# ROADMAP — Project Nexus

## Nivel 1 (objetivo actual)
| Fase | Nombre | Estado |
|---:|---|---|
| 0 | Inicialización y arquitectura | IN_PROGRESS |
| 1 | Motor de combate | NOT_STARTED |
| 2 | Sistema de cartas data-driven | NOT_STARTED |
| 3 | Interfaz visual de combate | NOT_STARTED |
| 4 | Arte y presentación | NOT_STARTED |
| 5 | IA | NOT_STARTED |
| 6 | Colección y constructor de mazos | NOT_STARTED |
| 7 | Economía y sobres | NOT_STARTED |
| 8 | Progresión | NOT_STARTED |
| 9 | Balance y simulación | NOT_STARTED |
| 10 | Guardado y QA | NOT_STARTED |
| 11 | Export Android/PC | NOT_STARTED |
| 12 | Auditoría final y release | NOT_STARTED |

## Dependencias clave
- F1 depende de F0.
- F2 depende de F1.
- F3 depende de F1+F2.
- F4 depende de F3.
- F5 depende de F1+F2 (puede integrarse con F3).
- F6 depende de F2.
- F7 depende de F2+F6.
- F8 depende de F6+F7.
- F9 depende de F1+F2+F5.
- F10 depende de F6+F7+F8.
- F11 depende de F3+F10.
- F12 depende de todas.

## Fases futuras (post Nivel 1)
- Instalaciones jugables.
- Crafting.
- Más cartas y facciones.
- Multijugador online (FastAPI + PostgreSQL + Supabase).
- Modo campaña.
- Ranked/season.
