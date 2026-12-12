# PROJECT STATUS ? Project Nexus

## Estado general
- Fase actual: Fase 12 ? Auditor?a y cierre Level 1 (con bloqueos externos de export)
- Estado global: EN PROGRESO (cierre t?cnico offline casi completo; export Android/Windows no validado por entorno)
- ?ltima actualizaci?n: 2026-12-12
- ?ltimo test exitoso: 2026-12-12 ? GDScript 340/340 PASS; Sim Python 12/12 PASS

## Resumen ejecutivo
- Fases 0-2: completadas y estables.
- Fase 9: implementada (simulador Python reproducible + reportes CSV/JSON + comparaci?n + detecci?n de outliers + fixture de equivalencia ejecutada en tests Godot).
- Fases 3-8: implementadas a nivel funcional/c?digo (combate, meta/colecci?n/mazos/sobres/progresi?n, IA 3 dificultades, recompensas al terminar partida, guardado). Queda validaci?n manual GUI humana completa y pulido visual adicional.
- Fase 10: auditor?a de persistencia reforzada (tmp+flush+backup+verificaci?n, corrupci?n/incompleto/tmp residual, no recompensa duplicada por match_id, roundtrip de sistemas). PASS en tests.
- Fase 11: bloqueada por entorno (sin export templates Windows/Android, sin JDK/Android SDK, sin rcedit configurado). Se dej? export_presets.cfg preparado.
- Fase 12: auditor?a t?cnica ejecutada; no se declara Level 1 ?release final exportado? por bloqueos externos.

## Fases
| Fase | Estado | Notas |
|---:|---|---|
| 0. Inicializaci?n y arquitectura | COMPLETED | Smoke + estructura + docs. |
| 1. Motor de combate | COMPLETED | Core engine + tests PASS. |
| 2. Cartas data-driven | COMPLETED | 50 cartas, validator/DB, tests PASS. |
| 3. Interfaz visual de combate | IN_PROGRESS (funcional) | Escena combate conectada al engine, selecci?n/clicks, jugar/atacar/end turn, log, victoria/derrota, carga mazo seleccionado. Captura GUI automatizada OK. Falta playtest manual fino. |
| 4. Arte y presentaci?n | IN_PROGRESS (placeholder mejorado) | Identidad por facci?n/colores en UI y carta; icono/logo base; sin arte final externo. |
| 5. IA | IN_PROGRESS (validada por tests/sim) | Easy/normal/hard completas y legales; diferencias observadas en simulaci?n. Falta tuning fino por telemetr?a mayor. |
| 6. Colecci?n y constructor de mazos | IN_PROGRESS (funcional) | Colecci?n, filtros/b?squeda, crear/editar/seleccionar/borrar, validaci?n copia/facci?n/tama?o. UI program?tica. |
| 7. Econom?a y sobres | IN_PROGRESS (funcional) | CG, compra sobre, apertura, recompensa por partida, no duplicado por match_id, persistencia. |
| 8. Progresi?n | IN_PROGRESS (funcional) | Perfil/XP/nivel/misiones y claim con cr?dito a econom?a; integraci?n al fin de partida. |
| 9. Balance y simulaci?n | COMPLETED | 	ools/sim/ + CLI + reportes CSV/JSON + comparaci?n + outliers + tests Python + fixture equivalencia Godot. |
| 10. Guardado y QA | COMPLETED (offline) | SaveSystem endurecido; tests corrupci?n/backup/tmp/duplicados/roundtrip. |
| 11. Export Android/PC | BLOCKED (entorno) | Sin templates/SDK/JDK/rcedit. Export Windows intentado y fall? por falta de templates. game/export_presets.cfg creado. |
| 12. Auditor?a final y release | IN_PROGRESS | Auditor?a t?cnica hecha; release bloqueado por export real. |

## Evidencia de validaci?n
- GDScript headless: 340 passed, 0 failed (game/tests/run_tests.gd).
- Python sim tests: 12 passed, 0 failed (python -m tools.run_sim_tests).
- Simulaci?n baseline: 	ools/reports/baseline_une_vs_xenos_n_n.* (200 juegos, seed 12345, normal/normal).
- Capturas GUI runtime Godot: 	ools/screenshots/main_menu.png, meta.png, combat_start.png, combat_card_selected.png, combat_after_end_turn.png.

## Bloqueos externos (reales)
- No hay export templates Godot 4.3 instalados en %APPDATA%\Godot\export_templates\4.3.stable.
- No hay javac/JDK ni db/Android SDK detectados en PATH.
- 
cedit no configurado (adem?s faltan templates Windows).
- Por eso no se gener? ni valid? .exe exportado ni .apk.

## Pr?xima acci?n recomendada (cuando haya entorno)
1. Instalar Godot export templates 4.3.stable (Windows + Android).
2. Instalar/configurar JDK + Android SDK + aceptar licencias; configurar rutas en Godot Editor.
3. Configurar rcedit para Windows.
4. Exportar Windows/Android, ejecutar smoke manual y registrar hashes/resultados en docs/TEST_REPORT.md.

## Checkpoints Git
- 7c783c6 checkpoint: phase 0-1 baseline (docs, godot project, core combat engine, tests)
- e9b1bf7 checkpoint: phase 2 card database, validator, core catalog, tests
- 3d6c02 checkpoint: partial phase3-7 systems/ui (combat meta ai economy collection save) + tests
- c8ef39a checkpoint: integrate deck selection and match rewards into combat flow
