# GDD — Project Nexus (Level 1)

## 1. Visión
Project Nexus es un CCG de ciencia ficción, offline, para Android y PC (export web experimental). Dos comandantes se enfrentan en duelos por turnos usando cartas de unidades y tecnologías. Nivel 1 es una experiencia completa y jugable sin conexión.

## 2. Pilares
- Partidas rápidas y legibles (5-12 min).
- Decisiones tácticas claras (energía, intercambio en mesa, tempo).
- Identidad sci-fi original: U.N.E., XENOS, NEXUS.
- Progresión local satisfactoria sin monetización real.
- Código modular, data-driven y testeable.

## 3. Plataformas y alcance Nivel 1
- Android (portrait, objetivo principal).
- PC (ventana/escalado).
- Web experimental (no bloqueante).
- Offline, sin backend, sin cuentas.

## 4. Facciones
### U.N.E. (United Nations of the Stars)
Humanos militares. Identidad: equilibrio, defensa, daño directo confiable. Estilo: armas convencionales, tácticas.

### XENOS (Swarm alienígena)
Organismos invasivos. Identidad: agresión, swarm, sinergias de presencia en mesa.

### NEXUS (IA autónoma)
Máquinas conscientes. Identidad: escudos, drones, manipulación de estadísticas, control/defensa.

Cartas neutrales: disponibles para todas las facciones (Nivel 1 incluye algunas para variedad).

## 5. Reglas de combate (resumen)
- 2 jugadores, 30 HP por comandante, mazo 30 cartas.
- Mano inicial 3 cartas. Robo 1 por turno. Límite mano 10 (exceso se descarta/ quema según regla definida en GAME_RULES).
- Energía: empieza en 0, +1 por turno hasta máx 10, se recarga al inicio del turno.
- Máx 5 unidades por lado.
- Unidades: coste, ataque, salud, facción, rareza, efecto opcional. No atacan el turno que entran (summoning sickness).
- Tecnologías: efecto inmediato y van al cementerio.
- Instalaciones: reservadas en modelo de datos, no en Nivel 1.
- Victoria: reducir HP enemigo a 0. Derrota si tu HP llega a 0. Empate posible si daño simultáneo (definido en reglas).

## 6. Tipos y rarezas
- Tipos: Unit, Technology (Installation reservada).
- Rarezas: Common, Rare, Epic, Legendary.

## 7. Modos y contenido Nivel 1
- Combate contra IA (3 dificultades: Fácil, Normal, Difícil).
- Selección de mazo preconstruido por facción + mazos personalizados.
- Colección local con filtros/búsqueda.
- Constructor de mazos con validación.
- Sobres de cartas comprados con Créditos Galácticos (CG).
- Progresión básica: perfil, XP, nivel, misiones diarias/semanales, estadísticas, historial.

## 8. Economía (virtual, sin dinero real)
- Moneda: Créditos Galácticos (CG).
- Victoria: 100 CG. Derrota: 35 CG. Misión diaria: 150 CG. Semanal: 500 CG.
- Sobre básico: 500 CG (5 cartas).
- Probabilidades: Common 70%, Rare 22%, Epic 7%, Legendary 1% (configurable).
- Sin compras reales, sin anuncios.

## 9. Efectos iniciales (Nivel 1)
1. Daño directo (a unidad o comandante).
2. Daño en área (a todas las unidades enemigas / o a todas).
3. Curación (comandante o unidad).
4. Robo de cartas.
5. Escudo (absorbe daño una vez / o reduce).
6. Mejora de estadísticas (+ATK/+HP).

## 10. UX/UI
- Portrait mobile first, adaptable a desktop.
- Estilo oscuro sci-fi, holográfico, legible.
- Feedback claro: acciones legales, daño, muerte, victoria/derrota.
- Sin dependencia de assets finales: placeholders funcionales.

## 11. Requisitos no funcionales
- Lógica de combate independiente de UI.
- Determinismo para tests (seeded RNG).
- Guardado local robusto (colección, mazos, economía, progreso).
- Rendimiento estable en móviles de gama media.

## 12. Fuera de alcance (Nivel 1)
- Multijugador online, matchmaking, backend real.
- Cuentas, login, cloud save.
- Compras reales, anuncios.
- Crafting de duplicados (reservado).
- Instalaciones jugables (solo modelo de datos).
- Animaciones 3D avanzadas.

## 13. Criterios de éxito Nivel 1
Ver sección 13 del Master Prompt / ROADMAP: partida completa jugable, 3 facciones, 6 efectos, IA 3 dificultades, colección, mazos, sobres, CG, progresión, persistencia, tests pasando, export Android cuando haya entorno.
