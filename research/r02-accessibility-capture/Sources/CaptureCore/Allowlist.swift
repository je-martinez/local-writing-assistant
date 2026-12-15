/// The only apps the probe reads. Any other app is counted and nothing else: not even its bundle id.
public enum Allowlist {
    public static let textEdit = "com.apple.TextEdit"
    public static let notes = "com.apple.Notes"
    public static let mail = "com.apple.mail"
    public static let slack = "com.tinyspeck.slackmacgap"
    public static let safari = "com.apple.Safari"
    public static let chrome = "com.google.Chrome"
    public static let firefoxDeveloperEdition = "org.mozilla.firefoxdeveloperedition"

    public static let bundleIDs: Set<String> = [textEdit, notes, mail, slack, safari, chrome, firefoxDeveloperEdition]

    /// Web and Electron apps, whose accessibility tree may have to be switched on before it shows web content.
    public static let webContent: Set<String> = [slack, safari, chrome, firefoxDeveloperEdition]

    public static func permits(_ bundleID: String?) -> Bool {
        guard let bundleID else { return false }
        return bundleIDs.contains(bundleID)
    }
}

public enum FieldPolicy {
    public static let secureTextField = "AXSecureTextField"
    public static let textRoles: Set<String> = ["AXTextField", "AXTextArea", "AXComboBox", "AXSearchField"]

    /// AppKit and the browsers report a password field as role `AXTextField` with subrole `AXSecureTextField`; some report the role itself.
    public static func isSecure(role: String?, subrole: String?) -> Bool {
        role == secureTextField || subrole == secureTextField
    }

    /// A text role, a settable value or selected text, or an editable ancestor (web content inside a contenteditable region).
    /// Values of anything else, such as a mail message viewer, are never read.
    public static func isEditable(role: String?, settable: [String: Bool], hasEditableAncestor: () -> Bool) -> Bool {
        textRoles.contains(role ?? "") || settable[AXName.value] == true || settable[AXName.selectedText] == true || hasEditableAncestor()
    }
}
