# GAME RULES — Project Nexus (Level 1)

## 1. Preparación
- Cada jugador usa un mazo de exactamente 30 cartas.
- Cada comandante comienza con 30 HP.
- Se baraja cada mazo con RNG (seed registrable).
- Cada jugador roba 3 cartas iniciales.
- El Jugador 1 comienza (Nivel 1; coin flip configurable futuro). Para tests, configurable.

## 2. Estructura de turno
1. **Inicio de turno**
   - Aumentar energía máxima en 1 (hasta 10).
   - Rellenar energía actual a la energía máxima.
   - Robar 1 carta (si el mazo está vacío, aplicar fatiga).
   - Las unidades del jugador activo pierden "summoning sickness" (pueden atacar este turno, salvo las jugadas este mismo turno).
2. **Fase principal**
   - Jugar cartas de unidad/tecnología si hay energía y espacio válido.
   - Atacar con unidades listas (una vez por unidad por turno).
   - Orden libre de acciones válidas.
3. **Fin de turno**
   - Pasar el turno al oponente.

## 3. Energía
- Máximo 10.
- Solo se gana +1 de maná máximo por turno (no por cartas en Nivel 1, salvo efecto futuro).
- El coste de la carta se descuenta de la energía actual.
- No se puede jugar una carta con coste > energía actual.

## 4. Cartas
### Unidades
- Campos: coste, ataque, salud, facción, rareza, efecto(s) opcional(es).
- Entran al tablero (máx 5 por lado).
- No pueden atacar el turno en que entran.
- Pueden atacar una vez por turno.
- Mueren cuando la salud llega a 0 o menos.

### Tecnologías
- Se juegan desde la mano, pagan coste, resuelven efecto y van al cementerio.
- Si requieren objetivo, debe ser válido.

## 5. Combate
- Un atacante elige objetivo: comandante enemigo o unidad enemiga.
- Daño simultáneo en combate entre unidades: ambas reciben daño igual al ataque del oponente.
- Atacar al comandante reduce su HP por el ataque del atacante.
- Exceso de daño no se transfiere.
- Una unidad con 0 HP es retirada al cementerio.

## 6. Zonas y límites
- Mano: máximo 10 cartas. Si se roba con mano llena, la carta robada se quema (va al cementerio) y se registra evento.
- Tablero: máximo 5 unidades por jugador. No se puede jugar unidad si está lleno.
- Mazo: 30 cartas al inicio.
- Cementerio: cartas destruidas/quemadas/usadas.

## 7. Fatiga
- Si un jugador debe robar y su mazo está vacío, recibe daño de fatiga.
- Fatiga inicial: 1 daño, incrementa en +1 por cada robo fallido posterior (1,2,3...). (Configurable; por defecto incremental.)
- El daño de fatiga se aplica al comandante.

## 8. Victoria y derrota
- Un jugador pierde cuando su HP llega a 0 o menos.
- Si ambos llegan a 0 simultáneamente (caso raro), el jugador activo pierde (regla configurable; por defecto: quien recibe daño letal pierde; empate solo si daño idéntico simultáneo — se resuelve como derrota del defensor en auto-daño, pero Nivel 1 evita auto-daño letal fuera de fatiga). Para Nivel 1: se evalúa tras cada acción; si el oponente queda a 0, gana el activo; si el activo queda a 0 (fatiga), pierde el activo.
- Rendición: acción válida (futuro UI).

## 9. Acciones ilegales
El motor rechaza:
- Jugar carta fuera de turno.
- Jugar carta sin energía suficiente.
- Jugar unidad con tablero lleno.
- Atacar con unidad con summoning sickness.
- Atacar con unidad que ya atacó.
- Atacar objetivo inválido.
- Jugar carta que no está en la mano.
- Usar carta que no pertenece al jugador.

## 10. Efectos (Nivel 1)
- **damage**: daño a objetivo válido (enemigo unidad/comandante según carta).
- **aoe_damage**: daño a todas las unidades enemigas (o todas las unidades, según parámetro).
- **heal**: cura HP (no supera HP máximo salvo que se especifique; por defecto cap a max_hp).
- **draw**: roba N cartas (sujeto a fatiga/quemado por mano llena).
- **shield**: otorga escudo que absorbe X daño (se consume antes de HP; no acumulativo salvo definido, por defecto se suma).
- **buff**: modifica ataque/salud de una unidad objetivo (+ATK/+HP permanente en partida).

Orden de resolución: pagar coste -> colocar/activar carta -> resolver efectos -> comprobar muertes -> comprobar victoria.

## 11. Casos límite definidos
- Mano llena + robo: carta quemada.
- Mazo vacío + robo: fatiga.
- Daño excede escudo: resto va a HP.
- Curación sobre HP máximo: se limita a máximo.
- Buff a unidad: persiste mientras esté en tablero.
- Unidad muere por daño simultáneo: ambas mueren.
- Efecto sin objetivo válido: la carta no se puede jugar si el objetivo es obligatorio; si el efecto es "si hay objetivo" se especifica en datos (Nivel 1: objetivos obligatorios se validan).
