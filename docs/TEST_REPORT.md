# TEST REPORT ? Project Nexus

## ?ltima ejecuci?n (real)
- Fecha: 2026-12-12
- Comando GDScript: `C:\Users\Nacho\AppData\Local\Temp\opencode\godot\Godot_v4.3-stable_win64_console.exe --headless --path game -s res://tests/run_tests.gd`
- Resultado GDScript: **PASS (340 passed, 0 failed)**
- Comando Python: `python -m tools.run_sim_tests`
- Resultado Python: **PASS (12 passed, 0 failed)**

## Suites a?adidas/actualizadas (cierre t?cnico)
| Suite | Resultado | Detalle |
|---|---|---|
| smoke + core_sanity | PASS | Base proyecto Godot/headless. |
| phase1_setup/play/combat/victory_fatigue/effects/full_game | PASS | Motor de combate y reglas base. |
| phase2_cards | PASS | Cat?logo 50 cartas + validaci?n. |
| phase3_ui_smoke | PASS | Carga/instancia escenas principales. |
| phase5_ai | PASS | IA easy/normal/hard termina partidas y juega legal. |
| phase6_collection_deck | PASS | Colecci?n/mazo/validaci?n/save-load. |
| phase7_economy_packs | PASS | Econom?a/sobres/duplicados/save-load. |
| phase9_sim_equivalence_fixture (GDScript) | PASS | 2 casos scriptados generados por Python (`shuffle_decks=false`) con mismo resultado final. |
| phase10_persistence_audit (GDScript) | PASS | Roundtrip sistemas; corrupci?n primaria->backup; archivo vac?o; tmp residual; recompensa duplicada bloqueada tras reinicio. |
| tools.run_sim_tests (Python) | PASS | Determinismo por seed, 30 sims mixtas, CSV/JSON, comparaci?n, invariantes, l?mites de copias, sanity IA. |

## Simulaci?n/balance (evidencia)
- Comando: `python -m tools.sim.simulator --games 200 --seed 12345 --p0-faction UNE --p1-faction XENOS --difficulty0 normal --difficulty1 normal --out tools/reports --label baseline_une_vs_xenos_n_n`
- Resumen: 200 partidas, UNE 66% (132) vs XENOS 34% (68), empates 0, avg turns 13.03, p90 18, max 25.
- Artefactos: `tools/reports/baseline_une_vs_xenos_n_n.json`, `.csv` (summary/cards/games).

## Validaci?n visual (runtime Godot)
- Comando: `C:\Users\Nacho\AppData\Local\Temp\opencode\godot\Godot_v4.3-stable_win64_console.exe --path game --script res://tests/gui_capture.gd`
- Resultado: capturas generadas en `tools/screenshots/`:
  - `main_menu.png`
  - `meta.png`
  - `combat_start.png`
  - `combat_card_selected.png`
  - `combat_after_end_turn.png`
- Limitaci?n: validaci?n automatizada de render/arranque de escenas y acciones b?sicas; **no** sustituye playtest manual humano completo ni prueba en Android t?ctil real.

## Exportaci?n
- Templates oficiales instalados: `%APPDATA%\Godot\export_templates\4.3.stable` (Godot 4.3.stable).
- Windows export (real): `Godot_v4.3-stable_win64_console.exe --headless --path game --export-release "Windows Desktop" C:\Users\Nacho\project_nexus\build\windows\ProjectNexus.exe`
  - Resultado: **OK** (artefacto generado).
  - Artefacto: `build/windows/ProjectNexus.exe` (84,301,792 bytes, 2026-12-12 17:16:21).
  - Smoke: lanzamiento GUI manual completo no automatizado en este entorno; no se reclama playtest humano completo.
- Android export (real): `Godot_v4.3-stable_win64_console.exe --headless --path game --export-debug "Android" C:\Users\Nacho\project_nexus\build\android\ProjectNexus-debug.apk`
  - Resultado: **OK** (APK generado y firmado con debug keystore).
  - Artefacto: `build/android/ProjectNexus-debug.apk` (24,556,035 bytes, 2026-12-12 17:17:25).
  - Verificaci?n herramienta: `aapt dump badging` OK (`package: name='com.projectnexus.level1' versionCode='1' versionName='0.1.0' ... application-label:'Project Nexus'`).
  - Dispositivos/emulador: `adb devices` sin dispositivos adjuntos; no se ejecut? en emulador/dispositivo real.

## Historial
| Fecha | Fase | Suite | Resultado | Detalle |
|---|---|---|---|---|
| 2026-12-11 | 0 | smoke + core_sanity | PASS | 11/11 |
| 2026-12-11 | 1 | smoke + core_sanity + phase1_* | PASS | 92/92 |
| 2026-12-12 | 2 | + phase2_cards | PASS | 121/121 |
| 2026-12-12 | 3/5/6/7 parcial | + phase3_ui_smoke + phase5_ai + phase6_collection_deck + phase7_economy_packs | PASS | 307/307 |
| 2026-12-12 | 9/10 + integraci?n | + phase9_sim_equivalence_fixture + phase10_persistence_audit + python sim tests | PASS | 340/340 GDScript, 12/12 Python |
| 2026-12-12 | 11 cierre | export Windows + Android debug | PASS (artefactos) | `.exe` y `.apk` generados; smoke dispositivo/emulador no disponible |
