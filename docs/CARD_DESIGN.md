# CARD DESIGN — Project Nexus (Level 1)

## 1. Filosofía
- Coste ≈ poder base. 1 coste ~ 1/2 stats o efecto menor.
- Rareza aumenta complejidad/poder pero no rompe el juego.
- Cada facción tiene identidad mecánica clara.
- Texto de carta corto y explícito.

## 2. Esquema JSON
```json
{
  "id": "une_trooper_01",
  "name": "Soldado U.N.E.",
  "faction": "UNE", 
  "type": "unit",
  "rarity": "common",
  "cost": 1,
  "attack": 2,
  "health": 1,
  "effects": [],
  "text": ""
}
```
Campos:
- `id`: string estable único.
- `faction`: `UNE` | `XENOS` | `NEXUS` | `NEUTRAL`.
- `type`: `unit` | `technology`.
- `rarity`: `common` | `rare` | `epic` | `legendary`.
- `cost`: 0-10.
- `attack`/`health`: enteros >= 0 (solo unidades).
- `effects`: lista de objetos efecto.
- `text`: descripción visible.

## 3. Efectos soportados (Nivel 1)
| type | params | notas |
|---|---|---|
| damage | amount, target | target: `enemy_unit_or_commander`, `enemy_unit`, `enemy_commander` |
| aoe_damage | amount, target | target: `all_enemy_units`, `all_units` |
| heal | amount, target | target: `friendly_commander`, `friendly_unit`, `friendly_unit_or_commander` |
| draw | amount | |
| shield | amount, target | target: `friendly_unit`, `friendly_commander`, `friendly_unit_or_commander` |
| buff | attack, health, target | target: `friendly_unit` |

## 4. Reglas de diseño por rareza
- Common: stats vanilla o efecto simple.
- Rare: efecto útil o stats eficientes.
- Epic: efecto fuerte o sinergia.
- Legendary: único (máx 1 copia en mazo), efecto potente pero no automático win.

## 5. Distribución Nivel 1 (objetivo 50 cartas)
- U.N.E.: 14 cartas
- XENOS: 14 cartas
- NEXUS: 14 cartas
- NEUTRAL: 8 cartas
Total: 50 (mínimo 40).

## 6. Identidad por facción
- U.N.E.: daño directo, unidades equilibradas, curación ligera, buff militar.
- XENOS: unidades agresivas baratas, swarm, daño de contacto, buff de ataque.
- NEXUS: escudos, drones eficientes, robo, control de stats, defensa.

## 7. Validación
El cargador debe rechazar:
- IDs duplicados.
- Campos faltantes.
- Facción/tipo/rareza inválidos.
- Coste fuera de rango.
- Unidades sin attack/health.
- Tecnologías con stats de unidad.
- Efectos desconocidos o mal formados.
- Legendary/rarity inconsistencias (solo regla de mazo, no de carta).

## 8. Presentación visual de la plantilla

La plantilla compartida está en `game/scenes/components/card_view.tscn` y su
presentación dinámica en `game/scripts/ui/card_view.gd`. La base es 176×272 px;
ilustración, identidad, texto de reglas y estadísticas se muestran en zonas
separadas. La geometría exterior se mantiene constante para todas las cartas:
el texto calcula sus líneas y amplía su panel cediendo altura de la ilustración,
con un mínimo reservado para el arte. Los títulos se ajustan a una línea o se
equilibran en dos líneas dentro de la cabecera. Las unidades muestran ataque y
salud y las tecnologías presentan un sello propio sin estadísticas de unidad.
Estos cambios no modifican el esquema de cartas, las reglas ni el catálogo. Las
muestras para revisión viven en `game/data/cards/card_template_showcase.json`
y no se cargan en partidas.

El editor de mazos en escritorio distribuye la lista, la composición y el
catálogo en tres paneles; en pantallas estrechas los apila dentro de un área
desplazable. Las listas, acciones y filas de cartas usan tamaños de lectura y
toque mayores.
