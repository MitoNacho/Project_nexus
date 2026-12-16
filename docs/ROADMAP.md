# ROADMAP — Project Nexus

## Level 1

| Phase | Name | Status |
|---:|---|---|
| 0 | Initialization and architecture | COMPLETED |
| 1 | Combat engine and rules | COMPLETED |
| 2 | Data-driven card catalogue | COMPLETED |
| 3 | Combat interface | COMPLETED |
| 4 | Art and presentation foundation | COMPLETED |
| 5 | AI | COMPLETED |
| 6 | Collection and deck builder | COMPLETED |
| 7 | Economy and packs | COMPLETED |
| 8 | Progression | COMPLETED |
| 9 | Balance simulator | COMPLETED |
| 10 | Persistence and QA | COMPLETED |
| 11 | Windows and Android export preparation | COMPLETED (artifact-checked) |
| 12 | Level 1 audit | COMPLETED |
| 13.0 | Visual audit and architecture | COMPLETED |
| 13.1 | Design tokens and shared components | COMPLETED |
| 13.2 | Card system and original art | COMPLETED |
| 13.3 | Battlefield redesign | COMPLETED |
| 13.4 | Combat animations and effects | COMPLETED |
| 13.5 | Menu and metagame redesign | COMPLETED |
| 13.6 | Integration, responsive layout, and optimization | COMPLETED |
| 13.7 | Visual QA and regression | COMPLETED |
| 14 | Readability and card presentation | COMPLETED |
| 15 | Large-format collection and combat cards | COMPLETED |
| 15.1 | Portrait layout hardening | COMPLETED |
| 15.2 | Angular card frame restyle | COMPLETED |
| 15.3 | Combat turn and restart safety | COMPLETED |
| 15.4 | Orbital combat HUD and card text fit | COMPLETED |

Phases 13–15.4 did not change the combat engine, card rules, AI decisions, or
economy probabilities. See `PROJECT_STATUS.md`, `TEST_REPORT.md`, and
`UI_VISUAL_SYSTEM.md` for the verification evidence and remaining limits.

## Dependencies

- Phase 1 depends on phase 0.
- Phase 2 depends on phase 1.
- Phase 3 depends on phases 1 and 2.
- Phase 4 depends on phase 3.
- Phase 5 depends on phases 1 and 2.
- Phase 6 depends on phase 2.
- Phase 7 depends on phases 2 and 6.
- Phase 8 depends on phases 6 and 7.
- Phase 9 depends on phases 1, 2, and 5.
- Phase 10 depends on phases 6, 7, and 8.
- Phase 11 depends on phases 3 and 10.
- Phase 12 depends on all Level 1 phases.
- Phase 13 builds on phases 3, 4, and 6–8.
- Phase 14 builds on phase 13.
- Phase 15 builds on phase 14.
- Phase 15.1 builds on phase 15 (portrait layout regression fixes).

## Future scope

Playable installations, crafting, more cards and factions, online multiplayer
(FastAPI/PostgreSQL/Supabase), campaign mode, and ranked seasons remain outside
Level 1.
