import CoreGraphics
import Foundation

// Installs a CGEventTap that swallows every key while active, so the keyboard
// can be cleaned without typing or system beeps. Escape + Backspace held
// together unlocks.
@MainActor
final class KeyboardBlocker {

    private var tap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var capsRemapped = false

    // Escape (53) + Backspace/Delete (51) held together unlock.
    private static let escKey: Int64 = 53
    private static let backspaceKey: Int64 = 51

    var isRunning: Bool { tap != nil }

    // Installs the tap. Returns false if it could not be created, which in
    // practice means Accessibility is not granted.
    // onUnlockCombo fires on the main thread when Esc + Backspace are held.
    // onKeyActivity fires on the main thread for any swallowed key, so callers
    // can react (e.g. dismiss the screen dimmer) even though keys are blocked.
    @discardableResult
    func start(
        onUnlockCombo: @escaping () -> Void,
        onKeyActivity: @escaping () -> Void,
        remapCapsLock: Bool = true
    ) -> Bool {
        guard tap == nil else { return true }

        KeyboardBlocker.onUnlockCombo = onUnlockCombo
        KeyboardBlocker.onKeyActivity = onKeyActivity
        KeyboardBlocker.heldComboKeys.removeAll()

        // keyDown/keyUp cover normal keys; flagsChanged covers Caps Lock and
        // other modifiers; systemDefined (14) covers media / F-row keys.
        let systemDefined: UInt32 = 14
        let mask =
            (1 << CGEventType.keyDown.rawValue)
            | (1 << CGEventType.keyUp.rawValue)
            | (1 << CGEventType.flagsChanged.rawValue)
            | (1 << systemDefined)

        // The callback is a C function pointer: it cannot capture state, so
        // it runs nonisolated and only touches static state.
        let callback: CGEventTapCallBack = { _, type, event, _ in
            let code = event.getIntegerValueField(.keyboardEventKeycode)

            if type == .keyDown {
                if code == KeyboardBlocker.escKey || code == KeyboardBlocker.backspaceKey {
                    KeyboardBlocker.heldComboKeys.insert(code)
                    if KeyboardBlocker.heldComboKeys.contains(KeyboardBlocker.escKey),
                        KeyboardBlocker.heldComboKeys.contains(KeyboardBlocker.backspaceKey)
                    {
                        let handler = KeyboardBlocker.onUnlockCombo
                        DispatchQueue.main.async { handler?() }
                    }
                }
                let activity = KeyboardBlocker.onKeyActivity
                DispatchQueue.main.async { activity?() }
                return nil  // swallow every key while locked (no beeps)
            } else if type == .keyUp {
                KeyboardBlocker.heldComboKeys.remove(code)
                return nil
            } else if type == .flagsChanged || type.rawValue == 14 {
                let activity = KeyboardBlocker.onKeyActivity
                DispatchQueue.main.async { activity?() }
                return nil  // Caps Lock, other modifiers, media / F keys
            } else if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                KeyboardBlocker.reenableActiveTap()
            }
            return Unmanaged.passUnretained(event)
        }

        guard
            let tap = CGEvent.tapCreate(
                tap: .cgSessionEventTap,
                place: .headInsertEventTap,
                options: .defaultTap,
                eventsOfInterest: CGEventMask(mask),
                callback: callback,
                userInfo: nil
            )
        else {
            return false
        }

        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)

        self.tap = tap
        self.runLoopSource = source
        KeyboardBlocker.activeTap = tap
        if remapCapsLock {
            // Tap cannot suppress Caps Lock; remap it. (Skipped for dim-only
            // use so a Caps Lock press still emits an event that dismisses.)
            setCapsLockDisabled(true)
            capsRemapped = true
        }
        return true
    }

    // Caps Lock toggles below the session event tap, so swallow it by
    // remapping the key to no-op via hidutil while locked, then restore.
    private func setCapsLockDisabled(_ disabled: Bool) {
        let mapping =
            disabled
            ? #"{"UserKeyMapping":[{"HIDKeyboardModifierMappingSrc":0x700000039,"HIDKeyboardModifierMappingDst":0x0}]}"#
            : #"{"UserKeyMapping":[]}"#
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/hidutil")
        process.arguments = ["property", "--set", mapping]
        try? process.run()
    }

    func stop() {
        if capsRemapped {
            setCapsLockDisabled(false)  // restore Caps Lock
            capsRemapped = false
        }
        if let tap {
            CGEvent.tapEnable(tap: tap, enable: false)
        }
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        }
        tap = nil
        runLoopSource = nil
        KeyboardBlocker.activeTap = nil
        KeyboardBlocker.onUnlockCombo = nil
        KeyboardBlocker.onKeyActivity = nil
        KeyboardBlocker.heldComboKeys.removeAll()
    }

    // MARK: - Tap re-enable on system disable
    nonisolated(unsafe) private static var activeTap: CFMachPort?

    nonisolated private static func reenableActiveTap() {
        if let tap = activeTap {
            CGEvent.tapEnable(tap: tap, enable: true)
        }
    }

    // MARK: - Unlock combo state (touched only from the tap callback / main)
    nonisolated(unsafe) private static var onUnlockCombo: (() -> Void)?
    nonisolated(unsafe) private static var onKeyActivity: (() -> Void)?
    nonisolated(unsafe) private static var heldComboKeys: Set<Int64> = []
}
