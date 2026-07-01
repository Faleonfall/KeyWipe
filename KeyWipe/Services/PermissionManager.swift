import AppKit
import ApplicationServices
import Foundation

// Checks and routes the user to the permissions a suppressing event tap
// needs: Input Monitoring and Accessibility.
enum PermissionManager {

    static var hasInputMonitoring: Bool {
        CGPreflightListenEventAccess()
    }

    static var hasAccessibility: Bool {
        AXIsProcessTrusted()
    }

    static var isReady: Bool {
        hasInputMonitoring && hasAccessibility
    }

    // Prompts the OS for both permissions (shows the system dialogs once).
    static func request() {
        if !hasInputMonitoring {
            CGRequestListenEventAccess()
        }
        if !hasAccessibility {
            // Key literal avoids the non-Sendable global kAXTrustedCheckOptionPrompt.
            let opts = ["AXTrustedCheckOptionPrompt": true]
            AXIsProcessTrustedWithOptions(opts as CFDictionary)
        }
    }

    // MARK: - Settings routing
    static func openInputMonitoringSettings() {
        open("x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent")
    }

    static func openAccessibilitySettings() {
        open("x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")
    }

    private static func open(_ urlString: String) {
        if let url = URL(string: urlString) {
            NSWorkspace.shared.open(url)
        }
    }
}
