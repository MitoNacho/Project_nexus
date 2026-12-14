# Build artifacts - Project Nexus Level 1

## Contents
- `windows/ProjectNexus.exe` - Windows Desktop export (Godot 4.3.stable, release preset, embedded PCK).
- `android/ProjectNexus-debug.apk` - Android debug APK (signed with local debug keystore).

## Windows (run)
1. On Windows x64, double-click `build/windows/ProjectNexus.exe`.
2. Main menu should load; start a match from "Jugar".
3. If SmartScreen warns (unsigned local build), choose "More info" / run anyway only if you trust this local artifact.

## Android (install)
Prerequisite: Android device with USB debugging enabled, or an emulator.
1. Install: `adb install -r build/android/ProjectNexus-debug.apk`
2. Launch package: `com.projectnexus.level1`.

## Validation performed
- Godot GDScript tests: 480/480 PASS.
- Python sim tests: 12/12 PASS.
- Godot UI flow checks: 17/17 PASS.
- Responsive layout audit: 0 issues at 720×1280, 874×1280, and 1080×1280 logical viewports, with populated combat boards.
- Screenshot QA: 19/19 PASS, including native 720×1280 portrait captures.
- Windows executable headless smoke launch: exit code 0.

The Windows executable was regenerated from the Phase 13.9 (cinematic depth)
source, including the deployment-travel animation. The Android APK is the older
Phase 11 build and does not include the Phase 13–15.3 visual work; it was not
rebuilt because no JDK is installed in this environment.

## Limitations
- No emulator/device was attached in this environment (`adb devices` empty), so APK was not executed on-device here.
- The Android APK could not be regenerated: Godot's Android export requires a JDK and none is installed/configured here.
- No manual human playtest on exported Windows binary was recorded here.
