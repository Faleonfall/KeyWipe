import SwiftUI

private enum Metrics {
    static let pill: CGFloat = 48
    static let stack: CGFloat = 16
}

// Single window, single layout. Only color, icon, text and the button
// label change between idle and locked - elements keep their places.
struct MainView: View {
    @Bindable var controller: LockController

    private var locked: Bool { controller.isLocked }

    // MARK: - Easter egg
    // Easter egg: tap the keyboard glyph 10 times within 3s to toggle a fancy
    // rainbow background.
    @State private var fancy = false
    @State private var tapStamps: [TimeInterval] = []

    private func registerEasterEggTap() {
        let now = ProcessInfo.processInfo.systemUptime
        tapStamps.append(now)
        tapStamps = tapStamps.filter { now - $0 < 3 }
        if tapStamps.count >= 10 {
            tapStamps.removeAll()
            fancy.toggle()
        }
    }

    // The permission state adds two rows, so it needs more room. Idle and
    // locked share one height so there is no resize jump between them.
    private var contentHeight: CGFloat {
        controller.state == .needsPermission ? 480 : 370
    }

    // Shared style for the non primary buttons: translucent with a border on
    // any colorful background so they stay readable, plain gray otherwise.
    private var supportKind: PillButton.Kind { locked || fancy ? .translucent : .secondary }
    private var supportBordered: Bool { fancy && !locked }

    var body: some View {
        VStack(spacing: 24) {
            VStack(spacing: 10) {
                Image(systemName: "keyboard")
                    .font(.system(size: 56, weight: .light))
                    .foregroundStyle(locked || fancy ? AnyShapeStyle(.white) : AnyShapeStyle(.tint))
                    .frame(width: 110, height: 70)
                    .overlay(alignment: .topTrailing) {
                        if locked {
                            Image(systemName: "lock.circle.fill")
                                .font(.system(size: 28))
                                .foregroundStyle(.white)
                                .frame(width: 30, height: 30)
                                .shadow(color: .black.opacity(0.2), radius: 4, y: 1)
                                .transition(.scale.combined(with: .opacity))
                        }
                    }
                    .contentShape(Rectangle())
                    .onTapGesture { registerEasterEggTap() }
                Text("KeyWipe")
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundStyle(locked || fancy ? .white : .primary)
                    .shadow(color: .black.opacity(fancy ? 0.35 : 0), radius: 3, y: 1)
            }

            VStack(spacing: Metrics.stack) {
                Text(statusText)
                    .font(.body)
                    .foregroundStyle(
                        locked || fancy
                            ? AnyShapeStyle(.white.opacity(0.9)) : AnyShapeStyle(.secondary)
                    )
                    .multilineTextAlignment(.center)
                    .shadow(color: .black.opacity(fancy ? 0.35 : 0), radius: 3, y: 1)

                if controller.state == .needsPermission {
                    PillButton(
                        title: "Open Input Monitoring", systemImage: "eye",
                        kind: supportKind, bordered: supportBordered
                    ) {
                        PermissionManager.openInputMonitoringSettings()
                    }
                    PillButton(
                        title: "Open Accessibility", systemImage: "accessibility",
                        kind: supportKind, bordered: supportBordered
                    ) {
                        PermissionManager.openAccessibilitySettings()
                    }
                }

                if locked {
                    HoldToUnlockButton { controller.unlock() }
                        .transition(.identity)
                } else {
                    PillButton(
                        title: "Lock keyboard", systemImage: "lock.open.fill", kind: .prominent
                    ) {
                        controller.lock()
                    }
                    .transition(.identity)
                }

                PillButton(
                    title: "Turn off screen", systemImage: "moon.fill",
                    kind: supportKind, bordered: supportBordered
                ) {
                    controller.turnOffScreen()
                }
            }
            .frame(maxWidth: 280)
        }
        .padding(32)
        .frame(minWidth: 340, maxWidth: .infinity, minHeight: contentHeight, maxHeight: .infinity)
        .background(WindowConfigurator(contentHeight: contentHeight))
        .background {
            if locked {
                LinearGradient(
                    colors: [
                        Color(red: 0.36, green: 0.55, blue: 0.94),
                        Color(red: 0.55, green: 0.24, blue: 1.0),
                    ],
                    startPoint: .top, endPoint: .bottom
                )
                .ignoresSafeArea()
            } else if fancy {
                GeometryReader { geo in
                    TimelineView(.animation) { context in
                        let angle =
                            context.date.timeIntervalSinceReferenceDate
                            .truncatingRemainder(dividingBy: 8) / 8 * 360
                        // A square with the window diagonal as its side keeps
                        // every corner covered at any rotation and window size.
                        let side =
                            (geo.size.width * geo.size.width
                            + geo.size.height * geo.size.height).squareRoot() + 2
                        AngularGradient(
                            colors: [
                                .purple, .blue, .cyan, .green, .yellow, .orange, .red, .pink,
                                .purple,
                            ],
                            center: .center
                        )
                        .frame(width: side, height: side)
                        .rotationEffect(.degrees(angle))
                        .position(x: geo.size.width / 2, y: geo.size.height / 2)
                    }
                }
                .ignoresSafeArea()
            } else {
                Color(.windowBackgroundColor).ignoresSafeArea()
            }
        }
        .animation(.smooth(duration: 0.3), value: locked)
        .animation(.smooth(duration: 0.4), value: fancy)
    }

    // MARK: - Status text
    private var statusText: String {
        switch controller.state {
        case .idle: "Ready. All keys will be blocked."
        case .locked: "Keyboard locked. Wipe away.\nPress esc + backspace to unlock."
        case .needsPermission: "Grant permissions, then lock again."
        }
    }
}

// MARK: - Pill button
// Shared tap button: full width, pill height, capsule shape. Backed by
// PressCatcher so trackpad gestures (pinch etc.) cannot trigger it.
private struct PillButton: View {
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

// MARK: - Hold to unlock
// Hold ~1.5s to unlock. Backed by PressCatcher (real mouse-button events),
// so trackpad pinches and stray gestures cannot trigger it - only a genuine
// sustained click.
private struct HoldToUnlockButton: View {
    let onUnlock: () -> Void

    private let duration: Double = 1.5
    @State private var progress: CGFloat = 0
    @State private var holding = false
    @State private var hovering = false
    @State private var pendingUnlock: DispatchWorkItem?

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Capsule().fill(.white.opacity(hovering ? 0.26 : 0.18))
                Capsule()
                    .fill(.white.opacity(0.45))
                    .frame(width: geo.size.width * progress)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Label(
                    holding ? "Keep holding…" : "Hold to unlock",
                    systemImage: "lock.fill"
                )
                .font(.title3.weight(.semibold))
                .foregroundStyle(.white)
            }
            .clipShape(Capsule())
            .overlay(Capsule().strokeBorder(.white.opacity(0.5), lineWidth: 1))
            .overlay(
                PressCatcher(
                    onPressChanged: setHolding,
                    onHoverChanged: { hovering = $0 }))
        }
        .frame(height: Metrics.pill)
        .scaleEffect(holding ? 0.98 : (hovering ? 1.02 : 1))
        .animation(.easeOut(duration: 0.14), value: hovering)
    }

    private func setHolding(_ pressing: Bool) {
        holding = pressing
        withAnimation(.linear(duration: pressing ? duration : 0.2)) {
            progress = pressing ? 1 : 0
        }
        pendingUnlock?.cancel()
        if pressing {
            let task = DispatchWorkItem { onUnlock() }
            pendingUnlock = task
            DispatchQueue.main.asyncAfter(deadline: .now() + duration, execute: task)
        } else {
            pendingUnlock = nil
        }
    }
}
