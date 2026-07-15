import AppKit
import Carbon.HIToolbox
import Foundation
import TextExtractorCore

struct HotKeyDefinition: Equatable {
    let keyCode: UInt32
    let carbonModifiers: UInt32
    let keyLabel: String

    static let `default` = HotKeyDefinition(
        keyCode: UInt32(kVK_ANSI_T),
        carbonModifiers: UInt32(controlKey | shiftKey),
        keyLabel: "T"
    )

    var displayString: String {
        var result = ""
        if carbonModifiers & UInt32(controlKey) != 0 { result += "⌃" }
        if carbonModifiers & UInt32(optionKey) != 0 { result += "⌥" }
        if carbonModifiers & UInt32(shiftKey) != 0 { result += "⇧" }
        if carbonModifiers & UInt32(cmdKey) != 0 { result += "⌘" }
        return result + keyLabel
    }

    var menuModifierFlags: NSEvent.ModifierFlags {
        var flags: NSEvent.ModifierFlags = []
        if carbonModifiers & UInt32(controlKey) != 0 { flags.insert(.control) }
        if carbonModifiers & UInt32(optionKey) != 0 { flags.insert(.option) }
        if carbonModifiers & UInt32(shiftKey) != 0 { flags.insert(.shift) }
        if carbonModifiers & UInt32(cmdKey) != 0 { flags.insert(.command) }
        return flags
    }

    static func from(event: NSEvent) -> HotKeyDefinition? {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        guard flags.contains(.control) || flags.contains(.command) else { return nil }
        guard let label = KeyCodeLabel.label(for: event) else { return nil }

        var modifiers: UInt32 = 0
        if flags.contains(.control) { modifiers |= UInt32(controlKey) }
        if flags.contains(.option) { modifiers |= UInt32(optionKey) }
        if flags.contains(.shift) { modifiers |= UInt32(shiftKey) }
        if flags.contains(.command) { modifiers |= UInt32(cmdKey) }

        return HotKeyDefinition(
            keyCode: UInt32(event.keyCode),
            carbonModifiers: modifiers,
            keyLabel: label
        )
    }
}

enum KeyCodeLabel {
    static func label(for event: NSEvent) -> String? {
        let special: [UInt16: String] = [
            UInt16(kVK_Space): "Space",
            UInt16(kVK_Return): "↩",
            UInt16(kVK_Tab): "⇥",
            UInt16(kVK_Delete): "⌫",
            UInt16(kVK_ForwardDelete): "⌦",
            UInt16(kVK_Home): "↖",
            UInt16(kVK_End): "↘",
            UInt16(kVK_PageUp): "⇞",
            UInt16(kVK_PageDown): "⇟",
            UInt16(kVK_LeftArrow): "←",
            UInt16(kVK_RightArrow): "→",
            UInt16(kVK_UpArrow): "↑",
            UInt16(kVK_DownArrow): "↓",
            UInt16(kVK_F1): "F1", UInt16(kVK_F2): "F2", UInt16(kVK_F3): "F3",
            UInt16(kVK_F4): "F4", UInt16(kVK_F5): "F5", UInt16(kVK_F6): "F6",
            UInt16(kVK_F7): "F7", UInt16(kVK_F8): "F8", UInt16(kVK_F9): "F9",
            UInt16(kVK_F10): "F10", UInt16(kVK_F11): "F11", UInt16(kVK_F12): "F12"
        ]
        if let label = special[event.keyCode] { return label }
        guard let characters = event.charactersIgnoringModifiers, !characters.isEmpty else { return nil }
        return characters.uppercased()
    }
}

@MainActor
final class AppSettings {
    private enum Key {
        static let hotKeyCode = "hotKeyCode"
        static let hotKeyModifiers = "hotKeyModifiers"
        static let hotKeyLabel = "hotKeyLabel"
        static let cleanupMode = "cleanupMode"
        static let didShowPermissionOnboarding = "didShowPermissionOnboarding"
        static let launchAtLoginRequested = "launchAtLoginRequested"
    }

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var hotKey: HotKeyDefinition {
        get {
            guard defaults.object(forKey: Key.hotKeyCode) != nil else { return .default }
            let code = UInt32(defaults.integer(forKey: Key.hotKeyCode))
            let modifiers = UInt32(defaults.integer(forKey: Key.hotKeyModifiers))
            let label = defaults.string(forKey: Key.hotKeyLabel) ?? "T"
            return HotKeyDefinition(keyCode: code, carbonModifiers: modifiers, keyLabel: label)
        }
        set {
            defaults.set(Int(newValue.keyCode), forKey: Key.hotKeyCode)
            defaults.set(Int(newValue.carbonModifiers), forKey: Key.hotKeyModifiers)
            defaults.set(newValue.keyLabel, forKey: Key.hotKeyLabel)
        }
    }

    var cleanupMode: CleanupMode {
        get {
            guard let raw = defaults.string(forKey: Key.cleanupMode), let mode = CleanupMode(rawValue: raw) else {
                return .smart
            }
            return mode
        }
        set { defaults.set(newValue.rawValue, forKey: Key.cleanupMode) }
    }

    var didShowPermissionOnboarding: Bool {
        get { defaults.bool(forKey: Key.didShowPermissionOnboarding) }
        set { defaults.set(newValue, forKey: Key.didShowPermissionOnboarding) }
    }

    var launchAtLoginRequested: Bool {
        get { defaults.bool(forKey: Key.launchAtLoginRequested) }
        set { defaults.set(newValue, forKey: Key.launchAtLoginRequested) }
    }
}
