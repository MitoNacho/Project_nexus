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
	var cy := h * 0.5
	var radius := clampf(minf(h * 0.40, slot * 0.34), 8.0, 36.0)

	# Platform base line under the pads.
	var base_y := cy + radius * 0.92
	draw_line(Vector2(slot * 0.25, base_y), Vector2(w - slot * 0.25, base_y),
		UITheme.with_alpha(col, 0.16), 1.0, true)
	for i in range(PAD_COUNT):
		var cx := slot * (float(i) + 0.5)
		var pulse := 0.5 + 0.5 * sin(_phase * 1.6 + float(i) * 0.85)
		var ring_alpha := (0.34 + 0.16 * pulse) if motion_enabled else 0.42
		# Soft filled disc so the pad is visible without becoming a solid block.
		for step in range(3):
			var r := radius * (0.98 - step * 0.22)
			draw_circle(Vector2(cx, cy), r, UITheme.with_alpha(col, 0.035 + step * 0.018))
		# Broken outer ring: four arc segments leave the slot feeling holographic.
		for seg in range(4):
			var start := float(seg) * TAU / 4.0 + 0.16 + _phase * 0.22
			draw_arc(Vector2(cx, cy), radius, start, start + TAU / 4.0 - 0.32,
				12, UITheme.with_alpha(col, ring_alpha), 1.8, true)
		# Inner alignment diamond and cardinal ticks.
		var d := maxf(3.0, radius * 0.18)
		draw_colored_polygon(PackedVector2Array([
			Vector2(cx, cy - d), Vector2(cx + d, cy),
			Vector2(cx, cy + d), Vector2(cx - d, cy),
		]), UITheme.with_alpha(col, 0.5))
		draw_line(Vector2(cx, cy - radius - 4.0), Vector2(cx, cy - radius + 2.0),
			UITheme.with_alpha(col, 0.5), 1.0, true)
		draw_line(Vector2(cx - radius - 4.0, cy), Vector2(cx - radius + 2.0, cy),
			UITheme.with_alpha(col, 0.34), 1.0, true)
		draw_line(Vector2(cx + radius - 2.0, cy), Vector2(cx + radius + 4.0, cy),
			UITheme.with_alpha(col, 0.34), 1.0, true)
	# Deployment direction arrow: enemies push down, the player pushes up.
	var ay := h - 8.0 if is_player_side else 8.0
	var dir := -1.0 if is_player_side else 1.0
	draw_polyline(PackedVector2Array([
		Vector2(w * 0.5 - 8.0, ay - dir * 4.0),
		Vector2(w * 0.5, ay + dir * 2.0),
		Vector2(w * 0.5 + 8.0, ay - dir * 4.0),
	]), UITheme.with_alpha(col, 0.22), 1.2, true)
	# Scanner sweep when animation is enabled.
	if motion_enabled:
		var sweep_x := fmod(_phase * 46.0, w)
		draw_rect(Rect2(sweep_x, cy - radius, 2.0, radius * 2.0),
			UITheme.with_alpha(col, 0.05))
