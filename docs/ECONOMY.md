# ECONOMY — Project Nexus (Level 1)

## 1. Moneda
- Nombre: Créditos Galácticos (CG).
- Solo virtual. Sin dinero real. Sin anuncios.

## 2. Valores iniciales (configurables)
| Fuente | CG |
|---|---:|
| Victoria | 100 |
| Derrota | 35 |
| Misión diaria | 150 |
| Misión semanal | 500 |

## 3. Sobres
- Sobre básico: 500 CG, 5 cartas.
- Sin límite de compra salvo CG insuficientes.

### Probabilidades por rareza (por carta)
| Rareza | Probabilidad |
|---|---:|
| Common | 70% |
| Rare | 22% |
| Epic | 7% |
| Legendary | 1% |

- Configurable en `game/data/economy_config.json`.
- La selección de carta dentro de la rareza es uniforme entre cartas disponibles.
- Garantía mínima Nivel 1: al menos 1 carta Rare o superior por sobre (configurable). Si se aplica, ajustar la última carta si no salió.

## 4. Colección y duplicados
- Se registra cantidad por carta.
- Máximo útil en mazo: 2 (1 si legendaria). Duplicados extra se guardan (futuro crafting).
- No se venden cartas en Nivel 1.

## 5. Protección
- Transacciones atómicas en lógica: comprobar saldo -> descontar -> otorgar.
- Nunca saldo negativo.
- Recompensas por partida: una vez por resultado de partida (id de partida/flag).
- Misiones: recompensa una vez por misión completada.

## 6. Persistencia
- Saldo CG, historial de recompensas, estado de misiones y colección en `user://save/`.
