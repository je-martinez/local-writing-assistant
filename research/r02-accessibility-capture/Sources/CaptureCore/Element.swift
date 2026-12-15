/// The result of one Accessibility call.
public enum AXRead<T> {
    case ok(T)
    case error(Int32)
    case wrongType

    public var value: T? {
        if case .ok(let v) = self { return v }
        return nil
    }

    public var status: String {
        switch self {
        case .ok: "ok"
        case .error(let code): AXStatus.describe(code)
        case .wrongType: "wrong_type"
        }
    }
}

public enum AXStatus {
    public static func describe(_ code: Int32) -> String {
        code == 0 ? "ok" : "error \(code) \(names[code] ?? "unknown")"
    }

    static let names: [Int32: String] = [
        -25200: "failure", -25201: "illegal_argument", -25202: "invalid_ui_element", -25203: "invalid_ui_element_observer",
        -25204: "cannot_complete", -25205: "attribute_unsupported", -25206: "action_unsupported",
        -25207: "notification_unsupported", -25208: "not_implemented", -25209: "notification_already_registered",
        -25210: "notification_not_registered", -25211: "api_disabled", -25212: "no_value",
        -25213: "parameterized_attribute_unsupported", -25214: "not_enough_precision",
    ]
}

public struct Rect: Codable, Equatable, Sendable {
    public let x, y, width, height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        (self.x, self.y, self.width, self.height) = (x, y, width, height)
    }
}

public enum AXName {
    public static let role = "AXRole"
    public static let subrole = "AXSubrole"
    public static let value = "AXValue"
    public static let selectedText = "AXSelectedText"
    public static let selectedTextRange = "AXSelectedTextRange"
    public static let numberOfCharacters = "AXNumberOfCharacters"
    public static let visibleCharacterRange = "AXVisibleCharacterRange"
    public static let editableAncestor = "AXEditableAncestor"
    public static let focusedUIElementChanged = "AXFocusedUIElementChanged"
    public static let valueChanged = "AXValueChanged"
    public static let selectedTextChanged = "AXSelectedTextChanged"
}

/// Read-only access to one Accessibility element. The probe implements it over `AXUIElement`; the tests fake it.
public protocol ElementReader {
    func string(_ attribute: String) -> AXRead<String>
    func range(_ attribute: String) -> AXRead<UTF16Range>
    func integer(_ attribute: String) -> AXRead<Int>
    /// Whether the attribute holds another element, such as `AXEditableAncestor`.
    func hasElement(_ attribute: String) -> Bool
    func attributeNames() -> AXRead<[String]>
    func parameterizedAttributeNames() -> AXRead<[String]>
    func isSettable(_ attribute: String) -> AXRead<Bool>
    func string(forRange range: UTF16Range) -> AXRead<String>
    func bounds(forRange range: UTF16Range) -> AXRead<Rect>
}
