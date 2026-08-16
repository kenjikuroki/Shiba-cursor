import AppKit
import QuartzCore

/// Draws the cursor spot, the click ripple and the spotlight dimming,
/// all with Core Animation layers.
final class HaloView: NSView {

    private enum ShibaMotion {
        case running
        case pointing
    }

    /// Translucent disc: clear in the middle, coloured towards the rim.
    private let discLayer = CAGradientLayer()
    /// 2pt outline around the disc.
    private let ringLayer = CAShapeLayer()
    /// Darkens everything except a soft circle around the cursor.
    private let spotlightLayer = CAGradientLayer()
    /// Eight-frame pixel-art companion shown to the left of the pointer.
    private let shibaLayer = CALayer()

    private var currentColor: HaloColor = .yellow
    private var currentSize: HaloSize = .medium
    private var currentDim: SpotlightDim = .medium
    private var currentAppearance: CursorAppearance = .halo
    private var spotIsVisible = false
    private var shibaIsOnRight = false
    private var shibaMotion: ShibaMotion = .pointing
    private var shibaRunSheet: CGImage?
    private var shibaPointSheet: CGImage?
    private var shibaBlinkSheet: CGImage?
    private var shibaEarTwitchSheet: CGImage?
    private var shibaHeadTiltSlightSheet: CGImage?
    private var shibaHeadTiltPeakSheet: CGImage?
    private var shibaClickSheet: CGImage?
    private var idleReactionTask: Task<Void, Never>?
    private var isPlayingIdleReaction = false
    private var headTiltTask: Task<Void, Never>?
    private var isPlayingHeadTilt = false
    private var headTiltPlayedForCurrentStop = false
    private var clickReactionTask: Task<Void, Never>?

    private static let discAlpha: CGFloat = 0.35
    private static let ringWidth: CGFloat = 2
    private static let spotlightFeather: CGFloat = 90
    private static let shibaVerticalOffset: CGFloat = 0
    private static let pawRippleOffset = CGPoint.zero
    private static let shibaAnimationKey = "shiba-motion"

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.masksToBounds = true
        buildLayers()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override var isFlipped: Bool { false }

    // MARK: - Setup

    private func buildLayers() {
        guard let host = layer else { return }

        let noActions: [String: CAAction] = [
            "position": NSNull(),
            "bounds": NSNull(),
            "path": NSNull(),
            "hidden": NSNull(),
            "contents": NSNull(),
            "contentsRect": NSNull(),
            "transform": NSNull(),
            "colors": NSNull(),
            "locations": NSNull(),
        ]

        spotlightLayer.type = .radial
        spotlightLayer.startPoint = CGPoint(x: 0.5, y: 0.5)
        spotlightLayer.endPoint = CGPoint(x: 1.0, y: 1.0)
        spotlightLayer.actions = noActions
        spotlightLayer.isHidden = true
        host.addSublayer(spotlightLayer)

        discLayer.type = .radial
        discLayer.startPoint = CGPoint(x: 0.5, y: 0.5)
        discLayer.endPoint = CGPoint(x: 1.0, y: 1.0)
        discLayer.masksToBounds = true
        discLayer.actions = noActions
        host.addSublayer(discLayer)

        ringLayer.fillColor = NSColor.clear.cgColor
        ringLayer.lineWidth = Self.ringWidth
        ringLayer.shadowColor = NSColor.black.cgColor
        ringLayer.shadowOpacity = 0.30
        ringLayer.shadowRadius = 3
        ringLayer.shadowOffset = .zero
        ringLayer.actions = noActions
        host.addSublayer(ringLayer)

        shibaLayer.bounds = CGRect(
            x: 0, y: 0,
            width: currentSize.shibaPointSide,
            height: currentSize.shibaPointSide
        )
        shibaLayer.contentsGravity = .resize
        shibaLayer.magnificationFilter = .nearest
        shibaLayer.minificationFilter = .nearest
        shibaLayer.actions = noActions
        shibaLayer.isHidden = true
        shibaRunSheet = Self.loadImage(named: "shiba-front-run-sheet")
        shibaPointSheet = Self.loadImage(named: "shiba-point-loop-sheet")
        shibaBlinkSheet = Self.loadImage(named: "shiba-blink-sheet")
        shibaEarTwitchSheet = Self.loadImage(named: "shiba-ear-twitch-sheet")
        shibaHeadTiltSlightSheet = Self.loadImage(named: "shiba-head-tilt-slight-sheet")
        shibaHeadTiltPeakSheet = Self.loadImage(named: "shiba-head-tilt-peak-sheet")
        shibaClickSheet = Self.loadImage(named: "shiba-click-sheet")
        shibaLayer.contents = shibaPointSheet
        host.addSublayer(shibaLayer)

        apply(color: currentColor, size: currentSize, dim: currentDim,
              appearance: currentAppearance)
    }

    override func layout() {
        super.layout()
        updateSpotlightGeometry()
    }

    private static func loadImage(named name: String) -> CGImage? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "png"),
              let image = NSImage(contentsOf: url) else { return nil }
        return image.cgImage(forProposedRect: nil, context: nil, hints: nil)
    }

    // MARK: - Appearance

    func apply(color: HaloColor, size: HaloSize, dim: SpotlightDim,
               appearance: CursorAppearance) {
        let colorChanged = (color != currentColor)
        currentColor = color
        currentSize = size
        currentDim = dim
        currentAppearance = appearance

        let side = size.discDiameter
        let shibaSide = shibaMotion == .running
            ? size.shibaRunSide
            : size.shibaPointSide
        let base = color.nsColor

        let newDiscColors = [
            base.withAlphaComponent(0.0).cgColor,
            base.withAlphaComponent(Self.discAlpha * 0.28).cgColor,
            base.withAlphaComponent(Self.discAlpha).cgColor,
        ]
        let newStroke = base.withAlphaComponent(0.85).cgColor

        let oldDiscColors = discLayer.colors
        let oldStroke = ringLayer.strokeColor

        CATransaction.begin()
        CATransaction.setDisableActions(true)

        discLayer.bounds = CGRect(x: 0, y: 0, width: side, height: side)
        discLayer.cornerRadius = side / 2
        discLayer.colors = newDiscColors
        discLayer.locations = [0.0, 0.55, 1.0]

        ringLayer.bounds = CGRect(x: 0, y: 0, width: side, height: side)
        ringLayer.path = Self.circlePath(side: side, lineWidth: Self.ringWidth)
        ringLayer.strokeColor = newStroke
        shibaLayer.bounds = CGRect(x: 0, y: 0,
                                   width: shibaSide, height: shibaSide)

        CATransaction.commit()

        // Match the panel: the spot itself eases into the new colour too.
        if colorChanged, let oldDiscColors, let oldStroke {
            addTintAnimation(to: discLayer, keyPath: "colors",
                             from: oldDiscColors, to: newDiscColors)
            addTintAnimation(to: ringLayer, keyPath: "strokeColor",
                             from: oldStroke, to: newStroke)
        }

        updateSpotlightGeometry()
        updatePrimaryVisual()
    }

    private func addTintAnimation(to layer: CALayer, keyPath: String,
                                  from: Any, to: Any) {
        let animation = CABasicAnimation(keyPath: keyPath)
        animation.fromValue = from
        animation.toValue = to
        animation.duration = 0.35
        animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        layer.add(animation, forKey: "tint-\(keyPath)")
    }

    private static func circlePath(side: CGFloat, lineWidth: CGFloat) -> CGPath {
        let rect = CGRect(x: 0, y: 0, width: side, height: side)
            .insetBy(dx: lineWidth / 2, dy: lineWidth / 2)
        return CGPath(ellipseIn: rect, transform: nil)
    }

    private static func pawPath(side: CGFloat, lineWidth: CGFloat) -> CGPath {
        let path = CGMutablePath()
        let inset = lineWidth / 2

        // Large central pad.
        path.addEllipse(in: CGRect(
            x: side * 0.25 + inset,
            y: side * 0.13 + inset,
            width: side * 0.50 - lineWidth,
            height: side * 0.42 - lineWidth
        ))

        // Four toe pads, with the inner pair slightly higher.
        let toes: [CGRect] = [
            CGRect(x: 0.10, y: 0.57, width: 0.18, height: 0.24),
            CGRect(x: 0.29, y: 0.67, width: 0.18, height: 0.24),
            CGRect(x: 0.53, y: 0.67, width: 0.18, height: 0.24),
            CGRect(x: 0.72, y: 0.57, width: 0.18, height: 0.24),
        ]
        for toe in toes {
            path.addEllipse(in: CGRect(
                x: toe.minX * side + inset,
                y: toe.minY * side + inset,
                width: toe.width * side - lineWidth,
                height: toe.height * side - lineWidth
            ))
        }
        return path
    }

    /// The spotlight is one big radial gradient: clear out to `spotlightRadius`,
    /// then a soft feather, then flat black. Making it larger than the screen
    /// means the darkened area always reaches every corner.
    private func updateSpotlightGeometry() {
        let coverRadius = max(hypot(bounds.width, bounds.height), 1)
        let side = coverRadius * 2
        let hole = currentSize.spotlightRadius
        let feather = Self.spotlightFeather
        let black = NSColor.black

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        spotlightLayer.bounds = CGRect(x: 0, y: 0, width: side, height: side)
        spotlightLayer.colors = [
            black.withAlphaComponent(0).cgColor,
            black.withAlphaComponent(0).cgColor,
            black.withAlphaComponent(currentDim.opacity).cgColor,
            black.withAlphaComponent(currentDim.opacity).cgColor,
        ]
        spotlightLayer.locations = [
            0.0,
            NSNumber(value: Double(hole / coverRadius)),
            NSNumber(value: Double(min((hole + feather) / coverRadius, 1.0))),
            1.0,
        ]
        CATransaction.commit()
    }

    // MARK: - Visibility

    func setSpotVisible(_ visible: Bool) {
        spotIsVisible = visible
        updatePrimaryVisual()
    }

    private func updatePrimaryVisual() {
        let showHalo = spotIsVisible && currentAppearance == .halo
        let showShiba = spotIsVisible && currentAppearance == .shiba

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        discLayer.isHidden = !showHalo
        ringLayer.isHidden = !showHalo
        shibaLayer.isHidden = !showShiba
        CATransaction.commit()

        if showShiba {
            startShibaAnimationIfNeeded()
            scheduleIdleReactionIfNeeded()
            scheduleHeadTiltIfNeeded()
        } else {
            cancelIdleReaction()
            cancelHeadTilt()
            cancelClickReaction()
            shibaLayer.removeAnimation(forKey: Self.shibaAnimationKey)
        }
    }

    private static let shibaFrames: [CGRect] = (0..<8).map { index in
        CGRect(x: CGFloat(index % 4) / 4,
               y: CGFloat(index / 4) / 2,
               width: 1.0 / 4,
               height: 1.0 / 2)
    }

    private func startShibaAnimationIfNeeded(startingAt startIndex: Int = 0) {
        guard shibaLayer.animation(forKey: Self.shibaAnimationKey) == nil else { return }

        shibaLayer.contents = shibaMotion == .running ? shibaRunSheet : shibaPointSheet
        let side = shibaMotion == .running
            ? currentSize.shibaRunSide
            : currentSize.shibaPointSide
        shibaLayer.bounds = CGRect(x: 0, y: 0, width: side, height: side)

        // The source is a 4×2 sheet of 64 px frames. `contentsRect` crops it
        // without resampling, and nearest-neighbour filtering keeps pixels crisp.
        let safeStart = min(max(startIndex, 0), Self.shibaFrames.count - 1)
        let frames = Array(Self.shibaFrames[safeStart...])
            + Array(Self.shibaFrames[..<safeStart])
        shibaLayer.contentsRect = frames[0]

        let animation = CAKeyframeAnimation(keyPath: "contentsRect")
        animation.values = frames.map(NSValue.init(rect:))
        animation.keyTimes = (0..<8).map { NSNumber(value: Double($0) / 8.0) }
        animation.calculationMode = .discrete
        animation.duration = 8.0 / (shibaMotion == .running ? 14.0 : 10.0)
        animation.repeatCount = .infinity
        animation.isRemovedOnCompletion = false
        shibaLayer.add(animation, forKey: Self.shibaAnimationKey)
    }

    func setCursorMoving(_ moving: Bool) {
        if moving {
            guard shibaMotion != .running else { return }
            cancelIdleReaction()
            cancelHeadTilt()
            cancelClickReaction()
            headTiltPlayedForCurrentStop = false
            shibaMotion = .running
            shibaLayer.removeAnimation(forKey: Self.shibaAnimationKey)
            if spotIsVisible, currentAppearance == .shiba {
                startShibaAnimationIfNeeded()
            }
        } else {
            guard shibaMotion == .running else { return }
            cancelClickReaction()
            shibaMotion = .pointing
            headTiltPlayedForCurrentStop = false
            shibaLayer.removeAnimation(forKey: Self.shibaAnimationKey)
            if spotIsVisible, currentAppearance == .shiba {
                startShibaAnimationIfNeeded()
                scheduleIdleReactionIfNeeded()
                scheduleHeadTiltIfNeeded()
            }
        }
    }

    /// Occasionally swaps to a matching eight-pose variant while the original
    /// hip animation keeps running. Blink and ear twitch are separate events.
    private func scheduleIdleReactionIfNeeded() {
        guard idleReactionTask == nil,
              spotIsVisible,
              currentAppearance == .shiba,
              shibaMotion == .pointing,
              shibaBlinkSheet != nil,
              shibaEarTwitchSheet != nil else { return }

        idleReactionTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                let delay = Double.random(in: 6.0...10.0)
                try? await Task.sleep(for: .seconds(delay))
                guard !Task.isCancelled, let self else { return }
                guard self.spotIsVisible,
                      self.currentAppearance == .shiba,
                      self.shibaMotion == .pointing,
                      self.clickReactionTask == nil else { continue }

                self.isPlayingIdleReaction = true
                if Bool.random() {
                    await self.playDoubleBlink()
                } else {
                    await self.playEarTwitch()
                }
                guard !Task.isCancelled else { return }
                self.isPlayingIdleReaction = false
            }
        }
    }

    private func playDoubleBlink() async {
        shibaLayer.contents = shibaBlinkSheet
        try? await Task.sleep(for: .milliseconds(85))
        guard !Task.isCancelled else { return }
        shibaLayer.contents = shibaPointSheet
        try? await Task.sleep(for: .milliseconds(90))
        guard !Task.isCancelled else { return }
        shibaLayer.contents = shibaBlinkSheet
        try? await Task.sleep(for: .milliseconds(85))
        guard !Task.isCancelled else { return }
        shibaLayer.contents = shibaPointSheet
    }

    private func playEarTwitch() async {
        shibaLayer.contents = shibaEarTwitchSheet
        try? await Task.sleep(for: .milliseconds(170))
        guard !Task.isCancelled else { return }
        shibaLayer.contents = shibaPointSheet
    }

    private func cancelIdleReaction() {
        idleReactionTask?.cancel()
        idleReactionTask = nil
        isPlayingIdleReaction = false
        if shibaMotion == .pointing {
            shibaLayer.contents = shibaPointSheet
        }
    }

    /// After a long stationary period, freezes the current hip pose, tilts the
    /// head, holds the curious peak for two seconds, then resumes the loop.
    private func scheduleHeadTiltIfNeeded() {
        guard headTiltTask == nil,
              !headTiltPlayedForCurrentStop,
              spotIsVisible,
              currentAppearance == .shiba,
              shibaMotion == .pointing,
              shibaHeadTiltSlightSheet != nil,
              shibaHeadTiltPeakSheet != nil else { return }

        headTiltTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(15))
            guard !Task.isCancelled, let self else { return }

            while self.clickReactionTask != nil {
                try? await Task.sleep(for: .milliseconds(100))
                guard !Task.isCancelled else { return }
            }
            guard self.spotIsVisible,
                  self.currentAppearance == .shiba,
                  self.shibaMotion == .pointing else { return }

            self.cancelIdleReaction()
            let visibleRect = self.shibaLayer.presentation()?.contentsRect
                ?? self.shibaLayer.contentsRect
            let frameIndex = Self.nearestShibaFrame(to: visibleRect)
            self.isPlayingHeadTilt = true
            self.shibaLayer.removeAnimation(forKey: Self.shibaAnimationKey)
            self.shibaLayer.contentsRect = Self.shibaFrames[frameIndex]

            self.shibaLayer.contents = self.shibaHeadTiltSlightSheet
            try? await Task.sleep(for: .milliseconds(180))
            guard !Task.isCancelled else { return }
            self.shibaLayer.contents = self.shibaHeadTiltPeakSheet
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            self.shibaLayer.contents = self.shibaHeadTiltSlightSheet
            try? await Task.sleep(for: .milliseconds(180))
            guard !Task.isCancelled else { return }

            self.shibaLayer.contents = self.shibaPointSheet
            self.isPlayingHeadTilt = false
            self.headTiltPlayedForCurrentStop = true
            self.headTiltTask = nil
            self.startShibaAnimationIfNeeded(
                startingAt: (frameIndex + 1) % Self.shibaFrames.count
            )
            self.scheduleIdleReactionIfNeeded()
        }
    }

    private func cancelHeadTilt() {
        headTiltTask?.cancel()
        headTiltTask = nil
        isPlayingHeadTilt = false
    }

    /// Shows the pressed variant matching the current hip-sway frame, then
    /// resumes the pointing loop at the next phase. Repeated clicks during the
    /// short reaction are intentionally ignored.
    func emitShibaClickReaction(prependPointingFrame: Bool = false) {
        cancelHeadTilt()
        headTiltPlayedForCurrentStop = false
        if isPlayingIdleReaction {
            cancelIdleReaction()
        }
        guard spotIsVisible,
              currentAppearance == .shiba,
              shibaMotion == .pointing,
              shibaClickSheet != nil,
              clickReactionTask == nil else { return }

        let visibleRect = shibaLayer.presentation()?.contentsRect
            ?? shibaLayer.contentsRect
        let frameIndex = Self.nearestShibaFrame(to: visibleRect)

        shibaLayer.removeAnimation(forKey: Self.shibaAnimationKey)
        shibaLayer.contents = shibaPointSheet
        shibaLayer.contentsRect = Self.shibaFrames[frameIndex]

        clickReactionTask = Task { @MainActor [weak self] in
            guard let self else { return }

            if prependPointingFrame {
                try? await Task.sleep(for: .milliseconds(60))
                guard !Task.isCancelled else { return }
            }

            guard self.spotIsVisible,
                  self.currentAppearance == .shiba,
                  self.shibaMotion == .pointing else {
                self.clickReactionTask = nil
                return
            }
            self.shibaLayer.contents = self.shibaClickSheet
            self.shibaLayer.contentsRect = Self.shibaFrames[frameIndex]

            try? await Task.sleep(for: .milliseconds(120))
            guard !Task.isCancelled else { return }
            self.clickReactionTask = nil
            guard self.spotIsVisible,
                  self.currentAppearance == .shiba,
                  self.shibaMotion == .pointing else { return }
            self.shibaLayer.contents = self.shibaPointSheet
            self.startShibaAnimationIfNeeded(
                startingAt: (frameIndex + 1) % Self.shibaFrames.count
            )
            self.scheduleIdleReactionIfNeeded()
            self.scheduleHeadTiltIfNeeded()
        }
    }

    private func cancelClickReaction() {
        clickReactionTask?.cancel()
        clickReactionTask = nil
    }

    private static func nearestShibaFrame(to rect: CGRect) -> Int {
        let column = min(max(Int((rect.minX * 4).rounded()), 0), 3)
        let row = min(max(Int((rect.minY * 2).rounded()), 0), 1)
        return row * 4 + column
    }

    func setSpotlightVisible(_ visible: Bool) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        spotlightLayer.isHidden = !visible
        CATransaction.commit()
    }

    // MARK: - Position

    func move(to point: CGPoint) {
        let edgeFlipIn = currentSize.shibaPointSide / 2
            + abs(currentSize.shibaHorizontalOffset)
        let edgeFlipOut = edgeFlipIn + 12
        // Keep the companion visible at the left edge. A small hysteresis
        // prevents rapid left/right flipping while the cursor hugs the edge.
        if shibaIsOnRight {
            if point.x >= edgeFlipOut {
                shibaIsOnRight = false
            }
        } else if point.x <= edgeFlipIn {
            shibaIsOnRight = true
        }

        let horizontalOffset = shibaIsOnRight
            ? -currentSize.shibaHorizontalOffset
            : currentSize.shibaHorizontalOffset

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        discLayer.position = point
        ringLayer.position = point
        spotlightLayer.position = point
        shibaLayer.position = CGPoint(x: point.x + horizontalOffset,
                                      y: point.y + Self.shibaVerticalOffset)
        shibaLayer.transform = shibaIsOnRight
            ? CATransform3DMakeScale(-1, 1, 1)
            : CATransform3DIdentity
        CATransaction.commit()
    }

    // MARK: - Click ripple

    func emitRipple() {
        guard let host = layer else { return }

        let side = currentSize.discDiameter
        let target = currentSize.rippleDiameter
        let scale = max(target / side, 1.05)

        let ripple = CAShapeLayer()
        ripple.bounds = CGRect(x: 0, y: 0, width: side, height: side)
        let rippleOffset = currentAppearance == .shiba
            ? Self.pawRippleOffset
            : .zero
        ripple.position = CGPoint(x: discLayer.position.x + rippleOffset.x,
                                  y: discLayer.position.y + rippleOffset.y)
        if currentAppearance == .shiba {
            ripple.path = Self.pawPath(side: side, lineWidth: Self.ringWidth)
            ripple.fillColor = currentColor.nsColor.withAlphaComponent(0.24).cgColor
        } else {
            ripple.path = Self.circlePath(side: side, lineWidth: Self.ringWidth)
            ripple.fillColor = currentColor.nsColor.withAlphaComponent(0.18).cgColor
        }
        ripple.strokeColor = currentColor.nsColor.withAlphaComponent(0.9).cgColor
        ripple.lineWidth = Self.ringWidth
        host.addSublayer(ripple)

        let grow = CABasicAnimation(keyPath: "transform.scale")
        grow.fromValue = 1.0
        grow.toValue = scale
        grow.timingFunction = CAMediaTimingFunction(name: .easeOut)

        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 1.0
        fade.toValue = 0.0
        fade.timingFunction = CAMediaTimingFunction(name: .easeOut)

        let group = CAAnimationGroup()
        group.animations = [grow, fade]
        group.duration = 0.38
        group.fillMode = .forwards
        group.isRemovedOnCompletion = false

        CATransaction.begin()
        CATransaction.setCompletionBlock { ripple.removeFromSuperlayer() }
        ripple.add(group, forKey: "ripple")
        CATransaction.commit()
    }
}
