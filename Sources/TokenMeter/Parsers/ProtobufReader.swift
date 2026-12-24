import Foundation

/// Minimal, bounds-checked Protobuf wire-format reader for decoding Antigravity SQLite blobs.
struct ProtobufReader {
    enum WireValue {
        case varint(UInt64)
        case bytes(Data)
        case fixed64(UInt64)
        case fixed32(UInt32)
    }

    struct Field {
        let number: Int
        let value: WireValue
    }

    static func parseFields(from data: Data) -> [Field] {
        var fields: [Field] = []
        data.withUnsafeBytes { rawBuffer in
            let bytes = rawBuffer.bindMemory(to: UInt8.self)
            let count = bytes.count
            var idx = 0

            while idx < count {
                guard let tag = readVarint(bytes, count: count, idx: &idx) else { break }
                let fieldNumber = Int(tag >> 3)
                let wireType = Int(tag & 0x07)
                guard fieldNumber > 0 else { break }

                switch wireType {
                case 0:
                    guard let val = readVarint(bytes, count: count, idx: &idx) else { return }
                    fields.append(Field(number: fieldNumber, value: .varint(val)))
                case 1:
                    guard idx + 8 <= count else { return }
                    var v: UInt64 = 0
                    for shift in 0..<8 {
                        v |= UInt64(bytes[idx + shift]) << (shift * 8)
                    }
                    idx += 8
                    fields.append(Field(number: fieldNumber, value: .fixed64(v)))
                case 2:
                    guard let len64 = readVarint(bytes, count: count, idx: &idx) else { return }
                    guard len64 <= UInt64(count - idx) else { return }
                    let len = Int(len64)
                    let subData = Data(bytes: rawBuffer.baseAddress!.advanced(by: idx), count: len)
                    idx += len
                    fields.append(Field(number: fieldNumber, value: .bytes(subData)))
                case 5:
                    guard idx + 4 <= count else { return }
                    var v: UInt32 = 0
                    for shift in 0..<4 {
                        v |= UInt32(bytes[idx + shift]) << (shift * 8)
                    }
                    idx += 4
                    fields.append(Field(number: fieldNumber, value: .fixed32(v)))
                default:
                    return
                }
            }
        }
        return fields
    }

    private static func readVarint(_ bytes: UnsafeBufferPointer<UInt8>, count: Int, idx: inout Int) -> UInt64? {
        var result: UInt64 = 0
        var shift: UInt64 = 0
        while idx < count {
            let b = bytes[idx]
            idx += 1
            result |= UInt64(b & 0x7F) << shift
            if (b & 0x80) == 0 {
                return result
            }
            shift += 7
            if shift >= 64 { return nil }
        }
        return nil
    }
}
