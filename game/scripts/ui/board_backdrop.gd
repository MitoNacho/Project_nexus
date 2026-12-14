class_name BoardBackdrop
extends Control

## Procedural battlefield dressing drawn over the generated board texture.
##
## Adds the missing depth layers without touching gameplay: a distant hangar
## silhouette, faction-coloured atmosphere at both deployment ends, a pulsing
## central energy seam, side rails, and slow ambient motes. Everything is drawn
## with CanvasItem primitives, so it costs no extra textures and stays cheap on
## mobile. Motion can be disabled by the settings screen.

const MOTE_COUNT := 26

var player_faction: String = "UNE"
var enemy_faction: String = "XENOS"
var seam_ratio: float = 0.5
var motion_enabled: bool = true

var _phase: float = 0.0
var _motes: Array = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	resized.connect(_rebuild_motes)
	_rebuild_motes()
	set_process(motion_enabled)


func configure(player: String, enemy: String) -> void:
	player_faction = str(player).to_upper()
	enemy_faction = str(enemy).to_upper()
	queue_redraw()


func set_motion_enabled(value: bool) -> void:
	motion_enabled = value
	set_process(value)
	if not value:
		_phase = 0.0
	queue_redraw()


func _rebuild_motes() -> void:
	_motes.clear()
	_rng.seed = 1313
	var w := maxf(size.x, 1.0)
	var h := maxf(size.y, 1.0)
	for i in range(MOTE_COUNT):
		_motes.append(Vector3(
			_rng.randf_range(10.0, w - 10.0),
			_rng.randf_range(0.0, h),
			_rng.randf_range(6.0, 22.0)))
	queue_redraw()


func _process(delta: float) -> void:
	if not motion_enabled or not is_visible_in_tree():
		return
	_phase += delta
	var h := maxf(size.y, 1.0)
	for i in range(_motes.size()):
		var mote: Vector3 = _motes[i]
		mote.y -= mote.z * delta
		if mote.y < -8.0:
			mote.y = h + 8.0
		_motes[i] = mote
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w <= 2.0 or h <= 2.0:
		return
	var pcol := UITheme.faction_color(player_faction)
	var ecol := UITheme.faction_color(enemy_faction)

	# Angular hangar trusses framing the play area.
	_draw_truss(Rect2(0, 0, w, h), ecol, true)
	_draw_truss(Rect2(0, 0, w, h), pcol, false)

	# Faction atmosphere near each deployment end.
	_draw_end_glow(w, h * 0.16, ecol, 1.0)
	_draw_end_glow(w, h * 0.86, pcol, -1.0)

	# Side rails with regular mechanical ticks.
	_draw_side_rail(Vector2(7, 0), h, ecol)
	_draw_side_rail(Vector2(w - 7, 0), h, pcol)

	# Central confrontation seam.
	_draw_seam(w, h, pcol, ecol)

	# Ambient motes drifting upward. Kept static when motion is disabled.
	for mote in _motes:
		var m: Vector3 = mote
		var twinkle := 0.35 + 0.35 * absf(sin((m.x + m.y) * 0.05 + _phase * 0.8))
		draw_circle(Vector2(m.x, m.y), 1.1, UITheme.with_alpha(UITheme.COLOR_TEXT, twinkle * 0.5))


func _draw_truss(bounds: Rect2, col: Color, top: bool) -> void:
	var w := bounds.size.x
	var h := bounds.size.y
	var arm := minf(w * 0.30, 190.0)
	var band_y := 0.0 if top else h
	var dir := 1.0 if top else -1.0
	# Distant structural beams receding into the environment.
	for i in range(3):
		var inset := 14.0 + i * 13.0
		var y := band_y + dir * (7.0 + i * 12.0)
		draw_line(Vector2(inset, y), Vector2(inset + arm, y),
			UITheme.with_alpha(col, 0.20 - i * 0.05), 1.0, true)
		draw_line(Vector2(w - inset - arm, y), Vector2(w - inset, y),
			UITheme.with_alpha(col, 0.20 - i * 0.05), 1.0, true)
	for i in range(5):
		var t := float(i) / 4.0
		var x := 24.0 + t * (w * 0.5 - 48.0)
		var y0 := band_y + dir * 4.0
		var y1 := band_y + dir * (10.0 + (1.0 - t) * 26.0)
		draw_line(Vector2(x, y0), Vector2(x + 10.0, y1),
			UITheme.with_alpha(col, 0.16), 1.0, true)
		draw_line(Vector2(w - x, y0), Vector2(w - x - 10.0, y1),
			UITheme.with_alpha(col, 0.16), 1.0, true)
	# Lit windows on the far structure.
	for i in range(7):
		var wx := w * (0.18 + 0.10 * i) + (6.0 if top else -6.0)
		var wy := band_y + dir * 6.0
		var lit := 0.10 + 0.10 * absf(sin(i * 1.7 + _phase * 0.5))
		draw_rect(Rect2(wx, wy, 2.0, 2.0), UITheme.with_alpha(UITheme.COLOR_TEXT, lit))


func _draw_end_glow(w: float, y: float, col: Color, dir: float) -> void:
	for i in range(9):
		var band_h := 5.0 + i * 9.0
		var alpha := 0.030 * (9.0 - i)
		draw_rect(Rect2(0, y - dir * band_h * 0.5, w, band_h),
			UITheme.with_alpha(col, alpha))
	# Central faction marker just inside the deployment end.
	var cx := w * 0.5
	var cy := y + dir * 44.0
	draw_line(Vector2(cx - 52.0, cy), Vector2(cx - 20.0, cy), UITheme.with_alpha(col, 0.25), 1.0, true)
	draw_line(Vector2(cx + 20.0, cy), Vector2(cx + 52.0, cy), UITheme.with_alpha(col, 0.25), 1.0, true)
	var d := 5.0
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx, cy - d), Vector2(cx + d, cy), Vector2(cx, cy + d), Vector2(cx - d, cy),
	]), UITheme.with_alpha(col, 0.4))


func _draw_side_rail(origin: Vector2, h: float, col: Color) -> void:
	draw_line(origin, origin + Vector2(0, h), UITheme.with_alpha(col, 0.12), 1.0, true)
	var step := 96.0
	var y := step * 0.5
	while y < h:
		draw_line(origin + Vector2(-3, y), origin + Vector2(3, y),
			UITheme.with_alpha(col, 0.22), 1.0, true)
		draw_circle(origin + Vector2(0, y + 12.0), 1.4, UITheme.with_alpha(col, 0.18))
		y += step


func _draw_seam(w: float, h: float, pcol: Color, ecol: Color) -> void:
	var y := h * clampf(seam_ratio, 0.2, 0.8)
	var pulse := 0.42 + 0.16 * sin(_phase * 1.7)
	# Soft energy haze around the seam.
	for i in range(6):
		var pad := 2.0 + i * 5.0
		draw_rect(Rect2(0, y - pad, w, pad * 2.0),
			UITheme.with_alpha(UITheme.COLOR_CYAN, 0.028 * (6 - i)))
	draw_line(Vector2(12, y), Vector2(w - 12, y),
		UITheme.with_alpha(UITheme.COLOR_CYAN, pulse * 0.5), 1.6, true)
	# Energy packets travelling along the seam.
	var packet := 26.0
	var offset := fmod(_phase * 34.0, w + packet)
	var x := offset - packet
	while x < w:
		if x > 8.0 and x < w - 8.0:
			var shift := clampf(x / maxf(w, 1.0), 0.0, 1.0)
			var col := ecol.lerp(pcol, shift)
			draw_line(Vector2(x, y), Vector2(minf(x + 14.0, w - 8.0), y),
				UITheme.with_alpha(col, 0.55), 2.0, true)
		x += packet * 2.0
	# Faction chevrons pointing at the confrontation line.
	for i in range(3):
		var cx := w * (0.25 + i * 0.25)
		draw_polyline(PackedVector2Array([
			Vector2(cx - 6, y - 9), Vector2(cx, y - 4), Vector2(cx + 6, y - 9),
		]), UITheme.with_alpha(ecol, 0.5), 1.2, true)
		draw_polyline(PackedVector2Array([
			Vector2(cx - 6, y + 9), Vector2(cx, y + 4), Vector2(cx + 6, y + 9),
		]), UITheme.with_alpha(pcol, 0.5), 1.2, true)
