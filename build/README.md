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
- Godot GDScript tests: 340/340 PASS.
- Python sim tests: 12/12 PASS.
- Godot GUI runtime capture script generated screenshots for menu/meta/combat.
- APK verified with `aapt dump badging` (package/version/label OK).

## Limitations
- No emulator/device was attached in this environment (`adb devices` empty), so APK was not executed on-device here.
- No manual human playtest on exported Windows binary was recorded here.
