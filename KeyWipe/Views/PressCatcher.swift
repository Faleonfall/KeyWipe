import AppKit
import SwiftUI

// AppKit-backed press/click catcher. Responds only to genuine mouse-button
// events through the responder chain, NOT to trackpad gestures that macOS
// routes via NSGestureRecognizers. This stops a pinch-to-zoom (or any
// trackpad gesture) from triggering the control the way a SwiftUI Button or
// tap/long-press gesture does.
struct PressCatcher: NSViewRepresentable {
    var onPressChanged: (Bool) -> Void = { _ in }
    var onHoverChanged: (Bool) -> Void = { _ in }
    var onClick: () -> Void = {}

    func makeNSView(context: Context) -> CatcherView {
        let view = CatcherView()
        apply(to: view)
        return view
    }

    func updateNSView(_ view: CatcherView, context: Context) {
        apply(to: view)
    }

    private func apply(to view: CatcherView) {
        view.onPressChanged = onPressChanged
        view.onHoverChanged = onHoverChanged
        view.onClick = onClick
    }

    // MARK: - Catcher view
    final class CatcherView: NSView {
        var onPressChanged: (Bool) -> Void = { _ in }
        var onHoverChanged: (Bool) -> Void = { _ in }
        var onClick: () -> Void = {}
        private var pressed = false

        override func mouseDown(with event: NSEvent) {
            pressed = true
            onPressChanged(true)
        }

        override func mouseUp(with event: NSEvent) {
            guard pressed else { return }
            pressed = false
            onPressChanged(false)
            let point = convert(event.locationInWindow, from: nil)
            if bounds.contains(point) { onClick() }
        }

        // Pointing-hand cursor over the control.
        override func resetCursorRects() {
            addCursorRect(bounds, cursor: .pointingHand)
        }

        // Hover tracking.
        override func updateTrackingAreas() {
            super.updateTrackingAreas()
            trackingAreas.forEach(removeTrackingArea)
            addTrackingArea(
                NSTrackingArea(
                    rect: bounds,
                    options: [.mouseEnteredAndExited, .activeInActiveApp, .inVisibleRect],
                    owner: self
                ))
        }

        override func mouseEntered(with event: NSEvent) {
            onHoverChanged(true)
        }

        override func mouseExited(with event: NSEvent) {
            onHoverChanged(false)
            if pressed {
                pressed = false
                onPressChanged(false)
            }
        }
    }
}
