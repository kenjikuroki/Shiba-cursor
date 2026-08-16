import AppKit
import Combine
import QuartzCore
import SwiftUI

/// Cross-fades the panel's accent colour.
///
/// `Toggle(.switch)` and `Picker(.segmented)` are AppKit controls under the
/// hood, so a plain `.animation` on `.tint()` snaps instead of blending.
/// Stepping through interpolated colours ourselves makes every control fade
/// together, smoothly.
final class TintFader: ObservableObject {

    @Published private(set) var color: Color

    private var from: NSColor
    private var to: NSColor
    private var timer: Timer?
    private var startedAt: CFTimeInterval = 0
    private let duration: CFTimeInterval = 0.35

    init(_ initial: NSColor) {
        let base = initial.usingColorSpace(.sRGB) ?? initial
        from = base
        to = base
        color = Color(nsColor: base)
    }

    func fade(to target: NSColor) {
        let end = target.usingColorSpace(.sRGB) ?? target
        guard end != to else { return }

        from = (color.nsColorInSRGB ?? to)
        to = end
        startedAt = CACurrentMediaTime()

        timer?.invalidate()
        let timer = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.step() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func step() {
        let elapsed = CACurrentMediaTime() - startedAt
        let raw = min(max(elapsed / duration, 0), 1)
        // Ease in-out, so it starts and lands softly.
        let t = raw * raw * (3 - 2 * raw)

        color = Color(nsColor: Self.blend(from, to, CGFloat(t)))

        if raw >= 1 {
            timer?.invalidate()
            timer = nil
        }
    }

    private static func blend(_ a: NSColor, _ b: NSColor, _ t: CGFloat) -> NSColor {
        NSColor(
            srgbRed: a.redComponent + (b.redComponent - a.redComponent) * t,
            green: a.greenComponent + (b.greenComponent - a.greenComponent) * t,
            blue: a.blueComponent + (b.blueComponent - a.blueComponent) * t,
            alpha: 1
        )
    }
}

private extension Color {
    var nsColorInSRGB: NSColor? {
        NSColor(self).usingColorSpace(.sRGB)
    }
}
