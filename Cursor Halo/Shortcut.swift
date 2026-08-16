import Carbon.HIToolbox
import Foundation

/// A small fixed set of shortcut choices. Keeping it to presets avoids a
/// key recorder in v1 and guarantees no conflict with system shortcuts.
enum Shortcut: String, CaseIterable, Identifiable {
    case commandShiftH
    case commandShiftJ
    case commandShiftK
    case optionShiftH
    case f13

    var id: String { rawValue }

    var keyCode: UInt32 {
        switch self {
        case .commandShiftH, .optionShiftH: return UInt32(kVK_ANSI_H)
        case .commandShiftJ: return UInt32(kVK_ANSI_J)
        case .commandShiftK: return UInt32(kVK_ANSI_K)
        case .f13: return UInt32(kVK_F13)
        }
    }

    /// Carbon modifier mask used by `RegisterEventHotKey`.
    var carbonModifiers: UInt32 {
        switch self {
        case .commandShiftH, .commandShiftJ, .commandShiftK:
            return UInt32(cmdKey | shiftKey)
        case .optionShiftH:
            return UInt32(optionKey | shiftKey)
        case .f13:
            return 0
        }
    }

    var displayString: String {
        switch self {
        case .commandShiftH: return "⌘⇧H"
        case .commandShiftJ: return "⌘⇧J"
        case .commandShiftK: return "⌘⇧K"
        case .optionShiftH:  return "⌥⇧H"
        case .f13:           return "F13"
        }
    }
}
