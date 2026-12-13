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

## Readability update — 2026-12-13

UI typography and button labels use the shared 1.16 font scale. The collection
uses three larger card columns and a compact preview column that fits the
720 px portrait canvas. Hand cards and battlefield units have larger readable
dimensions; battlefield overlays no longer darken card art heavily. Opening a
pack presents one complete enlarged card at a time with previous/next controls,
followed by access to the pack summary.

## Layout and accessibility

The project uses a 720×1280 portrait design canvas with Godot `canvas_items`
stretch and `expand` aspect handling. Scrollable collection/deck content stays
inside scroll containers. `tools_layout_audit.gd` audits phone portrait and two
desktop logical widths, including 48 px interactive targets and viewport
overflow. Android export remains configured for portrait/touch controls.

The settings overlay can disable decorative effects globally or enable reduced
motion. Disabling effects skips their nodes and animation waits. Reduced motion
removes translating/scaling effects and particles while preserving essential
combat feedback and immediate state changes.

## Verification tools

- `game/tools_ui_flow_check.gd`: tabs, collection preview, deck creation,
  autocomplete, save/select/delete, and enlarged-card overlay.
- `game/tools_layout_audit.gd`: phone portrait and desktop layout/touch targets.
- `game/tools_capture_screenshots.gd`: captures visible runtime screens and
  combat states from Godot.
- `python -m tools.verify_screenshots`: verifies the expected runtime captures
  exist, have adequate detail, differ across states, and show key palette cues.

These checks do not replace a human playtest on a physical Android device.
