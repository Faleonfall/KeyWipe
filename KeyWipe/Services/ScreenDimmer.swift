import AppKit
import QuartzCore

// Covers every display with a black window so the screen can be wiped. This
// is NOT real display sleep, so it never triggers the screen lock and the
// keyboard stays locked. Any mouse move, click, scroll, or key dismisses it.
@MainActor
final class ScreenDimmer {

    private var windows: [NSWindow] = []
    private var globalMonitor: Any?
    private var localMonitor: Any?
    private var armed = false

    // Called whenever the overlay hides, so the owner can tear down anything
    // it set up for the dim (e.g. a transient key tap).
    var onHide: (() -> Void)?

    // origin is a global screen point (the click). The black iris grows from
    // there to cover every display, like an old-movie circle wipe.
    func show(from origin: CGPoint? = nil) {
        guard windows.isEmpty else { return }

        let start =
            origin
            ?? CGPoint(
                x: NSScreen.main?.frame.midX ?? 0,
                y: NSScreen.main?.frame.midY ?? 0)

        for screen in NSScreen.screens {
            let window = NSWindow(
                contentRect: screen.frame,
                styleMask: [.borderless],
                backing: .buffered,
                defer: false
            )
            window.backgroundColor = .clear
            window.isOpaque = false
            window.level = NSWindow.Level(rawValue: Int(CGShieldingWindowLevel()))
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
            window.ignoresMouseEvents = false  // swallow clicks, no pass-through
            window.acceptsMouseMovedEvents = true
            window.setFrame(screen.frame, display: true)
            window.orderFrontRegardless()
            windows.append(window)

            irisIn(window: window, screen: screen, globalOrigin: start)
        }

        NSCursor.hide()

        // Arm dismissal slightly after showing so the click that opened the
        // overlay (its release / residual events) does not bounce it shut.
        armed = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            self?.armed = true
        }

        // Mouse only - the key tap owns all keyboard dismissal (it reliably
        // catches even system keys like F3/F4/F5 that never reach NSEvent).
        let events: NSEvent.EventTypeMask = [
            .mouseMoved, .leftMouseDown, .rightMouseDown, .otherMouseDown,
            .scrollWheel,
        ]
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: events) { [weak self] _ in
            MainActor.assumeIsolated { self?.dismissIfArmed() }
        }
        // Local monitor returns nil to swallow the event so the first click
        // does not reach the button beneath the overlay.
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: events) { [weak self] _ in
            MainActor.assumeIsolated {
                if self?.armed == true { self?.hide() }
            }
            return nil  // consume; never pass through to the UI below
        }
    }

    // MARK: - Iris animation
    // Grows a black circle from globalOrigin until it covers the screen.
    private func irisIn(window: NSWindow, screen: NSScreen, globalOrigin: CGPoint) {
        guard let content = window.contentView else { return }
        content.wantsLayer = true

        let black = CALayer()
        black.frame = content.bounds
        black.backgroundColor = NSColor.black.cgColor
        black.autoresizingMask = [.layerWidthSizable, .layerHeightSizable]
        content.layer?.addSublayer(black)

        // Local point inside this screen (layers are y-up like the global space).
        let local = CGPoint(
            x: globalOrigin.x - screen.frame.minX,
            y: globalOrigin.y - screen.frame.minY)
        let r = maxRadius(from: local, in: content.bounds)

        let mask = CAShapeLayer()
        func circle(_ radius: CGFloat) -> CGPath {
            CGPath(
                ellipseIn: CGRect(
                    x: local.x - radius, y: local.y - radius,
                    width: radius * 2, height: radius * 2),
                transform: nil)
        }
        mask.path = circle(r)
        black.mask = mask

        let grow = CABasicAnimation(keyPath: "path")
        grow.fromValue = circle(1)
        grow.toValue = circle(r)
        grow.duration = 0.28
        grow.timingFunction = CAMediaTimingFunction(name: .easeIn)
        mask.add(grow, forKey: "iris")
    }

    // Farthest distance from a point to the rect corners, so the circle covers.
    private func maxRadius(from point: CGPoint, in rect: CGRect) -> CGFloat {
        let dx = max(point.x - rect.minX, rect.maxX - point.x)
        let dy = max(point.y - rect.minY, rect.maxY - point.y)
        return (dx * dx + dy * dy).squareRoot()
    }

    // MARK: - Dismissal
    private func dismissIfArmed() {
        if armed { hide() }
    }

    func hide() {
        guard !windows.isEmpty else { return }
        NSCursor.unhide()
        for window in windows { window.orderOut(nil) }
        windows.removeAll()
        if let monitor = globalMonitor {
            NSEvent.removeMonitor(monitor)
            globalMonitor = nil
        }
        if let monitor = localMonitor {
            NSEvent.removeMonitor(monitor)
            localMonitor = nil
        }
        onHide?()
    }
}
