# DECISIONS — Project Nexus

## 2026-12-11
- **D-001 (Entorno):** Godot 4.x no estaba instalado. Se descargó `Godot_v4.3-stable_win64.exe` desde release oficial a `%TEMP%/opencode/godot` para ejecutar tests headless. No se añade al repo.
- **D-002 (Stack):** Godot 4.3 stable + GDScript. Python 3.14.5 disponible para herramientas.
- **D-003 (Estructura):** Proyecto Godot dentro de `game/` para separar docs/tools.
- **D-004 (Tests):** Runner GDScript headless (`res://tests/run_tests.gd`) como fuente de verdad; Python para simulación de balance.
- **D-005 (Combate):** Jugador 1 comienza por defecto; seed RNG configurable. Fatiga incremental (1,2,3...). Mano llena quema carta robada.
- **D-006 (Persistencia):** JSON en `user://save/` con escritura atómica y backup.
- **D-007 (Assets):** Placeholders originales generados por código/colores; sin assets con copyright.
