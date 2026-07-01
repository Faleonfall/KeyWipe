# KeyWipe ⌨︎

A macOS app that locks the keyboard so you can wipe it down without typing,
beeping, or triggering anything. Blocks every key system-wide, blacks out the
screen for cleaning, and unlocks itself if the Mac ever sleeps or locks.

---

## 🧭 Features

* Lock the keyboard: every key is swallowed, letters, modifiers, Caps Lock, F-row, media, power-key press
* Turn off the screen: a black iris grows from the cursor to cover every display for wiping
* Hold-to-unlock button, or press Esc + Backspace together
* Auto-unlock on screen lock, sleep, or fast-user-switch, so the keyboard is never blocked at the login window
* Opens centered, hidden titlebar with custom double-click to zoom
* Rainbow easter egg after ten taps on the keyboard glyph

---

## 🛠️ Tech Stack

* **Language:** Swift 6
* **UI:** SwiftUI + AppKit
* **Platform:** macOS 26+
* **Blocking:** CGEventTap on the session tap
* **Architecture:** MV with a thin services layer
* **Dependencies:** none

---

## 🚀 Setup

```bash
git config core.hooksPath .githooks   # enable swift-format pre-commit hook
open KeyWipe.xcodeproj
```

Build and run from Xcode, or use the CLI helper:

```bash
scripts/xc.sh build   # build the app for macOS
scripts/xc.sh which   # print the resolved paths
```

KeyWipe needs **Input Monitoring** and **Accessibility** (System Settings ->
Privacy & Security) and runs without a sandbox, since the event tap needs
system-wide key access. Grant both, then relaunch.

---

## 📦 About

The keyboard is locked with a `CGEventTap` that returns `nil` for every key
event, so nothing reaches the system and there are no beeps. Caps Lock toggles
below the tap, so it is remapped to no-op via `hidutil` while locked and
restored on unlock. State lives in a small `LockController`, and the mechanics
(`KeyboardBlocker`, `ScreenDimmer`, `PermissionManager`) sit in a thin services
layer. Touch ID / power is handled in firmware below any software, so it cannot
be intercepted.
