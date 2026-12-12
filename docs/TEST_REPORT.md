# Test Report — Project Nexus

## Phase 13 validation — 2026-12-13

Godot was run with isolated `APPDATA` and `LOCALAPPDATA` directories under the
workspace so its `user://` saves and logs stayed inside the writable project
area. The GDScript runner intentionally exercises corrupted-save recovery; the
JSON parse messages from those cases are expected and those assertions passed.

| Check | Result | Evidence |
|---|---|---|
| GDScript full regression | **PASS — 394 passed, 0 failed** | `game/tests/run_tests.gd` |
| Python simulation suite | **PASS — 12 passed, 0 failed** | `python -m tools.run_sim_tests` |
| UI interaction flow | **PASS — 17 passed, 0 failed** | `game/tools_ui_flow_check.gd`; collection, deck creation, autocomplete/save/select/delete, enlarged view, and tabs |
| Responsive/touch layout | **PASS — 0 issues** | `game/tools_layout_audit.gd`; 720×1280, 874×1280, 1080×1280 logical viewports |
| Runtime screenshot QA | **PASS — 13 captures, 0 failures** | `python -m tools.verify_screenshots`; images are 720×1055 from the runtime window |
| Diff whitespace validation | **PASS** | `git diff --check` |

The runtime screenshot set covers the main menu, collection and preview, deck
builder, missions, pack store and reveal, combat start, deployed units,
targeting, effect resolution, enlarged card, and victory. The victory capture
uses the game engine's normal win check. Files are in `tools/screenshots/` and
the image-check summary is `tools/reports/phase13_screenshots.json`.

### Regression and safety scope

- The existing full suite exercises combat rules, all six effects, AI, card
  validation/catalogue, collection/decks, pack probabilities/rewards, and save
  recovery. All cases passed after Phase 13.
- The new presentation tests verify all 50 card art paths, rarity rendering,
  shared button styles, and that disabled effects create no decorative nodes.
- The engine, card definitions, AI, and economy configuration were not changed
  for Phase 13. Only the UI, settings, card database art lookup, pack UI, and
  presentation tests were touched.
- Layout and runtime capture checks do not replace human playtesting on a
  physical Android device. No device or emulator was available.

## Previous Level 1 checks

Before Phase 13, the baseline was 340/340 GDScript tests and 12/12 Python
simulation tests. The project recorded Windows and Android debug exports in
Phase 11. The Windows build was refreshed with the Phase 13 content below; the
Android artifact was not rebuilt. No application was published or deployed.

## Windows visual build refresh — 2026-12-13

- Command: `Godot_v4.3-stable_win64_console.exe --headless --path game --export-release "Windows Desktop" build/windows/ProjectNexus.exe`
- Result: **PASS — Windows Desktop export completed**.
- Artifact: `build/windows/ProjectNexus.exe` (92,091,632 bytes; generated 2026-12-13).
- This export includes the Phase 13 scenes, scripts, fonts, and images. The
  Android artifact was not rebuilt in this refresh.
