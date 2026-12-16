# UI Visual System — Project Nexus

## Runtime architecture

The visual layer lives in `game/scripts/ui/` and `game/scenes/`. It requests
actions through the existing combat engine and renders the returned state and
events. It does not own card rules, rewards, turn order, or combat validation.

- `UITheme` is the shared source for colors, faction and rarity tokens, bundled
  Rajdhani fonts, panel/button styles, icons, and card-art paths.
- `CardView` is the reusable card component used in the hand, collection, deck
  builder, pack reveal, and enlarged-card overlay. It receives the same runtime
  card dictionaries loaded from `core_set.json`; it does not keep a second
  catalogue. Faction, type, rarity, cost, stats, text, and art are resolved from
  those definitions.
- `UnitView` presents battlefield units and their attack, health, shield,
  readiness, selected, and targetable states.
- `UIOverlay` provides enlarged cards and settings. `SettingsSystem` persists
  visual effects, reduced motion, and master volume locally.
- `UIFx` contains short Godot tweens, flashes, rings, particles, floating
  numbers, banners, and screen transitions. Combat UI calls it after the engine
  accepts an action, using the engine's returned events and state snapshots.
  These effects never change game state.
- `BoardBackdrop` and `DeployField` are procedural `CanvasItem` layers for the
  battlefield: hangar structure, faction atmosphere, side rails, a central
  confrontation seam, ambient motes, and five holographic deployment pads per
  side. They are decorative and follow the same motion settings.
- `Sfx` is an optional audio router. It never creates nodes when a cue file is
  absent; see the cue contract below.

## Asset pipeline

`tools/generate_art_assets.py` deterministically produces original raster art
for the menu, battlefield, commanders, card illustrations, rarity gems, icons,
pack, and result banners. Per-card images are keyed by existing card IDs. The
bundled Rajdhani font is distributed with its OFL license in
`game/assets/fonts/OFL.txt`. No external game artwork is used.

### Manual visual customization

- Card illustrations: `game/assets/cards/art_<card_id>.png`. The `<card_id>`
  comes from `game/data/cards/core_set.json`; replace the PNG while preserving
  its filename to change one card's illustration.
- Main menu and battlefield backgrounds: `game/assets/backgrounds/`.
- Logos, commander portraits, icons, pack art, rarity gems, and result banners:
  `game/assets/ui/`.
- Bundled fonts and font license: `game/assets/fonts/`.

Use PNG files with transparency where suitable and preserve existing asset
filenames so the current UI paths continue to resolve.

## Cinematic depth pass — 2026-12-14

`CardView._draw()` extends the angular frame with faction and rarity finish
layers. Faction detail is structural: UNE rivets, welded seams and a red
service stripe; XENOS organic arcs, growth nubs and a vein; NEXUS right-angled
circuit traces with terminal nodes. Rarity adds a secondary line and base
chevrons (rare), corner energy nodes and edge conduits (epic), and a gold
filigree crest, base fan brackets and edge shimmer (legendary). Costs sit in a
faction ring with a diamond core; technologies show a hex seal in the footer.

The battlefield backdrop is layered as follows, from back to front:

1. Generated `board_bg.png`.
2. A light tint `ColorRect`.
3. `BoardBackdrop`: hangar trusses, faction end-glow bands, side rails, the
   central energy seam and ambient motes.
4. Board-zone panels; each contains a `DeployField` with five broken
   holographic pads and a scanner sweep, behind the scrolling unit row.
5. Unit views, commander panels, hand and HUD.

Commander feedback is centralised in `CombatUI._commander_hit_fx`,
`_commander_heal_fx` and `_commander_shield_fx`; attacks also draw a
faction-coloured `_attack_beam`. All helpers read already-resolved engine state
and only add presentation nodes.

Deployment uses `CombatUI._animate_summon`: when the played card's hand
position is known, `_spawn_summon_ghost` creates a temporary `CardView` in the
FX layer, flies it to the target slot, shrinks and fades it, then settles the
real unit with a ring and label. AI deployments start from the enemy commander
panel. The ghost ignores input, frees itself, and is skipped under reduced
motion. The `select` audio cue fires when a hand card or attacker is selected.

### Audio cue contract

No audio files are bundled. `Sfx.play(host, cue, volume_db)` looks for
`res://assets/audio/<cue>.ogg` then `.wav`. Supported cue names are `draw`,
`summon`, `technology`, `attack`, `impact`, `destroy`, `heal`, `shield`,
`end_turn`, `turn`, `victory`, `defeat`, and `select`. When a file is missing,
the call returns immediately and creates no node, so the game remains silent
but fully functional. Add a matching file to enable that cue.

## Angular card frame — 2026-12-13

`CardView` builds the frame in two layers. The panel `StyleBoxFlat` keeps the
faction-dark plate, the rarity-coloured outer border, and the rarity shadow.
`_draw()` adds the angular NEXUS detailing on top:

- A chamfered inner octagon in the faction colour completes the double frame
  (rarity outside, faction inside).
- A cut-metal header band with a faction underline and a chevron end.
- An art-window frame with rarity ticks at its top-left and bottom-right.
- A footer divider with a central diamond notch.
- Corner brackets, the selected outline, and the legendary pulse follow the
  chamfer geometry instead of plain rectangles.

Cost, type, stat, and owned badges use `UITheme.angular_style()`, a
`StyleBoxFlat` with a small `skew` so the plates read as cut metal. Buttons use
an 8 px corner radius. These are presentation-only changes: base sizes, margins,
and layout structure are unchanged, so the Phase 15.1 size targets still apply.

## Large-format and portrait layout — 2026-12-13

Collection cards render at 1.52× on desktop and 1.24× in portrait from the
component base size; combat hand cards use 1.5×; battlefield units are
160×180 px with always-visible attack/health badges. These sizes are the
approved minimum readability target and are not reduced to solve layout.

The portrait collection stacks the grid above the preview. Its grid column has
vertical expansion so the `ScrollContainer` keeps real height at 720×1280.
Combat keeps REGISTRO/AJUSTES in the hand action column instead of a separate
footer row, so a fully populated battlefield fits the 1280 px logical height.

## Layout and accessibility

The project uses a 720×1280 portrait design canvas with Godot `canvas_items`
stretch and `expand` aspect handling. Scrollable collection/deck content stays
inside scroll containers. `tools_layout_audit.gd` audits phone portrait and two
desktop logical widths, including 48 px interactive targets and viewport
overflow. The combat audit populates both boards and checks the root column
fits; the collection audit checks the grid scroll keeps height. Android export
remains configured for portrait/touch controls.

The settings overlay can disable decorative effects globally or enable reduced
motion. Disabling effects skips their nodes and animation waits. Reduced motion
removes translating/scaling effects and particles while preserving essential
combat feedback and immediate state changes.

## Master card template refresh — 2026-12-15

`CardView` now uses a 176×272 logical base with a larger art window (120 px),
a dedicated faction/type identity strip, a separate ability panel with a
keyword heading, and an expanded footer. Units retain always-visible attack
and health chips. Technologies hide those chips and show their own seal. The
shared API (`set_card`, `set_ui_scale`, `set_playable`, `set_selected`,
`set_owned`, `get_card_data`, and the two existing signals) is unchanged, so
combat, collection, deck builder, packs, and previews keep using the same
component.

`data/cards/card_template_showcase.json` is an isolated visual fixture; it is
not loaded into the playable database. The optional `art_path` falls back to
the existing ID-based art map for normal catalogue cards. Three original SVG
sample illustrations live under `assets/cards/test_art/`; faction identity
marks live under `assets/ui/cards/`. The `scenes/tools/card_template_showcase.tscn`
and `tools_capture_card_template.gd` provide a review screen and PNG capture
entry point. Run from the `game/` project with Godot installed:
`Godot --path . --resolution 1280x800 -s res://tools_capture_card_template.gd`.
Run the integration capture set from the repository root with
`Godot --path game --resolution 1280x800 -s res://tools_capture_screenshots.gd -- --card-template`.

The template passed the 492-test Godot suite, 17 UI flow checks and three-size
layout audit. The Windows build was re-exported. Example captures are stored in
`tools/screenshots/card_template_showcase.png` and
`tools/screenshots/card_template_integrated_*.png`. To regenerate the set from
the repository root, run Godot with
`--path game --resolution 1280x800 -s res://tools_capture_screenshots.gd -- --card-template`.

## Card geometry and deck editor

Every `CardView` keeps the same 176×272 logical footprint at a given UI scale.
Its rules panel grows according to estimated wrapped lines while the image
panel gives up the corresponding height; image height has a lower bound. The
name label fits one line where possible, otherwise uses a balanced two-line
heading and reduces type size for unusually long names. These rules apply to
the same reusable scene in collection, deck editing, hand, battlefield and
enlarged preview.

The deck editor groups deck selection, the selected deck and owned-card
catalogue into framed panels. Desktop uses three columns; the layout switches
to a vertically scrollable stack below 800 logical pixels. Lists and catalogue
rows use larger text and touch targets. `phase15_portrait_layout` covers both
responsive modes; `card_template_integrated_deck_builder.png` is the desktop
reference capture.

## Verification tools

- `game/tools_ui_flow_check.gd`: tabs, collection preview, deck creation,
  autocomplete, save/select/delete, and enlarged-card overlay.
- `game/tools_layout_audit.gd`: phone portrait and desktop layout/touch targets.
- `game/tools_capture_screenshots.gd`: captures visible runtime screens and
  combat states from Godot at the desktop logical width, including a hand crop,
  a stacked commander strip, and an attack-in-progress frame.
- `game/tools_capture_portrait.gd`: captures collection and populated combat at
  the native 720×1280 logical portrait viewport.
- `python -m tools.verify_screenshots`: verifies the expected runtime captures
  exist, have adequate detail, differ across states, show key palette cues, and
  that Phase 15.1 captures are genuinely portrait. Derived hand/commander strips
  use their own size and colour-complexity floors.

These checks do not replace a human playtest on a physical Android device.

## Orbital combat HUD (Phase 15.4)

`combat_ui.gd` remains a presentation layer over the existing combat engine.
The original `game/assets/backgrounds/arena_orbit.svg` supplies the orbital
station, planet, and metal deck environment; layered controls add faction
commander frames, health/shield/energy readouts, a central turn indicator, and
exactly five deployment platforms per side. `DeployField` draws each platform
and lights the selected or targetable slot. Landscape and portrait layouts
adapt hand scale and controls while keeping all five pads and hand cards inside
their visible panels. `UnitView` continues to show unit stats on the battlefield.

Card rules copy uses font-measured wrapping and a separate `DescriptionInk`
renderer over the rules panel. Its available height grows at the expense of
art height without changing the card's outer dimensions. The capture runner
supports `--combat-redesign` and `--combat-redesign-portrait`; examples live in
`tools/screenshots/combat_redesign_combat_start.png` and
`tools/screenshots/combat_redesign_portrait_combat_start.png`.

## Visual references

`docs/reference/` holds style references supplied by the project owner (screen
captures, sketches, palettes, annotated shots). They are documentation only:
they are excluded from git except for `docs/reference/README.md` and are never
exported or loaded at runtime. Final assets still live under `game/assets/`
using the path rules documented above.
