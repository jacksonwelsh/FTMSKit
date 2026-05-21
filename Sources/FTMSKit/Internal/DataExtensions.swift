import Foundation

extension Data {
    /// Reads a little-endian integer at the given byte offset without bounds-checking overhead.
    func readUInt8(at offset: Int) -> UInt8 {
        self[startIndex + offset]
    }

    func readUInt16LE(at offset: Int) -> UInt16 {
        let lo = UInt16(self[startIndex + offset])
        let hi = UInt16(self[startIndex + offset + 1])
        return lo | (hi << 8)
    }

    func readInt16LE(at offset: Int) -> Int16 {
        Int16(bitPattern: readUInt16LE(at: offset))
    }

    /// Reads a 3-byte little-endian unsigned integer (UInt24).
    func readUInt24LE(at offset: Int) -> UInt32 {
        let b0 = UInt32(self[startIndex + offset])
        let b1 = UInt32(self[startIndex + offset + 1])
        let b2 = UInt32(self[startIndex + offset + 2])
        return b0 | (b1 << 8) | (b2 << 16)
    }
}
