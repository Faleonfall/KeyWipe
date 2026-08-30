import SwiftUI

// Setup is one permission: Accessibility. It applies live, so granting it
// clears this view within a poll tick, with no relaunch.
//
// The Input Monitoring fallback is not part of that flow. It shows only if the
// tap failed even with Accessibility granted, which no tested Mac has done.
struct PermissionSetup: View {
    let showInputMonitoringFallback: Bool
    let kind: PillButton.Kind
    let bordered: Bool
    let openAccessibility: () -> Void
    let openInputMonitoring: () -> Void
    let restart: () -> Void

    var body: some View {
        if showInputMonitoringFallback {
            PillButton(
                title: "Open Input Monitoring", systemImage: "eye",
                kind: kind, bordered: bordered, action: openInputMonitoring
            )
            LinkButton(title: "Turned it on? Restart KeyWipe", action: restart)
        } else {
            PillButton(
                title: "Open Accessibility", systemImage: "accessibility",
                kind: kind, bordered: bordered, action: openAccessibility
            )
        }
    }
}

// MARK: - Link button
// Quieter than a pill: a way out of the fallback, not a step of its own.
private struct LinkButton: View {
    let title: String
    let action: () -> Void

    @State private var hovering = false

    var body: some View {
        Text(title)
            .font(.callout.weight(.medium))
            .underline(hovering)
            .frame(maxWidth: .infinity)
            .frame(height: Metrics.link)
            .contentShape(Rectangle())
            .overlay(
                PressCatcher(
                    onHoverChanged: { hovering = $0 },
                    onClick: action
                )
            )
    }
}
