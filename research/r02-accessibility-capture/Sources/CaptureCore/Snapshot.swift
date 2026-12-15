/// What one element supports. Recorded once per app, role and subrole.
public struct ElementKind: Codable, Equatable, Sendable {
    public var attributes: [String]
    public var parameterizedAttributes: [String]
    public var settable: [String: Bool]
    /// Result of registering each notification on the element itself.
    public var elementNotifications: [String: String] = [:]
}

/// Metadata about one element. It holds no text: values and selections are compared with the fixtures in memory and dropped.
/// Lengths, ranges and bounds are kept only when the value is a fixture, or when the value is unreadable and the selection is a fixture word.
public struct ElementSnapshot: Codable, Equatable, Sendable {
    public var role: String?
    public var subrole: String?
    public var secureSkipped: Bool?
    public var editable: Bool?
    public var valueStatus: String?
    /// The fixture id, or `non_fixture`.
    public var fixture: String?
    public var matchKind: MatchKind?
    public var fixtureOffsetUTF16: Int?
    public var valueLengthUTF16: Int?
    public var numberOfCharacters: Int?
    public var numberOfCharactersStatus: String?
    public var visibleCharacterRange: UTF16Range?
    public var visibleCharacterRangeStatus: String?
    public var selection: SelectionSnapshot?
}

public struct SelectionSnapshot: Codable, Equatable, Sendable {
    /// `fixture_word`, `empty`, `non_fixture`, or the read error.
    public var selectedTextStatus: String
    public var selectedLengthUTF16: Int?
    public var rangeStatus: String
    public var range: UTF16Range?
    /// Where the fixture word sits in the captured value, counted three ways.
    public var expected: Offsets?
    /// Whether `range` equals the word's UTF-16 location and length.
    public var rangeMatchesUTF16: Bool?
    /// Whether the value's code units at `range` equal the selected text.
    public var rangeSliceMatchesSelectedText: Bool?
    /// `matches`, `differs`, or the read error, for `AXStringForRange` at `range`.
    public var stringForRange: String?
    public var boundsForRange: Rect?
    public var boundsForRangeStatus: String?
}

public enum Snapshot {
    public static let settableChecked = [AXName.value, AXName.selectedText, AXName.selectedTextRange]

    /// Reads one element. A secure field gets exactly two calls, for its role and subrole.
    public static func take(_ e: ElementReader) -> (ElementSnapshot, ElementKind?) {
        let role = e.string(AXName.role).value
        let subrole = e.string(AXName.subrole).value
        var s = ElementSnapshot(role: role, subrole: subrole)
        if FieldPolicy.isSecure(role: role, subrole: subrole) {
            s.secureSkipped = true
            return (s, nil)
        }
        var settable: [String: Bool] = [:]
        for a in settableChecked { settable[a] = e.isSettable(a).value }
        let editable = FieldPolicy.isEditable(role: role, settable: settable) { e.hasElement(AXName.editableAncestor) }
        s.editable = editable
        guard editable else { return (s, nil) }
        let kind = ElementKind(attributes: (e.attributeNames().value ?? []).sorted(),
                               parameterizedAttributes: (e.parameterizedAttributeNames().value ?? []).sorted(),
                               settable: settable)

        let read = e.string(AXName.value)
        s.valueStatus = read.status
        let value = read.value
        let match = value.flatMap { Fixtures.match($0) }
        if value != nil { s.fixture = match?.fixture.id ?? Fixtures.nonFixture }
        if let match, let value {
            s.matchKind = match.kind
            s.fixtureOffsetUTF16 = match.offsetUTF16
            s.valueLengthUTF16 = value.utf16.count
            let count = e.integer(AXName.numberOfCharacters)
            (s.numberOfCharacters, s.numberOfCharactersStatus) = (count.value, count.status)
            let visible = e.range(AXName.visibleCharacterRange)
            (s.visibleCharacterRange, s.visibleCharacterRangeStatus) = (visible.value, visible.status)
        }
        // A non-fixture value ends here: its selection is not read.
        if match != nil || value == nil { s.selection = selection(e, value: value, match: match) }
        return (s, kind)
    }

    static func selection(_ e: ElementReader, value: String?, match: FixtureMatch?) -> SelectionSnapshot {
        let read = e.string(AXName.selectedText)
        let rangeRead = e.range(AXName.selectedTextRange)
        var sel = SelectionSnapshot(selectedTextStatus: read.status, rangeStatus: rangeRead.status)
        guard let selected = read.value else {
            if match != nil { sel.range = rangeRead.value }
            return sel
        }
        let candidates = match.map { [$0.fixture] } ?? Fixtures.all
        let word = candidates.compactMap(\.select).first { UTF16Text.equal($0, selected) }
        if selected.isEmpty {
            sel.selectedTextStatus = "empty"
        } else if word == nil {
            sel.selectedTextStatus = Fixtures.nonFixture
        } else {
            sel.selectedTextStatus = "fixture_word"
            sel.selectedLengthUTF16 = selected.utf16.count
        }
        // Ranges and bounds only in a fixture context: a fixture value, or a fixture word in an unreadable value.
        guard match != nil || word != nil, let range = rangeRead.value else { return sel }
        sel.range = range
        if let value {
            sel.rangeSliceMatchesSelectedText = UTF16Text.slice(value, range).map { $0.elementsEqual(selected.utf16) } ?? false
            if let word, let at = UTF16Text.offset(of: word, in: value) {
                sel.expected = UTF16Text.offsets(at: at, in: value)
                sel.rangeMatchesUTF16 = range == UTF16Range(location: at, length: word.utf16.count)
            }
        }
        if !selected.isEmpty {
            let r = e.string(forRange: range)
            sel.stringForRange = r.value.map { UTF16Text.equal($0, selected) ? "matches" : "differs" } ?? r.status
        }
        let b = e.bounds(forRange: range)
        (sel.boundsForRange, sel.boundsForRangeStatus) = (b.value, b.status)
        return sel
    }
}
