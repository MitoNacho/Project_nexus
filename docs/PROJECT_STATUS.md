# Project Nexus — Project Status

## Web HTML5/WebAssembly export (2026-12-19)

- **Status:** TESTING (implementation and desktop-browser validation complete; Safari on iPhone not tested)
- Added the `Web` export preset using the no-threads variant and disabled the cross-origin-isolation header workaround; Windows and Android presets were not modified.
- Export target is `build/web/index.html`; the custom shell lives at `game/web_shell.html` because `.gitignore` excludes `export/` and `build/`.
- The shell keeps the logical `720x1280` canvas and `canvas_items` + `expand` behavior, reserves safe areas, and shows a landscape-orientation notice on portrait mobile viewports.
- Touch and mouse input were deduplicated in `CardView`, `UnitView`, `CommanderPanel`, `combat_ui.gd`, and `UIOverlay._scrim()` using an active-pointer source plus a 500 ms post-release suppression window; mouse-only input and long press remain functional. No gameplay rules changed.
- Export completed with exit code 0. Generated HTML has no `$GODOT_*` placeholders, no Windows paths, `GODOT_THREADS_ENABLED=false`, and `ensureCrossOriginIsolationHeaders=false`.
- Local HTTP serving returned 200 for all export files; Chrome headless started the engine without JS errors and toggled the rotation notice correctly on viewport changes.
- Temporary touch-deduplication probe: 6 passed, 0 failed; deleted before final export. `game/tests/run_tests.gd`: 1034 passed, 1 failed (pre-existing catalog touch-row assertion). UI flow: 17 passed, 0 failed. Layout audit: 9 pre-existing `[SMALL]` findings.
- **SAFARI IOS / PENDIENTE DE PRUEBA EN IPHONE:** no Mac, Xcode, iPhone, or Safari iOS was available. IndexedDB persistence, real touch handling, audio autoplay, and physical rotation remain unverified on iPhone.
- No commit, deployment, or publication was created. See `docs/WEB_EXPORT_GUIDE.md` and `docs/WEB_COMPATIBILITY_AUDIT.md`.

## Android configuration audit (2026-12-19)

- **Status:** TESTING (configuration and manifest checks pass; device testing not performed)
- Added the explicit handheld landscape setting to `game/project.godot`; the Android export preset and Windows configuration were otherwise unchanged.
- Regenerated the Android debug APK at `build/android/ProjectNexus.apk`.
- `aapt2` confirms `com.projectnexus.level1`, ARM64 native code and `android:screenOrientation=0`.
- Full GDScript suite: 1034 passed, 1 failed on both executions after the change; the deck-catalog touch-row failure was already recorded in the previous status section.
- Layout audit: 9 pre-existing `[SMALL]` findings on a collection `CheckButton`; no overflow or collapse.
- No connected device or emulator was available, so installation and runtime behavior on Android remain unverified.

## Battlefield card art consistency fix (2026-12-16)

- Fixed the reported card-image mismatch: `BoardManager.summon_unit` kept only a
  partial card snapshot on the battlefield. It now preserves the card `id`,
  `type`, `rarity`, and optional `art_path` in addition to `card_id`, so
  `UnitView` and the enlarged card overlay opened from the battlefield resolve
  the same card-specific artwork as the hand `CardView`.
- `UITheme.art_path_for_card` now falls back to `card_id` when `id` is absent,
  covering older unit snapshots that have only the legacy field.
- Added regression coverage for rendered hand/field texture equality, summon
  data preservation, explicit art overrides, and legacy `card_id` units.
- Validation: 835 GDScript tests, 12 Python simulations, 17 UI-flow checks, 0
  layout issues at nine viewport sizes, 19 baseline screenshot checks, and 36
  landscape screenshot checks.
- Status: **COMPLETED**. Combat rules, stats, costs, AI, economy, rewards,
  persistence, and catalogue data were not changed.

## Android landscape and combat board fit (2026-12-16)

- Android is now fixed to landscape through `window/handheld/orientation=0` in
  `project.godot` and `screen/orientation=0` in the Android export preset. The
  setting is global, so menu, combat, collection, deck builder, packs, missions,
  settings overlay, and victory/defeat banners share the same lock. Windows and
  editor window behavior were not changed.
- The wide combat composition now gives both board rows the full 218 px logical
  height used in portrait, keeps commanders at 156 px, places status and hint
  text on one compact turn-rail row, derives hand height and card scale from the
  remaining space, and rebuilds the hand when that scale changes. Action buttons
  are 48 px tall. Deployed units keep their Phase 15.1 card face and their
  name/stat/status labels stay inside the zone.
- Added `phase15_2_landscape` regression coverage at `1280x720`, `1920x1080`,
  `2340x1080`, and `2400x1080`. It checks both board rows, label containment,
  hand bounds, touch targets, and the menu/hub screens. The layout audit now
  also covers those physical sizes and their expanded logical canvas sizes
  (`2276x1280`, `2844x1280`); a defect that made the auditor silently skip its
  checks was fixed.
- Godot rendered 84 landscape frames in real scenes through an offscreen
  viewport at the expanded logical size, then resized them to the requested
  physical resolution. `phase15_landscape_*` captures live in
  `tools/screenshots/`; 36 required frames pass
  `python -m tools.verify_landscape_screenshots`.
- A fresh debug APK exported successfully. `aapt` reports
  `android:screenOrientation=0x0` (landscape) in its manifest. The APK was not
  committed or published. No physical device or emulator was attached, so an
  on-device rotation test remains pending.
- Validation: 817 GDScript tests, 12 Python simulations, 17 UI-flow checks,
  0 layout issues at nine viewport sizes, 19 baseline screenshot checks, and
  36 landscape screenshot checks.
- Status: **COMPLETED**. This was presentation/configuration only: combat rules,
  card data, AI, economy, rewards, persistence, collection, and deck builder
  were not changed.

## Combat battlefield redesign and card copy fix (2026-12-16)

- Rebuilt the combat presentation around an original orbital environment, faction
  commander HUD modules, a central turn rail, five fully visible deployment pads
  per side, and larger hand/action controls. Added slot highlight states for
  selection and valid targets while keeping `CombatEngine` authoritative.
- Fixed card rules copy by measuring wrapped text at the real panel width,
  resizing the text/art regions while preserving the shared outer card size,
  and drawing the rules copy in a dedicated overlay so it remains visible.
- Captures: `tools/screenshots/combat_redesign_combat_start.png`,
  `combat_redesign_combat_units.png`, `combat_redesign_combat_hand_five_cards.png`,
  `combat_redesign_combat_targeting.png`, `combat_redesign_victory.png`,
  `combat_redesign_defeat.png`, and portrait start/unit captures.
- Validation passed: 660 GDScript tests, 17 UI-flow checks, 0 responsive layout
  issues across 720×1280, 874×1280 and 1080×1280, and 12 Python simulation
  checks. Combat states were run and captured in Godot on desktop and portrait.
- Status: **COMPLETED**. No combat rules, AI, costs, card stats, economy, or
  persistence behavior changed. No physical Android device was available.

## Card sizing and deck editor follow-up (2026-12-15)

- `CardView` preserves one outer size for all card content lengths. Rules text
  expands within its reserved panel by shrinking the art region; long names fit
  in the header in up to two lines.
- The deck editor uses three framed columns at desktop widths and a vertically
  scrollable stack on narrow viewports. Lists and catalogue rows have larger
  type and spacing.
- Validation passed: 501 GDScript tests, 17 UI flow checks, 0 layout issues at
  three viewport sizes, 12 Python simulations and 19 screenshot QA checks.
  Latest showcase and deck editor captures are in `tools/screenshots/`.
- Status: **PASSED**. `build/windows/ProjectNexus-preview.exe` was exported
  and launched headlessly. Godot could not replace the existing `ProjectNexus.exe`
  because its temporary-file rename failed; no gameplay rules or catalogue entries changed.



## Master card template redesign (2026-12-15)

- Implemented the shared larger card hierarchy, faction identity SVGs, isolated
  three-card showcase fixture/scene, capture script, and GDScript regression
  assertions. Existing card records and public `CardView` methods/signals are
  preserved.
- Validation passed: 492 GDScript tests, 17 UI flow checks, 0 issues across
  three responsive layouts, 12 Python simulations and 19 screenshot QA checks.
  New full-size and integrated captures are in `tools/screenshots/`.
- Windows build was re-exported and launched headlessly without errors.
- Status: **COMPLETED**. No gameplay rules or core card definitions changed.

## Current state

- Current state: **post-Level 1 maintenance** after Phase 15.2.
- Last completed work: enlarged card presentation for Vanguard Scout and Scout
  Drone on 2026-12-18, verified with the complete headless GDScript regression suite.
- Card consultation presentation status: **PASSED** in headless tests (1034
  passed, 1 pre-existing landscape-orientation failure). Both views reuse
  `CardView` from real card data. No engine, rules, private-reveal flow, artwork,
  collection, deck, pack, unlock, or developer-mode behavior changed; no GUI
  playtest was performed.
- Phase 15.2 status: **COMPLETED** on 2026-12-16 after full regression, Python
  simulation, UI flow, responsive landscape audit, runtime landscape captures,
  APK export, and manifest orientation verification.
- Level 1 remains an offline Godot 4.3 game with the existing three factions,
  card catalogue, combat engine, AI, collection, decks, economy, progression,
  and local persistence.
- Phases 13–15.2 changed presentation, layout, and combat UI affordances only.
  They did not change gameplay rules, combat validation, AI decisions, card
  data, or economy probabilities.

## Phase 13.9 — Cinematic depth pass

- `CardView._draw` gained faction manufacturing detail beyond border colour:
  UNE rivets/welded seams/red service stripe, XENOS organic ridges/growth nubs
  and a vein, NEXUS right-angled circuit traces with terminal nodes. Rarity is
  expressed through finish as well: rare secondary light and base chevrons,
  epic corner energy nodes and edge conduits, legendary gold filigree crest,
  base fans and edge shimmer. The cost badge gained a faction ring and diamond
  core, and technologies gained a hex seal in the footer.
- The battlefield now layers a generated backdrop under two procedural depth
  components: `BoardBackdrop` (hangar trusses, faction atmosphere, side rails,
  central confrontation seam, ambient motes) and `DeployField` (five broken
  holographic deployment pads per side, alignment ticks and a scanner sweep).
  Both follow the global FX and reduced-motion settings.
- Commander feedback was centralised in `_commander_hit_fx`,
  `_commander_heal_fx` and `_commander_shield_fx`: portrait/panel flash and
  jolt, impact rings, healing motes, shield rings and signed floating amounts.
  Attacks add a faction-coloured `_attack_beam` and impact burst.
- Added `Sfx` integration points for draw, summon, technology, attack, impact,
  destroy, heal, shield, end-turn, turn, victory, defeat and select. No audio
  files are shipped or invented; every cue is a silent no-op until a matching
  `res://assets/audio/<cue>.ogg|wav` exists.
- Deployment travel now launches a full card from the played hand card's real
  position (or the enemy reserve for AI plays), shrinks and dissolves it into
  the slot, then settles the unit with a ring and label. Reduced-motion mode
  keeps the instant pop-in. The `select` cue fires on hand-card and attacker
  selection.
- Faction identity now derives from the dominant non-neutral faction in each
  runtime deck instead of the first card, fixing commanders and deploy pads
  falling back to NEUTRAL when a deck starts with a neutral card.
- Screenshot QA grew to 19 captures, adding a hand strip, a stacked commander
  strip (both real panels with HP/shield) and an attack-in-progress frame.
- Verified with 480 GDScript tests, 12 Python simulation tests, 17 UI-flow
  checks, 0 layout issues at 720×1280, 874×1280 and 1080×1280, and 19 runtime
  screenshot checks. The Windows release was re-exported
  (`build/windows/ProjectNexus.exe`, 92,134,336 bytes) and passes a headless
  smoke launch.

## Phase 15.2–15.3 delivery

- `CardView` now draws the angular NEXUS frame: chamfered inner faction
  octagon, chevron header band, framed art window with rarity ticks, diamond
  footer notch, chamfer-aligned brackets, and selected/legendary outlines.
  Badges use the skewed `UITheme.angular_style()` plate; buttons use an 8 px
  radius. Rarity border colours are unchanged (`#a9b4c6`, `#4a8dff`,
  `#b05cff`, `#ffcf5c`).
- FIN DE TURNO is enabled during an active match, including while an action
  animation is resolving. Pressing it off-turn or mid-action reports the reason
  in the status line instead of doing nothing. It is disabled only once the
  match has ended.
- REINICIAR now opens a confirmation overlay ("Se perderá el progreso de esta
  partida") with CANCELAR and SÍ, REINICIAR. The overlay blocks board input and
  fits 720×1280; REVANCHA after the end banner still restarts directly.
- Restarting invalidates an in-flight AI coroutine through a run token, so a
  pending enemy turn cannot act on the freshly restarted match.
- Card, unit, and font sizes approved in phases 14–15.1 were not reduced.

## Phase 15.1 delivery

- Fixed the portrait collection regression: the card grid column now expands
  vertically, so its scroll keeps real height at 720×1280 instead of collapsing
  to 0 px. The stacked portrait layout keeps three columns and a readable
  preview.
- Removed the separate combat footer row and moved REGISTRO/AJUSTES into the
  hand action column. With both boards populated, the full combat column now
  ends at 1268 px inside the 1280 px logical viewport; no control leaves the
  screen and the hand keeps its height and width.
- Added regression coverage for the collection scroll height, populated
  battleboards, reachable log/settings buttons, and hand dimensions.
- The layout audit now populates the combat board before checking overflow and
  reports collection/combat scroll collapses.
- Added native 720×1280 portrait captures (`phase15_portrait_*.png`) to the
  screenshot QA, including a genuine portrait aspect check.
- Card, unit, and font sizes approved in phases 14–15 were not reduced.

## Phase 15 delivery

- Collection cards render at 1.52× on desktop and 1.24× in portrait, up from
  the previous 0.60× scale (about 2.5× larger), with responsive column count
  and centered placement. Portrait stacks the grid above the preview and uses
  three columns on the 720 px canvas.
- Combat hand cards use scale 1.5 (previously 0.70), about 2.1× their previous
  rendered size. Hand and board rows scroll horizontally when needed.
- Battlefield units are larger and show attack and health in prominent badges
  without requiring the player to open an inspection view.
- Shared typography remains at its validated 1.16 scale to preserve layout;
  card text grows with card scale and battlefield stats use larger labels.

## Phase 14 delivery

- Increased shared UI font sizing and enlarged card presentation in menus,
  collection, hand, battlefield, detail overlays, and pack reveals.
- Reduced dark tint layers over battlefield units and card illustrations.
- Pack opening now shows one complete enlarged card at a time, with previous
  and next controls plus a route to the pack summary.
- Adjusted the collection preview width to fit the 720 px portrait canvas.
- Manual asset paths are documented in `docs/UI_VISUAL_SYSTEM.md`.

## Phase 13 delivery

- Central UI design system: palette, faction/rarity/type tokens, typography,
  shared panels, buttons, and icons.
- Data-driven card face used in hand, collection, deck builder, pack reveals,
  and enlarged-card views. All 50 catalogue cards resolve to original art.
- Redesigned main menu, battlefield, commander panels, unit rows, collection,
  deck builder, pack store/reveal, missions, profile, and result presentation.
- Combat feedback for draw, summon, attack, damage, healing, shields, buffs,
  technology, destruction, turn changes, and victory/defeat.
- Persistent visual-effects, reduced-motion, and volume settings.
- Original procedural art and bundled Rajdhani font with OFL license.
- Portrait-first layout with responsive desktop expansion and 48 px control
  target checks.

## Phase gates

| Subphase | Status | Evidence |
|---|---|---|
| 13.0 Visual audit and architecture | COMPLETED | Existing scenes, UI scripts, JSON card source, and engine integration reviewed. |
| 13.1 Design system and components | COMPLETED | `UITheme`, overlays, settings, and reusable UI pieces. |
| 13.2 Card system and artwork | COMPLETED | 50/50 cards have art; card view checks across four rarities. |
| 13.3 Battlefield | COMPLETED | Runtime combat captures; engine-backed UI flow retained. |
| 13.4 Animations and effects | COMPLETED | Event-driven feedback and FX/reduced-motion controls. |
| 13.5 Main menu and metagame | COMPLETED | Runtime captures for menu, collection, decks, packs, and missions. |
| 13.6 Responsive integration | COMPLETED | Layout audit passed at 720×1280, 874×1280, and 1080×1280. |
| 13.7 QA and regression | COMPLETED | 398 GDScript, 12 Python, 17 UI-flow checks, 13 screenshot checks passed; scene transitions are covered. |
| 14.0 Readability and card presentation | COMPLETED | 405 GDScript tests, 12 Python tests, 17 UI-flow checks, 0 layout issues at three widths, and 13 runtime screenshots passed. |
| 15.0 Large-format collection and combat cards | COMPLETED | 407 GDScript tests, 12 Python tests, 17 UI-flow checks, 0 layout issues at three widths, and 13 runtime screenshots passed. |
| 15.1 Portrait layout hardening | COMPLETED | 419 GDScript tests, 12 Python tests, 17 UI-flow checks, 0 populated-layout issues at three widths, and 16 runtime screenshots (3 native 720×1280 portrait) passed. |
| 15.2 Angular card frame restyle | COMPLETED | `CardView` double frame (rarity + faction chamfer), header band, art frame, footer notch, and angular badges; 432 GDScript tests, 12 Python tests, 17 UI-flow checks, 0 layout issues, and 16 screenshot checks passed. |
| 15.3 Combat turn and restart safety | COMPLETED | FIN DE TURNO stays enabled during an active match and explains off-turn/busy presses; REINICIAR asks for confirmation in an in-game overlay; 439 GDScript tests, 12 Python tests, 17 UI-flow checks, 0 layout issues, 16 screenshot checks, and a 720×1280 overlay capture passed. |
| 15.4 Orbital combat HUD and card text fit | COMPLETED | Original orbital background, commander HUD, five complete pads per side, larger hand, measured card copy and portraits; 660 GDScript tests, 12 Python tests, 17 UI-flow checks, 0 layout issues and real desktop/portrait combat captures passed. |
| 15.2 Android landscape and combat board fit | COMPLETED | Global landscape lock, reallocated wide board rows, 48 px touch targets, four physical landscape sizes plus expanded logical canvas checks; 817 GDScript tests, 12 Python tests, 17 UI-flow checks, 0 layout issues, 19 baseline and 36 landscape screenshot checks, and verified landscape APK manifest. |
| 13.9 Cinematic depth pass | COMPLETED | Faction/rarity card ornamentation, layered battlefield backdrop and holographic deploy pads, card-to-board deployment travel, commander damage/heal/shield feedback, attack beams, `Sfx` hook points with the select cue wired, dominant-faction derivation, and 19 screenshot checks including hand, commander and attack frames; 480 GDScript tests, 12 Python tests, 17 UI-flow checks, and 0 layout issues passed. |
| Post-15.2 art consistency fix | COMPLETED | Deployed units keep the source card identity for art; hand, field and inspect views resolve the same texture; 835 GDScript tests, 12 Python tests, 17 UI-flow checks, 0 layout issues, 19 baseline and 36 landscape screenshot checks passed. |
| 16.0 Web HTML5/WebAssembly export | TESTING | No-threads Web preset and custom mobile shell exported to `build/web/`; HTTP/Chrome desktop smoke passed; 1034 GDScript tests with 1 pre-existing failure, 17 UI-flow checks, 9 pre-existing layout notices; Safari/iPhone pending. |

## Screenshots and technical notes

Runtime captures are in `tools/screenshots/phase13_*.png` (desktop logical
width) and `tools/screenshots/phase15_portrait_*.png` (native 720×1280 logical
portrait); their QA results are in `tools/reports/phase13_screenshots.json`.
`phase13_combat_hand.png` is a bottom-band crop and
`phase13_combat_commanders.png` a stacked crop of the two real commander
panels; both are derived from the same verified full frame.
Components, art source, engine/UI boundary, accessibility settings, audio hook
contract and verification tools are documented in `docs/UI_VISUAL_SYSTEM.md`.
Phase 15.4 desktop and portrait combat captures use the
`combat_redesign_combat_*.png` and `combat_redesign_portrait_combat_*.png`
names in the same folder. Phase 15.2 landscape captures use
`phase15_landscape_<resolution>_*.png`; their QA summary is
`tools/reports/phase15_landscape_screenshots.json`.

## Limitations

- The screenshot runner captures the game running in Godot and exercises real
  UI handlers/engine state. It is not a full human playtest.
- No physical Android device or emulator was attached. The landscape lock was
  verified through project/export configuration and the exported APK manifest;
  hardware rotation behavior still needs a device or emulator check.
- The Windows export remains the Phase 13.9 artifact from 2026-12-14. A fresh
  Phase 15.2 Android debug APK was exported locally to the temporary directory;
  it was not committed or published.
- Card illustrations are original procedural production placeholders rather
  than commissioned final artwork.
- No audio assets are bundled. `Sfx` documents and resolves cue names only;
  sound design remains future work and every cue is silent until a file exists.
- Pack reveal and battlefield visuals were checked through runtime screenshots;
  physical mobile device testing is still not available.
- The Web export was validated in a desktop Chromium browser over HTTP, not in
  Safari iOS. `user://` persistence (IndexedDB), real touch input, audio autoplay,
  and physical rotation on an iPhone remain **PENDIENTE DE PRUEBA EN IPHONE**.

## Next

Phase 15.2 and the post-closure art consistency fix are closed. Level 1 has no
further planned implementation phase; any future work should be scoped as a new
phase after the project owner's design decisions. Physical Android verification
and Safari-on-iPhone verification remain the open QA tasks. Visual
references supplied by the project owner live in
`docs/reference/` (documentation only, never exported).
