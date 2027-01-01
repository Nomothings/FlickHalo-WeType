import AppKit
import ApplicationServices
import Carbon.HIToolbox
import Foundation

/// Controls what happens when the user single-taps the floating orb or keyboard microphone key.
public enum OrbTapVoiceEngine: String, CaseIterable, Identifiable, Codable, Sendable {
    case externalIME = "external_ime"
    case builtIn = "built_in"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .externalIME: "微信输入法 / 外部语音"
        case .builtIn: "轻环内置听写"
        }
    }

    public var subtitle: String {
        switch self {
        case .externalIME:
            "单点悬浮球或键盘麦克风直接发送系统修饰键热键，不抢焦点、不弹窗，与实体键盘左 Option 及 PenRemote 手写笔侧键互通控制同一次微信语音。"
        case .builtIn:
            "使用轻环内置的 Apple 语音识别 / 云端 ASR 与悬浮草稿面板。"
        }
    }
}

/// Verified hardware modifier triggers used by WeType (微信输入法) and macOS Dictation.
public enum ExternalVoiceTrigger: String, CaseIterable, Identifiable, Codable, Sendable {
    case leftOption = "left_option"
    case rightOption = "right_option"
    case leftControl = "left_control"
    case doubleLeftControl = "double_left_control"
    case doubleFn = "double_fn"
    case leftShift = "left_shift"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .leftOption: "左 Option ⌥（微信输入法默认）"
        case .rightOption: "右 Option ⌥"
        case .leftControl: "左 Control ⌃"
        case .doubleLeftControl: "双击左 Control ⌃⌃（系统听写）"
        case .doubleFn: "双击 Fn 🌐（系统听写）"
        case .leftShift: "左 Shift ⇧"
        }
    }

    public var shortBadge: String {
        switch self {
        case .leftOption: "左 ⌥"
        case .rightOption: "右 ⌥"
        case .leftControl: "左 ⌃"
        case .doubleLeftControl: "双击左 ⌃"
        case .doubleFn: "双击 Fn"
        case .leftShift: "左 ⇧"
        }
    }

    public var keyCode: CGKeyCode {
        switch self {
        case .leftOption: CGKeyCode(kVK_Option)
        case .rightOption: CGKeyCode(kVK_RightOption)
        case .leftControl, .doubleLeftControl: CGKeyCode(kVK_Control)
        case .doubleFn: CGKeyCode(kVK_Function)
        case .leftShift: CGKeyCode(kVK_Shift)
        }
    }

    public var flagMask: CGEventFlags {
        switch self {
        case .leftOption, .rightOption: .maskAlternate
        case .leftControl, .doubleLeftControl: .maskControl
        case .doubleFn: .maskSecondaryFn
        case .leftShift: .maskShift
        }
    }

    /// Device-dependent side mask in CGEventFlags lower 16 bits (matches IOLLEvent.h NX_DEVICE*KEYMASK),
    /// required by WeType to distinguish Left vs Right Option/Shift/Control.
    public var deviceMask: CGEventFlags {
        switch self {
        case .leftOption: CGEventFlags(rawValue: 0x0000_0020)
        case .rightOption: CGEventFlags(rawValue: 0x0000_0040)
        case .leftControl, .doubleLeftControl: CGEventFlags(rawValue: 0x0000_0001)
        case .doubleFn: []
        case .leftShift: CGEventFlags(rawValue: 0x0000_0002)
        }
    }

    public var tapCount: Int {
        switch self {
        case .doubleLeftControl, .doubleFn: 2
        default: 1
        }
    }
}

/// Bridges FlickHalo's non-activating orb & touch keyboard cleanly to WeType (微信输入法)
/// and any other macOS InputMethodKit IME.
@MainActor
public enum WeTypeVoiceBridge {
    private static let modifierHoldMs: UInt64 = 60
    private static let doubleTapGapMs: UInt64 = 110
    private static let eventTag: Int64 = 0x4648_5754 // 'FHWT'

    /// Pure classifier for unit tests and live TIS inspection.
    public nonisolated static func isWeTypeSource(id: String?, localizedName: String?) -> Bool {
        if let id = id?.lowercased(), id.contains("wetype") {
            return true
        }
        if let name = localizedName, name.contains("微信输入法") || name.localizedCaseInsensitiveContains("wetype") {
            return true
        }
        return false
    }

    /// Pure classifier for floating IME candidate / voice windows so tapping them never dismisses the touch keyboard.
    public nonisolated static func isFloatingIMEOwner(bundleID: String?, ownerName: String?) -> Bool {
        let b = bundleID?.lowercased() ?? ""
        let n = ownerName?.lowercased() ?? ""
        if b.contains("wetype") || b.contains("inputmethod") || b.contains("squirrel") || b.contains("sogou") || b.contains("baidu.inputmethod") {
            return true
        }
        if n.contains("wetype") || n.contains("微信输入法") || n.contains("inputmethod") || n.contains("scim") || n.contains("tcim") {
            return true
        }
        return false
    }

    public static func currentInputSourceInfo() -> (id: String?, name: String?) {
        let current = TISCopyCurrentKeyboardInputSource().takeRetainedValue()
        return info(for: current)
    }

    public static func isWeTypeCurrentlyActive() -> Bool {
        let info = currentInputSourceInfo()
        return isWeTypeSource(id: info.id, localizedName: info.name)
    }

    public static func isWeTypeInstalled() -> Bool {
        findEnabledWeTypeInputSource() != nil
    }

    /// Ensures WeType is selected as the active keyboard input source when available.
    /// Returns true if an input source switch was actually performed.
    @discardableResult
    public static func ensureWeTypeSelectedIfNeeded() -> Bool {
        guard !IsSecureEventInputEnabled() else { return false }
        if isWeTypeCurrentlyActive() { return false }
        guard let target = findEnabledWeTypeInputSource() else { return false }
        return TISSelectInputSource(target) == noErr
    }

    /// Triggers WeType (or other external IME) voice input without stealing focus.
    @discardableResult
    public static func triggerVoice(with trigger: ExternalVoiceTrigger, autoSelectWeType: Bool) async -> Bool {
        guard AXIsProcessTrusted() else { return false }
        if autoSelectWeType && ensureWeTypeSelectedIfNeeded() {
            try? await Task.sleep(for: .milliseconds(45))
        }
        await postModifierTap(
            keyCode: trigger.keyCode,
            flagMask: trigger.flagMask,
            deviceMask: trigger.deviceMask,
            tapCount: trigger.tapCount
        )
        return true
    }

    /// Sends a short Left Shift tap to toggle WeType's native Chinese/English mode
    /// while staying in System/WeType pass-through mode.
    public static func postWeTypeLanguageShiftTap() {
        guard AXIsProcessTrusted() else { return }
        Task { @MainActor in
            await postModifierTap(
                keyCode: CGKeyCode(kVK_Shift),
                flagMask: .maskShift,
                deviceMask: CGEventFlags(rawValue: 0x0000_0002),
                tapCount: 1
            )
        }
    }

    /// Posts a real HID-level kCGEventFlagsChanged press+release with exact device side mask,
    /// matching PenRemote's verified WeType trigger protocol.
    public static func postModifierTap(
        keyCode: CGKeyCode,
        flagMask: CGEventFlags,
        deviceMask: CGEventFlags,
        tapCount: Int = 1
    ) async {
        let count = max(1, min(2, tapCount))
        for index in 0..<count {
            if index > 0 {
                try? await Task.sleep(for: .milliseconds(Int(doubleTapGapMs)))
            }
            guard let source = CGEventSource(stateID: .hidSystemState) else { return }
            let baseFlags = CGEventSource.flagsState(.hidSystemState)
            if let down = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true) {
                down.type = .flagsChanged
                down.flags = baseFlags.union(flagMask).union(deviceMask)
                down.setIntegerValueField(.eventSourceUserData, value: eventTag)
                down.post(tap: .cghidEventTap)
            }
            try? await Task.sleep(for: .milliseconds(Int(modifierHoldMs)))
            let curFlags = CGEventSource.flagsState(.hidSystemState)
            if let up = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: false) {
                up.type = .flagsChanged
                up.flags = curFlags.subtracting(flagMask).subtracting(deviceMask)
                up.setIntegerValueField(.eventSourceUserData, value: eventTag)
                up.post(tap: .cghidEventTap)
            }
        }
    }

    /// Checks whether a screen point in CG top-left coordinates hits an on-screen floating IME window
    /// (e.g. WeType candidate bar or voice bubble).
    public static func isPointInsideFloatingIMEWindow(_ cgPoint: CGPoint) -> Bool {
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else {
            return false
        }
        for info in list {
            guard let layer = info[kCGWindowLayer as String] as? Int, layer > 0 else { continue }
            guard let boundsDict = info[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: boundsDict as CFDictionary),
                  bounds.width > 0, bounds.height > 0,
                  bounds.contains(cgPoint) else { continue }
            let ownerName = info[kCGWindowOwnerName as String] as? String
            let pid = (info[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value ?? 0
            let bundleID = pid > 0 ? NSRunningApplication(processIdentifier: pid)?.bundleIdentifier : nil
            if isFloatingIMEOwner(bundleID: bundleID, ownerName: ownerName) {
                return true
            }
        }
        return false
    }

    private static func findEnabledWeTypeInputSource() -> TISInputSource? {
        guard let rawList = TISCreateInputSourceList(nil, false)?.takeRetainedValue() as? [TISInputSource] else {
            return nil
        }
        var fallback: TISInputSource?
        for source in rawList {
            guard boolProperty(source, key: kTISPropertyInputSourceIsSelectCapable) else { continue }
            let meta = info(for: source)
            guard isWeTypeSource(id: meta.id, localizedName: meta.name) else { continue }
            if let id = meta.id?.lowercased(), id.contains("pinyin") || !boolProperty(source, key: kTISPropertyInputSourceIsASCIICapable) {
                return source
            }
            if fallback == nil { fallback = source }
        }
        return fallback
    }

    private static func info(for source: TISInputSource) -> (id: String?, name: String?) {
        let id = stringProperty(source, key: kTISPropertyInputSourceID)
        let name = stringProperty(source, key: kTISPropertyLocalizedName)
        return (id, name)
    }

    private static func stringProperty(_ source: TISInputSource, key: CFString) -> String? {
        guard let raw = TISGetInputSourceProperty(source, key) else { return nil }
        return Unmanaged<CFString>.fromOpaque(raw).takeUnretainedValue() as String
    }

    private static func boolProperty(_ source: TISInputSource, key: CFString) -> Bool {
        guard let raw = TISGetInputSourceProperty(source, key) else { return false }
        return CFBooleanGetValue(Unmanaged<CFBoolean>.fromOpaque(raw).takeUnretainedValue())
    }
}
