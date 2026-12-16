# CHANGELOG — Project Nexus

## [2026-12-16] - Interfaz orbital de combate y texto de cartas
### Changed
- Rediseñados los módulos de comandantes, el indicador de turno, las plataformas de despliegue, las cartas de mano y los controles en una composición cinematográfica adaptable. Las cinco posiciones por bando caben en móvil y se iluminan al seleccionar o apuntar.
- Recurso ambiental original `game/assets/backgrounds/arena_orbit.svg`; la imagen de referencia del propietario permanece solo como referencia y no se usa como fondo.
- El texto de reglas se mide con el ancho real, conserva el tamaño exterior de carta y reduce la imagen cuando necesita más líneas. Un renderizador de texto dedicado asegura que la descripción se dibuje sobre la carta.
### Validation
- Godot: 660 passed; UI flow: 17 passed; responsive audit: 0 issues en 720×1280, 874×1280 y 1080×1280. Python simulations: 12 passed. Capturas reales de combate revisadas en 1600×900 y 720×1280.
- Sin cambios a reglas, IA, estadísticas, costes, economía ni guardado.

## [2026-12-15] - Geometría de carta y editor de mazos
### Fixed
- Todas las cartas conservan el mismo tamaño exterior. El panel de reglas gana altura cuando hay más líneas y la ilustración se reduce dentro de un mínimo; los nombres largos caben en la cabecera en hasta dos líneas.
- El editor de mazos presenta tres paneles en escritorio y una composición apilada y desplazable en pantallas estrechas, con listas, acciones y filas de catálogo más legibles.
### Validation
- Godot: 501 passed, 0 failed. UI flow: 17 passed. Layout responsive: 0 issues at 720×1280, 874×1280 and 1080×1280. Python simulations: 12 passed. Screenshot QA: 19 passed.
- Capturas de muestra y de integración regeneradas; revisión visual de cartas y editor de mazos completada.

## [2026-12-15] - Rediseño de plantilla maestra de cartas
### Changed
- `CardView` usa una plantilla vertical de 176×272 con zona de arte mayor, panel independiente de facción/tipo, jerarquía de palabra clave y texto, y pie diferenciado para unidad o tecnología. Conserva su API pública y las cartas jugables mantienen sus datos y reglas.
- Las cartas de muestra aceptan `art_path` opcional para ilustraciones SVG originales, manteniendo el mapa por ID para el catálogo normal.
### Added
- Muestras UNE común, XENOS épica y NEXUS legendaria; vista `card_template_showcase.tscn` y capturador PNG reutilizable.
- Pruebas de regresión para recursos de muestra, jerarquía visual y visibilidad de estadísticas según tipo.
### Validation
- Godot: 492 passed, 0 failed. UI flow: 17 passed. Layout responsive: 0 issues at 720×1280, 874×1280 and 1080×1280. Python simulations: 12 passed. Runtime screenshot QA: 19 baseline checks passed; 16 additional integration screenshots and 4 sample-card captures generated, with representative screens visually reviewed.
- Windows Desktop re-exported and headless launch smoke passed. No gameplay/data changes.

## [2026-12-14] - Cinematic depth pass (Phase 13 follow-up)
### Added
- `BoardBackdrop` layers hangar trusses, faction atmosphere, side rails, a central confrontation seam and ambient motes behind the battlefield without touching combat state.
- `DeployField` draws five broken holographic deployment pads per side with alignment ticks and a scanner sweep, replacing the plain empty-slot look.
- Faction manufacturing detail on `CardView`: UNE rivets/welded seams/service stripe, XENOS organic ridges and veins, NEXUS circuit traces. Rarity now also changes finish: rare secondary light, epic corner energy nodes, legendary gold filigree and base fans; costs get a faction ring and technologies a hex seal.
- Commander damage, heal and shield feedback helpers (portrait/panel flash, jolt, rings, motes, signed floating amounts) and a faction-coloured attack beam.
- `Sfx` integration points for draw, summon, technology, attack, impact, destroy, heal, shield, end-turn, turn, victory, defeat and select. No audio files are bundled; each cue is a silent no-op until a matching `res://assets/audio/<cue>.ogg|wav` exists.
- Deployment travel: a played unit sends a full card from its real hand position to the slot, shrinks and dissolves as the unit settles; AI deployments travel from the enemy reserve. Reduced-motion mode keeps the instant pop-in.
- The `select` cue now fires when a hand card or an attacker is selected, completing the documented hook contract.

### Fixed
- Commander portrait, battlefield atmosphere and deploy pads now derive the dominant non-neutral faction from each deck instead of the first card, so a deck beginning with a neutral card no longer renders the enemy as NEUTRAL.

### Tests
- Added visual-depth regression checks for the new scripts, silent SFX fallback across every documented cue, deploy/backdrop faction configuration, motion toggles, dominant-faction derivation, commander feedback, malformed event cues, and the full unit-deployment path (travelling card, resolved board unit, released action lock). Full suite: 480 passed.
- Screenshot QA now covers 19 captures, adding hand and stacked commander reference strips and an attack-in-progress frame.

## [2026-12-14] - Combat turn and restart safety
### Changed
- FIN DE TURNO stays enabled during an active match, including while an action animation resolves. Pressing it off-turn or during an action now shows a status message instead of leaving the button unresponsive.
- REINICIAR opens an in-game confirmation overlay ("Se perderá el progreso de esta partida") with CANCELAR and SÍ, REINICIAR. The overlay blocks board input and fits 720×1280.
- Restarting increments an AI run token so a pending enemy coroutine cannot keep acting on the freshly restarted match.

### Tests
- Added checks for end-turn availability (normal and busy), restart confirmation open/cancel/confirm, and a fresh engine after restart. Full suite: 439 passed.

## [2026-12-13] - Angular NEXUS card frame
### Changed
- `CardView` now draws a chamfered double frame (rarity outer border, faction inner octagon), a cut-metal header band, a framed art window with rarity ticks, a footer divider, and corner brackets aligned with the bisels.
- Cost, type, stat, and owned badges use `UITheme.angular_style()`, a skewed flat plate that reads as cut metal; button corners are sharper (8 px radius).
- Sizes, margins, and layout structure are unchanged; collection, hand, pack reveal, and overlay cards keep their Phase 15.1 dimensions.

### Tests
- Added frame assertions across the four rarities (sharp silhouette, rarity border colour, closed chamfer outline) and an angular badge style check. Full suite: 432 passed.

## [2026-12-13] - Editor project version header
### Fixed
- `game/project.godot` used `#` for its header comment, but Godot's `ConfigFile` parser only treats `;` as a comment. The global `config_version=5` key was silently ignored, so the Godot 4.3 project manager offered to convert the project. The header now uses `;` and the version is read correctly.
- Added a project-config regression test asserting `config_version=5` and the `4.3` feature are readable from `project.godot`.

## [2026-12-13] - Portrait layout hardening (Phase 15.1)
### Fixed
- Portrait collection grid no longer collapses to 0 px: its column now expands vertically so cards remain visible and scrollable at 720×1280.
- Combat no longer overflows with populated boards: the footer row was removed and REGISTRO/AJUSTES moved into the hand action column, keeping every control inside the logical viewport.
- Added regression tests for the collection scroll height, populated boards, reachable log/settings buttons, and hand dimensions.
- Layout audit now populates combat boards before checking overflow and flags collapsed collection/combat scrolls.
- Added native 720×1280 portrait captures to the screenshot QA with an explicit portrait-aspect check.

### Changed
- Documentation now records the actual previous scales and the Phase 15.1 verification evidence. Card, unit, and font sizes were not reduced.

## [2026-12-13] - Large-format collection and combat cards
### Changed
- Enlarged collection cards from 0.60 to 1.52 on desktop and 1.24 in portrait (about 2.5× larger) and centered responsive columns in the available lane.
- Switched the portrait collection to a full-width grid above its preview.
- Increased combat hand card scale from 0.70 to 1.5 (about 2.1×) and added horizontal scrolling for full hands and boards.
- Enlarged battlefield units and their always-visible attack and health badges.

## [2026-12-13] — Readability and card presentation
### Changed
- Increased shared UI typography and enlarged cards across menus, collection, combat, and overlays.
- Brightened battlefield units and card illustrations; increased hand and unit card dimensions.
- Pack opening now reveals one full enlarged card at a time with navigation and a summary view.
- Adjusted the collection preview column to prevent horizontal overflow on the portrait canvas.
- Documented manual art and UI asset locations in `docs/UI_VISUAL_SYSTEM.md`.

## [2026-12-13] — Phase 13 visual redesign
### Added
- Central visual system (`UITheme`) with faction/rarity styles, shared controls, bundled Rajdhani typography, and original generated art for all 50 catalogue cards.
- Reusable data-driven card faces and battlefield unit views, plus enlarged-card and settings overlays.
- Redesigned combat, main menu, collection, deck builder, packs/reveals, missions, profile, and match result screens.
- Short combat feedback effects for attacks, damage, healing, shields, buffs, draw, summon, technology, destruction, turn changes, and match results.
- Persistent visual-effects, reduced-motion, and volume preferences.
- UI flow, responsive layout, screenshot capture, and screenshot verification tools.

### Fixed
- The global visual-effects preference now suppresses decorative effects across the UI and avoids combat animation waits; reduced motion uses immediate state presentation.
- Scene transition covers now fade out and are removed after navigation, preventing the black overlay from hiding screens after a successful scene load.

## [Unreleased]
### Added
- Estructura inicial del repositorio y carpetas de `game/`, `docs/`, `tools/`.
- Documentación autoritativa: GDD, TDD, GAME_RULES, CARD_DESIGN, ECONOMY, ART_DIRECTION, ROADMAP.
- Documentación de gestión: PROJECT_STATUS, TEST_REPORT, DECISIONS, CHANGELOG.
- Proyecto Godot 4.3 (`game/project.godot`) con configuración mobile portrait.
- Escena de menú principal placeholder (`scenes/main_menu.tscn`) y script UI.
- Icono placeholder SVG.
- Runner de tests headless GDScript (`game/tests/run_tests.gd`) y smoke tests de Fase 0.
- `.gitignore` para Godot/temporales.

### Fixed
- Normalizados archivos a UTF-8 sin BOM para compatibilidad con parser de Godot.
- Tipado explícito en test runner para evitar error de inferencia en GDScript.

- CardValidator y CardDatabase (carga/validación/índices JSON).
- Catálogo game/data/cards/core_set.json (50 cartas, 3 facciones + neutral, 6 efectos).
- Tests Fase 2 (carga, validación, rechazo inválidos, integración con motor).

- AIController (easy/normal/hard) y pruebas de legalidad/finalización.
- UI de combate básica conectada al motor (scenes/combat.tscn, scripts/ui/combat_ui.gd, card_view).
- UI meta básica (scenes/meta.tscn, scripts/ui/meta_ui.gd) para colección/mazos/sobres/progresión.
- Sistemas base: SaveSystem, CollectionSystem, DeckSystem, EconomySystem, PackSystem, ProgressionSystem.
- Config economía game/data/economy_config.json.
- Tests parciales para UI smoke, AI, colección/mazos, economía/sobres.


## [2026-12-12] - Level 1 technical closure (Phases 9-12)
- Added Python balance simulator (	ools/sim/) with reproducible seeds, configurable factions/difficulties/deck files, batch simulation, CSV/JSON reports, and config comparison.
- Added simulation tests (	ools/run_sim_tests.py) and equivalence fixture (game/tests/fixtures/sim_equivalence.json) replayed by GDScript tests.
- Improved combat/meta UI: navigation fixes, deck selection in combat, match reward/progression hookup, collection filters/search, mission claim credits economy integration.
- Hardened SaveSystem (tmp verify + flush + backup recovery) and added persistence audit tests.
- Added GUI capture script and generated runtime screenshots (	ools/screenshots/).
- Blocked by environment: no Android SDK/JDK/export templates; no validated APK/Windows export artifact produced.
