import Foundation
import Testing
@testable import CaptureCore

// No test touches the Accessibility API, so none needs the permission. FakeElement stands in for an AXUIElement.

final class FakeElement: ElementReader {
    var strings: [String: String] = [:]
    var ranges: [String: UTF16Range] = [:]
    var integers: [String: Int] = [:]
    var elements: Set<String> = []
    var settable: [String: Bool] = [:]
    var names = ["AXRole", "AXValue", "AXSelectedText", "AXSelectedTextRange", "AXNumberOfCharacters"]
    var parameterized = ["AXBoundsForRange", "AXStringForRange"]
    var calls: [String] = []

    init(role: String, subrole: String? = nil, value: String? = nil, selected: String? = nil, range: UTF16Range? = nil) {
        strings["AXRole"] = role
        strings["AXSubrole"] = subrole
        strings["AXValue"] = value
        strings["AXSelectedText"] = selected
        ranges["AXSelectedTextRange"] = range
        if let value { integers["AXNumberOfCharacters"] = value.utf16.count }
        settable["AXValue"] = true
    }

    func string(_ a: String) -> AXRead<String> { calls.append(a); return strings[a].map { .ok($0) } ?? .error(-25212) }
    func range(_ a: String) -> AXRead<UTF16Range> { calls.append(a); return ranges[a].map { .ok($0) } ?? .error(-25205) }
    func integer(_ a: String) -> AXRead<Int> { calls.append(a); return integers[a].map { .ok($0) } ?? .error(-25205) }
    func hasElement(_ a: String) -> Bool { calls.append(a); return elements.contains(a) }
    func attributeNames() -> AXRead<[String]> { calls.append("names"); return .ok(names) }
    func parameterizedAttributeNames() -> AXRead<[String]> { calls.append("parameterized"); return .ok(parameterized) }
    func isSettable(_ a: String) -> AXRead<Bool> { calls.append("settable:" + a); return settable[a].map { .ok($0) } ?? .ok(false) }

    func string(forRange r: UTF16Range) -> AXRead<String> {
        calls.append("AXStringForRange")
        guard let v = strings["AXValue"], let units = UTF16Text.slice(v, r) else { return .error(-25201) }
        return .ok(String(decoding: units, as: UTF16.self))
    }

    func bounds(forRange r: UTF16Range) -> AXRead<Rect> {
        calls.append("AXBoundsForRange")
        return .ok(Rect(x: 100, y: 200, width: 8 * Double(r.length), height: 18))
    }
}

func fixture(_ id: String) -> Fixture { Fixtures.all.first { $0.id == id }! }

/// The fixture word's UTF-16 range in `value`.
func wordRange(_ f: Fixture, in value: String? = nil) -> UTF16Range {
    let v = value ?? f.text
    return UTF16Range(location: UTF16Text.offset(of: f.select!, in: v)!, length: f.select!.utf16.count)
}

let packageRoot = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
let privateSentinel = "PRIVATE-SENTINEL: someone's real draft, which must never be recorded"

// MARK: - Allowlist

@Test func allowlistHoldsExactlyTheSevenScopedApps() {
    #expect(Allowlist.bundleIDs == ["com.apple.TextEdit", "com.apple.Notes", "com.apple.mail", "com.tinyspeck.slackmacgap",
                                    "com.apple.Safari", "com.google.Chrome", "org.mozilla.firefoxdeveloperedition"])
    #expect(!Allowlist.permits(nil))
    #expect(!Allowlist.permits("com.apple.Terminal"))
    #expect(!Allowlist.permits("com.apple.textedit"))  // bundle ids compare exactly
}

@Test func otherAppsAreCountedButNeitherReadNorNamed() throws {
    let r = Recorder(mode: "test", plannedSeconds: 1, osVersion: "test", startedAt: "test")
    #expect(!r.activation(bundleID: "com.example.private-app", version: "9.9"))
    #expect(!r.activation(bundleID: nil, version: nil))
    let element = FakeElement(role: "AXTextArea", value: privateSentinel)
    #expect(r.snapshot(app: "com.example.private-app", kind: "query", name: nil, via: nil, element: element) == nil)
    #expect(element.calls.isEmpty)
    r.registration(app: "com.example.private-app", name: "observer_create", status: "ok")
    r.enableStep(app: "com.example.private-app", flag: "none", setStatus: nil, focusStatus: "ok", role: nil, subrole: nil, reachedField: false)
    #expect(r.output.nonAllowlistedActivations == 2)
    #expect(r.output.nonAllowlistedEvents == 1)
    #expect(r.output.apps.isEmpty && r.output.events.isEmpty)
    let json = String(decoding: try r.json(), as: UTF8.self)
    #expect(!json.contains("example") && !json.contains("9.9"))
}

// MARK: - Secure fields

@Test(arguments: [("AXTextField", "AXSecureTextField"), ("AXSecureTextField", nil)] as [(String, String?)])
func secureFieldsGetOnlyRoleAndSubroleReads(role: String, subrole: String?) throws {
    let element = FakeElement(role: role, subrole: subrole, value: Fixtures.passwordFieldValue,
                              selected: Fixtures.passwordFieldValue, range: UTF16Range(location: 0, length: 20))
    let r = Recorder(mode: "test", plannedSeconds: 1, osVersion: "test", startedAt: "test")
    let snap = try #require(r.snapshot(app: Allowlist.safari, kind: "query", name: nil, via: nil, element: element))
    #expect(element.calls == ["AXRole", "AXSubrole"])
    #expect(snap.secureSkipped == true)
    #expect(snap.valueStatus == nil && snap.fixture == nil && snap.selection == nil && snap.editable == nil)
    #expect(r.output.secureSkipped == 1)
    #expect(r.output.elementKinds.isEmpty)
}

// MARK: - Fixture matching

@Test func everyFixtureMatchesItselfExactly() {
    for f in Fixtures.all {
        #expect(Fixtures.match(f.text) == FixtureMatch(fixture: f, kind: .exact, offsetUTF16: 0))
    }
}

@Test func surroundingTextGivesContainsWithAUTF16Offset() {
    let f = fixture("guided")
    let value = "👋\n" + f.text + "\n\nSent from a synthetic signature"
    #expect(Fixtures.match(value) == FixtureMatch(fixture: f, kind: .contains, offsetUTF16: 3))
    #expect(Fixtures.match(f.text + "\n")?.kind == .contains)
}

@Test func normalizationChangesAreCanonicalNotExact() {
    let f = fixture("es-textarea")
    let nfd = f.text.decomposedStringWithCanonicalMapping
    #expect(nfd == f.text)  // Swift's == hides the change...
    #expect(!UTF16Text.equal(nfd, f.text))  // ...code units do not
    #expect(Fixtures.match(nfd)?.kind == .canonical)
    #expect(Fixtures.match(fixture("textedit").text.replacingOccurrences(of: "\n", with: "\r\n"))?.kind == .canonical)
    #expect(Fixtures.match(fixture("en-input").text.replacingOccurrences(of: " ", with: "\u{00A0}"))?.kind == .canonical)
}

@Test func aChangedCopyIsPartialAndOtherTextIsNotAFixture() {
    let f = fixture("guided")
    let changed = f.text.replacingOccurrences(of: "👋🏽", with: ":wave::skin-tone-3:")
    #expect(Fixtures.match("Re: " + changed) == FixtureMatch(fixture: f, kind: .partial, offsetUTF16: 4))
    #expect(Fixtures.match(privateSentinel) == nil)
    #expect(Fixtures.match("") == nil)
    #expect(Fixtures.match("café") == nil)  // a shared word is not a fixture
}

// MARK: - UTF-16 ranges

@Test func selectedWordsSitAtDifferentOffsetsInEachUnit() {
    // Hand-counted: "R02 synthetic input: the café opens at 9:30 " is 44 characters, 👩🏽‍💻 is 1 grapheme, 4 scalars
    // and 7 code units, and " and the naïve " is 15 characters.
    #expect(Fixtures.wordOffsets["en-input"] == Offsets(utf16: 66, scalars: 63, graphemes: 60))
    // "R02 guided fixture " is 19, 👋🏽 is 1 grapheme, 2 scalars and 4 code units, ": el pingüino comió " is 20.
    #expect(Fixtures.wordOffsets["guided"] == Offsets(utf16: 43, scalars: 41, graphemes: 40))
    for f in Fixtures.all where f.select != nil {
        let o = Fixtures.wordOffsets[f.id]!
        #expect(o.utf16 > o.scalars && o.scalars >= o.graphemes, "\(f.id) must put the word after an emoji")
    }
    #expect("jalapeño".utf16.count == 8 && "azúcar".utf16.count == 6)
}

@Test func slicesAreBoundsChecked() {
    let text = fixture("mix-editable").text
    let r = wordRange(fixture("mix-editable"))
    #expect(UTF16Text.slice(text, r).map { String(decoding: $0, as: UTF16.self) } == "kerfuffle")
    #expect(UTF16Text.slice(text, UTF16Range(location: text.utf16.count, length: 0)) == [])
    #expect(UTF16Text.slice(text, UTF16Range(location: text.utf16.count, length: 1)) == nil)
    #expect(UTF16Text.slice(text, UTF16Range(location: -1, length: 2)) == nil)
    #expect(UTF16Text.slice(text, UTF16Range(location: 0, length: -1)) == nil)
    #expect(UTF16Text.offsets(at: text.utf16.count + 1, in: text) == nil)
}

@Test(arguments: ["en-input", "es-textarea", "mix-editable", "textedit", "guided"])
func aUTF16SelectionRangeIsConfirmedThreeWays(id: String) throws {
    let f = fixture(id)
    let range = wordRange(f)
    let element = FakeElement(role: "AXTextArea", value: f.text, selected: f.select, range: range)
    let (snap, kind) = Snapshot.take(element)
    #expect(snap.fixture == id && snap.matchKind == .exact && snap.valueLengthUTF16 == f.text.utf16.count)
    #expect(snap.numberOfCharacters == f.text.utf16.count)
    #expect(kind?.settable["AXValue"] == true)
    let sel = try #require(snap.selection)
    #expect(sel.selectedTextStatus == "fixture_word")
    #expect(sel.range == range && sel.expected?.utf16 == range.location)
    #expect(sel.rangeMatchesUTF16 == true && sel.rangeSliceMatchesSelectedText == true && sel.stringForRange == "matches")
    #expect(sel.boundsForRange != nil)
}

@Test func aGraphemeCountedRangeIsCaught() throws {
    let f = fixture("guided")
    let graphemes = Fixtures.wordOffsets["guided"]!.graphemes
    let element = FakeElement(role: "AXTextArea", value: f.text, selected: f.select,
                              range: UTF16Range(location: graphemes, length: f.select!.count))
    let sel = try #require(Snapshot.take(element).0.selection)
    #expect(sel.rangeMatchesUTF16 == false && sel.rangeSliceMatchesSelectedText == false && sel.stringForRange == "differs")
}

@Test func aRangeInsideALongerValueIsOffsetBySurroundingText() throws {
    let f = fixture("guided")
    let value = "Hola 👋🏽\n" + f.text + "\n-- \nsynthetic signature"
    let element = FakeElement(role: "AXTextArea", value: value, selected: f.select, range: wordRange(f, in: value))
    let snap = Snapshot.take(element).0
    #expect(snap.matchKind == .contains && snap.fixtureOffsetUTF16 == 10)
    #expect(snap.selection?.expected?.utf16 == 10 + 43 && snap.selection?.rangeMatchesUTF16 == true)
}

@Test func aNonFixtureValueRecordsNoLengthsAndNoSelection() {
    let element = FakeElement(role: "AXTextArea", value: privateSentinel, selected: "real", range: UTF16Range(location: 3, length: 4))
    let (snap, kind) = Snapshot.take(element)
    #expect(snap.fixture == Fixtures.nonFixture && snap.valueStatus == "ok")
    #expect(snap.valueLengthUTF16 == nil && snap.numberOfCharacters == nil && snap.visibleCharacterRange == nil && snap.selection == nil)
    #expect(!element.calls.contains("AXSelectedText") && !element.calls.contains("AXNumberOfCharacters"))
    #expect(kind != nil)  // attribute names are still recorded
}

@Test func anUnreadableValueKeepsOnlyAFixtureWordSelection() throws {
    let f = fixture("guided")
    let word = FakeElement(role: "AXTextArea", selected: f.select, range: UTF16Range(location: 43, length: 8))
    let sel = try #require(Snapshot.take(word).0.selection)
    #expect(sel.selectedTextStatus == "fixture_word" && sel.range == UTF16Range(location: 43, length: 8))
    #expect(sel.expected == nil && sel.rangeMatchesUTF16 == nil)

    let other = FakeElement(role: "AXTextArea", selected: "real", range: UTF16Range(location: 3, length: 4))
    let otherSel = try #require(Snapshot.take(other).0.selection)
    #expect(otherSel.selectedTextStatus == Fixtures.nonFixture && otherSel.range == nil && otherSel.boundsForRange == nil)
}

@Test func nonEditableElementsAreNotRead() {
    let element = FakeElement(role: "AXStaticText", value: privateSentinel)
    element.settable["AXValue"] = false
    let (snap, kind) = Snapshot.take(element)
    #expect(snap.editable == false && snap.valueStatus == nil && kind == nil)
    #expect(!element.calls.contains("AXValue"))
}

@Test func aWebAreaIsReadOnlyWhenItIsEditable() {
    let f = fixture("guided")
    let body = FakeElement(role: "AXWebArea", value: f.text)
    body.settable = ["AXValue": false, "AXSelectedText": true]  // an editable WebKit body, as in a compose window
    #expect(Snapshot.take(body).0.fixture == "guided")

    let viewer = FakeElement(role: "AXWebArea", value: privateSentinel)
    viewer.settable = [:]  // a read-only message viewer
    #expect(Snapshot.take(viewer).0.editable == false && !viewer.calls.contains("AXValue"))

    let editableChild = FakeElement(role: "AXGroup", value: f.text)
    editableChild.settable = [:]
    editableChild.elements = ["AXEditableAncestor"]
    #expect(Snapshot.take(editableChild).0.editable == true)
}

// MARK: - No text in any output

@Test func serializedOutputHoldsNoFixtureOrPrivateText() throws {
    let r = Recorder(mode: "test", plannedSeconds: 1, osVersion: "test", startedAt: "test")
    r.activation(bundleID: Allowlist.notes, version: "1")
    for f in Fixtures.all {
        let variants = [f.text, f.text + "\n-- synthetic signature", f.text.decomposedStringWithCanonicalMapping,
                        f.text.replacingOccurrences(of: f.marker, with: f.marker + " changed")]
        for v in variants {
            let range = f.select.flatMap { UTF16Text.offset(of: $0, in: v) }.map { UTF16Range(location: $0, length: f.select!.utf16.count) }
            r.snapshot(app: Allowlist.notes, kind: "notification", name: "AXValueChanged", via: "app",
                       element: FakeElement(role: "AXTextArea", value: v, selected: f.select, range: range))
        }
    }
    r.snapshot(app: Allowlist.chrome, kind: "query", name: nil, via: nil,
               element: FakeElement(role: "AXTextField", subrole: "AXSecureTextField", value: Fixtures.passwordFieldValue))
    r.snapshot(app: Allowlist.mail, kind: "query", name: nil, via: nil,
               element: FakeElement(role: "AXTextArea", value: privateSentinel, selected: privateSentinel))
    let json = String(decoding: try r.json(), as: UTF8.self)
    #expect(r.output.events.count == Fixtures.all.count * 4 + 3)
    for s in Fixtures.forbiddenInOutput + [privateSentinel] {
        #expect(!json.contains(s), "output contains a forbidden string")
    }
}

/// Covers the committed live results and logs: every file under results/.
@Test func committedResultsHoldNoFixtureText() throws {
    let dir = packageRoot.appendingPathComponent("results")
    let files = FileManager.default.enumerator(at: dir, includingPropertiesForKeys: nil)?.compactMap { $0 as? URL } ?? []
    for file in files where !file.hasDirectoryPath {
        let text = try String(contentsOf: file, encoding: .utf8)
        for s in Fixtures.forbiddenInOutput {
            #expect(!text.contains(s), "\(file.lastPathComponent) contains a fixture string")
        }
    }
}

// MARK: - Fixture files

@Test func fixtureFilesCarryTheSameStrings() throws {
    let txt = try String(contentsOf: packageRoot.appendingPathComponent("fixtures/textedit.txt"), encoding: .utf8)
    #expect(UTF16Text.equal(txt, fixture("textedit").text + "\n"))
    let html = try String(contentsOf: packageRoot.appendingPathComponent("fixtures/fields.html"), encoding: .utf8)
    for id in ["en-input", "es-textarea", "mix-editable", "otp"] {
        let literal = "\"" + fixture(id).text.replacingOccurrences(of: "\n", with: "\\n") + "\""
        #expect(UTF16Text.offset(of: literal, in: html) != nil, "fields.html lacks \(id)")
    }
    #expect(UTF16Text.offset(of: "\"" + Fixtures.passwordFieldValue + "\"", in: html) != nil)
}
