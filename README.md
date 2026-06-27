# KeyWipe

Locks the keyboard so you can wipe it down without typing, beeping, or triggering anything. macOS app, SwiftUI, Apple Silicon.

## What it does

- **Lock keyboard** — swallows every key: letters, numbers, modifiers, Caps Lock, F-row, media keys, power-key press. Nothing reaches the system, no beeps.
- **Turn off screen** — blacks out every display for wiping. Not real display sleep, so it does not lock the Mac and the keyboard stays locked. Any mouse move, click, or key dismisses it.
- **Auto-unlock safety net** — unlocks on screen lock, sleep, or fast-user-switch, so the keyboard is never blocked at the login window.

## Unlocking

- Hold the on-screen **Hold to unlock** button (1.5s), or
- Press **Esc + Backspace** together.

## How it works

- `KeyboardBlocker` installs a `CGEventTap` on the session tap and returns `nil` for every key event to suppress it. The same tap detects the Esc + Backspace combo and reports key activity so the screen overlay can dismiss.
- Caps Lock toggles below the event tap, so it is remapped to no-op via `hidutil` while locked and restored on unlock.
- `ScreenDimmer` covers each display with a black window at the shielding window level. Keyboard dismissal is owned by the event tap; mouse dismissal by `NSEvent` monitors.
- `PressCatcher` is an AppKit `NSView` behind the buttons. SwiftUI buttons are backed by gesture recognizers, so a trackpad pinch can register as a click; using real `mouseDown` / `mouseUp` avoids that.

## Permissions

Requires **Input Monitoring** and **Accessibility** (System Settings → Privacy & Security). The app cannot run without a sandbox, since the event tap needs system-wide key access. Grant both, then relaunch.

## What cannot be blocked

Touch ID / power button is handled in the Secure Enclave / SMC firmware, below any software, so it cannot be intercepted. The power-key *press* is swallowed as a side effect, but a real Touch ID read is not.

## Build

```sh
xcodebuild -project KeyWipe.xcodeproj -scheme KeyWipe -configuration Debug -destination 'platform=macOS' build
```

Or open `KeyWipe.xcodeproj` in Xcode and run.

Requires macOS 26, Xcode with the macOS 26 SDK, Swift 6.
