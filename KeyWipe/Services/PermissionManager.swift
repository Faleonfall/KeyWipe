import AppKit
import ApplicationServices
import Foundation

// Checks and routes the user to the one permission the tap needs.
//
// Accessibility, and only Accessibility: the tap is a .defaultTap, an active
// tap that suppresses events, and macOS gates those on Accessibility. Input
// Monitoring gates listen-only taps, which this app never creates. Verified
// with Accessibility alone and no KeyWipe entry in Input Monitoring at all.
//
// AXIsProcessTrusted is live, so the grant lands without a relaunch. Requiring
// Input Monitoring too is what used to force one, since its preflight caches
// per process and never flips mid run.
enum PermissionManager {

    static var hasAccessibility: Bool {
        AXIsProcessTrusted()
    }

    static func requestAccessibility() {
        // Key literal avoids the non-Sendable global kAXTrustedCheckOptionPrompt.
        let opts = ["AXTrustedCheckOptionPrompt": true]
        AXIsProcessTrustedWithOptions(opts as CFDictionary)
    }

    // MARK: - Input Monitoring fallback
    // Only for a Mac that refuses the tap despite Accessibility. There is no
    // matching check, since the preflight caches per process, so this path
    // ends in a restart.
    static func openInputMonitoringSettings() {
        // Requesting is what registers the app with TCC. Without it the pane
        // opens on a list KeyWipe is not in, with nothing to switch on.
        CGRequestListenEventAccess()
        open("x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent")
    }

    static func restartApp() {
        let config = NSWorkspace.OpenConfiguration()
        // Without this LaunchServices sees the bundle running and just
        // foregrounds the stale process instead of starting a new one.
        config.createsNewApplicationInstance = true
        config.activates = true
        NSWorkspace.shared.openApplication(
            at: Bundle.main.bundleURL, configuration: config
        ) { _, _ in
            DispatchQueue.main.async { NSApp.terminate(nil) }
        }
    }

    // MARK: - Settings routing
    static func openAccessibilitySettings() {
        open("x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")
    }

    private static func open(_ urlString: String) {
        if let url = URL(string: urlString) {
            NSWorkspace.shared.open(url)
        }
    }
}
