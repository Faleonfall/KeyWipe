import AppKit
import Foundation

// Drives the lock state and owns the keyboard blocker.
@MainActor
@Observable
final class LockController {

    enum State {
        case idle
        case locked
        case needsPermission
    }

    private(set) var state: State = .idle

    private let blocker = KeyboardBlocker()
    private let dimmer = ScreenDimmer()
    private var blockerStartedForDim = false

    var isLocked: Bool { state == .locked }

    init() {
        observeSafetyUnlocks()
    }

    // Auto-unlock if the screen locks, the Mac sleeps, or the session is
    // switched away, so the keyboard is never blocked at the login window.
    private func observeSafetyUnlocks() {
        let safetyUnlock: @Sendable (Notification) -> Void = { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.isLocked else { return }
                self.unlock()
            }
        }

        // Note: screensDidSleep is intentionally NOT here - turning the display
        // off for cleaning must keep the keyboard locked. An actual screen lock
        // still fires screenIsLocked below.
        let ws = NSWorkspace.shared.notificationCenter
        for name: Notification.Name in [
            NSWorkspace.willSleepNotification,
            NSWorkspace.sessionDidResignActiveNotification,
        ] {
            ws.addObserver(forName: name, object: nil, queue: .main, using: safetyUnlock)
        }

        DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("com.apple.screenIsLocked"),
            object: nil, queue: .main, using: safetyUnlock
        )
    }

    // MARK: - Lock
    func lock() {
        guard !isLocked else { return }

        guard PermissionManager.isReady else {
            state = .needsPermission
            PermissionManager.request()
            startPermissionPolling()
            return
        }

        guard
            blocker.start(
                onUnlockCombo: { [weak self] in self?.unlock() },
                onKeyActivity: { [weak self] in self?.dimmer.hide() }
            )
        else {
            state = .needsPermission
            startPermissionPolling()
            return
        }

        state = .locked
    }

    func unlock() {
        blocker.stop()
        state = .idle
    }

    // MARK: - Permission polling
    // While the permission rows are shown, poll so they clear themselves the
    // moment both grants land, instead of waiting for another Lock tap.
    private var permissionTimer: Timer?

    private func startPermissionPolling() {
        permissionTimer?.invalidate()
        permissionTimer = Timer.scheduledTimer(withTimeInterval: 0.6, repeats: true) {
            [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                guard self.state == .needsPermission else {
                    self.stopPermissionPolling()
                    return
                }
                if PermissionManager.isReady {
                    self.state = .idle
                    self.stopPermissionPolling()
                }
            }
        }
    }

    private func stopPermissionPolling() {
        permissionTimer?.invalidate()
        permissionTimer = nil
    }

    // MARK: - Screen dimming
    // Blacks out every display for cleaning the screen. Not real display
    // sleep, so it never locks the screen and the keyboard stays locked. Any
    // mouse move or input dismisses it.
    //
    // If the keyboard isn't already locked, run the same key tap for the
    // duration of the dim so every key - including system keys like F3/F4/F5
    // that the OS would otherwise grab - dismisses the overlay, exactly as it
    // does while locked. The tap is torn down when the overlay hides.
    func turnOffScreen() {
        if !isLocked && !blocker.isRunning {
            blockerStartedForDim = blocker.start(
                onUnlockCombo: { [weak self] in self?.dimmer.hide() },
                onKeyActivity: { [weak self] in self?.dimmer.hide() },
                remapCapsLock: false
            )
        }
        dimmer.onHide = { [weak self] in
            guard let self, self.blockerStartedForDim else { return }
            self.blocker.stop()
            self.blockerStartedForDim = false
        }
        // Grow the black iris from the cursor (the button that was clicked).
        dimmer.show(from: NSEvent.mouseLocation)
    }
}
