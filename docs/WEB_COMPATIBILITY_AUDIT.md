# Auditoría de compatibilidad Web / iPhone — Project Nexus

**Fecha:** 2026-12-19
**Alcance:** Fase 16.1. Solo auditoría; sin cambios de implementación.
**Versión objetivo:** Godot 4.3 stable + exportación HTML5/WebAssembly.

## 1. Estado inicial y conservación

- Repositorio con cambios previos sin commitear en `game/project.godot`,
  `docs/PROJECT_STATUS.md`, `docs/TEST_REPORT.md` y `docs/CHANGELOG.md`
  (auditoría Android del 2026-12-19). Esos cambios se conservan.
- `game/project.godot`: canvas lógico `720x1280`, `canvas_items` + `expand`,
  `handheld/orientation=0`, renderer `gl_compatibility`.
- `game/export_presets.cfg`: presets `Windows Desktop` y `Android`. El preset
  Android tiene `screen/orientation=0` y no debe modificarse.
- No se han modificado reglas, cartas, IA, economía ni progresión.

## 2. Clasificación

| Elemento | Clasificación | Evidencia / consecuencia |
|---|---|---|
| Godot 4.3 stable y plantillas Web instaladas | **COMPATIBLE** | `C:\Users\Nacho\AppData\Local\Temp\opencode\godot\Godot_v4.3-stable_win64_console.exe`; plantillas `%APPDATA%\Godot\export_templates\4.3.stable` con `version.txt=4.3.stable`, `web_release.zip`, `web_debug.zip` y variantes `web_nothreads_*`. |
| Renderer `gl_compatibility` | **COMPATIBLE** | Es el backend soportado por la exportación Web de Godot 4.3. Requiere WebGL2 en Safari; verificación real pendiente en iPhone. |
| Lenguaje y arquitectura | **COMPATIBLE** | Todo el juego es GDScript; no hay GDExtension, C#, plugins nativos ni `addons/` con código. La lógica de combate está separada de la UI. |
| Hilos / concurrencia | **COMPATIBLE** | No se usa `Thread`, `WorkerThreadPool` ni sincronización entre hilos. Las plantillas `web_nothreads_*` permiten evitar COOP/COEP. |
| Red / HTTP | **COMPATIBLE** | No hay `HTTPRequest`, `HTTPClient`, `StreamPeer` ni servicios en el código de juego. Level 1 sigue siendo offline. |
| APIs de SO | **COMPATIBLE** | No hay `OS.shell_open`, `OS.execute` ni dependencias de Windows/Android en gameplay. `OS.get_cmdline_user_args()` aparece solo en tests/herramientas. |
| Recursos | **COMPATIBLE** | PNG, SVG, WebP, TTF, JSON y audio OGG/WAV opcional; formatos gestionados por el importador de Godot. Catálogo y configuración en `res://data/`. |
| Persistencia `user://save/*.json` | **REQUIERE VALIDACIÓN** | `SaveSystem` usa `DirAccess`/`FileAccess` con escritura atómica y backup. En Web se mapea al sistema de archivos virtual de Emscripten (IndexedDB); requiere HTTPS y puede verse afectado por almacenamiento privado o cuotas. No se sustituye el sistema. |
| Audio | **REQUIERE VALIDACIÓN** | `Sfx` crea `AudioStreamPlayer` y busca archivos opcionales; las políticas de autoplay de Safari pueden retrasar audio hasta el primer gesto. No hay audio bundled, por lo que el riesgo actual es bajo. |
| Resolución y escalado | **COMPATIBLE** | `canvas_items` + `expand` ya soporta viewports anchos; las pruebas `phase15_2_landscape` cubren 1280×720 a 2400×1080. No se cambia el canvas 720×1280. |
| Main Menu | **COMPATIBLE** | Construido por código con anclas y márgenes; botones `Button` nativos y mínimos táctiles documentados. |
| Meta: colección, mazos, sobres, misiones | **COMPATIBLE / REQUIERE VALIDACIÓN** | `MetaUI` usa `ScrollContainer`, layout adaptable y reconstrucción ante `size_changed`. El fallo preexistente de fila táctil del catálogo se registra por separado. |
| Combate | **COMPATIBLE / REQUIERE VALIDACIÓN** | `CombatUI` recalcula layout en `size_changed` y usa controles nativos; se necesita prueba real en navegador para gestos y doble disparo. |
| Entrada táctil personalizada | **REQUIERE AJUSTES** | `CardView`, `UnitView` y `CommanderPanel` atienden simultáneamente `InputEventMouseButton` y `InputEventScreenTouch`. Con la emulación de ratón desde tacto habitual de Godot, un toque puede generar ambos eventos y provocar acciones duplicadas. Debe unificarse/deduplicarse sin cambiar el comportamiento del ratón. |
| Overlay de confirmación | **REQUIERE AJUSTES** | `UIOverlay._scrim()` cierra solo con `InputEventMouseButton`; un toque no emulado dejaría el aviso sin respuesta táctil. Debe aceptar también `InputEventScreenTouch`. |
| Orientación iOS desde web | **REQUIERE AJUSTES** | Safari no garantiza el bloqueo de orientación desde una página web. Se necesita aviso CSS cuando el viewport sea vertical, sin interferir en horizontal. `handheld/orientation=0` solo afecta a Android. |
| Safe areas / barras de Safari | **REQUIERE AJUSTES** | Los márgenes internos son fijos (12–18 px) y no consultan `env(safe-area-inset-*)`. La carcasa HTML debe reservar safe areas y evitar zoom/scroll accidentales. |
| Cambios de tamaño del navegador | **REQUIERE VALIDACIÓN** | Godot maneja `size_changed`; el wrapper HTML debe usar viewport dinámico y redimensionar el canvas. |
| Exportación a subdirectorio | **REQUIERE VALIDACIÓN** | Godot genera rutas relativas, pero debe comprobarse en el `index.html` resultante antes de publicar en GitHub Pages. |
| Alojamiento HTTPS | **COMPATIBLE** | GitHub Pages sirve HTTPS; la exportación no depende de servidores propios. |
| Suite existente | **PENDIENTE DE VALIDACIÓN EN ESTA FASE** | El historial registra 1034 passed / 1 failed (fila táctil del catálogo) y 9 avisos `[SMALL]` en un `CheckButton`; son preexistentes y se volverán a ejecutar tras los cambios. |

## 3. Riesgos específicos de iPhone / Safari

1. **Sin Safari real:** no hay Mac, Xcode ni dispositivo iOS conectado. Todo lo que
   dependa de Safari/iPhone se marcará `PENDIENTE DE PRUEBA EN IPHONE`.
2. **Orientación:** no se puede confiar en un bloqueo desde la web. La experiencia
   debe priorizar horizontal y avisar en vertical.
3. **Viewport:** barras de Safari, `viewport-fit=cover`, safe areas, doble toque
   para zoom y `100dvh` deben resolverse en la carcasa HTML, no cambiando el
   canvas lógico.
4. **Almacenamiento:** `user://` persiste por origen en IndexedDB; cerrar Safari y
   volver a abrir debe conservar los JSON, salvo borrado de datos del sitio.
5. **Rendimiento:** ~60 MB de recursos de proyecto; la exportación empaquetada
   debe revisarse para detectar archivos innecesarios, sin eliminar recursos
   usados por el juego.
6. **Reanudación:** al volver de otra app, el bucle de Godot puede pausarse; el
   estado en memoria se conserva y la persistencia ya cubre progreso/colección.

## 4. Conclusión de la auditoría

**Viabilidad: SÍ, con ajustes acotados.** No se encontraron incompatibilidades
bloqueantes ni dependencias que obliguen a rediseñar el juego. Los trabajos
necesarios son:

1. Añadir un preset Web sin hilos y exportar a `build/web/`.
2. Ajustar la carcasa HTML para viewport móvil, safe areas, aviso de rotación y
   rutas relativas.
3. Deduplicar eventos ratón/tácto y hacer que el scrim acepte contacto.
4. Validar exportación, servidor HTTP local, suite de tests y auditorías de UI.
5. Documentar explícitamente lo no probado en Safari/iPhone.

No se modificarán mecánicas, combate, IA, cartas, facciones, economía,
progresión, resolución lógica, preset Android ni configuración Windows.

## 5. Addendum de implementación (2026-12-19)

Esta sección registra el resultado de los trabajos autorizados después de la
auditoría. No cambia las clasificaciones anteriores.

| Elemento auditado | Resolución | Evidencia |
|---|---|---|
| Preset Web sin hilos | **RESUELTO** | `[preset.2]` en `game/export_presets.cfg`: `variant/thread_support=false`, `progressive_web_app/ensure_cross_origin_isolation_headers=false`. Exportación Release completada en `build/web/index.html`. |
| Carcasa HTML móvil | **RESUELTO** | `game/web_shell.html`: `viewport-fit=cover`, safe areas, `touch-action: none`, deduplicación de eventos y overlay de rotación. Se guarda fuera de `game/export/` porque `.gitignore` ignora ese directorio. |
| Aviso de rotación | **RESUELTO EN NAVEGADOR ESCRITORIO** | La carcasa muestra el aviso solo en viewports verticales de hasta 1024 px y pide girar el dispositivo a horizontal, coherente con `handheld/orientation=0`. Comportamiento real en Safari/iPhone: **PENDIENTE DE PRUEBA EN IPHONE**. |
| Entrada ratón/tácto | **RESUELTO** | `CardView`, `UnitView`, `CommanderPanel`, `combat_ui.gd` y `UIOverlay._scrim()` usan un identificador de puntero activo para ignorar eventos de ratón sintetizados desde un toque. Las reglas de juego no cambiaron. |
| Persistencia `user://` | **PENDIENTE DE PRUEBA EN IPHONE** | El mismo `SaveSystem` se empaqueta sin cambios. Requiere comprobar IndexedDB en Safari real, especialmente al cerrar y reabrir la página. |
| Audio | **PENDIENTE DE PRUEBA EN IPHONE** | No hay assets bundled. La política de autoplay de Safari no se pudo ejercitar sin dispositivo. |
| Rutas relativas y GitHub Pages | **RESUELTO EN NAVEGADOR ESCRITORIO** | `index.html` generado sin marcadores `$GODOT_*`, sin rutas `C:\` y con referencias relativas (`index.js`, `index.png`, `index.icon.png`). Servido por HTTP local con MIME `application/wasm` para `index.wasm`. |
| Suite y auditorías de UI | **EJECUTADAS** | `1034 passed / 1 failed` y `9 [SMALL]` son idénticos al baseline previo a esta fase; la comprobación de flujo UI dio `17 passed / 0 failed`. |

La implementación queda lista para prueba en dispositivo. No se ha declarado
Safari/iPhone como validado y no se han creado commits ni publicaciones.
