import SwiftUI

enum Metrics {
    static let pill: CGFloat = 48
    static let stack: CGFloat = 16
    static let link: CGFloat = 22
}

// MARK: - Pill button
// Shared tap button: full width, pill height, capsule shape. Backed by
// PressCatcher so trackpad gestures (pinch etc.) cannot trigger it.
struct PillButton: View {
    enum Kind { case prominent, secondary, translucent }

    let title: String
    let systemImage: String
    var kind: Kind = .prominent
    // On the rainbow background a plain translucent fill is hard to read, so
    // callers can add the same white border the hold to unlock button uses.
    var bordered = false
    let action: () -> Void

    @State private var pressed = false
    @State private var hovering = false

    var body: some View {
        Label(title, systemImage: systemImage)
            .font(.title3.weight(.semibold))
            .frame(maxWidth: .infinity)
            .frame(height: Metrics.pill)
            .foregroundStyle(kind == .secondary ? AnyShapeStyle(.primary) : AnyShapeStyle(.white))
            .background(fill, in: Capsule())
            .overlay(Capsule().strokeBorder(.white.opacity(bordered ? 0.5 : 0), lineWidth: 1))
            .brightness(hovering && !pressed ? 0.06 : 0)
            .scaleEffect(pressed ? 0.98 : (hovering ? 1.02 : 1))
            .shadow(color: .black.opacity(hovering ? 0.18 : 0), radius: 8, y: 3)
            .overlay(
                PressCatcher(
                    onPressChanged: { pressed = $0 },
                    onHoverChanged: { hovering = $0 },
                    onClick: action
                )
            )
            .animation(.easeOut(duration: 0.14), value: pressed)
            .animation(.easeOut(duration: 0.14), value: hovering)
    }

    private var fill: AnyShapeStyle {
        switch kind {
        case .prominent: AnyShapeStyle(Color.accentColor)
        case .secondary: AnyShapeStyle(.quaternary)
        case .translucent: AnyShapeStyle(.white.opacity(bordered ? 0.28 : 0.18))
        }
    }
}
