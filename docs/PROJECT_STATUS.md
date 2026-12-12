# Project Nexus — Project Status

## Current state

- Current phase: **13 — Art direction and complete visual redesign**.
- Phase status: **COMPLETED** after automated regression and visual QA on 2026-12-13.
- Level 1 remains an offline Godot 4.3 game with the existing three factions,
  card catalogue, combat engine, AI, collection, decks, economy, progression,
  and local persistence.
- Phase 13 changed presentation and settings only. It did not change gameplay
  rules, combat validation, AI decisions, card data, or economy probabilities.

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

## Screenshots and technical notes

Runtime captures are in `tools/screenshots/phase13_*.png`; their QA results are
in `tools/reports/phase13_screenshots.json`. Components, art source, engine/UI
boundary, accessibility settings, and verification tools are documented in
`docs/UI_VISUAL_SYSTEM.md`.

## Limitations

- The screenshot runner captures the game running in Godot and exercises real
  UI handlers/engine state. It is not a full human playtest.
- No physical Android device or emulator was attached for this phase. Android
  portrait/touch readiness was checked through project configuration and
  logical layout/touch-target audits, not device interaction.
- The Windows export was regenerated with Phase 13 assets on 2026-12-13 at the
  project owner's request. The Android debug artifact remains the phase 11
  build; neither artifact was published.
- Card illustrations are original procedural production placeholders rather
  than commissioned final artwork.

## Next

Phase 13 is closed. Level 1 has no further planned implementation phase; any
future work should be scoped as a new phase after the project owner's design
decisions.
