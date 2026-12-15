import Foundation

/// A synthetic text written for this issue. `select` is the word a run selects. `marker` identifies a copy that an app changed.
public struct Fixture: Sendable, Equatable {
    public let id: String
    public let text: String
    public let select: String?
    public let marker: String
}

public enum MatchKind: String, Codable, Sendable {
    /// The value is the fixture, code unit for code unit.
    case exact
    /// The value holds the fixture unchanged, with other text around it (a signature, a trailing newline).
    case contains
    /// The value holds the fixture after NFC, LF line endings, no-break spaces as spaces and trimming.
    case canonical
    /// The value holds the fixture's marker but not the whole fixture: the app changed the text.
    case partial
}

public struct FixtureMatch: Sendable, Equatable {
    public let fixture: Fixture
    public let kind: MatchKind
    /// Where the fixture (or, for `partial`, its marker) starts in the value. Nil for `canonical`.
    public let offsetUTF16: Int?
}

public enum Fixtures {
    public static let nonFixture = "non_fixture"

    // The browser page (fixtures/fields.html) and the TextEdit file (fixtures/textedit.txt) carry the same strings; a test checks them.
    public static let all: [Fixture] = [
        Fixture(id: "en-input", text: "R02 synthetic input: the café opens at 9:30 👩🏽‍💻 and the naïve résumé check runs later.",
                select: "résumé", marker: "R02 synthetic input"),
        Fixture(id: "es-textarea", text: "Nota sintética R02 🚀\nEl señor Núñez pidió un café con azúcar y una piña.",
                select: "azúcar", marker: "Nota sintética R02"),
        Fixture(id: "mix-editable", text: "Mixed R02 fixture 🇪🇸 ✍️: año, über and coöperate, then the word kerfuffle.",
                select: "kerfuffle", marker: "Mixed R02 fixture"),
        Fixture(id: "otp", text: "R02-OTP-FIXTURE", select: nil, marker: "R02-OTP-FIXTURE"),
        Fixture(id: "textedit", text: "R02 TextEdit fixture ✍🏽\nLa niña escribió «hola» y el café está frío.\nThe naïve façade costs €5.",
                select: "façade", marker: "R02 TextEdit fixture"),
        Fixture(id: "guided", text: "R02 guided fixture 👋🏽: el pingüino comió jalapeño y crème brûlée.",
                select: "jalapeño", marker: "R02 guided fixture"),
    ]

    /// The fixture page puts this in its password field. The probe never reads a secure field; the output check covers it anyway.
    public static let passwordFieldValue = "R02-password-fixture"

    /// Every fixture string, line and selected word: none of them may appear in any output.
    public static var forbiddenInOutput: [String] {
        all.flatMap { f in [f.text, f.marker] + f.text.split(separator: "\n").map(String.init) + (f.select.map { [$0] } ?? []) }
            + [passwordFieldValue]
    }

    /// Finds a fixture in a captured value. Returns nil for any other text.
    public static func match(_ value: String, in fixtures: [Fixture] = all) -> FixtureMatch? {
        if let f = fixtures.first(where: { UTF16Text.equal($0.text, value) }) {
            return FixtureMatch(fixture: f, kind: .exact, offsetUTF16: 0)
        }
        for f in fixtures {
            if let o = UTF16Text.offset(of: f.text, in: value) { return FixtureMatch(fixture: f, kind: .contains, offsetUTF16: o) }
        }
        let v = canonical(value)
        for f in fixtures where UTF16Text.offset(of: canonical(f.text), in: v) != nil {
            return FixtureMatch(fixture: f, kind: .canonical, offsetUTF16: nil)
        }
        for f in fixtures {
            if let o = UTF16Text.offset(of: f.marker, in: value) { return FixtureMatch(fixture: f, kind: .partial, offsetUTF16: o) }
        }
        return nil
    }

    static func canonical(_ s: String) -> String {
        s.precomposedStringWithCanonicalMapping
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .replacingOccurrences(of: "\u{00A0}", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Where each fixture's selected word sits in the fixture, counted three ways. Metadata only.
    public static var wordOffsets: [String: Offsets] {
        var result: [String: Offsets] = [:]
        for f in all {
            if let w = f.select, let o = UTF16Text.offset(of: w, in: f.text) { result[f.id] = UTF16Text.offsets(at: o, in: f.text) }
        }
        return result
    }
}
