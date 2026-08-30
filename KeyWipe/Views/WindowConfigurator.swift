import AppKit
import SwiftUI

// Sits behind the content. Two jobs:
// 1. Configure the window once it exists: open centered every launch, no
//    state restoration, draggable from anywhere.
// 2. Catch a double-click on empty space and zoom the window, since the
//    hidden titlebar means there is no native titlebar strip to double-click.
struct WindowConfigurator: NSViewRepresentable {
    // Target content height for the current state. Setting contentMinSize is
    // not enough: it only blocks shrinking, it does not resize an open window
    // when content grows (e.g. the permission rows appear). So resize here when
    // this value changes.
    var contentHeight: CGFloat

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator {
        var lastHeight: CGFloat?
    }

    func makeNSView(context: Context) -> NSView {
        let view = ZoomCatcherView()
        // Capture the launch target: the app can open straight into the taller
        // permission state, which .defaultSize does not know about.
        let target = contentHeight
        DispatchQueue.main.async {
            guard let window = view.window else { return }
            window.isRestorable = false
            window.setFrameAutosaveName("")
            // Drag the window from any empty area, since there is no titlebar.
            window.isMovableByWindowBackground = true

            // The native titlebar strip right of the traffic lights sits on top
            // of the content and swallows clicks, and its own double-click does
            // not zoom. Drop a clear catcher into the titlebar there so a
            // double-click in that band zooms too. layoutAttribute .left places
            // it trailing the traffic lights.
            let accessory = NSTitlebarAccessoryViewController()
            let strip = ZoomCatcherView(frame: NSRect(x: 0, y: 0, width: 4000, height: 28))
            strip.autoresizingMask = [.width, .height]
            accessory.view = strip
            accessory.layoutAttribute = .left
            window.addTitlebarAccessoryViewController(accessory)

            // Apply the launch height before centering, so a window that opens
            // in the permission state is centered at its real size.
            let delta = target - window.contentLayoutRect.height
            if abs(delta) > 0.5 {
                var frame = window.frame
                frame.size.height += delta
                window.setFrame(frame, display: false)
            }
            context.coordinator.lastHeight = target

            // Exact center. NSWindow.center() biases above the middle, so place
            // it on the visible frame midpoint instead.
            if let screen = window.screen ?? NSScreen.main {
                let area = screen.visibleFrame
                let size = window.frame.size
                let origin = NSPoint(
                    x: area.midX - size.width / 2,
                    y: area.midY - size.height / 2
                )
                window.setFrameOrigin(origin)
            }
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        // Only act when the target actually changes, so normal re-renders (hover,
        // press) and a user zoom or manual resize are left alone.
        guard context.coordinator.lastHeight != contentHeight else { return }
        // Only record the height once it can actually be applied: on the first
        // pass the view has no window yet, and caching here would make every
        // later pass short-circuit above.
        guard let window = nsView.window else { return }
        context.coordinator.lastHeight = contentHeight

        let delta = contentHeight - window.contentLayoutRect.height
        guard abs(delta) > 0.5 else { return }
        var frame = window.frame
        frame.size.height += delta
        frame.origin.y -= delta  // keep the top edge fixed
        window.setFrame(frame, display: true, animate: true)
    }
}

// MARK: - Zoom catcher
// A double-click on empty space zooms the window, the way double-clicking a
// titlebar would. Single clicks and drags fall through to window moving.
private final class ZoomCatcherView: NSView {
    override func mouseDown(with event: NSEvent) {
        if event.clickCount == 2 {
            window?.zoom(nil)
        } else {
            super.mouseDown(with: event)
        }
    }
}
