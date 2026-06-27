import AppKit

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

    func show() {
        guard windows.isEmpty else { return }

        for screen in NSScreen.screens {
            let window = NSWindow(
                contentRect: screen.frame,
                styleMask: [.borderless],
                backing: .buffered,
                defer: false
            )
            window.backgroundColor = .black
            window.isOpaque = true
            window.level = NSWindow.Level(rawValue: Int(CGShieldingWindowLevel()))
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
            window.ignoresMouseEvents = false   // swallow clicks, no pass-through
            window.acceptsMouseMovedEvents = true
            window.setFrame(screen.frame, display: true)
            window.orderFrontRegardless()
            windows.append(window)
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
            return nil   // consume; never pass through to the UI below
        }
    }

    private func dismissIfArmed() {
        if armed { hide() }
    }

    func hide() {
        guard !windows.isEmpty else { return }
        NSCursor.unhide()
        windows.forEach { $0.orderOut(nil) }
        windows.removeAll()
        if let monitor = globalMonitor { NSEvent.removeMonitor(monitor); globalMonitor = nil }
        if let monitor = localMonitor { NSEvent.removeMonitor(monitor); localMonitor = nil }
        onHide?()
    }
}
