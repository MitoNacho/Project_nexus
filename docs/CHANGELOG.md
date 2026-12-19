# CHANGELOG - Project Nexus

## [2026-12-19] - Exportación Web HTML5/WebAssembly

### Added
- Nuevo preset `Web` en `game/export_presets.cfg`, sin hilos y sin dependencia de COOP/COEP, con salida en `build/web/index.html`.
- Carcasa propia `game/web_shell.html` con `viewport-fit=cover`, safe areas, `touch-action: none`, carga con barra de progreso y aviso de rotación para viewports verticales de móvil.
- Guía de exportación y publicación en `docs/WEB_EXPORT_GUIDE.md`.
- Auditoría previa y addendum de resultado en `docs/WEB_COMPATIBILITY_AUDIT.md`.

### Changed
- `CardView`, `UnitView`, `CommanderPanel` y el callback de comandantes en `combat_ui.gd` ignoran el ratón sintetizado mientras hay un puntero táctil activo y durante 500 ms tras su liberación, conservando clic, pulsación larga y clic derecho.
- `UIOverlay._scrim()` acepta `InputEventScreenTouch` además de `InputEventMouseButton` para cerrar avisos con un toque.

### Validation
- Exportación Release completada con `EXITCODE=0`; `build/web/` contiene `index.html`, `index.js`, `index.wasm`, `index.pck`, `index.png`, `index.icon.png`, `index.apple-touch-icon.png` e `index.audio.worklet.js`.
- `index.html` sin marcadores `$GODOT_*`, sin rutas absolutas de Windows, `GODOT_THREADS_ENABLED=false` y `ensureCrossOriginIsolationHeaders=false`.
- Servidor HTTP local: todos los archivos devueltos con `200`; `index.wasm` con `Content-type: application/wasm`.
- Chrome headless sobre HTTP local: motor Godot iniciado, overlay de carga retirado, sin errores JS; aviso de rotación oculto en horizontal y visible en vertical.
- `game/tests/run_tests.gd`: 1034 passed, 1 failed; fallo preexistente de fila táctil del catálogo.
- Sonda headless temporal de deduplicación: 6 passed, 0 failed; toque+ratón sintetizado y ratón aislado producen una sola pulsación. Sonda eliminada antes de la exportación final.
- `game/tools_ui_flow_check.gd`: 17 passed, 0 failed. Auditoría de layout: 9 avisos `[SMALL]` preexistentes.
- **SAFARI IOS / PENDIENTE DE PRUEBA EN IPHONE**: no hay dispositivo ni Safari iOS disponible; persistencia, táctil real y rotación física siguen sin verificar en iPhone.

## [2026-12-19] - Auditoría de configuración Android
### Changed
- Añadido `display/window/handheld/orientation=0` en `game/project.godot` para fijar la orientación horizontal en dispositivos portátiles, conservando el canvas lógico 720×1280 y el estiramiento `canvas_items` + `expand`.

### Validation
- Regenerado `build/android/ProjectNexus.apk` (50,431,222 bytes) en modo debug desde el código actual.
- `aapt2` confirma paquete `com.projectnexus.level1`, código nativo `arm64-v8a` y `android:screenOrientation=0`.
- `game/tests/run_tests.gd`: 1034 passed, 1 failed; el fallo del catálogo de mazos ya estaba presente en la entrada anterior.
- Auditoría de layout: 9 avisos `[SMALL]` preexistentes en un `CheckButton` de colección; sin desbordamientos.
- No se probó instalación ni funcionamiento en dispositivo o emulador.

## [2026-12-18] - Visualización ampliada de cartas consultadas
### Changed
- Explorador de Vanguardia muestra la carta superior del mazo con una instancia independiente y ampliada de `CardView`, conservando ilustración, marco de facción, nombre, coste, estadísticas, rareza y texto.
- Drone Explorador mantiene la confirmación de privacidad; tras aceptar, muestra la carta revelada con el mismo componente visual real y la elimina al cerrar.
- El panel de decisión solo se amplía para la consulta con carta; el panel de fusión conserva su tamaño anterior.

### Validation
- Godot headless: 1034 passed, 1 failed. El fallo restante es el preexistente de orientación horizontal; no se ejecutaron pruebas GUI manuales.

## [2026-12-18] - Corrección de ocho incidencias de cartas nuevas
### Fixed
- Larva Parasitaria usa una identidad de token independiente sin `ON_DEATH`; el motor eliminó el fallback duplicado y no reproduce el token si el tablero estaba lleno al morir.
- La UI deja de pedir objetivo manual para efectos automáticos (`self`, AoE y `none`); el panel de decisión se construye una sola vez, se reutiliza entre partidas y muestra la carta almacenada en `pending_choice`.
- La fusión revalida que el candidato sigue en el tablero y conserva `EVOLUCIONAR` antes de resolverse; las opciones y la cancelación enlazan `instance_id` sin capturas ambiguas.
- El escaneo privado incluye el tipo esperado por la UI y conserva la pantalla de privacidad; `UnitView` refleja el ATQ efectivo de la aura sin duplicar reglas en el motor.

### Added
- Suites de regresión `new_card_corrections` y `new_card_ui_corrections` para los ocho casos corregidos.

### Validation
- Godot headless: 1014 passed, 1 failed. Baseline anterior: 925 passed, 1 failed. El fallo restante es el preexistente de orientación horizontal; no se ejecutaron pruebas GUI manuales.

## [2026-12-16] - Corrección de arte de cartas desplegadas
### Fixed
- Las unidades desplegadas conservan ahora el ID, tipo, rareza y ruta de arte opcional de la carta original. La vista de campo y la ficha ampliada desde el campo vuelven a mostrar la misma ilustración que la carta en la mano.
- `UITheme.art_path_for_card` usa `card_id` como respaldo para instantáneas de unidad creadas antes de esta corrección.

### Added
- Regresión que compara la textura de arte renderizada por `CardView` y `UnitView`, verifica la preservación de campos al invocar una unidad y cubre overrides de arte y unidades heredadas.

### Validation
- Godot: 835 passed, 0 failed. Python simulations: 12 passed. UI flow: 17 passed. Layout: 0 issues. Screenshot QA: 19 baseline and 36 landscape checks passed.

## [2026-12-16] - Orientación horizontal y tablero de combate completo
### Changed
- Android queda bloqueado a horizontal mediante `window/handheld/orientation=0` y `screen/orientation=0` en el preset de exportación. La configuración es global: menú, combate, colección, mazos, sobres, misiones, ajustes y banners de resultado comparten el bloqueo. Windows y el editor conservan su comportamiento.
- El layout ancho devuelve a las dos filas de tablero la altura completa de 218 px lógicos, mantiene comandantes de 156 px, coloca estado y pista en una sola fila compacta y calcula la altura y escala de la mano desde el espacio restante. La mano se reconstruye cuando cambia su escala y los botones de acción miden 48 px.
- Las unidades desplegadas conservan su cara de carta y sus etiquetas de nombre, estadísticas y estado dentro de la zona; no se redujeron tamaños aprobados en fases anteriores.

### Added
- Suite `phase15_2_landscape` para 1280×720, 1920×1080, 2340×1080 y 2400×1080, con comprobaciones de unidades, etiquetas, mano, controles y pantallas del hub.
- `tools/verify_landscape_screenshots.py` y 84 capturas reales del motor con prefijo `phase15_landscape_*`, validadas en los cuatro tamaños solicitados.
- Cobertura del auditor de layout para tamaños físicos y para los canvas lógicos expandidos por `canvas_items`/`expand`.

### Fixed
- El auditor de layout consultaba el viewport en la ventana raíz y abortaba sus comprobaciones sin reportar fallos. Ahora consulta el control instanciado y aplica el mismo suelo de 48 px en horizontal.

### Validation
- Godot: 817 passed, 0 failed. UI flow: 17 passed. Python simulations: 12 passed. Layout: 0 issues en nueve tamaños. Screenshot QA: 19 capturas base y 36 capturas horizontales. APK debug exportado con manifiesto `screenOrientation=0x0`. Sin cambios a reglas, cartas, IA, economía ni guardado.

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
