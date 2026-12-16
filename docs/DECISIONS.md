# DECISIONS — Project Nexus

## 2026-12-16
- **D-042 (Identidad de arte en el campo):** `BoardManager.summon_unit` conserva `id`, `type`, `rarity` y un `art_path` opcional además de `card_id`, porque la vista de mano usa la definición completa de la carta y la vista desplegada usaba una instantánea parcial. `UITheme.art_path_for_card` también acepta `card_id` como respaldo para unidades creadas antes de este cambio. Así la mano, la ficha desplegada y la ficha ampliada desde el campo resuelven la misma ilustración por ID. No cambia reglas, estadísticas ni economía.

## 2026-12-14
- **D-033 (Fin de turno siempre disponible):** El botón FIN DE TURNO permanece activo durante una partida en curso, incluso mientras se resuelve una animación, para que el jugador pueda pulsarlo cuando quiera. El handler valida turno y estado ocupado y escribe el motivo en la línea de estado en lugar de ignorar la pulsación; solo se desactiva cuando la partida ha terminado. No cambia ninguna regla del motor.
- **D-034 (Confirmación de reinicio):** REINICIAR abre una capa de confirmación propia (no un `ConfirmationDialog` nativo) dibujada con `UITheme`, con fondo atenuado que bloquea la entrada, panel de 460 px, CANCELAR y SÍ, REINICIAR. REVANCHA tras el banner final reinicia directamente porque la partida ya terminó.
- **D-035 (Token de turno IA):** Cada reinicio incrementa `_ai_run_token`; la corrutina de la IA comprueba el token tras cada espera y tras cada acción, de modo que una resolución pendiente no puede seguir actuando sobre la partida nueva.
- **D-036 (Profundidad del campo):** El fondo generado se complementa con dos capas puramente decorativas, `BoardBackdrop` y `DeployField`, dibujadas con primitivas de `CanvasItem`. No usan texturas nuevas y respetan FX y movimiento reducido. Las almohadillas de despliegue son circulares y fragmentadas a propósito para no leerse como una cuadrícula.
- **D-037 (Identidad de facción por mazo):** La facción del comandante, la atmósfera y las almohadillas se obtienen de la facción no neutral dominante del mazo runtime, no de la primera carta. Esto evita que un mazo que empieza con una carta neutral pinte al enemigo como NEUTRAL; los datos de facción por carta del motor no se modifican.
- **D-038 (Audio condicionado):** No se inventan archivos de audio. `Sfx` define nombres de cue y resuelve `res://assets/audio/<cue>.ogg|wav`; si el archivo no existe, la llamada no crea nodos ni altera el juego. La integración real queda documentada para cuando existan assets adecuados.
- **D-039 (Capturas derivadas):** Las capturas de mano y comandantes se derivan del mismo frame verificado mediante recortes y un compuesto de los paneles reales, en lugar de duplicar frames completos. El QA exige tamaños mínimos propios para estos recortes.
- **D-040 (Despliegue animado):** Al jugar una unidad, se instancia temporalmente un `CardView` en la capa FX con la posición real de la carta en la mano y se desplaza hasta la ranura, reduciéndose y desvaneciéndose mientras la unidad aparece. La IA usa el panel de su comandante como origen. El fantasma ignora la entrada y se autodestruye; con movimiento reducido se mantiene la aparición instantánea. El motor ya resolvió la jugada antes de la animación.
- **D-041 (Cue de selección):** El cue `select` documentado se dispara al seleccionar una carta de la mano o un atacante. Sigue siendo un no-op silencioso hasta que exista `res://assets/audio/select.ogg|wav`; no altera la selección ni la validación.

## 2026-12-13
- **D-022 (Sistema visual Fase 13):** `UITheme`, `CardView`, `UnitView`, `UIOverlay` y `UIFx` mantienen la presentación reutilizable separada del motor. El JSON existente sigue siendo la única fuente de datos de cartas; la ruta de arte se deriva de las definiciones e IDs actuales.
- **D-023 (Arte y fuente):** El arte de la fase se genera localmente con `tools/generate_art_assets.py`; no se añaden recursos de videojuegos protegidos. Rajdhani se distribuye con su licencia OFL en `game/assets/fonts/OFL.txt`.
- **D-024 (Accesibilidad de FX):** `SettingsSystem` sincroniza los ajustes guardados con `UIFx`. Desactivar efectos evita crear elementos decorativos; movimiento reducido quita traslaciones, escalado y partículas sin retrasar ni cambiar acciones del motor.
- **D-025 (Verificación responsive):** El layout se audita en el canvas lógico portrait y en dos anchos de escritorio. Los chequeos automáticos de capturas runtime no se presentan como sustituto de un playtest humano en Android.
- **D-026 (Limpieza de transición):** La capa de transición de escena vive en el root para cubrir el cambio, espera a que el `SceneTree` instale la escena nueva y luego se desvanece y elimina. La regresión automatizada comprueba navegación al hub y regreso al menú.
- **D-027 (Legibilidad visual):** La escala tipográfica compartida es 1.16; las cartas de sobres se muestran individualmente y ampliadas, y la vista de unidad mantiene el arte casi sin sombreado. La colección reserva un ancho compacto para la ficha en el canvas portrait de 720 px.
- **D-028 (Edición manual de arte):** Se mantienen rutas basadas en ID para ilustraciones (`game/assets/cards/art_<card_id>.png`) y carpetas separadas para fondos, UI y fuentes; esto permite sustituir archivos sin cambiar el código si se conserva el nombre.
- **D-029 (Cartas de gran formato):** La colección elige columnas según el ancho del carril y centra las cartas; en portrait, el panel de vista previa se coloca debajo de la cuadrícula. La mano de combate usa 1.5× y las filas de unidades usan desplazamiento horizontal, con estadísticas siempre visibles.
- **D-030 (Layout portrait Fase 15.1):** La columna de la cuadrícula de colección se expande verticalmente para que su `ScrollContainer` conserve altura útil en 720×1280; el preview se apila debajo. Los tamaños ampliados aprobados no se reducen para resolver el layout.
- **D-031 (Acciones de combate en la mano):** Se elimina la fila de pie de combate y REGISTRO/AJUSTES pasan a la columna de acciones de la mano. Así el tablero poblado cabe en 720×1280 sin recortar botones, manteniendo los tamaños de carta, unidad y fuente.
- **D-032 (Marco angular NEXUS):** `CardView` dibuja un marco de doble línea —rareza en el borde exterior y facción en un octógono biselado interior—, banda de cabecera, marco de la ventana de arte con marcas de rareza, separador de pie y corchetes alineados con los biseles. Los badges (coste, tipo, estadísticas, propiedad) usan `UITheme.angular_style()` con un ligero sesgo de paralelogramo. Tamaños, márgenes y estructura de layout no cambian; las pruebas siguen cubriendo las cuatro rarezas.

## 2026-12-11
- **D-001 (Entorno):** Godot 4.x no estaba instalado. Se descargó `Godot_v4.3-stable_win64.exe` desde release oficial a `%TEMP%/opencode/godot` para ejecutar tests headless. No se añade al repo.
- **D-002 (Stack):** Godot 4.3 stable + GDScript. Python 3.14.5 disponible para herramientas.
- **D-003 (Estructura):** Proyecto Godot dentro de `game/` para separar docs/tools.
- **D-004 (Tests):** Runner GDScript headless (`res://tests/run_tests.gd`) como fuente de verdad; Python para simulación de balance.
- **D-005 (Combate):** Jugador 1 comienza por defecto; seed RNG configurable. Fatiga incremental (1,2,3...). Mano llena quema carta robada.
- **D-006 (Persistencia):** JSON en `user://save/` con escritura atómica y backup.
- **D-007 (Assets):** Placeholders originales generados por código/colores; sin assets con copyright.

- **D-011 (Catálogo):** Se creó game/data/cards/core_set.json con 50 cartas (14 UNE, 14 XENOS, 14 NEXUS, 8 NEUTRAL), coste 0-10, 6 efectos cubiertos. Las cartas son originales y funcionales con el motor actual.
- **D-012 (Validación):** CardValidator rechaza IDs faltantes/duplicados, facción/tipo/rareza inválidos, coste fuera de rango, stats inválidos, efectos/targets desconocidos.
- **D-013 (UI/IA parcial):** Se implementó UI de combate y AI básica para desbloquear integración, pero las fases no se cierran hasta validar aceptación completa (UX/manual, integración total, exports).
- **D-014 (Persistencia):** SaveSystem usa JSON en user://save/ con escritura temp+backup. Falta auditoría de corrupción/interrupción sobre todos los flujos.
- **D-015 (Export):** Sin SDK/JDK/export templates en entorno; Fase 11 queda bloqueada por entorno. Se prioriza preparación y documentación.

- **D-016 (Simulador Python):** Se implement? un simulador Python en 	ools/sim/ que replica las reglas del motor (fases, energ?a, fatiga, combate, efectos, IA). Se usa RNG Python con la misma secuencia de decisiones/mazo para reproducibilidad interna; la equivalencia de reglas se valida con fixture de acciones scriptadas ejecutada en Godot (game/tests/fixtures/sim_equivalence.json) y tests Python de invariantes/determinismo. No se declara equivalencia bit-a-bit de RNG con Godot.
- **D-017 (shuffle_decks config):** CombatEngine.setup_game respeta state.config.shuffle_decks (default 	rue) para permitir escenarios deterministas de prueba/equivalencia sin cambiar el comportamiento normal.
- **D-018 (Persistencia robusta):** SaveSystem hace lush()+close(), verifica JSON del .tmp antes de reemplazar, y mantiene .bak. Carga cae a backup/default ante corrupci?n o JSON inv?lido.
- **D-019 (Validaci?n visual):** Se generaron capturas GUI automatizadas con runtime Godot (	ools/screenshots/*.png) mediante game/tests/gui_capture.gd. Esto valida render b?sico de escenas; no sustituye pruebas manuales de interacci?n humana completa en dispositivo.

- **D-020 (Export Windows/Android):** Se usaron plantillas oficiales Godot 4.3.stable, `rcedit` x64 (electron/rcedit), Microsoft OpenJDK 17 y Android command-line tools oficiales de Google. Se generaron artefactos locales (`.exe` y debug `.apk` firmado con debug keystore). No se publica ni se usan credenciales personales.
- **D-021 (Validaci?n de export):** Se considera export "generado y verificado a nivel artefacto/herramientas" (tama?o + aapt badging + build logs), no "playtest manual completo en dispositivo/emulador" porque no hay emulador/dispositivo adjunto.
