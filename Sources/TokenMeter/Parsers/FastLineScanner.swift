import Foundation
import Darwin

/// Ultra-fast mmap + C memchr/memmem line scanner for multi-gigabyte JSONL logs.
enum FastLineScanner {
    static func forEachMatchingLine(
        at url: URL,
        needles: [Data],
        maxLineBytes: Int? = nil,
        handler: (Data) -> Void
    ) {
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

                var matched = false
                for needle in needles {
                    let hit = needle.withUnsafeBytes { nBuf -> Bool in
                        guard let nBase = nBuf.baseAddress, nBuf.count > 0 else { return false }
                        return memmem(lineStart, lineLen, nBase, nBuf.count) != nil
                    }
                    if hit {
                        matched = true
                        break
                    }
                }

                if matched {
                    let lineData = Data(bytes: lineStart, count: lineLen)
                    handler(lineData)
                }
            }
        }
    }
}
