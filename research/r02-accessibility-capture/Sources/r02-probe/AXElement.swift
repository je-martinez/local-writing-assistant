import ApplicationServices
import CaptureCore

/// `ElementReader` over a live `AXUIElement`. Every call is a read: nothing here sets an attribute.
struct AXElement: ElementReader {
    let ref: AXUIElement

    private func raw(_ attribute: String) -> (AXError, CFTypeRef?) {
        var value: CFTypeRef?
        let err = AXUIElementCopyAttributeValue(ref, attribute as CFString, &value)
        return (err, value)
    }

    func string(_ attribute: String) -> AXRead<String> {
        let (err, value) = raw(attribute)
        guard err == .success else { return .error(err.rawValue) }
        guard let s = value as? String else { return .wrongType }
        return .ok(s)
    }

    func range(_ attribute: String) -> AXRead<UTF16Range> {
        let (err, value) = raw(attribute)
        guard err == .success else { return .error(err.rawValue) }
        return Self.cfRange(value)
    }

    func integer(_ attribute: String) -> AXRead<Int> {
        let (err, value) = raw(attribute)
        guard err == .success else { return .error(err.rawValue) }
        guard let n = value as? Int else { return .wrongType }
        return .ok(n)
    }

    func hasElement(_ attribute: String) -> Bool {
        let (err, value) = raw(attribute)
        guard err == .success, let value else { return false }
        return CFGetTypeID(value) == AXUIElementGetTypeID()
    }

    func attributeNames() -> AXRead<[String]> {
        var names: CFArray?
        let err = AXUIElementCopyAttributeNames(ref, &names)
        guard err == .success else { return .error(err.rawValue) }
        return .ok((names as? [String]) ?? [])
    }

    func parameterizedAttributeNames() -> AXRead<[String]> {
        var names: CFArray?
        let err = AXUIElementCopyParameterizedAttributeNames(ref, &names)
        guard err == .success else { return .error(err.rawValue) }
        return .ok((names as? [String]) ?? [])
    }

    func isSettable(_ attribute: String) -> AXRead<Bool> {
        var settable = DarwinBoolean(false)
        let err = AXUIElementIsAttributeSettable(ref, attribute as CFString, &settable)
        guard err == .success else { return .error(err.rawValue) }
        return .ok(settable.boolValue)
    }

    func string(forRange range: UTF16Range) -> AXRead<String> {
        let (err, value) = parameterized("AXStringForRange", range)
        guard err == .success else { return .error(err.rawValue) }
        guard let s = value as? String else { return .wrongType }
        return .ok(s)
    }

    func bounds(forRange range: UTF16Range) -> AXRead<Rect> {
        let (err, value) = parameterized("AXBoundsForRange", range)
        guard err == .success else { return .error(err.rawValue) }
        guard let value, CFGetTypeID(value) == AXValueGetTypeID() else { return .wrongType }
        var rect = CGRect.zero
        guard AXValueGetValue(value as! AXValue, .cgRect, &rect) else { return .wrongType }
        return .ok(Rect(x: rect.origin.x, y: rect.origin.y, width: rect.width, height: rect.height))
    }

    private func parameterized(_ attribute: String, _ range: UTF16Range) -> (AXError, CFTypeRef?) {
        var cf = CFRange(location: range.location, length: range.length)
        guard let param = AXValueCreate(.cfRange, &cf) else { return (.failure, nil) }
        var value: CFTypeRef?
        let err = AXUIElementCopyParameterizedAttributeValue(ref, attribute as CFString, param, &value)
        return (err, value)
    }

    static func cfRange(_ value: CFTypeRef?) -> AXRead<UTF16Range> {
        guard let value, CFGetTypeID(value) == AXValueGetTypeID() else { return .wrongType }
        var r = CFRange()
        guard AXValueGetValue(value as! AXValue, .cfRange, &r) else { return .wrongType }
        return .ok(UTF16Range(location: r.location, length: r.length))
    }
}
