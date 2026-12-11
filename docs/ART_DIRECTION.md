# ART DIRECTION — Project Nexus

## 1. Identidad visual
- Ciencia ficción original, tono oscuro, interfaz holográfica.
- Legibilidad ante todo (móvil portrait).

## 2. Paleta
- Fondo: azul espacial profundo (#0B1020), paneles (#141C2E).
- Acento UI: cian (#44D9FF) / violeta neón (#8A5CFF) para highlights.
- U.N.E.: azul acero + blanco + dorado táctico.
- XENOS: verde bio + púrpura oscuro + ácido.
- NEXUS: cian + naranja energía + negro metálico.

## 3. Facciones (marcos)
- U.N.E.: marco angular militar, placas, insignia humana.
- XENOS: marco orgánico, garras/quitina, bioluminiscencia.
- NEXUS: marco geométrico, circuitos, glow.

## 4. Cartas
- Layout: coste (arriba izq), nombre, ilustración, tipo/facción, texto efecto, ATK/HP (unidades).
- Rareza: color de gema/borde (Common gris, Rare azul, Epic morado, Legendary dorado).
- Placeholder: fondo sólido por facción + icono tipo + texto.

## 5. Tipografía
- UI: sans-serif legible (Roboto/Noto Sans/OpenSans disponible en sistema; empaquetar si se añade).
- Números grandes para coste/ATK/HP.

## 6. UI combate
- Tablero dividido en dos zonas.
- Mano abajo, comandante y HP visibles.
- Botón fin de turno grande (accesible en táctil).
- Indicadores de energía como celdas.
- Resaltado verde para jugables/atacables, rojo para objetivos.

## 7. Assets
- Placeholders generados/procedurales permitidos.
- No usar arte con copyright (Hearthstone, etc.).
- Estructura: `game/assets/cards/`, `ui/`, `fonts/`, `icons/`.
- Licencias de terceros documentadas en `docs/DECISIONS.md` o `assets/LICENSES.txt`.

## 8. Animación (Nivel 1)
- Tween simples: jugar carta, ataque, daño, muerte.
- Feedback numérico flotante opcional.
