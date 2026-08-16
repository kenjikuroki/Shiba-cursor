import AppKit
import Combine
import SwiftUI

// MARK: - Enums

enum HaloColor: String, CaseIterable, Identifiable {
    case yellow, red, blue, green, white

    var id: String { rawValue }

    var nsColor: NSColor {
        switch self {
        case .yellow: return NSColor(srgbRed: 1.00, green: 0.83, blue: 0.10, alpha: 1)
        case .red:    return NSColor(srgbRed: 1.00, green: 0.23, blue: 0.19, alpha: 1)
        case .blue:   return NSColor(srgbRed: 0.16, green: 0.55, blue: 1.00, alpha: 1)
        case .green:  return NSColor(srgbRed: 0.20, green: 0.82, blue: 0.35, alpha: 1)
        case .white:  return NSColor(srgbRed: 1.00, green: 1.00, blue: 1.00, alpha: 1)
        }
    }

    var swiftUIColor: Color { Color(nsColor: nsColor) }

    var localizedName: String {
        switch self {
        case .yellow: return String(localized: "color.yellow", defaultValue: "Yellow")
        case .red:    return String(localized: "color.red", defaultValue: "Red")
        case .blue:   return String(localized: "color.blue", defaultValue: "Blue")
        case .green:  return String(localized: "color.green", defaultValue: "Green")
        case .white:  return String(localized: "color.white", defaultValue: "White")
        }
    }
}

enum HaloSize: String, CaseIterable, Identifiable {
    case small, medium, large

    var id: String { rawValue }

    /// Diameter of the translucent disc, in points. Medium is the 60pt spec.
    var discDiameter: CGFloat {
        switch self {
        case .small:  return 44
        case .medium: return 60
        case .large:  return 82
        }
    }

    /// Diameter the click ripple expands to. Medium is the 100pt spec.
    var rippleDiameter: CGFloat {
        switch self {
        case .small:  return 74
        case .medium: return 100
        case .large:  return 136
        }
    }

    /// Radius of the clear area in spotlight mode.
    var spotlightRadius: CGFloat {
        switch self {
        case .small:  return 105
        case .medium: return 145
        case .large:  return 195
        }
    }

    /// Companion dimensions. Medium preserves the hand-tuned production size.
    var shibaPointSide: CGFloat {
        switch self {
        case .small:  return 52
        case .medium: return 64
        case .large:  return 76
        }
    }

    var shibaRunSide: CGFloat { shibaPointSide * (58.0 / 64.0) }

    var shibaHorizontalOffset: CGFloat {
        -24.0 * (shibaPointSide / 64.0)
    }

    var localizedName: String {
        switch self {
        case .small:  return String(localized: "size.small", defaultValue: "Small")
        case .medium: return String(localized: "size.medium", defaultValue: "Medium")
        case .large:  return String(localized: "size.large", defaultValue: "Large")
        }
    }
}

enum DisplayMode: String, CaseIterable, Identifiable {
    /// Always visible while the app is enabled.
    case always
    /// Visible only while a modifier key is held down.
    case hold
    /// Shortcut flips visibility on and off.
    case toggle

    var id: String { rawValue }

    var localizedName: String {
        switch self {
        case .always: return String(localized: "mode.always", defaultValue: "Always")
        case .hold:   return String(localized: "mode.hold", defaultValue: "While held")
        case .toggle: return String(localized: "mode.toggle", defaultValue: "Toggle")
        }
    }
}

enum CursorAppearance: String, CaseIterable, Identifiable {
    case shiba
    case halo

    var id: String { rawValue }

    var localizedName: String {
        switch self {
        case .halo:  return String(localized: "appearance.halo", defaultValue: "Halo")
        case .shiba: return String(localized: "appearance.shiba", defaultValue: "Shiba")
        }
    }
}

/// The key you hold down in "while held" mode.
///
/// Detected by polling `NSEvent.modifierFlags`, which needs no permission —
/// unlike a global key monitor or an event tap.
enum HoldModifier: String, CaseIterable, Identifiable {
    case option, control, function

    var id: String { rawValue }

    var flag: NSEvent.ModifierFlags {
        switch self {
        case .option:   return .option
        case .control:  return .control
        case .function: return .function
        }
    }

    var displayString: String {
        switch self {
        case .option:   return "⌥ option"
        case .control:  return "⌃ control"
        case .function: return "fn"
        }
    }
}

enum SpotlightDim: String, CaseIterable, Identifiable {
    case light, medium, strong

    var id: String { rawValue }

    var opacity: CGFloat {
        switch self {
        case .light:  return 0.28
        case .medium: return 0.48
        case .strong: return 0.68
        }
    }

    var localizedName: String {
        switch self {
        case .light:  return String(localized: "dim.light", defaultValue: "Light")
        case .medium: return String(localized: "dim.medium", defaultValue: "Medium")
        case .strong: return String(localized: "dim.strong", defaultValue: "Strong")
        }
    }
}

// MARK: - Settings store

/// Single source of truth. Persists to UserDefaults; no network, no accounts.
final class HaloSettings: ObservableObject {
    static let shared = HaloSettings()

    private enum Key {
        static let enabled = "enabled"
        static let color = "color"
        static let size = "size"
        static let mode = "displayMode"
        static let ripple = "clickRipple"
        static let shortcut = "shortcut"
        static let holdModifier = "holdModifier"
        static let spotlight = "spotlight"
        static let dim = "spotlightDim"
        static let appearance = "cursorAppearance"
    }

    @Published var isEnabled: Bool {
        didSet { defaults.set(isEnabled, forKey: Key.enabled) }
    }
    @Published var color: HaloColor {
        didSet { defaults.set(color.rawValue, forKey: Key.color) }
    }
    @Published var size: HaloSize {
        didSet { defaults.set(size.rawValue, forKey: Key.size) }
    }
    @Published var displayMode: DisplayMode {
        didSet { defaults.set(displayMode.rawValue, forKey: Key.mode) }
    }
    @Published var clickRipple: Bool {
        didSet { defaults.set(clickRipple, forKey: Key.ripple) }
    }
    @Published var shortcut: Shortcut {
        didSet { defaults.set(shortcut.rawValue, forKey: Key.shortcut) }
    }
    @Published var holdModifier: HoldModifier {
        didSet { defaults.set(holdModifier.rawValue, forKey: Key.holdModifier) }
    }
    @Published var spotlight: Bool {
        didSet { defaults.set(spotlight, forKey: Key.spotlight) }
    }
    @Published var spotlightDim: SpotlightDim {
        didSet { defaults.set(spotlightDim.rawValue, forKey: Key.dim) }
    }
    @Published var cursorAppearance: CursorAppearance {
        didSet { defaults.set(cursorAppearance.rawValue, forKey: Key.appearance) }
    }

    /// Runtime-only: whether the hold/toggle state currently says "show".
    @Published var shortcutActive: Bool = false

    /// Mirrored from `Store`. Drives every `effective…` value below.
    @Published var isPro: Bool = false

    private let defaults = UserDefaults.standard

    private init() {
        defaults.register(defaults: [
            Key.enabled: true,
            Key.color: HaloColor.yellow.rawValue,
            Key.size: HaloSize.medium.rawValue,
            Key.mode: DisplayMode.hold.rawValue,
            Key.ripple: true,
            Key.shortcut: Shortcut.commandShiftH.rawValue,
            Key.holdModifier: HoldModifier.option.rawValue,
            Key.spotlight: false,
            Key.dim: SpotlightDim.medium.rawValue,
            Key.appearance: CursorAppearance.shiba.rawValue,
        ])
        isEnabled = defaults.bool(forKey: Key.enabled)
        color = HaloColor(rawValue: defaults.string(forKey: Key.color) ?? "") ?? .yellow
        size = HaloSize(rawValue: defaults.string(forKey: Key.size) ?? "") ?? .medium
        displayMode = DisplayMode(rawValue: defaults.string(forKey: Key.mode) ?? "") ?? .hold
        clickRipple = defaults.bool(forKey: Key.ripple)
        shortcut = Shortcut(rawValue: defaults.string(forKey: Key.shortcut) ?? "") ?? .commandShiftH
        holdModifier = HoldModifier(rawValue: defaults.string(forKey: Key.holdModifier) ?? "") ?? .option
        spotlight = defaults.bool(forKey: Key.spotlight)
        spotlightDim = SpotlightDim(rawValue: defaults.string(forKey: Key.dim) ?? "") ?? .medium
        cursorAppearance = CursorAppearance(
            rawValue: defaults.string(forKey: Key.appearance) ?? ""
        ) ?? .halo
    }

    // MARK: - Free vs. Pro
    //
    // The stored properties keep whatever the user picked, so a purchase
    // instantly brings their choices back. Everything that actually draws
    // reads the `effective…` values, so the gate cannot be bypassed by
    // editing the preferences file.

    var effectiveColor: HaloColor { isPro ? color : .yellow }
    var effectiveSize: HaloSize { isPro ? size : .medium }
    var effectiveDisplayMode: DisplayMode { isPro ? displayMode : .hold }
    var effectiveClickRipple: Bool { isPro && clickRipple }
    var effectiveSpotlight: Bool { isPro && spotlight }

    /// Whether the cursor spot should be on screen right now.
    var shouldShowSpot: Bool {
        guard isEnabled else { return false }
        switch effectiveDisplayMode {
        case .always: return true
        case .hold, .toggle: return shortcutActive
        }
    }
}
