# PROJECT STATUS — Project Nexus

## Estado general
- Fase actual: Fase 2 — Sistema de cartas data-driven (iniciando)
- Estado global: EN PROGRESO
- Última actualización: 2026-12-11
- Último test exitoso: 2026-12-11 — Fase 1 completa (92 passed, 0 failed), Godot 4.3-stable headless

## Resumen
Fase 0 completada (estructura/docs/proyecto Godot/smoke tests). Fase 1 completada: motor de combate core independiente de UI con validación de acciones, turnos, energía, mazo/mano/tablero, combate, efectos base, fatiga, victoria y simulación completa headless.

## Fases
| Fase | Estado | Notas |
|---:|---|---|
| 0. Inicialización y arquitectura | COMPLETED | Smoke + estructura + docs. 11/11 PASS. |
| 1. Motor de combate | COMPLETED | Core engine + 92/92 tests PASS (incluye regresión smoke). |
| 2. Sistema de cartas data-driven | IN_PROGRESS | Próximo: CardDatabase, validador JSON, catálogo 50 cartas, efectos. |
| 3. Interfaz visual de combate | NOT_STARTED | |
| 4. Arte y presentación | NOT_STARTED | |
| 5. IA | NOT_STARTED | |
| 6. Colección y constructor de mazos | NOT_STARTED | |
| 7. Economía y sobres | NOT_STARTED | |
| 8. Progresión | NOT_STARTED | |
| 9. Balance y simulación | NOT_STARTED | |
| 10. Guardado y QA | NOT_STARTED | |
| 11. Export Android/PC | NOT_STARTED | |
| 12. Auditoría final y release | NOT_STARTED | |

## Baseline técnico
- SO: Windows (win32)
- Git: 2.46.0.windows.1
- Python: 3.14.5
- Godot: 4.3-stable official (win64) descargado en %TEMP%\opencode\godot para pruebas headless; no incluido en repo.
- Android SDK / export templates: NO verificados/instalados (bloqueo potencial para Fase 11).

## Issues abiertos
- No hay Godot instalado en PATH del sistema (se usa binario temporal descargado).
- Export Android/PC bloqueado hasta disponer de export templates/SDK/JDK.
- Los assets son placeholders.

## Próxima acción
Fase 2: implementar CardDatabase (carga/índice/validación JSON), esquema de efectos, catálogo inicial >=40 cartas (objetivo 50) para U.N.E./XENOS/NEXUS/NEUTRAL, y tests de carga/validación/efectos/regresión.
