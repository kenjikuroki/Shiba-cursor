import AppKit
import Combine
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {

    private let overlay = HaloOverlayController()
    private let settings = HaloSettings.shared
    private var cancellables = Set<AnyCancellable>()

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Menu bar only — no Dock icon, no main window.
        NSApp.setActivationPolicy(.accessory)

        overlay.start()
        wireHotKey()
        wireStore()
    }

    // MARK: - Purchases

    private func wireStore() {
        let store = Store.shared
        store.start()

        store.$isPro
            .receive(on: RunLoop.main)
            .sink { [weak self] unlocked in
#if DEBUG
                // Local development convenience: exercise every paid control
                // without changing the App Store entitlement path in Release.
                self?.settings.isPro = true
#else
                self?.settings.isPro = unlocked
                if !unlocked, LaunchAtLogin.isEnabled {
                    _ = LaunchAtLogin.set(false)
                }
#endif
            }
            .store(in: &cancellables)
    }

    func applicationWillTerminate(_ notification: Notification) {
        HotKeyManager.shared.unregisterHotKey()
        overlay.stop()
    }

    // MARK: - Shortcut

    private func wireHotKey() {
        let manager = HotKeyManager.shared

        manager.onPressed = { [weak self] in
            guard let self else { return }
            switch self.settings.effectiveDisplayMode {
            case .toggle:
                self.settings.shortcutActive.toggle()
            case .always, .hold:
                // In these modes the shortcut is a quick master switch.
                self.settings.isEnabled.toggle()
            }
        }

        // "While held" is driven by polling NSEvent.modifierFlags in the
        // overlay controller, not by this hot key.
        manager.onReleased = nil

        manager.register(settings.shortcut)

        settings.$shortcut
            .dropFirst()
            .receive(on: RunLoop.main)
            .sink { manager.register($0) }
            .store(in: &cancellables)

        // Switching modes should never leave the ring stuck on screen.
        settings.$displayMode
            .dropFirst()
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.settings.shortcutActive = false
            }
            .store(in: &cancellables)
    }
}
