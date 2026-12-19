# Guía de exportación Web — Project Nexus

Esta guía describe la exportación HTML5/WebAssembly añadida en la fase 16.0.
El objetivo es abrir PROJECT NEXUS en un navegador de escritorio y,
posteriormente, en Safari desde iPhone, sin modificar Windows ni Android.

## Alcance

- Preset: `Web` en `game/export_presets.cfg`.
- Plantilla: Godot 4.3 stable, variante `web_nothreads_release.zip`.
- Carcasa: `game/web_shell.html`.
- Salida: `build/web/index.html` y archivos asociados.
- Canvas lógico: `720x1280`, sin cambios.
- Reglas de juego, cartas, IA, economía y progresión: sin cambios.

El preset usa `variant/thread_support=false` y
`progressive_web_app/ensure_cross_origin_isolation_headers=false`. Por tanto,
la exportación no necesita `SharedArrayBuffer`, COOP ni COEP.

## Requisitos

- Godot 4.3 stable con plantillas `4.3.stable` instaladas en
  `%APPDATA%\Godot\export_templates\4.3.stable`.
- Verificar que existen `web_release.zip` y `web_nothreads_release.zip`.
- Un servidor HTTP estático. Abrir `index.html` con `file://` no es válido.

## Exportar desde Windows

```powershell
New-Item -ItemType Directory -Force -Path build\web
$exe = Join-Path $env:TEMP 'opencode\godot\Godot_v4.3-stable_win64_console.exe'
& $exe --headless --path game --export-release "Web" "C:\Users\Nacho\project_nexus\build\web\index.html"
```

Si se usa otra instalación de Godot, sustituir `$exe` por la ruta del ejecutable
headless. El comando debe terminar con `EXITCODE=0`.

### Archivos generados

| Archivo | Uso |
|---|---|
| `index.html` | Página generada a partir de `game/web_shell.html`. |
| `index.js` | Cargador del motor. |
| `index.wasm` | Módulo WebAssembly sin hilos. |
| `index.pck` | Paquete del juego. |
| `index.png` | Splash de carga. |
| `index.icon.png`, `index.apple-touch-icon.png` | Iconos. |
| `index.audio.worklet.js` | Soporte de audio web de Godot. |

No editar `build/web/index.html` a mano: una nueva exportación lo sobrescribe.
Las modificaciones de carcasa, CSS o aviso de rotación van en
`game/web_shell.html`.

`build/` está ignorado por `.gitignore`. Para publicar, copiar el contenido de
`build/web/` al directorio que publique el servidor o añadir explícitamente esos
archivos al control de versiones. `game/web_shell.html` no está ignorado y debe
formar parte del repositorio.

## Probar en local

Desde la raíz del proyecto:

```powershell
python -m http.server 8765 --bind 127.0.0.1 --directory build\web
```

Abrir `http://127.0.0.1:8765/index.html`. Comprobar que:

1. Aparece la pantalla de carga y desaparece al terminar.
2. El juego se ve en horizontal.
3. En un viewport vertical estrecho aparece el aviso para girar el dispositivo.
4. No hay errores en la consola del navegador.

El servidor debe servir `index.wasm` como `application/wasm`. Python lo hace en
el entorno validado. Para producción, usar un servidor estático estándar.

## Publicar en GitHub Pages

1. Exportar con el comando anterior.
2. Copiar **todo** el contenido de `build/web/` al directorio que sirva Pages
   (por ejemplo, un directorio `site/` o la raíz de la rama de publicación).
3. Conservar los nombres `index.*`: el cargador y el paquete comparten el prefijo
   del HTML.
4. Publicar por HTTPS. GitHub Pages ya sirve HTTPS y comprime con gzip.
5. No añadir cabeceras COOP/COEP: la exportación no las necesita.
6. Usar rutas relativas; la carcasa generada referencia `index.js`, `index.png`
   e `index.icon.png` sin rutas absolutas.

La instalación como PWA no está habilitada en este preset. En iPhone se puede
abrir directamente en Safari y, si se desea, añadir el sitio a la pantalla de
inicio desde el menú de Safari.

## Uso en iPhone / Safari

- Mantener el dispositivo en **horizontal**. La web no puede garantizar el
  bloqueo de orientación que sí aplica al APK de Android; la carcasa muestra un
  aviso cuando detecta un viewport vertical de móvil.
- No usar zoom ni doble toque: el viewport y `touch-action: none` evitan
  desplazamiento y zoom accidentales.
- La carcasa reserva `env(safe-area-inset-*)` para las barras y el área segura
  de Safari.
- La partida y el progreso se guardan en `user://save/*.json`, que en Web se
  mapea a IndexedDB por origen. El modo privado o borrar datos del sitio puede
  eliminar la partida.
- Safari puede retrasar audio hasta el primer gesto del usuario. Actualmente no
  hay archivos de audio empaquetados.

## Estado de validación

| Entorno | Estado | Detalle |
|---|---|---|
| Windows | **VALIDADO EN WINDOWS** | Exportación exitosa, archivos generados, HTML sin marcadores ni rutas absolutas. |
| Navegador de escritorio | **NAVEGADOR ESCRITORIO** | Chrome headless sobre HTTP local: motor iniciado, sin errores JS, aviso de rotación conmutado por viewport. |
| Safari iOS | **SAFARI IOS** | No ejecutado: sin Mac, Xcode ni Safari iOS disponible. |
| iPhone físico | **PENDIENTE DE PRUEBA EN IPHONE** | Faltan pruebas reales de táctil, rotación física, safe areas, IndexedDB y audio. |

La suite GDScript conserva el baseline de `1034 passed / 1 failed` y la auditoría
de layout conserva 9 avisos `[SMALL]` preexistentes. Véase
`docs/TEST_REPORT.md` y `docs/WEB_COMPATIBILITY_AUDIT.md`.

## Resolución de problemas

- **`Could not read HTML shell`**: comprobar que `game/web_shell.html` existe y
  que `html/custom_html_shell` vale `res://web_shell.html`.
- **La página muestra un error de funciones WebGL**: el navegador debe soportar
  WebGL 2.0.
- **La carga se queda detenida**: servir por HTTP, no por `file://`, y
  comprobar que `index.wasm` se entrega como `application/wasm`.
- **El aviso de rotación no aparece**: comprobar que el viewport es más alto que
  ancho y que su anchura es menor o igual que 1024 px.
- **No se conserva la partida**: verificar que Safari permite almacenamiento del
  sitio y que no se está usando modo privado.
