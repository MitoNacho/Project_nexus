# TEST REPORT — Project Nexus

## Última ejecución
- Fecha: 2026-12-12
- Fase: 2 — Sistema de cartas data-driven
- Comando: Godot_v4.3-stable_win64_console.exe --headless --path game -s res://tests/run_tests.gd
- Resultado: PASS (121 passed, 0 failed)

## Detalle Fase 2
| Test/área | Resultado |
|---|---|
| Carga 
es://data/cards/core_set.json | PASS |
| Conteo catálogo = 50 | PASS |
| Sin errores de validación | PASS |
| IDs representativos presentes (UNE/XENOS/NEXUS/NEUTRAL) | PASS |
| Conteo por facción 14/14/14/8 | PASS |
| Mínimos de tipo (units/tech) | PASS |
| Cobertura de 6 efectos (damage/aoe/heal/draw/shield/buff) | PASS |
| Sin IDs duplicados | PASS |
| Campos básicos saneados | PASS |
| Rechazo carta inválida | PASS |
| Rechazo ID duplicado | PASS |
| Rechazo efecto desconocido | PASS |
| Partida inicia con mazos del catálogo y progresa turnos | PASS |

## Regresiones
- Fase 0 (smoke/core_sanity): PASS
- Fase 1 (phase1_*): PASS

## Historial
| Fecha | Fase | Suite | Resultado | Detalle |
|---|---|---|---|---|
| 2026-12-11 | 0 | smoke + core_sanity | PASS | 11/11 |
| 2026-12-11 | 1 | smoke + core_sanity + phase1_* | PASS | 92/92 |
| 2026-12-12 | 2 | + phase2_cards | PASS | 121/121 |
