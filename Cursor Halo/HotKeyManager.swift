import AppKit
import Carbon

/// Global shortcut via Carbon `RegisterEventHotKey`.
///
/// Deliberately *not* an NSEvent key monitor or a CGEventTap: those need the
/// Accessibility permission. Carbon hot keys work inside the App Sandbox with
/// no permission prompt at all, which is the whole point of this app.
final class HotKeyManager {

    static let shared = HotKeyManager()

    var onPressed: (() -> Void)?
    var onReleased: (() -> Void)?

    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?
    private var installed = false

    private let signature: OSType = 0x43_48_4C_4F  // 'CHLO'

    private init() {}

    // MARK: - Registration

    func register(_ shortcut: Shortcut) {
        installHandlerIfNeeded()
        unregisterHotKey()

        var ref: EventHotKeyRef?
        let hotKeyID = EventHotKeyID(signature: signature, id: 1)
        let status = RegisterEventHotKey(
            shortcut.keyCode,
            shortcut.carbonModifiers,
            hotKeyID,
            GetEventDispatcherTarget(),
            0,
            &ref
        )
        if status == noErr {
            hotKeyRef = ref
        } else {
            NSLog("Cursor Halo: RegisterEventHotKey failed (\(status))")
        }
    }

    func unregisterHotKey() {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
            self.hotKeyRef = nil
        }
    }

    private func installHandlerIfNeeded() {
        guard !installed else { return }
        let types = [
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard),
                          eventKind: UInt32(kEventHotKeyPressed)),
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard),
                          eventKind: UInt32(kEventHotKeyReleased)),
        ]
        let status = InstallEventHandler(
            GetEventDispatcherTarget(),
            cursorHaloHotKeyCallback,
            .init(types.count),
            types,
            nil,
            &handlerRef
        )
        installed = (status == noErr)
    }

    // MARK: - Dispatch

    fileprivate func handle(kind: UInt32) {
        if kind == UInt32(kEventHotKeyPressed) {
            onPressed?()
        } else if kind == UInt32(kEventHotKeyReleased) {
            onReleased?()
        }
    }
}

/// C callback — must be non-isolated to be usable as a function pointer.
private nonisolated func cursorHaloHotKeyCallback(
    _ callRef: EventHandlerCallRef?,
    _ event: EventRef?,
    _ userData: UnsafeMutableRawPointer?
) -> OSStatus {
    guard let event else { return OSStatus(eventNotHandledErr) }
    let kind = GetEventKind(event)
    DispatchQueue.main.async {
        MainActor.assumeIsolated {
            HotKeyManager.shared.handle(kind: kind)
        }
    }
    return noErr
}
