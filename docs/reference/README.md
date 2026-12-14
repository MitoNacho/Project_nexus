# Carpeta de referencias visuales

Aquí puedes dejar las imágenes que quieras usar como **referencia de estilo**:
capturas de otras interfaces, bocetos, paletas, composiciones, anotaciones sobre
pantallas del propio juego, etc. No son assets del juego: no se exportan a
Windows ni Android y no se cargan en tiempo de ejecución.

## Cómo dejarlas

1. Copia la imagen en esta carpeta (`docs/reference/`).
2. Usa un nombre que diga qué pantalla o elemento quieres cambiar. Ejemplos:
   - `battlefield_reference.png`
   - `card_frame_reference.png`
   - `collection_reference.png`
   - `combat_hud_reference.png`
   - `palette_reference.png`
3. Dime el nombre del archivo y qué te gusta de la referencia: colores,
   distribución, marcos, tipografía, ambiente, etc. Cuanto más concreto, mejor.
4. También puedes adjuntar la imagen directamente en el chat, si el cliente lo
   permite.

Formatos válidos: PNG, JPG/JPEG o WebP. Para anotaciones, una captura con flechas
o texto encima ayuda mucho. Si la referencia es una captura de pantalla, intenta
que la zona a cambiar se vea completa.

## Límites

- Las referencias son solo para **dirección visual**; no copiamos arte, marcos,
  logotipos ni branding protegido de otros juegos al producto final.
- Los assets reales del juego viven en:
  - `game/assets/cards/` — ilustraciones por carta (`art_<card_id>.png`).
  - `game/assets/ui/` — iconos, comandantes, gemas de rareza, banners.
  - `game/assets/backgrounds/` — fondos de menú y campo de batalla.
  - `game/assets/fonts/` — fuentes y su licencia.
- Si quieres sustituir un asset definitivo, dime cuál y lo integramos respetando
  el nombre de archivo esperado por el código.

## Flujo de trabajo

1. Tú dejas la referencia y describes el objetivo.
2. Yo localizo el componente (`card_view.gd`, `ui_theme.gd`, `combat_ui.gd`,
   `meta_ui.gd`, fondos, etc.), implemento el cambio y mantengo los tamaños
   aprobados de carta, unidad y fuente.
3. Ejecuto tests, auditoría de layout y capturas runtime.
4. Te indico los archivos tocados, el commit y cómo verlo en el editor (F5).
