class_name DeployField
extends Control

## Holographic deployment surface drawn behind a battlefield row.
##
## The five pads are intentionally subtle when empty and light up with the
## faction colour, so empty slots read as part of the environment instead of a
## grid of boxes. Unit views are drawn above this layer by the combat screen.

const PAD_COUNT := 5

var faction: String = "UNE"
var is_player_side: bool = true
var motion_enabled: bool = true
var occupied_count: int = 0
var selected_slot: int = -1
var target_slots: Array[int] = []

var _phase: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(motion_enabled)


func configure(faction_name: String, player_side: bool) -> void:
	faction = str(faction_name).to_upper()
	is_player_side = player_side
	queue_redraw()


func set_motion_enabled(value: bool) -> void:
	motion_enabled = value
	set_process(value)
	queue_redraw()


func set_slot_states(occupied: int, selected: int = -1, targetable: Array[int] = []) -> void:
	occupied_count = clampi(occupied, 0, PAD_COUNT)
	selected_slot = selected
	target_slots = targetable.duplicate()
	queue_redraw()


func _process(delta: float) -> void:
	if not motion_enabled or not is_visible_in_tree():
		return
	_phase += delta
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w <= 4.0 or h <= 4.0:
		return
	var col := UITheme.faction_color(faction)
	var slot := w / float(PAD_COUNT)
	var cy := h * (0.53 if is_player_side else 0.47)
	var rx := clampf(slot * 0.34, 28.0, 68.0)
	var ry := clampf(h * 0.24, 12.0, 30.0)

	# Recessed runway and structural seams tie all five deployment stations
	# together as one deck, instead of reading as five floating buttons.
	var runway := Rect2(0, cy - ry * 1.38, w, ry * 2.76)
	draw_rect(runway, Color("07111d", 0.42))
	draw_line(Vector2(0, cy - ry * 1.38), Vector2(w, cy - ry * 1.38),
		Color("a2d4e5", 0.24), 1.2, true)
	draw_line(Vector2(0, cy + ry * 1.38), Vector2(w, cy + ry * 1.38),
		Color("020811", 0.92), 2.0, true)
	for i in range(PAD_COUNT + 1):
		var seam_x := slot * float(i)
		draw_line(Vector2(seam_x, cy - ry * 1.7), Vector2(seam_x, cy - ry * 1.25),
			Color("7bb4c9", 0.3), 1.0, true)
		draw_line(Vector2(seam_x, cy + ry * 1.25), Vector2(seam_x, cy + ry * 1.7),
			Color("7bb4c9", 0.22), 1.0, true)
	for i in range(PAD_COUNT):
		var cx := slot * (float(i) + 0.5)
		var pulse := 0.5 + 0.5 * sin(_phase * 1.6 + float(i) * 0.85)
		var is_selected := i == selected_slot
		var is_targetable := target_slots.has(i)
		var active_color := UITheme.COLOR_RED if is_targetable and not is_player_side else UITheme.COLOR_GOLD if is_selected else col
		var ring_alpha := (0.46 + 0.24 * pulse) if motion_enabled and (is_selected or is_targetable) else 0.3 if motion_enabled else 0.38
		var occupied_alpha := 0.14 if i < occupied_count else 0.0
		# Stacked elliptical metal plate with inset emitter and an underlit rim.
		_draw_ellipse(cx, cy + ry * 0.35, rx * 1.06, ry * 0.76, Color("01050c", 0.88))
		_draw_ellipse(cx, cy, rx, ry, Color("101f2e", 0.93))
		_draw_ellipse(cx, cy - 1.0, rx * 0.84, ry * 0.67, Color("1b2c3b", 0.88))
		_draw_ellipse(cx, cy - 2.0, rx * 0.68, ry * 0.45,
			UITheme.with_alpha(active_color, 0.08 + occupied_alpha + (0.10 if is_selected or is_targetable else 0.0)))
		_draw_ellipse_outline(cx, cy, rx, ry, Color("a2ccdc", 0.48), 1.6)
		_draw_ellipse_outline(cx, cy - 2.0, rx * 0.84, ry * 0.67,
			UITheme.with_alpha(active_color, ring_alpha), 2.6 if is_selected or is_targetable else 1.5)
		_draw_ellipse_outline(cx, cy - 2.0, rx * 0.58, ry * 0.36,
			UITheme.with_alpha(active_color, 0.55), 1.1)
		# segmented emitter arcs and metal clamp details
		for seg in range(6):
			var angle := TAU * float(seg) / 6.0 + (pulse * 0.04 if motion_enabled else 0.0)
			var p1 := Vector2(cx + cos(angle) * rx * 0.9, cy + sin(angle) * ry * 0.9)
			var p2 := Vector2(cx + cos(angle) * rx * 0.78, cy + sin(angle) * ry * 0.78)
			draw_line(p1, p2, Color("b0c9d4", 0.72), 2.0, true)
		# Inner alignment diamond brightens when this slot is selected or targetable.
		var d := maxf(3.0, ry * 0.20)
		var core_col := active_color if is_selected or is_targetable else UITheme.with_alpha(col, 0.42)
		draw_colored_polygon(PackedVector2Array([
			Vector2(cx, cy - d), Vector2(cx + d, cy),
			Vector2(cx, cy + d), Vector2(cx - d, cy),
		]), UITheme.with_alpha(core_col, 0.75))
		draw_circle(Vector2(cx, cy), d * 0.42, UITheme.with_alpha(active_color, 0.9 if is_selected or is_targetable else 0.35))
		for side in [-1.0, 1.0]:
			var notch_y: float = cy + side * ry * 1.55
			draw_rect(Rect2(cx - 10.0, notch_y - 2.0, 20.0, 4.0), Color("030914", 0.9))
			draw_rect(Rect2(cx - 7.0, notch_y - 1.0, 14.0, 1.5), UITheme.with_alpha(active_color, ring_alpha))
		if is_selected or is_targetable:
			draw_line(Vector2(cx - rx * 0.45, cy - ry * 1.1),
				Vector2(cx + rx * 0.45, cy - ry * 1.1), UITheme.with_alpha(active_color, 0.72), 2.0, true)
	# Deployment direction arrow: enemies push down, the player pushes up.
	var ay := h - 5.0 if is_player_side else 5.0
	var dir := -1.0 if is_player_side else 1.0
	draw_polyline(PackedVector2Array([
		Vector2(w * 0.5 - 8.0, ay - dir * 4.0),
		Vector2(w * 0.5, ay + dir * 2.0),
		Vector2(w * 0.5 + 8.0, ay - dir * 4.0),
	]), UITheme.with_alpha(col, 0.22), 1.2, true)
	# Scanner sweep when animation is enabled.
	if motion_enabled:
		var sweep_x := fmod(_phase * 46.0, w)
		draw_rect(Rect2(sweep_x, cy - ry, 2.0, ry * 2.0),
			UITheme.with_alpha(col, 0.08))


func _draw_ellipse(cx: float, cy: float, rx: float, ry: float, color: Color) -> void:
	draw_colored_polygon(_ellipse_points(cx, cy, rx, ry), color)


func _draw_ellipse_outline(cx: float, cy: float, rx: float, ry: float,
		color: Color, width: float) -> void:
	var points := _ellipse_points(cx, cy, rx, ry)
	points.append(points[0])
	draw_polyline(points, color, width, true)


func _ellipse_points(cx: float, cy: float, rx: float, ry: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in range(32):
		var angle := TAU * float(i) / 32.0
		points.append(Vector2(cx + cos(angle) * rx, cy + sin(angle) * ry))
	return points
