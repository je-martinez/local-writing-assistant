/// An Accessibility text range: a `CFRange` counted in UTF-16 code units.
public struct UTF16Range: Codable, Equatable, Sendable {
    public var location: Int
    public var length: Int

    public init(location: Int, length: Int) {
        self.location = location
        self.length = length
    }
}

/// The same text position counted three ways, to show which unit an app's ranges use.
public struct Offsets: Codable, Equatable, Sendable {
    public let utf16: Int
    public let scalars: Int
    public let graphemes: Int
}

public enum UTF16Text {
    /// The UTF-16 offset of the first occurrence of `needle`, compared code unit by code unit.
    /// Swift's `==` uses canonical equivalence, so it would hide normalization changes; this does not.
    public static func offset(of needle: String, in haystack: String) -> Int? {
        let h = Array(haystack.utf16), n = Array(needle.utf16)
        guard !n.isEmpty, n.count <= h.count else { return nil }
        return (0...(h.count - n.count)).first { h[$0..<($0 + n.count)].elementsEqual(n) }
    }

    /// The code units an Accessibility range covers, or nil when the range is outside the text.
    public static func slice(_ text: String, _ range: UTF16Range) -> [UInt16]? {
        let units = Array(text.utf16)
        guard range.location >= 0, range.length >= 0, range.location + range.length <= units.count else { return nil }
        return Array(units[range.location..<(range.location + range.length)])
    }

    /// A UTF-16 offset re-counted as Unicode scalars and grapheme clusters.
    public static func offsets(at utf16Offset: Int, in text: String) -> Offsets? {
        let units = Array(text.utf16)
        guard utf16Offset >= 0, utf16Offset <= units.count else { return nil }
        let prefix = String(decoding: units[..<utf16Offset], as: UTF16.self)
        return Offsets(utf16: utf16Offset, scalars: prefix.unicodeScalars.count, graphemes: prefix.count)
    }

    public static func equal(_ a: String, _ b: String) -> Bool { a.utf16.elementsEqual(b.utf16) }
}
