# TDD — Arquitectura Técnica (Level 1)

## 1. Stack
- Motor: Godot 4.3 (GDScript). Proyecto en `game/`.
- Datos: JSON (`game/data/cards/*.json`).
- Tests: GDScript (script runner headless) + tests Python auxiliares para simulación/balance.
- Herramientas: Git, Python 3.14.5 (instalado). Godot 4.3 stable (descargado localmente para headless tests).

## 2. Estructura de proyecto
```
project_nexus/
  AGENTS.md
  docs/ (GDD, TDD, GAME_RULES, CARD_DESIGN, ECONOMY, ART_DIRECTION, ROADMAP, PROJECT_STATUS, TEST_REPORT, DECISIONS, CHANGELOG)
  game/
    project.godot
    scenes/ (main_menu, combat, collection, deck_builder, pack_opening, ui components)
    scripts/
      core/    (GameState, PlayerState, TurnManager, CombatEngine, ActionValidator, BoardManager, DeckManager)
      cards/   (CardData, CardDatabase, EffectResolver, CardValidator)
      ai/      (AIController, AIProfiles)
      systems/ (SaveSystem, EconomySystem, ProgressionSystem, MissionSystem, PackSystem)
      ui/      (scene controllers)
    data/cards/ (json catalog)
    assets/ (placeholders organizados)
    tests/ (GDScript test runner + test suites)
  tools/ (simulador balance Python)
```

## 3. Principios de arquitectura
- **Motor de combate independiente de UI**: `scripts/core` y `scripts/cards` no dependen de nodos de escena. Reciben/retornan datos y señales/estructuras.
- **Acciones validadas**: toda acción pasa por `ActionValidator`/`CombatEngine`. La UI solo solicita acciones.
- **Data-driven**: cartas en JSON; efectos referenciados por id + params.
- **Determinismo**: RNG inyectable con seed para tests y simulaciones.
- **Estado explícito**: GameState serializable para debug/tests.

## 4. Módulos core
- `CardData` (Resource/RefCounted): id, name, faction, type, rarity, cost, attack, health, effects[], text.
- `CardDatabase`: carga JSON, valida, indexa por id/facción/tipo.
- `EffectResolver`: ejecuta efectos por tipo (`damage`, `aoe_damage`, `heal`, `draw`, `shield`, `buff`). Sin scripts por carta.
- `PlayerState`: hp, max_hp, energy, max_energy, deck, hand, board, graveyard, fatigue counter.
- `GameState`: players[2], current_player, turn_number, phase, rng, log, winner.
- `DeckManager`: shuffle, draw, fatigue (configurable), mill.
- `BoardManager`: max 5 slots, summon, remove, get valid targets.
- `ActionValidator`: can_play_card, can_attack, legal targets, resource checks.
- `CombatEngine`: apply_action (play_card, attack, end_turn), resolve combat, resolve effects, check win, emit results.
- `TurnManager`: start_turn (increment energy cap, refill, draw, reset attacks/summon sickness flags).

## 5. Modelo de acciones
Acciones discretas:
- `PLAY_CARD` {player, card_hand_index, target?}
- `ATTACK` {player, attacker_board_index, target_type: COMMANDER|UNIT, target_index?}
- `END_TURN` {player}

El engine devuelve `ActionResult {ok, error, events[]}` para que UI/tests lo consuman.

## 6. Sistema de efectos
Formato JSON:
```json
{"type":"damage","target":"enemy_unit_or_commander","amount":3}
{"type":"aoe_damage","target":"all_enemy_units","amount":2}
{"type":"heal","target":"friendly_commander","amount":4}
{"type":"draw","amount":2}
{"type":"shield","amount":2}
{"type":"buff","target":"friendly_unit","attack":2,"health":2}
```
Resolver aplica sobre GameState; validación de targets previa.

## 7. Persistencia
- `user://save/profile.json`, `collection.json`, `decks.json`, `progression.json`, `settings.json`.
- Escritura atómica: escribir a temp + rename.
- Validación de esquema/versión; backup `.bak`.
- Manejo de archivos faltantes/corruptos: recuperar defaults seguros sin crashear.

## 8. AI
- `AIController` recibe GameState + player_id y devuelve acción válida.
- Usa el mismo `CombatEngine`/`ActionValidator`.
- Heurísticas por dificultad (easy/normal/hard), deterministas con RNG seed.
- Sin servicios externos.

## 9. UI
- Escenas Godot desacopladas; controladores llaman al engine.
- Señales/refresh desde estado.
- Layout portrait (720x1280 base) con escalado.

## 10. Testing
- Tests GDScript ejecutables en headless: `godot --headless --path game -s res://tests/run_tests.gd`.
- Suites: core combat, cards/effects, deck validation, economy/packs, save/load, AI legality, regression.
- Python: simulador de balance en `tools/simulate_balance.py` (usa lógica espejo o invoca godot headless por lotes; para Nivel 1 se implementa simulador Python independiente fiel a reglas para análisis rápido).

## 11. Versionado y convenciones
- GDScript: snake_case funciones/vars, PascalCase clases, constantes UPPER_SNAKE.
- Un script por responsabilidad.
- Commits pequeños por fase.

## 12. Decisiones técnicas clave
- Sin autoloads mágicos para lógica core; instanciación explícita.
- IDs de cartas string estables (`une_infantry_01`).
- Seed RNG almacenado en GameState para replay/debug.
