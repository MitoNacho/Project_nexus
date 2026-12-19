# Test Report — Project Nexus

## Web HTML5/WebAssembly export — 2026-12-19

Validation labels used in this section:

- **VALIDADO EN WINDOWS:** export generation and Godot headless checks executed on Windows.
- **NAVEGADOR ESCRITORIO:** served over local HTTP and exercised in headless Chrome with WebGL 2.0.
- **SAFARI IOS:** not executed; no Safari/iOS environment was available.
- **PENDIENTE DE PRUEBA EN IPHONE:** requires a physical iPhone or equivalent Safari iOS setup.

| Check | Result | Evidence |
|---|---|---|
| Release export | **PASS — VALIDADO EN WINDOWS** | `Godot_v4.3-stable_win64_console.exe --headless --path game --export-release "Web" build/web/index.html`; exit code 0. |
| Artifact set | **PASS — VALIDADO EN WINDOWS** | `build/web/index.html` (7,855 B), `index.js` (331,495 B), `index.wasm` (35,376,909 B), `index.pck` (26,034,448 B), `index.png`, `index.icon.png`, `index.apple-touch-icon.png`, `index.audio.worklet.js`. |
| Generated HTML integrity | **PASS — VALIDADO EN WINDOWS** | 0 `$GODOT_*` placeholders, 0 `C:\` / `C:/` paths, relative asset names only, `GODOT_THREADS_ENABLED = false`, `ensureCrossOriginIsolationHeaders:false`, no service worker. |
| Local HTTP serving | **PASS — NAVEGADOR ESCRITORIO** | `python -m http.server 8765 --bind 127.0.0.1 --directory build/web`; all HEAD/GET requests returned 200. `index.wasm` served as `application/wasm`, `index.js` as `application/javascript`, `index.pck` as `application/octet-stream`. |
| Engine startup | **PASS — NAVEGADOR ESCRITORIO** | Chrome headless with SwiftShader/WebGL 2.0 and CDP inspection: loading overlay removed, `status-notice` empty, canvas present, only Godot/WebGL informational console logs. |
| Rotation notice | **PASS — NAVEGADOR ESCRITORIO** | CDP viewport override: 844x390 landscape → overlay hidden; 390x844 portrait → overlay visible with `is-visible`. Safari physical rotation remains **PENDIENTE DE PRUEBA EN IPHONE**. |
| Touch/mouse deduplication probe | **PASS — 6 passed, 0 failed — VALIDADO EN WINDOWS** | Temporal headless probe over `CardView`, `UnitView`, and `CommanderPanel`: touch+synthesized mouse produces one press, mouse-only still produces one press. Probe deleted before the final export. |
| Full GDScript suite | **FAIL — 1034 passed, 1 failed, baseline unchanged** | `game/tests/run_tests.gd`; the failure is the pre-existing `catalog choices use larger touch rows` assertion in `phase15_portrait_layout`. The pre-existing `remove_unit` / JSON parse diagnostics remain documented below and are not assertion failures. |
| UI interaction flow | **PASS — 17 passed, 0 failed** | `game/tools_ui_flow_check.gd`. |
| Responsive layout audit | **FAIL — 9 `[SMALL]` findings, baseline unchanged** | `game/tools_layout_audit.gd`; collection `CheckButton` at 338x44 versus the 48 px target. No overflow or collapse. |
| Safari iOS runtime | **PENDIENTE DE PRUEBA EN IPHONE** | No Mac, Xcode, iPhone, or Safari iOS available. IndexedDB persistence, touch deduplication on a real screen, audio autoplay, safe areas with Safari chrome, and physical rotation were not exercised. |

The export uses the no-threads Web template, so it does not require
`SharedArrayBuffer`, COOP, or COEP headers. The custom shell in
`game/web_shell.html` is the source of the generated `build/web/index.html`;
editing the generated file directly would be overwritten by a new export.
No Windows or Android preset was changed, and no gameplay, card, AI, economy,
or progression rule was changed. No commit, deployment, or publication was made.

## Android configuration audit — 2026-12-19

Targeted configuration validation passed using Godot 4.3 stable headless:
`project_config` confirmed `display/window/handheld/orientation=0`, existence of
an Android export preset, and `screen/orientation=0` in that preset. The project
kept the 720×1280 logical canvas and `canvas_items` + `expand` stretch.

A fresh Android debug APK was produced with:
`Godot_v4.3-stable_win64_console.exe --headless --path game --export-debug "Android" ../build/android/ProjectNexus.apk`.
The export completed and signed the APK successfully. The artifact is
`build/android/ProjectNexus.apk` (50,431,222 bytes). `aapt2 dump badging`
reported package `com.projectnexus.level1`, versionCode 1/versionName 0.1.0,
native code `arm64-v8a`, landscape implied feature, and support for small,
normal, large and xlarge screens. `aapt2 dump xmltree` reported
`android:screenOrientation=0` for the launch activity `com.godot.game.GodotApp`.

The full `game/tests/run_tests.gd` suite executed twice after the configuration
change and both runs reported 1034 passed and 1 failed. The single failure is
the mobile deck-catalog touch-row assertion ("catalog choices use larger touch
rows") in `phase15_portrait_layout`; it is unrelated to the Android export
configuration and remains unresolved. The previous section in this document
also recorded 1034 passed, 1 failed, so this is not a regression introduced by
the orientation setting.

The responsive-layout audit (`game/tools_layout_audit.gd`) was executed at the
default sizes, including landscape-derived logical viewports. It reported 9
`[SMALL]` issues, all on an `@CheckButton@105` control in the collection screen
(338×44 at a 48 px target); no overflow or collapse was reported. This is also
unrelated to the Android export configuration and remained out of scope for
this audit.

No Android device or emulator was connected (`adb devices -l` listed none), so
installation, launch, touch input and actual landscape rendering on a phone or
emulator remain unverified.

| Check | Result | Evidence |
|---|---|---|
| GDScript full regression | **FAIL — 1034 passed, 1 failed on both executions** | `game/tests/run_tests.gd`; deck-catalog touch-row assertion |
| Responsive/touch layout | **FAIL — 9 `[SMALL]` findings** | `game/tools_layout_audit.gd`; collection `CheckButton` height 44 px vs 48 px target |

## Visualización ampliada de cartas consultadas — 2026-12-18

| Check | Result | Evidence |
|---|---|---|
| Full GDScript regression | **1034 passed, 1 failed** | `game/tests/run_tests.gd`; previously 1014 passed, 1 failed |
| Vanguard Scout presentation | **PASS** | Decision panel creates one independent enlarged `CardView` from `pending_choice.card`; asserts art, name, cost, attack, health and rules text |
| Scout Drone presentation | **PASS** | Private payload stays hidden until confirmation; one enlarged `CardView` then renders the exact revealed card; close button removes the overlay |
| Decision and reveal behavior | **PASS** | Both scout options still mutate the deck correctly, clear `pending_choice`, consume the reveal once and leave the match running |
| Shared component regressions | **PASS** | Hand/board card layout, UI smoke, presentation, portrait and landscape suites remain green in the full run |
| Manual GUI verification | **NOT RUN** | Only headless assertions; no visual playtest was performed |
| Diff whitespace validation | **FAIL — pre-existing** | `git diff --check` still reports the unrelated blank line at EOF in `game/scripts/core/board_manager.gd:176` |

No new artwork was generated. Both panels instantiate the existing `CardView` scene from the real card dictionary and scale it independently; the engine, private-reveal flow and card data are unchanged.

## Corrección de ocho incidencias de cartas nuevas — 2026-12-18

| Check | Result | Evidence |
|---|---|---|
| Full GDScript regression | **1014 passed, 1 failed** | `game/tests/run_tests.gd`; baseline anterior 925 passed, 1 failed |
| New engine regression suite | **PASS** | `new_card_corrections`: Larva/token, Fusilero de Asalto, Máquina de Guerra, Cría del Enjambre, Drone Explorador y Drone de Combate |
| New UI regression suite | **PASS** | `new_card_ui_corrections`: panel de decisión, Vanguard Scout, fusión, vista de aura y revelado privado |
| Regression checks | **PASS** | Combate, invocaciones, decisiones, efectos e IA incluidos en la suite completa |
| Manual GUI verification | **NOT RUN** | Solo se ejecutaron pruebas headless; no se afirma playtest gráfico |
| Diff whitespace validation | **FAIL — pre-existing** | `git diff --check` reports one new blank line at EOF in `game/scripts/core/board_manager.gd:176`, introduced outside this task; no whitespace issues in the files changed here |

El único fallo de la suite completa es el conocido `handheld orientation is locked to landscape (expected=0 actual=1)`, ya presente antes de esta tarea. Los mensajes `Invalid call ... remove_unit` y `Parse JSON failed` también son preexistentes: provienen de un test que invoca un método inexistente y de pruebas negativas de JSON, respectivamente. Ninguno fue introducido por esta corrección ni cuenta como fallo de aserción.

## Battlefield card art consistency — 2026-12-16

| Check | Result | Evidence |
|---|---|---|
| Full GDScript regression | **PASS — 835 passed, 0 failed** | `game/tests/run_tests.gd`; new `battlefield_art_consistency` suite compares the actual `CardView` and `UnitView` art textures, checks summon field preservation, explicit `art_path`, and legacy `card_id` fallback |
| Python simulation suite | **PASS — 12 passed, 0 failed** | `python -m tools.run_sim_tests` |
| UI interaction flow | **PASS — 17 passed, 0 failed** | `game/tools_ui_flow_check.gd` |
| Responsive/touch layout | **PASS — 0 issues** | `game/tools_layout_audit.gd`; nine viewport sizes |
| Baseline screenshot QA | **PASS — 19 shots, 0 failures** | `python -m tools.verify_screenshots` |
| Landscape screenshot QA | **PASS — 36 shots, 0 failures** | `python -m tools.verify_landscape_screenshots` |
| Diff whitespace validation | **PASS** | `git diff --check` |

The defect was caused by `summon_unit` storing only a partial battlefield
snapshot: the hand used the catalog card ID for art, while the deployed view
and inspection overlay received a unit record without `id`, `type`, `rarity`, or
`art_path`, so they fell back to a faction/type image. The fix keeps those
fields on the unit and lets the art resolver accept legacy `card_id` records.
No gameplay rule or card data changed.

## Android landscape and combat board fit — 2026-12-16

| Check | Result | Evidence |
|---|---|---|
| Full GDScript regression | **PASS — 817 passed, 0 failed** | `game/tests/run_tests.gd`; new `phase15_2_landscape` suite covers four physical resolutions, deployed unit/label containment, hand bounds, 48 px controls, and menu/hub screens |
| Python simulation suite | **PASS — 12 passed, 0 failed** | `python -m tools.run_sim_tests` |
| UI interaction flow | **PASS — 17 passed, 0 failed** | `game/tools_ui_flow_check.gd` |
| Responsive/touch layout | **PASS — 0 issues** | `game/tools_layout_audit.gd`; 720×1280, 874×1280, 1080×1280, 1280×720, 1920×1080, 2340×1080, 2400×1080, plus expanded logical 2276×1280 and 2844×1280; 48 px interactive floor |
| Orientation configuration | **PASS** | `project.godot` handheld orientation `0` and Android preset `screen/orientation=0` asserted in the config suite |
| Android export + manifest | **PASS** | Fresh debug APK exported from Godot 4.3 (43,987,782 bytes); `aapt dump xmltree` reports `android:screenOrientation=0x0` (landscape) |
| Runtime landscape captures | **PASS — 84 frames generated, 36 required checks passed** | `tools_capture_screenshots.gd -- --phase15-landscape <size>` at 1280×720, 1920×1080, 2340×1080, 2400×1080; `python -m tools.verify_landscape_screenshots`; min pairwise frame diffs 5.20 / 5.04 / 4.87 / 2.34 |
| Baseline screenshot QA | **PASS — 19 shots, 0 failures** | `python -m tools.verify_screenshots`; Phase 15.1 portrait captures remain valid |
| Diff whitespace validation | **PASS** | `git diff --check` |

The landscape captures are rendered by Godot itself from the real scenes in an
offscreen `SubViewport`. A host window cannot be forced to 2340×1080 here, and
the headless dummy renderer cannot read a framebuffer, so the tool renders the
expanded logical viewport (`canvas_items` + `expand`) and resizes the completed
frame to the exact requested physical size. This is not a physical phone test.
No device or emulator was attached; the manifest and layout checks establish
configuration and geometry, not on-device rotation behavior.

The Android export used the real `APPDATA`/`LOCALAPPDATA` values so Godot could
find the installed export templates and Android SDK. GDScript tests, UI flow,
layout audit, and captures used isolated application-data directories under the
workspace. The APK was written to the temporary directory and was neither
committed nor published. Windows behavior and the existing Windows artifact
were unchanged.

## Interfaz de combate orbital y texto de cartas — 2026-12-16

| Check | Result | Evidence |
|---|---|---|
| Full GDScript regression | **PASS — 660 passed, 0 failed** | `game/tests/run_tests.gd`; all 50 card descriptions audited, fixed card footprint, no clipping flags, hand bounds on portrait/desktop |
| UI interaction flow | **PASS — 17 passed, 0 failed** | `game/tools_ui_flow_check.gd` |
| Responsive/touch layout | **PASS — 0 issues** | `game/tools_layout_audit.gd`; 720×1280, 874×1280, 1080×1280 |
| Python simulation suite | **PASS — 12 passed, 0 failed** | `C:\Python314\python.exe -m tools.run_sim_tests` |
| Runtime combat capture | **PASS** | Godot desktop 1600×900 and portrait 720×1280; start, full hand, deployed units, target/attack/effect, enemy turn, victory and defeat |
| Screenshot regression checks | **PASS — 19 baseline checks** | `python -m tools.verify_screenshots`; new combat captures visually reviewed |

The reference image was not loaded at runtime. The battlefield uses the original
`game/assets/backgrounds/arena_orbit.svg`; gameplay state still comes from the
existing combat engine. No physical Android device was available.

## Geometría de carta y editor de mazos — 2026-12-15

| Check | Result | Evidence |
|---|---|---|
| Full GDScript regression | **PASS — 501 passed, 0 failed** | `game/tests/run_tests.gd`; fixed card footprint, text/art tradeoff, title fit and deck layout |
| UI interaction flow | **PASS — 17 passed, 0 failed** | `game/tools_ui_flow_check.gd` |
| Responsive/touch layout | **PASS — 0 issues** | `game/tools_layout_audit.gd`; 720×1280, 874×1280, 1080×1280 |
| Python simulation suite | **PASS — 12 passed, 0 failed** | `C:\Python314\python.exe -m tools.run_sim_tests` |
| Screenshot QA | **PASS — 19 captures, 0 failures** | `python -m tools.verify_screenshots` |
| Updated visual references | **PASS** | `tools/screenshots/card_template_showcase.png` and `card_template_integrated_deck_builder.png` visually reviewed |

No gameplay rules or card catalogue entries changed. A fresh Windows build at
`build/windows/ProjectNexus-preview.exe` passed the headless launch smoke test.
Godot failed to replace the existing `ProjectNexus.exe` because it could not
rename its temporary export. Existing local commander work remains uncommitted.



## Master card template refresh — 2026-12-15

| Check | Result | Evidence |
|---|---|---|
| Python simulation suite | **PASS — 12 passed, 0 failed** | `C:\Python314\python.exe -m tools.run_sim_tests` |
| Diff whitespace validation | **PASS** | `git diff --check` |
| Full GDScript regression | **PASS — 492 passed, 0 failed** | `game/tests/run_tests.gd`; includes the three card fixtures |
| UI interaction flow | **PASS — 17 passed, 0 failed** | `game/tools_ui_flow_check.gd` |
| Responsive/touch layout | **PASS — 0 issues** | `game/tools_layout_audit.gd`; 720×1280, 874×1280, 1080×1280 |
| Existing screenshot QA | **PASS — 19 captures, 0 failures** | `python -m tools.verify_screenshots` |
| New showcase/integration captures | **PASS — 20 PNGs generated; representative screens visually reviewed** | `tools/screenshots/card_template*.png` and `card_template_integrated_*.png` |
| Windows release export + smoke | **PASS** | `build/windows/ProjectNexus.exe`; Godot `--headless --path build/windows --quit-after 30` |

The showcase assertions check three isolated card variants, their art resources,
keyword heading, and unit-stat visibility. The playable catalogue remains at 50
cards. Python simulations passed 12/12; `git diff --check` passed. The new
capture run also generated collection, deck builder, pack, and combat views
without overwriting the existing Phase 13 screenshot set.

## Cinematic depth pass (Phase 13 follow-up) — 2026-12-14

| Check | Result | Evidence |
|---|---|---|
| Full GDScript regression | **PASS — 480 passed, 0 failed** | `game/tests/run_tests.gd`; adds `phase13_visual_depth` checks |
| Python simulation suite | **PASS — 12 passed, 0 failed** | `python -m tools.run_sim_tests` (Python 3.14.5) |
| UI interaction flow | **PASS — 17 passed, 0 failed** | `game/tools_ui_flow_check.gd` |
| Responsive/touch layout | **PASS — 0 issues** | `game/tools_layout_audit.gd`; 720×1280, 874×1280, 1080×1280 |
| Runtime screenshot QA | **PASS — 19 captures, 0 failures** | `python -m tools.verify_screenshots`; adds hand, commander and attack captures |
| Diff whitespace validation | **PASS** | `git diff --check` |
| Windows release export + smoke | **PASS** | `build/windows/ProjectNexus.exe` (92,134,336 bytes); `--headless --quit-after 30` launch printed the engine banner and exited with code 0 and no script or parse errors |

New regression checks cover the decorative scripts (`BoardBackdrop`,
`DeployField`, `Sfx`), the silent no-op behaviour of every documented audio
cue, faction configuration and motion toggles, dominant-faction derivation when
a deck starts with neutral cards, commander damage/heal/shield feedback, and
the complete unit-deployment path (a travelling card is launched, the resolved
unit lands on the board, and the action lock is released) without touching
combat rules.

Pixel analysis of the regenerated captures confirmed the expected faction
palette in the commander bands (XENOS green on the enemy strip, UNE blue on
the player strip), and the derived hand/commander strips meet their own size
and detail floors. The deployment fields themselves are covered by the
scene-tree checks (both fields exist and adopt the correct faction); their
colour wash is intentionally subtle over the generated backdrop. Screenshot QA
adds explicit size floors for the derived strips while keeping full-frame
checks for every screen.

## Combat turn and restart safety — 2026-12-14

| Check | Result | Evidence |
|---|---|---|
| Full GDScript regression | **PASS — 439 passed, 0 failed** | `game/tests/run_tests.gd`; adds end-turn and restart-confirmation checks |
| Python simulation suite | **PASS — 12 passed, 0 failed** | `python -m tools.run_sim_tests` |
| UI interaction flow | **PASS — 17 passed, 0 failed** | `game/tools_ui_flow_check.gd` |
| Responsive/touch layout | **PASS — 0 issues** | `game/tools_layout_audit.gd`; 720×1280, 874×1280, 1080×1280 |
| Restart overlay fit | **PASS** | Runtime capture at 720×1280: panel 460×221 centered (y 529–750), dim backdrop, red border and both buttons render |
| Diff whitespace validation | **PASS** | `git diff --check` |

FIN DE TURNO is now disabled only when the match has ended. The handler still
rejects presses during the enemy turn or an in-flight action and reports why in
the status line. REINICIAR asks for confirmation before discarding progress;
REVANCHA after the end banner keeps its direct behavior.

The Windows release was re-exported from this source
(`build/windows/ProjectNexus.exe`, 92,105,824 bytes) and its headless smoke
launch exited with code 0. The Android APK was not rebuilt.

## Angular card frame restyle — 2026-12-13

| Check | Result | Evidence |
|---|---|---|
| Full GDScript regression | **PASS — 432 passed, 0 failed** | `game/tests/run_tests.gd`; adds frame geometry and angular-badge assertions |
| Python simulation suite | **PASS — 12 passed, 0 failed** | `python -m tools.run_sim_tests` |
| UI interaction flow | **PASS — 17 passed, 0 failed** | `game/tools_ui_flow_check.gd` |
| Responsive/touch layout | **PASS — 0 issues** | `game/tools_layout_audit.gd`; 720×1280, 874×1280, 1080×1280 |
| Runtime screenshot QA | **PASS — 16 captures, 0 failures** | `python -m tools.verify_screenshots`; desktop and native portrait captures regenerated |
| Diff whitespace validation | **PASS** | `git diff --check` |

The card panel keeps its faction-dark plate, rarity border, and shadow, while
`_draw()` adds a chamfered inner faction frame, header band, art-window frame,
footer notch, and chamfer-aligned corner brackets. Badges use the skewed
`UITheme.angular_style()` plate. Sizes and layout structure were not changed.

Rendered pixels were checked on a dedicated preview capture: the outer border
of common, rare, epic, and legendary cards matches the `RARITY_COLORS` tokens
(#a9b4c6, #4a8dff, #b05cff, #ffcf5c), and the inner faction line renders about
4 px inside the edge. The Windows release was re-exported from this source
(`build/windows/ProjectNexus.exe`, 92,102,736 bytes) and its headless smoke
launch exited with code 0. The Android APK was not rebuilt.

## Editor import hotfix — 2026-12-13

| Check | Result | Evidence |
|---|---|---|
| Full GDScript regression | **PASS — 419 passed, 0 failed** | `game/tests/run_tests.gd`; adds a project-config suite |
| `project.godot` version parse | **PASS** | `ConfigFile.load("res://project.godot")` returns `config_version=5`; the `4.3` feature is present |
| Python simulation suite | **PASS — 12 passed, 0 failed** | `python -m tools.run_sim_tests` |
| UI interaction flow | **PASS — 17 passed, 0 failed** | `game/tools_ui_flow_check.gd` |
| Responsive/touch layout | **PASS — 0 issues** | `game/tools_layout_audit.gd` after the header change |
| Diff whitespace validation | **PASS** | `git diff --check` |

`project.godot` started with a `#` comment. Godot's `ConfigFile` parser uses
`;` for comments, so the global `config_version=5` key was silently ignored and
the project manager offered to convert a project that was already Godot 4.3.
The header now uses `;`, and a regression test asserts the version and feature
are readable. No gameplay or export settings changed.

## Phase 15.1 validation — 2026-12-13

| Check | Result | Evidence |
|---|---|---|
| GDScript full regression | **PASS — 416 passed, 0 failed** | `game/tests/run_tests.gd`; new portrait suite checks grid scroll height, populated battleboards, reachable log/settings, and hand dimensions |
| Python simulation suite | **PASS — 12 passed, 0 failed** | `python -m tools.run_sim_tests` |
| UI interaction flow | **PASS — 17 passed, 0 failed** | `game/tools_ui_flow_check.gd` |
| Responsive/touch layout | **PASS — 0 issues** | `game/tools_layout_audit.gd`; combat audited with both boards populated, collection grid scroll height checked, at 720×1280, 874×1280, 1080×1280 |
| Runtime screenshot QA | **PASS — 16 captures, 0 failures** | `python -m tools.verify_screenshots`; adds three native 720×1280 portrait captures with a portrait-aspect assertion |
| Diff whitespace validation | **PASS** | `git diff --check` |

Phase 15.1 fixes two layout regressions found in the Phase 15 review without
reducing the enlarged card, unit, or font sizes: the portrait collection grid
scroll no longer collapses to 0 px, and populated combat boards fit the
720×1280 logical viewport after moving REGISTRO/AJUSTES into the hand action
column. The Windows release export was regenerated from this source
(`build/windows/ProjectNexus.exe`, 92,097,888 bytes) and its headless smoke
launch with `--quit-after 3` exited successfully. Android was not rebuilt.

## Phase 15 validation — 2026-12-13

| Check | Result | Evidence |
|---|---|---|
| GDScript full regression | **PASS — 407 passed, 0 failed** | `game/tests/run_tests.gd`; checks collection columns, enlarged battlefield units, and always-visible attack/health stats |
| Python simulation suite | **PASS — 12 passed, 0 failed** | `python -m tools.run_sim_tests` |
| UI interaction flow | **PASS — 17 passed, 0 failed** | `game/tools_ui_flow_check.gd` |
| Responsive/touch layout | **PASS — 0 issues** | `game/tools_layout_audit.gd`; 720×1280, 874×1280, 1080×1280 logical viewports |
| Runtime screenshot QA | **PASS — 13 captures, 0 failures** | `python -m tools.verify_screenshots`; collection and combat captures refreshed |
| Diff whitespace validation | **PASS** | `git diff --check` |

Combat captures show larger hand cards and attack/health badges on board units
without opening an inspection view. Godot's JSON parser emits expected
diagnostics in corrupted-save recovery cases; all recovery assertions pass.
The refreshed Windows release export completed at
`build/windows/ProjectNexus.exe` (92,093,648 bytes); its headless smoke launch
with `--quit-after 3` exited successfully. Android was not rebuilt.

## Phase 14 validation — 2026-12-13

| Check | Result | Evidence |
|---|---|---|
| GDScript full regression | **PASS — 405 passed, 0 failed** | `game/tests/run_tests.gd`; includes brighter battlefield art, enlarged units, pack reveal navigation, and scene transitions |
| Python simulation suite | **PASS — 12 passed, 0 failed** | `python -m tools.run_sim_tests` |
| UI interaction flow | **PASS — 17 passed, 0 failed** | `game/tools_ui_flow_check.gd` |
| Responsive/touch layout | **PASS — 0 issues** | `game/tools_layout_audit.gd`; 720×1280, 874×1280, 1080×1280 logical viewports |
| Runtime screenshot QA | **PASS — 13 captures, 0 failures** | `python -m tools.verify_screenshots`; refreshed captures at 720×1055 |
| Diff whitespace validation | **PASS** | `git diff --check` |

Runtime captures show the enlarged collection and pack reveal, plus brighter
battlefield unit art. Godot's JSON parser emits expected error messages while
the persistence suite intentionally tests corrupted-save recovery; those
recovery assertions pass. No gameplay or economy rules were changed.

The refreshed Windows release export completed successfully at
`build/windows/ProjectNexus.exe` (92,091,808 bytes). A headless smoke launch of
the exported executable with `--quit-after 3` exited with code 0. Android was
not rebuilt.

## Phase 13 validation — 2026-12-13

Godot was run with isolated `APPDATA` and `LOCALAPPDATA` directories under the
workspace so its `user://` saves and logs stayed inside the writable project
area. The GDScript runner intentionally exercises corrupted-save recovery; the
JSON parse messages from those cases are expected and those assertions passed.

| Check | Result | Evidence |
|---|---|---|
| GDScript full regression | **PASS — 398 passed, 0 failed** | `game/tests/run_tests.gd` |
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
- Scene-transition regression navigates menu → collection → menu and verifies
  that the transition cover is removed after each successful scene load.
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
- Artifact: `build/windows/ProjectNexus.exe` (92,086,352 bytes; regenerated 2026-12-13 after the scene-transition fix).
- This export includes the Phase 13 scenes, scripts, fonts, and images. The
  Android artifact was not rebuilt in this refresh.

## Scene navigation fix — 2026-12-13

- Fixed the transition overlay to wait for the next scene to load, fade away,
  and free itself after successful scene changes. Failed changes now also remove
  the overlay and report the Godot error.
- Regression result after the fix: **398/398 GDScript tests passed**,
  including menu → collection → menu and transition-cover cleanup.
- The Windows export was refreshed with this fix; the Android export remains the earlier Phase 11 artifact.
