import AppKit
import Combine
import QuartzCore

/// A transparent, click-through window that spans every screen and draws the
/// cursor spot, the spotlight and the click ripples.
final class HaloOverlayController {

    private var window: NSWindow?
    private var haloView: HaloView?
    private var tickTimer: Timer?
    private var clickMonitors: [Any] = []
    private var cancellables = Set<AnyCancellable>()
    private var lastMouseLocation: CGPoint?
    private var stationaryAnchor: CGPoint?
    private var lastMovementTime = ProcessInfo.processInfo.systemUptime
    private var cursorIsMoving = false

    private static let movementSampleThresholdSquared: CGFloat = 0.25
    private static let runStartDistanceSquared: CGFloat = 100
    private static let stoppedDelay: TimeInterval = 0.30

    private let settings = HaloSettings.shared

    // MARK: - Lifecycle

    func start() {
        buildWindow()
        observeSettings()
        observeScreens()
        installClickMonitors()
        refresh()
    }

    func stop() {
        stopTicking()
        removeClickMonitors()
        window?.orderOut(nil)
    }

    // MARK: - Window

    private func buildWindow() {
        let frame = Self.unionFrame()
        let window = NSWindow(
            contentRect: frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.ignoresMouseEvents = true
        window.level = .screenSaver
        window.collectionBehavior = [
            .canJoinAllSpaces,
            .stationary,
            .fullScreenAuxiliary,
            .ignoresCycle,
        ]
        window.isReleasedWhenClosed = false
        window.animationBehavior = .none
        // Keep the overlay visible in Zoom / Teams / QuickTime captures.
        window.sharingType = .readWrite

        let view = HaloView(frame: CGRect(origin: .zero, size: frame.size))
        window.contentView = view

        self.window = window
        self.haloView = view
    }

    private static func unionFrame() -> CGRect {
        NSScreen.screens.reduce(CGRect.zero) { partial, screen in
            partial.isEmpty ? screen.frame : partial.union(screen.frame)
        }
    }

    private func updateWindowFrame() {
        guard let window else { return }
        let frame = Self.unionFrame()
        guard !frame.isEmpty else { return }
        window.setFrame(frame, display: false)
        haloView?.frame = CGRect(origin: .zero, size: frame.size)
        haloView?.needsLayout = true
    }

    // MARK: - Observation

    private func observeSettings() {
        settings.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.refresh() }
            .store(in: &cancellables)
    }

    private func observeScreens() {
        NotificationCenter.default.publisher(
            for: NSApplication.didChangeScreenParametersNotification
        )
        .sink { [weak self] _ in
            self?.updateWindowFrame()
            self?.tick()
        }
        .store(in: &cancellables)
    }

    /// Re-reads settings and shows or hides the overlay.
    func refresh() {
        guard let window, let haloView else { return }
        haloView.apply(color: settings.effectiveColor,
                       size: settings.effectiveSize,
                       dim: settings.spotlightDim,
                       appearance: settings.cursorAppearance)

        if settings.isEnabled {
            if !window.isVisible { window.orderFrontRegardless() }
            startTicking()
        } else {
            stopTicking()
            if window.isVisible { window.orderOut(nil) }
        }
        updateVisibility()
    }

    private func updateVisibility() {
        let show = settings.shouldShowSpot
        haloView?.setSpotVisible(show)
        haloView?.setSpotlightVisible(show && settings.effectiveSpotlight)
    }

    // MARK: - Cursor + modifier tracking

    private func startTicking() {
        guard tickTimer == nil else { return }
        tick()
        let timer = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        RunLoop.main.add(timer, forMode: .common)
        tickTimer = timer
    }

    private func stopTicking() {
        tickTimer?.invalidate()
        tickTimer = nil
    }

    /// Polling `NSEvent.mouseLocation` and `NSEvent.modifierFlags` needs no
    /// permission at all — no Accessibility prompt, no Screen Recording prompt.
    private func tick() {
        guard let window, let haloView else { return }

        if settings.effectiveDisplayMode == .hold {
            let held = NSEvent.modifierFlags.contains(settings.holdModifier.flag)
            if held != settings.shortcutActive {
                if held {
                    prepareMotionForReveal(at: NSEvent.mouseLocation)
                }
                settings.shortcutActive = held
                updateVisibility()
            }
        }

        let global = NSEvent.mouseLocation
        let now = ProcessInfo.processInfo.systemUptime
        if let previous = lastMouseLocation {
            let dx = global.x - previous.x
            let dy = global.y - previous.y
            if dx * dx + dy * dy > Self.movementSampleThresholdSquared {
                lastMovementTime = now
                if !cursorIsMoving {
                    let anchor = stationaryAnchor ?? previous
                    stationaryAnchor = anchor
                    let anchorDX = global.x - anchor.x
                    let anchorDY = global.y - anchor.y
                    if anchorDX * anchorDX + anchorDY * anchorDY >= Self.runStartDistanceSquared {
                        setCursorMoving(true)
                    }
                }
            } else if now - lastMovementTime >= Self.stoppedDelay {
                setCursorMoving(false)
                stationaryAnchor = global
            }
        } else {
            lastMovementTime = now
            stationaryAnchor = global
            setCursorMoving(false)
        }
        lastMouseLocation = global

        let local = CGPoint(x: global.x - window.frame.minX,
                            y: global.y - window.frame.minY)
        haloView.move(to: local)
    }

    /// Avoid briefly revealing the last running frame when the hold key is
    /// pressed after the pointer has already stopped.
    private func prepareMotionForReveal(at location: CGPoint) {
        guard let previous = lastMouseLocation else {
            stationaryAnchor = location
            setCursorMoving(false)
            return
        }

        let dx = location.x - previous.x
        let dy = location.y - previous.y
        guard dx * dx + dy * dy <= Self.movementSampleThresholdSquared else { return }

        lastMovementTime = ProcessInfo.processInfo.systemUptime
        stationaryAnchor = location
        setCursorMoving(false)
    }

    private func setCursorMoving(_ moving: Bool) {
        guard moving != cursorIsMoving else { return }
        cursorIsMoving = moving
        haloView?.setCursorMoving(moving)
    }

    // MARK: - Click ripple

    /// Global monitors for *mouse* events do not require Accessibility
    /// permission (only key events do), so the ripple is prompt-free.
    private func installClickMonitors() {
        removeClickMonitors()

        let global = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown],
            handler: { [weak self] _ in
                self?.handleClick()
            }
        )
        if let global { clickMonitors.append(global) }

        // Fires when our own menu bar panel is frontmost.
        let local = NSEvent.addLocalMonitorForEvents(
            matching: [.leftMouseDown],
            handler: { [weak self] event in
                self?.handleClick()
                return event
            }
        )
        if let local { clickMonitors.append(local) }
    }

    private func removeClickMonitors() {
        for monitor in clickMonitors { NSEvent.removeMonitor(monitor) }
        clickMonitors.removeAll()
    }

    private func handleClick() {
        guard settings.isEnabled else { return }
        tick()
        let wasRunning = cursorIsMoving
        if settings.cursorAppearance == .shiba {
            let location = NSEvent.mouseLocation
            stationaryAnchor = location
            lastMouseLocation = location
            lastMovementTime = ProcessInfo.processInfo.systemUptime
            setCursorMoving(false)
        }
        haloView?.emitShibaClickReaction(prependPointingFrame: wasRunning)
        if settings.effectiveClickRipple {
            haloView?.emitRipple()
        }
    }
}
