import Foundation
import Darwin
import libzstd

/// Ultra-fast mmap + C memchr/memmem line scanner for multi-gigabyte JSONL and `.jsonl.zst` logs.
enum FastLineScanner {
    static func forEachMatchingLine(
        at url: URL,
        needles: [Data],
        maxLineBytes: Int? = nil,
        handler: (Data) -> Void
    ) {
        if url.pathExtension.lowercased() == "zst" {
            forEachMatchingZstdLine(at: url, needles: needles, maxLineBytes: maxLineBytes, handler: handler)
            return
        }

        guard let mapped = try? Data(contentsOf: url, options: [.mappedIfSafe]), !mapped.isEmpty else {
            return
        }

        mapped.withUnsafeBytes { rawBuf in
            guard let base = rawBuf.baseAddress else { return }
            let total = rawBuf.count
            var offset = 0

            while offset < total {
                let lineStart = base.advanced(by: offset)
                let remaining = total - offset
                let lineLen: Int
                if let nlPtr = memchr(lineStart, 0x0A, remaining) {
                    lineLen = UnsafeRawPointer(nlPtr) - lineStart
                    offset += lineLen + 1
                } else {
                    lineLen = remaining
                    offset = total
                }

                guard lineLen > 2 else { continue }
                if let maxBytes = maxLineBytes, lineLen > maxBytes { continue }

                if matchesAnyNeedle(ptr: lineStart, length: lineLen, needles: needles) {
                    let lineData = Data(bytes: lineStart, count: lineLen)
                    handler(lineData)
                }
            }
        }
    }

    /// Streams a Zstandard-compressed `.jsonl.zst` file through `ZSTD_decompressStream`
    /// using a fixed 128 KB window so archived multi-megabyte sessions never spike RAM.
    static func forEachMatchingZstdLine(
        at url: URL,
        needles: [Data],
        maxLineBytes: Int? = nil,
        handler: (Data) -> Void
    ) {
        guard let compressed = try? Data(contentsOf: url, options: [.mappedIfSafe]), !compressed.isEmpty else {
            return
        }
        guard let dctx = ZSTD_createDCtx() else { return }
        defer { ZSTD_freeDCtx(dctx) }

        let chunkSize = 131_072
        var outChunk = [UInt8](repeating: 0, count: chunkSize)
        var lineBuf = Data()
        lineBuf.reserveCapacity(8192)
        var skippingOverlong = false

        compressed.withUnsafeBytes { rawIn in
            guard let inBase = rawIn.baseAddress else { return }
            var inBuf = ZSTD_inBuffer(src: inBase, size: rawIn.count, pos: 0)

            outChunk.withUnsafeMutableBytes { rawOut in
                guard let outBase = rawOut.baseAddress else { return }

                while inBuf.pos < inBuf.size {
                    var outBuf = ZSTD_outBuffer(dst: outBase, size: chunkSize, pos: 0)
                    let ret = ZSTD_decompressStream(dctx, &outBuf, &inBuf)
                    if ZSTD_isError(ret) != 0 {
                        break
                    }
                    let produced = outBuf.pos
                    if produced == 0 {
                        if ret == 0 { break }
                        continue
                    }

                    var cursor = 0
                    while cursor < produced {
                        let segStart = outBase.advanced(by: cursor)
                        let rem = produced - cursor
                        if let nlPtr = memchr(segStart, 0x0A, rem) {
                            let segLen = UnsafeRawPointer(nlPtr) - UnsafeRawPointer(segStart)
                            cursor += segLen + 1

                            if skippingOverlong {
                                skippingOverlong = false
                                lineBuf.removeAll(keepingCapacity: true)
                                continue
                            }

                            if lineBuf.isEmpty {
                                // Fast path: complete line contained within current chunk
                                if segLen > 2 && (maxLineBytes == nil || segLen <= maxLineBytes!) {
                                    if matchesAnyNeedle(ptr: segStart, length: segLen, needles: needles) {
                                        handler(Data(bytes: segStart, count: segLen))
                                    }
                                }
                            } else {
                                if let maxBytes = maxLineBytes, lineBuf.count + segLen > maxBytes {
                                    lineBuf.removeAll(keepingCapacity: true)
                                } else {
                                    lineBuf.append(segStart.assumingMemoryBound(to: UInt8.self), count: segLen)
                                    if lineBuf.count > 2 {
                                        let matched = lineBuf.withUnsafeBytes { lb -> Bool in
                                            guard let base = lb.baseAddress else { return false }
                                            return matchesAnyNeedle(ptr: base, length: lb.count, needles: needles)
                                        }
                                        if matched {
                                            handler(lineBuf)
                                        }
                                    }
                                    lineBuf.removeAll(keepingCapacity: true)
                                }
                            }
                        } else {
                            // Partial line spanning into next decompressed chunk
                            if !skippingOverlong {
                                if let maxBytes = maxLineBytes, lineBuf.count + rem > maxBytes {
                                    skippingOverlong = true
                                    lineBuf.removeAll(keepingCapacity: true)
                                } else {
                                    lineBuf.append(segStart.assumingMemoryBound(to: UInt8.self), count: rem)
                                }
                            }
                            cursor = produced
                        }
                    }
                }
            }
        }

        if !skippingOverlong && lineBuf.count > 2 {
            let matched = lineBuf.withUnsafeBytes { lb -> Bool in
                guard let base = lb.baseAddress else { return false }
                return matchesAnyNeedle(ptr: base, length: lb.count, needles: needles)
            }
            if matched {
                handler(lineBuf)
            }
        }
    }

    @inline(__always)
    private static func matchesAnyNeedle(ptr: UnsafeRawPointer, length: Int, needles: [Data]) -> Bool {
        for needle in needles {
            let hit = needle.withUnsafeBytes { nBuf -> Bool in
                guard let nBase = nBuf.baseAddress, nBuf.count > 0 else { return false }
                return memmem(ptr, length, nBase, nBuf.count) != nil
            }
            if hit { return true }
        }
        return false
    }
}
