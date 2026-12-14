class_name CommanderHull
extends Control

## Decorative spaceship-shaped hull drawn behind a commander strip.
## Presentation only: the combat UI owns all real state.

var faction: String = "UNE"
var is_player_side: bool = true
var targetable: bool = false
var _phase: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)

func configure(faction_name: String, player_side: bool) -> void:
	faction = str(faction_name).to_upper()
	is_player_side = player_side
	queue_redraw()

func set_targetable(value: bool) -> void:
	targetable = value
	queue_redraw()

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_phase += delta
	if targetable or fmod(_phase, 0.08) < delta:
		queue_redraw()

func _draw() -> void:
	var w := size.x
	var h := size.y
	if w <= 20.0 or h <= 20.0:
		return
	var col := UITheme.faction_color(faction)
	var accent := UITheme.faction_accent(faction)
	var danger := UITheme.COLOR_RED if targetable else col
	var pts := _hull_points(Rect2(Vector2.ZERO, size), is_player_side)
	# Outer hull fill.
	draw_colored_polygon(pts, Color(0.04, 0.08, 0.15, 0.94))
	# Inner plate.
	var inner := _hull_points(Rect2(Vector2(10, 8), Vector2(w - 20, h - 16)), is_player_side)
	draw_colored_polygon(inner, Color(0.02, 0.05, 0.10, 0.72))
	# Border glow / target pulse.
	var pulse := 0.7 + 0.3 * absf(sin(_phase * (6.0 if targetable else 1.8)))
	var border_col := UITheme.COLOR_RED if targetable else UITheme.with_alpha(col, 0.55 + 0.18 * pulse)
	draw_polyline(_closed(pts), border_col, 2.4 if targetable else 1.6, true)
	draw_polyline(_closed(inner), UITheme.with_alpha(col, 0.22), 1.0, true)
	# Engine cluster on the rear.
	var cx := w * (0.18 if is_player_side else 0.82)
	var cy := h * 0.5
	var nose_dir := -1.0 if is_player_side else 1.0
	_draw_engine(Vector2(cx, cy), nose_dir, h, accent, col)
	_draw_engine(Vector2(cx, cy - h * 0.28), nose_dir, h * 0.55, accent, col)
	_draw_engine(Vector2(cx, cy + h * 0.28), nose_dir, h * 0.55, accent, col)
	# Bridge window near nose.
	var bridge := Vector2(w * (0.90 if is_player_side else 0.10), cy)
	var bw := 18.0
	var bh := 10.0
	var bpts := PackedVector2Array([
		bridge + Vector2(-bw, -bh), bridge + Vector2(bw * 0.4, -bh * 0.7),
		bridge + Vector2(bw, 0), bridge + Vector2(bw * 0.4, bh * 0.7),
		bridge + Vector2(-bw, bh), bridge + Vector2(-bw * 0.5, 0)
	])
	draw_colored_polygon(bpts, UITheme.with_alpha(col, 0.10))
	draw_polyline(_closed(bpts), UITheme.with_alpha(col, 0.55), 1.2, true)
	# Hull lines.
	var line_y := h * 0.5
	draw_line(Vector2(w * 0.22, line_y), Vector2(w * 0.78, line_y), UITheme.with_alpha(col, 0.10), 1.0, true)
	for i in range(3):
		var x := w * (0.32 + float(i) * 0.16)
		draw_line(Vector2(x, h * 0.18), Vector2(x + 10.0 * nose_dir, h * 0.30), UITheme.with_alpha(col, 0.18), 1.0, true)
		draw_line(Vector2(x, h * 0.82), Vector2(x + 10.0 * nose_dir, h * 0.70), UITheme.with_alpha(col, 0.18), 1.0, true)
	# Target brackets.
	if targetable:
		var m := 14.0
		var tcol := UITheme.with_alpha(UITheme.COLOR_RED, 0.75 + 0.25 * pulse)
		for c in [Vector2(m, m), Vector2(w - m, m), Vector2(m, h - m), Vector2(w - m, h - m)]:
			var sx := 1.0 if c.x < w * 0.5 else -1.0
			var sy := 1.0 if c.y < h * 0.5 else -1.0
			draw_line(c, c + Vector2(16.0 * sx, 0), tcol, 2.0, true)
			draw_line(c, c + Vector2(0, 16.0 * sy), tcol, 2.0, true)

func _draw_engine(pos: Vector2, nose_dir: float, hull_h: float, accent: Color, col: Color) -> void:
	var r := maxf(3.0, hull_h * 0.045)
	var glow := 0.45 + 0.35 * (0.5 + 0.5 * sin(_phase * 3.0 + pos.y * 0.05))
	draw_circle(pos, r + 3.0, UITheme.with_alpha(accent, glow * 0.20))
	draw_circle(pos, r, UITheme.with_alpha(accent, glow * 0.65))
	draw_circle(pos, r * 0.45, UITheme.with_alpha(Color.WHITE, glow * 0.8))
	# nozzle triangle pointing backward (away from nose)
	var back := -nose_dir
	var p := PackedVector2Array([
		pos + Vector2(back * r * 3.2, 0),
		pos + Vector2(-back * r * 0.5, -r * 1.4),
		pos + Vector2(-back * r * 0.5, r * 1.4),
	])
	draw_colored_polygon(p, UITheme.with_alpha(col, 0.18))
	draw_polyline(_closed(p), UITheme.with_alpha(col, 0.45), 1.0, true)

func _hull_points(rect: Rect2, player_side: bool) -> PackedVector2Array:
	var l := rect.position.x
	var t := rect.position.y
	var r := rect.end.x
	var b := rect.end.y
	var w := rect.size.x
	var h := rect.size.y
	var notch := h * 0.20
	var wing := w * 0.08
	var nose := w * 0.10
	if player_side:
		# Nose points right, engines on left.
		return PackedVector2Array([
			Vector2(l + wing, t + notch),
			Vector2(l + w * 0.28, t),
			Vector2(r - nose, t + h * 0.12),
			Vector2(r, t + h * 0.5),
			Vector2(r - nose, b - h * 0.12),
			Vector2(l + w * 0.28, b),
			Vector2(l + wing, b - notch),
			Vector2(l, b - h * 0.30),
			Vector2(l + wing * 0.5, b - h * 0.5),
			Vector2(l, t + h * 0.30),
		])
	else:
		# Nose points left, engines on right.
		return PackedVector2Array([
			Vector2(l + nose, t + h * 0.12),
			Vector2(l + w * 0.72, t),
			Vector2(r - wing, t + notch),
			Vector2(r, t + h * 0.30),
			Vector2(r - wing * 0.5, t + h * 0.5),
			Vector2(r, b - h * 0.30),
			Vector2(r - wing, b - notch),
			Vector2(l + w * 0.72, b),
			Vector2(l + nose, b - h * 0.12),
			Vector2(l, b - h * 0.5),
		])

func _closed(pts: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array(pts)
	if out.size() > 0:
		out.append(out[0])
	return out
