# CHANGELOG — Project Nexus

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
