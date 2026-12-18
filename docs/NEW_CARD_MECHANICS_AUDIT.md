# Auditoría técnica y especificación - Nuevas mecánicas de cartas (Fase 16.0)

## 1. Resumen ejecutivo

**Estado general:** el motor actual soporta bien el flujo base de CCG de Nivel 1 (jugar carta, invocar unidad, atacar, daño/escudo/curación/buff/robo, validación básica, IA simple, UI de selección de objetivos), pero **no está preparado para implementar directamente las 30 mecánicas nuevas** sin ampliar la arquitectura.

- **Reutilizable ya:** resolución de efectos de cartas (`damage`, `aoe_damage`, `heal`, `draw`, `shield`, `buff`), validación de objetivos por efecto, summon básico, daño con escudo (comandante y unidad en combate), eliminación de muertos, detección de victoria, barajado determinista RNG (`GameState.rng`), límite de tablero (`MAX_BOARD=5`), UI de selección de objetivos y overlay de inspección.
- **Faltantes críticos:** sistema de eventos/triggers (solo existe log de eventos, no hooks reactivos), auras dinámicas, buffs temporales "hasta fin de turno", ON_PLAY en unidades con elección/flujo especial, ON_DEATH, ON_TURN_START, selección de objetivos para efectos de unidades al entrar, invocación de fichas por efecto, fusión, retorno al mazo + rebarajado + invocación desde mano por habilidad, reducción de daño por turno (Fortaleza), modificación de mazo/orden ("top deck"), revelado privado al jugador, prevención de muerte/curación condicional por combate, y soporte IA/UI para nuevas decisiones.
- **Riesgo arquitectónico principal:** hoy los efectos se resuelven de forma inmediata y casi sin contexto (solo `resolve_effects` al jugar carta). Las nuevas mecánicas requieren un **dispatcher de eventos** con orden de resolución, fuente/objetivo, prevención de recursión y consultas de estado (auras, daño recibido este turno, combate actual).

**Conclusión:** se recomienda implementar primero infraestructura (eventos, stats efectivas/auras, hooks de daño/muerte/turno, generación de tokens, selección/cola de decisiones) y después cartas por oleadas. No hay que duplicar `EffectResolver` ni los 6 efectos existentes; hay que extenderlos y añadir capas de orquestación.

## 2. Inventario de capacidades existentes

| Sistema / capacidad | Estado real | Referencia | Notas / limitaciones |
|---|---|---|---|
| Modelo de carta (`id/name/faction/type/rarity/cost/attack/health/effects/text`) | Implementado | `game/scripts/cards/card_data.gd` (`CardData.from_dict/to_dict`) | No incluye campos para triggers, token_id, flags de aura, on_death, on_turn_start, choices, fusion, etc. |
| Carga/validación JSON de cartas | Implementado | `game/scripts/cards/card_database.gd`, `game/scripts/cards/card_validator.gd` | Validador acepta solo `damage, aoe_damage, heal, draw, shield, buff` y targets conocidos; rechazará mecánicas nuevas. |
| Efecto `damage` (single target) | Implementado | `effect_resolver.gd:_apply_damage` | Requiere target explícito; si falta -> `effect_failed`. No dispara hooks ON_DAMAGE_RECEIVED. |
| Efecto `aoe_damage` | Implementado | `effect_resolver.gd:_apply_aoe_damage` | Soporta `all_enemy_units` (default) y `all_units`. Daña unidades por iteración directa; no pasa por pipeline de daño con modificadores previos. |
| Efecto `heal` | Implementado | `effect_resolver.gd:_apply_heal` | Soporta comandante/unidad; cap a `max_health/hp`. Default friendly/enemy commander según spec. |
| Efecto `draw` | Implementado | `effect_resolver.gd:_apply_draw` + `deck_manager.gd:draw_card` | Roba N cartas; maneja fatiga y burn por mano llena. No permite "mirar top" ni reordenar. |
| Efecto `shield` | Implementado | `effect_resolver.gd:_apply_shield` | Suma escudo a unidad/comandante. No hay "conceder escudo existente a otro" como acción especial; es grant por amount. |
| Efecto `buff` | Implementado | `effect_resolver.gd:_apply_buff` | Suma ATQ/VIDA y también aumenta `max_health` al buffear vida (`max_health += hp_bonus`). Es permanente en stats de instancia; no hay duración ni fuente. |
| Objetivos de efectos | Implementado (básico) | `action_validator.gd:_effect_needs_target/_validate_effect_target` | Solo targets de carta jugada; no valida objetivos para habilidades on-play de unidades ni elecciones múltiples. |
| Invocación de unidad | Implementado | `board_manager.gd:summon_unit` | Crea instancia con `instance_id`, `can_attack=false` (summoning sickness), `attacks_this_turn=0`, copia efectos/text. No dispara trigger ON_PLAY/ON_UNIT_SUMMONED. |
| Límite tablero 5 | Implementado | `GameState.MAX_BOARD=5`, `board_manager.gd:can_summon`, `action_validator` | Correcto para invocaciones parciales futuras (habrá que permitir "invocar hasta llenar"). |
| Ataque y daño de combate | Implementado | `combat_engine.gd:attack/_apply_damage_to_unit` | Daño simultáneo unidad-unidad; atacante puede golpear comandante. No hay eventos ON_COMBAT_KILL/SURVIVE. Usa pipeline de daño local duplicado (no reutiliza EffectResolver para unidades). |
| Escudo en daño | Implementado | `combat_engine.gd:_apply_damage_to_unit`, `effect_resolver.gd:_apply_damage_to_unit/apply_damage_to_commander` | **Duplicación**: hay lógica de daño a unidad en `CombatEngine` y en `EffectResolver`. Comandante solo vía `EffectResolver.apply_damage_to_commander` desde engine. |
| Muerte/remoción | Implementado (básico) | `board_manager.gd:remove_dead` | Mueve a graveyard y loguea `unit_died`. No dispara ON_DEATH, no devuelve contexto rico para triggers encadenados. |
| Inicio/fin de turno | Implementado | `combat_engine.gd:_begin_turn/end_turn`, `turn_manager.gd` | Inicio da energía, resetea ataques, roba carta (excepto primer turno especial). No hay ON_TURN_START hooks para unidades. |
| Reset de ataques | Implementado | `board_manager.gd:reset_attacks_for_turn` | Pone `can_attack=true`, `attacks_this_turn=0` a todas las unidades del jugador. No considera buffs temporales ni estados especiales. |
| Barajado/mazo | Implementado | `deck_manager.gd:shuffle_deck/draw_card` | RNG determinista por `GameState.rng`. No hay insertar arriba/fondo, buscar carta, mover carta de mano a mazo. |
| Mano/privacidad | Parcial | `player_state.gd` (hand/deck arrays), `combat_ui.gd` renderiza solo mano local | La UI muestra mano del jugador local; la IA recibe estado completo en memoria (`engine.state`). No existe concepto de "revelado privado" ni de información oculta para IA/UI remota. |
| IA | Implementado (simple) | `ai/ai_controller.gd`, `combat_engine.gd:get_legal_actions` | IA elige jugadas/ataques con heurística; soporta target picking básico para efectos actuales. No soporta elecciones on-play (mirar top deck), fusión opcional, seleccionar carta revelada, ni decisiones de triggers. |
| UI selección objetivos | Implementado (cartas/ataques) | `ui/combat_ui.gd` | Selección de carta en mano + objetivo; ataque atacante->objetivo. No hay prompts genéricos (choice modal), ni selección para habilidades de unidad ya en mesa, ni reorder top/bottom. |
| Logs/eventos | Implementado como log | `game_state.gd:log_event`, llamadas en engine/effects/board/deck | Es auditoría/historial, no bus de eventos gameplay. Consumido por UI de log. |

## 3. Matriz de las 30 habilidades

Leyenda complejidad: **Baja** (ajuste acotado sobre sistema existente), **Media** (nuevo hook/sistema pequeño pero con integración), **Alta** (nuevo flujo, estado o decisiones con impacto transversal).

| # | Carta / habilidad | Trigger | Condiciones | Objetivo / elección | Efectos | Reutilizable | Falta | Dependencias | Complejidad |
|---|---|---|---|---|---|---|---|---|---|
| 1 | Explorador de Vanguardia — Reconocimiento | ON_PLAY (unidad) | Mazo propio no vacío | Jugador elige top o bottom | Mirar 1ª carta del mazo; mantener arriba o enviar al fondo | `deck` arrays, `GameState.rng` no necesario, UI overlay/log | Evento ON_PLAY para unidades, API ver tope mazo, mover carta top->bottom, prompt decisión jugador/IA, privacidad (no mostrar al rival) | Sistema eventos, sistema decisiones/choice, utilidades mazo | Alta |
| 2 | Fusilero de Asalto — Asalto coordinado | ON_PLAY | Existe otra unidad UNE aliada | Self | +1 ATQ hasta fin de turno | `buff` existe pero permanente; conteo de board | Buff temporal por turno, ON_PLAY, consulta "otra unidad UNE aliada", expiración en inicio/fin turno | Eventos, stats temporales | Media |
| 3 | Médico de Campaña — Reparación de combate | ON_PLAY | Hay unidad aliada válida (si no, no aplicar) | Unidad aliada seleccionada | Cura 2 | `heal` unidad existe | ON_PLAY con selección de objetivo para unidad, validación target friendly unit al jugar unidad, UI/IA target selection desde entrada | Eventos, targeting de on-play unitario | Media |
| 4 | Oficial Táctico — Liderazgo | Aura mientras en tablero | Otra unidad UNE aliada | Afecta otras UNE aliadas | +1 ATQ dinámico acumulable | Datos de facción/board | Sistema de auras dinámicas, cálculo ATQ efectivo, recalculo al entrar/salir/cambiar facción/stats, stack por fuente | Auras/stats efectivas, eventos board changes | Alta |
| 5 | Artillero Pesado — Fuego de cobertura | ON_PLAY | - | Todas unidades enemigas | 1 daño AoE enemigo | `aoe_damage` existe | ON_PLAY para unidades; reutilizar resolver AoE | Eventos ON_PLAY | Baja |
| 6 | Comando de Infiltración — Transporte | ON_ATTACK declarado/resuelto (según regla aprobada) | Sobrevive al ataque | Mano propia para unidad aleatoria | Si sobrevive, vuelve al mazo, baraja, invoca gratis unidad aleatoria de mano (cualquier coste/facción), no ataca inmediato | `shuffle_deck`, summon básico, ataque | **No implementar/cambiar**. Auditar: no se ve implementación en `combat_engine/board_manager/effect_resolver/card DB` (solo nombre `Comando Estelar` en JSON sin efecto). Falta trigger post-ataque, retorno a mazo, selección aleatoria en mano, summon ignorando coste, flag "no ataque inmediato" ya cubierto por summoning sickness pero flujo especial. | Eventos post-combat, utilidades mazo/hand, summon especial | Alta (pero bloqueada por "mantener mecánica aprobada") |
| 7 | Guardián Blindado — Fortaleza | ON_DAMAGE_RECEIVED (pre-damage) | Primera instancia de daño cada turno | Self | Reduce 1 daño; se consume aunque escudo absorba; reset al inicio turno propietario | Escudo/daño existe | Hook pre-daño, contador por turno/instancia en unidad, reset en turno propietario, orden reducción->escudo->vida, interacción con AoE/ataque/efectos | Pipeline daño, estado por turno | Alta |
| 8 | Francotirador Orbital — Disparo de precisión | ON_PLAY | Objetivo enemigo válido | Unidad enemiga seleccionada | 2 daño | `damage` existe | ON_PLAY + target selection para unidad | Eventos ON_PLAY, targeting | Media |
| 9 | Tanque de Asedio — Bombardeo | ON_PLAY | - | Todas unidades enemigas | 2 daño AoE | `aoe_damage` existe | ON_PLAY | Eventos ON_PLAY | Baja |
| 10 | Máquina de Guerra — Despliegue devastador | ON_PLAY | - | Todas unidades enemigas + comandante enemigo | 3 AoE + 3 comandante una vez | `aoe_damage`, daño comandante | ON_PLAY con efecto compuesto (AoE + commander damage). Orden explícito; asegurar una sola aplicación comandante | Eventos ON_PLAY, composición efectos | Media |
| 11 | Larva Parasitaria — Multiplicación | ON_DEATH | Hay espacio | Slot tablero propio | Invoca otra Larva 1/1 (token independiente), no ataca turno entrada | `summon_unit`, límite board | ON_DEATH hook, definición token/ficha, spawn al morir, evitar recursión infinita (nueva instancia no debe heredar "ya murió"?), manejo "si no hay espacio no invoca" | Eventos muerte, sistema tokens/summon | Alta |
| 12 | Cría del Enjambre — Instinto colectivo | Aura estática condicional | Otras Crías aliadas | Self/otras Crías | +1 ATQ por cada otra Cría aliada (dinámico) | Facción/id en board | Aura/bonificación dinámica basada en conteo de mismas cartas; recalculo al entrar/salir; evitar acumulación artificial | Auras/stats efectivas | Alta |
| 13 | Escupidor Ácido — Ácido corrosivo | ON_PLAY | Objetivo válido | Unidad enemiga seleccionada | 2 daño | `damage` existe | ON_PLAY + targeting | Eventos ON_PLAY | Media |
| 14 | Cazador Xenos — Depredador | ON_COMBAT_KILL | Destruyó unidad enemiga en combate; Cazador sobrevive | Self | Cura 2 | `heal` | Detectar muerte causada por combate, identificar atacante/defensor, hook post-combate antes/después de remove_dead con contexto supervivencia | Eventos combate/muerte | Alta |
| 15 | Bestia Acorazada — Caparazón regenerativo | ON_TURN_START (propietario) | Está dañada | Self | Cura 1 | `heal` | Hook inicio turno por unidad en board; condición damaged (`health < max_health`) | Eventos turno | Media |
| 16 | Devastador — Frenesí | ON_COMBAT_KILL | Destruyó unidad enemiga en combate | Self | +1 ATQ permanente | `buff`/mod stats | Evento kill en combate; buff permanente ATQ (sin max_health) | Eventos combate | Media |
| 17 | Reina de la Colmena — Proliferación | ON_PLAY | Espacios libres | Slots libres | Invoca hasta 2 Larvas 1/1 | summon, límite 5 | ON_PLAY + summon múltiple parcial, token Larva reutilizable | Tokens, summon por efecto | Media |
| 18 | Nube Corrosiva — Contaminación | ON_PLAY (tecnología existente como carta) | - | Enemigos AoE | 1 daño a todas unidades enemigas | **Ya existe carta/efecto** (`xenos_corrosive_cloud`) | Renombrar/ajustar datos de carta cuando se autorice contenido; motor ya soporta | Ninguna de motor | Baja |
| 19 | Alfa del Enjambre — Dominancia | Aura mientras en tablero | Otras unidades XENOS aliadas | Otras XENOS aliadas | +1 ATQ dinámico acumulable | Board/facción | Sistema auras acumulables por fuente; recalculo entrada/salida | Auras | Alta |
| 20 | Matriarca Evolucionada — Evolución del enjambre | ON_PLAY | Unidades XENOS aliadas presentes | Aliadas presentes | +1/+1 permanente a XENOS aliadas presentes; no futuras | `buff` | ON_PLAY iterando board filtrado por facción; aplicar buff permanente que también suba max_health/health actual. Confirmar si se incluye a sí misma (texto dice "todas las unidades XENOS aliadas presentes") | Eventos ON_PLAY | Media |
| 21 | Drone Explorador — Escaneo | ON_PLAY | Mano enemiga no vacía | Carta aleatoria mano enemiga | Revela solo al propietario; no roba/descarta/modifica | RNG determinista, hand arrays | Representación de "revelado privado" (UI local), acción sin mutar mano, evitar logs compartidos con identidad carta para ambos, IA no debe recibir info privilegiada del jugador humano en modo hotseat/local | Privacidad/reveal, UI overlay/log seguro | Alta |
| 22 | Unidad Sintética — Evolucionar | Acción activada / ON_PLAY choice (definir) | Otra unidad aliada elegible con EVOLUCIONAR | Unidad aliada elegible | Fusionar stats; conservar principal; absorber sin ON_DEATH; no transferir habilidades; misma posición; no ataque extra | Board slots, stats | Sistema de fusión completo, flags elegibilidad, UI selección objetivo de fusión, IA decisión, prevenir ON_DEATH/remoción normal, recalcular max/current hp clamp | Fusión, eventos muerte, UI/IA | Alta |
| 23 | Drone de Combate — Sobrecarga de armamento | ON_PLAY | - | Self | +2 ATQ permanente | `buff` | ON_PLAY self-buff (o efecto inmediato aplicado al summoned unit) | Eventos ON_PLAY / aplicar efecto a self | Baja |
| 24 | Ingeniero de Sistemas — Optimización | ON_PLAY | Unidad aliada seleccionada | Unidad aliada | +1 ATQ +1 VIDA permanente (max/current) | `buff` | ON_PLAY + target friendly unit | Eventos ON_PLAY, targeting | Media |
| 25 | Guardián de Datos — Firewall | ON_PLAY | Unidad aliada seleccionada y con/para escudo (según regla existente) | Unidad aliada | Concede escudo existente a una unidad aliada seleccionada | `shield` existe como grant amount | Interpretación: "concede el escudo existente" requiere target+source o grant de 1 escudo estándar? La regla dice "No crear un segundo sistema de escudos" - puede reutilizar `shield`; falta decisión de amount/origen. Necesita ON_PLAY target friendly unit. | Decisión menor de datos (amount/source), ON_PLAY | Media |
| 26 | Replicador Mecánico — Fabricación | ON_PLAY | Hay espacio | Slot tablero | Invoca token Drone de Combate 2/1 sin habilidades (ficha independiente) | summon, board limit | Definición de token no-carta-de-mazo, summon por efecto, asegurar que no usa carta normal 3/2 | Tokens, summon | Media |
| 27 | Núcleo de Inteligencia — Procesamiento | ON_TURN_START propio | Controla otra unidad NEXUS | Self | +1 ATQ permanente | stats, board scan | Hook inicio turno, condición otra unidad NEXUS viva | Eventos turno | Media |
| 28 | Centinela Autónomo — Adaptación | ON_COMBAT_SURVIVE | Participa en combate y sobrevive; 1 vez por combate | Self | +1 ATQ permanente | ataque resuelve daño simultáneo | Detectar participación en combate (atacante/defensor), supervivencia tras daño, flag por combate para evitar doble activación | Eventos combate | Alta |
| 29 | Arquitecto del Nexus — Sincronización | ON_PLAY | Unidades NEXUS aliadas presentes | Aliadas NEXUS presentes | +1 VIDA máxima y actual permanente; no futuras | `buff` vida | Iterar board por facción NEXUS y aplicar buff de vida (+max/+current). Confirmar auto-inclusión por "todas las unidades NEXUS aliadas presentes" | Eventos ON_PLAY | Media |
| 30 | NEXUS PRIME — Singularidad | ON_PLAY opcional | Unidad aliada elegible con EVOLUCIONAR existe | Opcional: unidad aliada elegible | Si fusiona: suma stats base fusión +2 ATQ adicionales; conserva identidad/habilidades PRIME; si no, queda 7/8 normal | summon, stats | Fusión opcional, elección UI/IA, aplicar bonificación +2 ATQ tras fusión, no ataque extra | Fusión, decisiones | Alta |

## 4. Sistemas que deben ampliarse

### 4.1 `EffectResolver` (`game/scripts/cards/effect_resolver.gd`)
- **Extender, no reemplazar.** Mantener `damage/aoe_damage/heal/draw/shield/buff`.
- Añadir soporte para: efectos aplicados a "self" (unidad recién invocada), efectos compuestos en orden, invocar token, modificar mazo (top/bottom), curar con clamp usando `max_health` ya existente, y buff temporales (si se modelan como efecto).
- Unificar lógica de daño a unidad con `CombatEngine._apply_damage_to_unit` (hoy duplicada). La reducción Fortaleza debe vivir en un único pipeline.
- Añadir contexto de resolución (fuente carta/instancia, trigger, combate_id) para logs y hooks.

### 4.2 `CombatEngine` (`game/scripts/core/combat_engine.gd`)
- Convertir `play_card` en orquestador de triggers: pagar coste, mover carta, summon/play tech, emitir ON_PLAY/ON_UNIT_SUMMONED, resolver efectos, limpiar muertos, emitir ON_DEATH encadenados controlados, comprobar victoria.
- Añadir paso de daño con hooks (pre-damage/post-damage) para Fortaleza y futuros efectos.
- En `attack`, registrar contexto de combate (atacante/defensor, daño previsto), resolver daño simultáneo, evaluar muertes, emitir ON_COMBAT_KILL / ON_COMBAT_SURVIVE antes de limpiar o con snapshot seguro.
- Exponer API/utilidad para invocar token desde motor (no desde UI) y para acciones especiales (transporte/fusión) respetando validación.
- `get_legal_actions` debe ampliarse a nuevas acciones (fusionar, elegir top/bottom, seleccionar objetivo de habilidad on-play, opcionalidad).

### 4.3 `BoardManager` (`game/scripts/core/board_manager.gd`)
- Añadir summon de token/instancia desde definición runtime (no solo carta de mano).
- Añadir utilidades: buscar por instance_id, contar por facción/id, obtener aliados elegibles para fusión, remover unidad específica sin trigger ON_DEATH (para fusión/absorción), insertar manteniendo posición.
- `remove_dead` debe poder devolver info suficiente para ON_DEATH; cuidado con modificar lista mientras se itera.
- `reset_attacks_for_turn` puede seguir, pero reset de "daño recibido este turno/Fortaleza" debe hacerse aquí o en inicio turno centralizado.

### 4.4 `ActionValidator` (`game/scripts/core/action_validator.gd`)
- Ampliar validación para: objetivos de efectos ON_PLAY de unidades, acciones de fusión, objetivos de habilidades activadas/choices, y cartas sin target jugable en ciertos casos.
- Separar "carta necesita objetivo para jugarla" de "efecto tiene target" (hoy usa primer efecto targetful; insuficiente para composición).
- Validar elegibilidad de fusión (misma owner, aliada, viva, tiene EVOLUCIONAR, no self salvo regla).

### 4.5 `TurnManager` / inicio de turno (`turn_manager.gd`, `combat_engine._begin_turn`)
- Centralizar ON_TURN_START. Hoy `TurnManager.start_turn` solo resetea ataques y `_begin_turn` hace economía/robo.
- Añadir reset de contadores por turno (Fortaleza usada, flags por combate si aplica, buffs temporales).

### 4.6 `CardValidator` / `CardDatabase` / `CardData`
- Extender schema para triggers y metadatos: por ejemplo `triggers`, `aura`, `token`, `keywords`, `evolve`/`fusion`, `on_play` choices, `duration`.
- Mantener compatibilidad con cartas existentes.
- Validar nuevas formas de target/amount/params sin romper reglas antiguas.

### 4.7 `PlayerState` / `GameState`
- `GameState`: quizá flags de contexto de combate/resolución, cola de decisiones pendientes, zona de revelado privado.
- `PlayerState`: utilidades de mazo/mano (peek top, move top->bottom, remove random hand card, insert deck top/bottom/shuffle). No exponer info privada al rival por defecto.

### 4.8 UI (`combat_ui.gd`, `card_view.gd`, `unit_view.gd`)
- `combat_ui.gd` hoy asume selección simple carta/atacante/objetivo. Necesita modo "pending choice" (reconocimiento top/bottom, fusión sí/no, elegir unidad para fusión, objetivos de on-play de unidad).
- Mostrar revelado privado solo al jugador local (overlay/panel temporal).
- Renderizar auras/bonificaciones y estados (Fortaleza disponible, evolucionar) sin ejecutar reglas.
- `card_view`/`unit_view` pueden necesitar badges/keywords; `card_view` ya renderiza texto y stats.

### 4.9 IA (`ai_controller.gd`)
- Debe consumir acciones legales ampliadas y resolver choices. Evitar acceso a información privada del humano (revelado de Drone Explorador solo relevante al jugador 0/1 propietario; en IA local habría que definir política, pero no filtrar al oponente humano).

## 5. Sistemas nuevos necesarios

Solo los no existentes realmente:

1. **Event/Trigger Dispatcher (gameplay)**
   - Bus liviano interno al motor para ON_PLAY, ON_DEATH, ON_TURN_START, ON_DAMAGE_RECEIVED (pre/post), ON_COMBAT_KILL, ON_COMBAT_SURVIVE, ON_UNIT_SUMMONED, ON_UNIT_REMOVED.
   - Debe ejecutarse dentro del motor, no en UI. El `event_log` actual puede seguir como auditoría.

2. **Sistema de stats efectivas / auras dinámicas**
   - Cálculo de ATQ (y potencialmente otros) a partir de base + buffs permanentes + auras activas.
   - Necesario para Liderazgo, Instinto colectivo, Dominancia. Evitar mutar base al recalcular.

3. **Sistema de buffs temporales / marcadores por turno**
   - Para "hasta fin de turno" (Asalto coordinado) y contadores de turno (Fortaleza usada este turno).

4. **Pipeline de daño unificado con modificadores pre-daño**
   - Interceptar daño antes de escudo/vida para Fortaleza. Único punto para unidades; comandante considerar equivalente si aplica en futuro.

5. **Sistema de invocación de tokens/fichas**
   - Definiciones runtime de tokens (Larva 1/1, Drone de Combate 2/1). No desde mazo/mano.

6. **Sistema de fusión/evolución**
   - Acción/efecto especial con validación, transferencia stats, preservación identidad, no-ON_DEATH del absorbido.

7. **Sistema de decisiones/choices del jugador (engine-safe)**
   - Cola de decisión pendiente con tipo, opciones válidas, jugador que decide, timeout/regla para IA. UI solo presenta y envía selección.

8. **Capa de privacidad/revelado**
   - Representar cartas reveladas al jugador X sin incluirlas en payloads/logs visibles al rival.

No crear un DSL nuevo de efectos si se puede extender el esquema actual incrementalmente. No duplicar `EffectResolver` con otro resolver paralelo.

## 6. Dependencias técnicas

Orden recomendado (dependencias primero):

1. **Normalización de daño y muerte** (unificar daño unidad; enriquecer remove_dead; contexto de fuente).
2. **Event/trigger dispatcher** + integración en engine (ON_PLAY, ON_UNIT_SUMMONED, ON_UNIT_REMOVED, ON_DEATH, ON_TURN_START).
3. **Stats efectivas / auras dinámicas** (necesario antes de cartas de aura).
4. **Buffs temporales y contadores por turno** (Asalto coordinado, Fortaleza reset).
5. **Pipeline pre-daño** (Fortaleza).
6. **Utilidades de mazo/mano/board para efectos** (peek/move top-bottom, random hand pick, summon token, remove without death).
7. **Sistema de decisiones/choices** (reconocimiento, fusión opcional, targets on-play complejos).
8. **Targeting ON_PLAY para unidades** (muchas cartas comunes).
9. **Tokens/summons por efecto** (Larva, Drone 2/1, Reina).
10. **Combate reactivo** (ON_COMBAT_KILL/SURVIVE, Adaptación/Frenesí/Depredador).
11. **Fusión** (Unidad Sintética, NEXUS PRIME) después de decisiones + utilidades board.
12. **Privacidad/reveal** (Drone Explorador) con ajuste de logs/UI/IA.
13. **Contenido de cartas** (solo cuando motor soporte y exista prompt autorizado).

Dependencias explícitas:
- Auras -> stats efectivas + eventos board.
- Fortaleza -> pipeline daño + reset turno.
- Larva/Reina/Replicador -> tokens + summon por efecto + límite board.
- Cazador/Frenesí/Adaptación -> eventos combate con supervivencia.
- Reconocimiento -> choice UI/IA + utilidades mazo + privacidad visual.
- Fusión -> choice + validación + remove sin ON_DEATH + update stats.
- NEXUS PRIME -> fusión + bonificación adicional.

## 7. Riesgos y casos límite

### Orden de resolución
- ON_PLAY debe resolverse tras colocar unidad en board (para que cuente como "presente" cuando corresponda) pero con reglas claras: Asalto coordinado pregunta por "otra unidad UNE aliada" (debe excluirse a sí misma); auras deben actualizar antes/después según definición.
- Efectos compuestos (Máquina de Guerra): aplicar AoE a unidades y daño al comandante una sola vez; definir orden para animación/log, pero resultado final consistente.
- ON_DEATH puede disparar invocaciones (Larva) y modificar board; procesar en cola segura para evitar mutación durante iteración.

### Muerte / recursión
- `remove_dead` actual muta listas y loguea; no reentrante. Invocar en ON_DEATH puede causar cadena (Larva muere por AoE mismo? no aplica aquí). Limitar a eventos reales de muerte.
- Fusión: unidad absorbida desaparece **sin ON_DEATH**.
- Muertes simultáneas por AoE/combate: recoger lista de muertos y luego disparar triggers con snapshots.

### Auras
- Deben ser dinámicas. No sumar +1 permanente al entrar; si no, al salir no se revierte.
- Instinto colectivo depende de número de otras Crías; recalcular en summon/death/move/remove.
- Evitar doble conteo al recalcular: calcular `attack_effective = base_attack + permanent_buffs + temp_buffs + aura_bonuses`.
- UI debe mostrar ATQ efectivo; motor debe usar ATQ efectivo para combate.

### Fortaleza
- "Primera instancia de daño recibida durante cada turno": definir instancia = cada aplicación de daño (cada golpe de combate, cada efecto damage, cada tick/entrada de AoE por unidad afectada). 
- Se aplica antes de escudo y antes de descontar VIDA.
- La protección se consume aunque el escudo absorba todo el daño restante tras reducción.
- Reset al comienzo del turno de su propietario.

### Escudos y daño
- Actualmente el daño se aplica en dos lugares (engine y effect resolver). Riesgo de bug si solo se parchea uno.
- Escudo no debe bloquear la "consumición" de Fortaleza (regla aprobada).

### Invocaciones
- Máximo 5. Invocar tantas como quepan.
- Token no roba mazo ni añade a mano.
- Tokens necesitan IDs únicos (`alloc_instance_id`) y datos mínimos de carta.
- Replicador genera Drone 2/1 sin habilidades (no la carta 3/2 normal).

### Fusión
- Unidad absorbida no activa ON_DEATH.
- No transferir habilidades.
- Conservar posición de la unidad principal.
- ATQ/HP actual/HP máxima suman; clamp de vida actual a máxima final.
- No ataque adicional por fusionarse.
- NEXUS PRIME añade +2 ATQ extra después de suma base.
- Si no hay objetivo elegible o no quiere fusionar (NEXUS PRIME), queda normal.

### Información privada (Escaneo)
- Mano enemiga está en `GameState.players[enemy].hand`.
- En local hotseat actual la UI solo renderiza mano del jugador 0 (`_render_hand()` usa `players[0]`), pero el estado completo está cargado.
- Riesgos: logs (`_log`, `state.log_event`), overlays de depuración, futuras vistas de red, IA leyendo estado completo.
- Para Nivel 1 local vs IA, mínimo: no registrar id/nombre de carta revelada en log visible compartido; mostrar overlay solo al jugador activo/propietario; no enviar a IA rival.

### IA
- `get_legal_actions` no contempla plays con targets de unidad-on-play más allá de `requires_target` para play card; la IA usa `_pick_target` básico.
- La IA debe poder elegir opciones no-target (top/bottom, fusionar sí/no, qué absorber). Esto requiere acciones estructuradas.
- No introducir decisiones aleatorias fuera de RNG del estado.

### UI
- UI no debe ejecutar reglas. Debe mostrar prompts basados en decisiones solicitadas por engine.
- Selecciones nuevas: objetivo de ON_PLAY al jugar unidad, elección binaria/lista, confirmación opcional.

## 8. Plan de implementación

No ejecutar estas fases ahora. Orden sugerido:

### Fase A — Base de eventos y contexto de resolución
- **Objetivo:** añadir dispatcher/hooks mínimos sin cambiar comportamiento de cartas existentes.
- **Archivos probablemente afectados:** `game/scripts/core/combat_engine.gd`, `game/scripts/core/board_manager.gd`, `game/scripts/core/turn_manager.gd`, `game/scripts/core/game_state.gd`, posible `game/scripts/core/event_bus.gd` o módulo equivalente.
- **Dependencias:** ninguna.
- **Pruebas necesarias:** regresión completa de motor (`test_combat_engine.gd`, `test_card_system.gd`, `test_ai.gd`), tests nuevos de emisión de eventos.
- **Aceptación:** cartas actuales funcionan igual; eventos ON_PLAY/ON_DEATH/ON_TURN_START/ON_UNIT_SUMMONED/ON_UNIT_REMOVED registrados.

### Fase B — Pipeline de daño unificado y hooks de daño
- **Objetivo:** una sola ruta de daño a unidad/comandante con pre/post hooks.
- **Archivos:** `effect_resolver.gd`, `combat_engine.gd`, `board_manager.gd` (si aplica).
- **Dependencias:** Fase A.
- **Pruebas:** regresión daño/escudo/aoe/combate/fatiga.
- **Aceptación:** mismo resultado que antes en cartas existentes; hook pre-damage disponible.

### Fase C — Stats efectivas y auras dinámicas
- **Objetivo:** soporte para Liderazgo, Dominancia, Instinto colectivo.
- **Archivos:** `combat_engine.gd`/`board_manager.gd`/nuevo helper de stats, `unit_view.gd`, `combat_ui.gd`, `player_state`/unit schema runtime.
- **Dependencias:** A, B.
- **Pruebas:** unit tests de auras acumulables, entrada/salida de tablero, recalculo.
- **Aceptación:** auras no permanentes, acumulables por fuente, ATQ efectivo usado en combate/UI.

### Fase D — Buffs temporales y contadores de turno
- **Objetivo:** soporte Asalto coordinado y Fortaleza.
- **Archivos:** `board_manager.gd`, `combat_engine.gd`, `effect_resolver.gd`.
- **Dependencias:** A, B, C.
- **Pruebas:** expiración fin/inicio turno, Fortaleza consume una vez por turno.
- **Aceptación:** buff temporal expira; Fortaleza reduce antes de escudo y se consume.

### Fase E — ON_PLAY de unidades + targeting/choices básicos
- **Objetivo:** habilitar cartas con efecto al entrar y selección de objetivo.
- **Archivos:** `combat_engine.gd`, `action_validator.gd`, `effect_resolver.gd`, `ai_controller.gd`, `combat_ui.gd`.
- **Dependencias:** A, B.
- **Pruebas:** cartas con ON_PLAY daño/curación/buff/AoE/self.
- **Aceptación:** UI/IA pueden jugar unidades con objetivo; motor valida.

### Fase F — Tokens e invocaciones por efecto
- **Objetivo:** Larva, Reina, Replicador.
- **Archivos:** `board_manager.gd`, `combat_engine.gd`, `effect_resolver.gd`, `card_database`/defs de tokens.
- **Dependencias:** A, E.
- **Pruebas:** invocación parcial por espacio, no ataque inmediato, tokens independientes.
- **Aceptación:** se invocan 0..N según espacio; sin tocar mazo/mano.

### Fase G — Combate reactivo
- **Objetivo:** Cazador, Frenesí, Adaptación.
- **Archivos:** `combat_engine.gd`, `board_manager.gd`, `effect_resolver.gd`.
- **Dependencias:** A, B.
- **Pruebas:** kill en combate, supervivencia, no activar por daño de habilidad.
- **Aceptación:** triggers solo en contexto de combate correcto.

### Fase H — Utilidades de mazo/hand y elección Reconocimiento
- **Objetivo:** Explorador de Vanguardia.
- **Archivos:** `deck_manager.gd`, `combat_engine.gd`, `combat_ui.gd`, `ai_controller.gd`.
- **Dependencias:** A, E, sistema choices.
- **Pruebas:** top/bottom, mazo vacío, determinismo.
- **Aceptación:** jugador decide; IA decide; sin exponer al rival.

### Fase I — Fusión
- **Objetivo:** Unidad Sintética y NEXUS PRIME.
- **Archivos:** `board_manager.gd`, `combat_engine.gd`, `action_validator.gd`, `ai_controller.gd`, `combat_ui.gd`.
- **Dependencias:** A, E, choices.
- **Pruebas:** suma stats, clamp vida, conserva posición, no ON_DEATH, no ataque extra, NEXUS PRIME +2 ATQ.
- **Aceptación:** reglas aprobadas cumplidas.

### Fase J — Revelado privado y hardening
- **Objetivo:** Drone Explorador y revisión privacidad/logs.
- **Archivos:** `combat_ui.gd`, `combat_engine.gd`, `ai_controller.gd`, `game_state.gd`.
- **Dependencias:** A, E, choices.
- **Pruebas:** mano vacía, no mutación, visibilidad solo propietario.
- **Aceptación:** sin filtración en UI/log/estado visible.

### Fase K — Datos de cartas nuevas y balance/QA
- **Objetivo:** añadir 30 cartas cuando motor soporte.
- **Archivos:** `game/data/cards/core_set.json` (u otro dataset autorizado), validadores/tests.
- **Dependencias:** Fases A-J según carta.
- **Pruebas:** validación JSON, tests por carta, regresión completa.
- **Aceptación:** todas las cartas válidas y jugables.

## 9. Decisiones pendientes

No resueltas por esta especificación (bloqueantes menores):

1. **Firewall (Guardián de Datos):** "concede el escudo existente a una unidad aliada seleccionada" no define cantidad. ¿Equivale a dar +1 escudo (reusar `shield amount=1`) o transferir el valor de escudo desde otra entidad? La regla aprobada solo dice "No crear un segundo sistema de escudos"; falta concretar valor/fuente.
2. **Transporte (Comando de Infiltración):** hay que confirmar la carta/ID final y su texto exacto. No se encontró implementación en código (`game/scripts` no contiene lógica de transporte; en `core_set.json` existe `une_commander` "Comando Estelar" con `draw 1`, no transporte). La mecánica aprobada debe mantenerse, pero falta definir si se renombra/crea carta nueva o se reemplaza `une_commander`.
3. **Activación de Evolucionar:** ¿se activa como ON_PLAY opcional, acción manual en tablero, o ambas? La regla define el efecto de fusión pero no el UX/trigger exacto.
4. **Auto-inclusión en buffs de facción presentes:** Matriarca ("todas las unidades XENOS aliadas presentes") y Arquitecto ("todas las unidades NEXUS aliadas presentes") podrían incluirse a sí mismas si están presentes; confirmar criterio (normalmente sí).
5. **Momento de ON_PLAY y auras:** si una unidad entra y da buff permanente a "presentes", ¿se aplica antes de evaluar otras entradas simultáneas? (relevante para secuencias futuras).
6. **Visibilidad de carta revelada en hotseat local:** en partida local vs IA en la misma pantalla, "solo propietario" requiere convención UX (overlay temporal) porque no hay dos dispositivos.

## 10. Comprobaciones concretas (evidencia)

- Efectos existentes: `game/scripts/cards/effect_resolver.gd` (`resolve_effects`, `_apply_damage/_aoe/_heal/_draw/_shield/_buff`, `apply_damage_to_commander`).
- Validación de efectos/targets: `game/scripts/cards/card_validator.gd` (`VALID_EFFECT_TYPES`, `VALID_TARGETS`), `game/scripts/core/action_validator.gd` (`can_play_card`, `_effect_needs_target`, `_validate_effect_target`).
- Flujo de juego: `game/scripts/core/combat_engine.gd` (`setup_game`, `play_card`, `attack`, `end_turn`, `_begin_turn`, `_check_win`, `get_legal_actions`).
- Board/summon/muerte: `game/scripts/core/board_manager.gd` (`summon_unit`, `remove_dead`, `reset_attacks_for_turn`).
- Turnos: `game/scripts/core/turn_manager.gd` (helper mínimo), `combat_engine._begin_turn`.
- Estado: `game/scripts/core/game_state.gd` (`log_event`, RNG), `game/scripts/core/player_state.gd` (hand/board/deck/graveyard/shield).
- Daño duplicado: `combat_engine.gd:_apply_damage_to_unit` y `effect_resolver.gd:_apply_damage_to_unit`.
- UI/selección: `game/scripts/ui/combat_ui.gd` (`_card_needs_target`, `_selected_target_spec`, `_on_hand_card_pressed`, `_on_board_unit_pressed`, `_on_commander_gui_input`).
- IA: `game/scripts/ai/ai_controller.gd` (`choose_action`, `_attach_target_if_needed`, `_pick_target`).
- Cartas actuales relevantes: `game/data/cards/core_set.json` contiene `xenos_corrosive_cloud` (AoE 1) y `xenos_alpha` (buff +1/+1 a friendly unit, no aura), `nexus_fortress` (sin efectos), `une_sniper`/`xenos_ravager` (sin efectos). No se encontró `une_command_transport` ni lógica de transporte.

## 11. Conclusión operativa

La base de Nivel 1 es sólida para efectos directos, pero las 30 cartas nuevas cruzan el límite de diseño actual: pasan de "efectos al jugar carta" a "sistema de reglas reactivas". La implementación segura requiere introducir eventos, stats efectivas, pipeline de daño, choices y utilidades de board/mazo, reutilizando los efectos existentes y evitando duplicación.

La siguiente acción recomendada (solo cuando se autorice) es la **Fase A + B** (eventos y daño unificado), porque desbloquea la mayoría de mecánicas y reduce riesgo de regresión.
