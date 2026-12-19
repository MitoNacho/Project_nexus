class_name CommanderPanel
extends PanelContainer

## Premium commander HUD module (presentation only).
## Renders a faction-flavored command console: portrait, identity, HP, shield,
## energy cores and secondary resources. The combat engine remains the only
## source of truth; this component only mirrors state and plays visual FX.

const UIThemeScript = preload("res://scripts/ui/ui_theme.gd")
const TOUCH_MOUSE_SUPPRESS_MS := 500

signal commander_pressed(is_player_side: bool)

@export var is_player_side: bool = true

var faction: String = "UNE"
var commander_name: String = "COMANDANTE"
var commander_subtitle: String = ""
var targetable: bool = false
var _hp_current: int = 30
var _hp_max: int = 30
var _hp_display: float = 30.0
var _shield: int = 0
var _energy: int = 0
var _max_energy: int = 0
var _phase: float = 0.0
var _turn_active: bool = false
var _last_hp: int = -1
var _last_shield: int = -1
var _flash_t: float = 0.0
var _heal_t: float = 0.0
var _shield_t: float = 0.0
var _active_pointer_index: int = -1
var _active_pointer_from_touch: bool = false
var _last_touch_release_ms: int = -TOUCH_MOUSE_SUPPRESS_MS * 2

# Exposed nodes for combat_ui compatibility / FX anchors.
var portrait_frame: PanelContainer
var portrait: TextureRect
var name_label: Label
var subtitle_label: Label
var hp_bar: ProgressBar
var hp_value_label: Label
var shield_chip: PanelContainer
var shield_value_label: Label
var energy_label: Label
var energy_cores: HBoxContainer
var hand_label: Label
var _frame: Control
var _portrait_stack: Control
var _display_scale: float = 1.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	pivot_offset = size * 0.5
	resized.connect(func(): pivot_offset = size * 0.5)
	set_process(true)
	gui_input.connect(_on_gui_input)
	_build()

func _build() -> void:
	for c in get_children():
		c.queue_free()
	# Base transparent; custom frame draws the hull.
	var base := UIThemeScript.panel_style(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 0, 0)
	base.content_margin_left = 0
	base.content_margin_right = 0
	base.content_margin_top = 0
	base.content_margin_bottom = 0
	add_theme_stylebox_override("panel", base)

	_frame = _CommanderFrame.new()
	_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_frame)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 3)
	margin.add_theme_constant_override("margin_bottom", 3)
	add_child(margin)

	var root := HBoxContainer.new()
	root.add_theme_constant_override("separation", 14)
	margin.add_child(root)

	# Portrait block
	_portrait_stack = Control.new()
	_portrait_stack.custom_minimum_size = Vector2(112, 112)
	_portrait_stack.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	root.add_child(_portrait_stack)

	portrait_frame = PanelContainer.new()
	portrait_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	portrait_frame.add_theme_stylebox_override("panel", UIThemeScript.panel_style(
		Color(0.01, 0.03, 0.06, 0.96), UIThemeScript.COLOR_STROKE, 14, 2, 8))
	_portrait_stack.add_child(portrait_frame)

	portrait = TextureRect.new()
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_frame.add_child(portrait)

	var portrait_overlay := _PortraitOverlay.new()
	portrait_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	portrait_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait_stack.add_child(portrait_overlay)
	_frame.portrait_overlay = portrait_overlay

	# Info block
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 2)
	root.add_child(info)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 8)
	info.add_child(top_row)

	var name_col := VBoxContainer.new()
	name_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_col.add_theme_constant_override("separation", -2)
	top_row.add_child(name_col)

	name_label = UIThemeScript.make_label("COMANDANTE", 25, UIThemeScript.COLOR_TEXT, true)
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_col.add_child(name_label)

	subtitle_label = UIThemeScript.make_label("", 14, UIThemeScript.COLOR_TEXT_FAINT)
	subtitle_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	subtitle_label.uppercase = true
	name_col.add_child(subtitle_label)

	shield_chip = _make_shield_chip()
	top_row.add_child(shield_chip)
	shield_value_label = shield_chip.get_node("Row/Value") as Label

	# Large health rail like a command console readout.
	var hp_row := HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", 8)
	info.add_child(hp_row)

	var hp_icon := UIThemeScript.make_icon(UIThemeScript.icon_path("health"), 24)
	hp_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hp_row.add_child(hp_icon)

	hp_bar = ProgressBar.new()
	hp_bar.custom_minimum_size = Vector2(0, 24)
	hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp_bar.min_value = 0
	hp_bar.max_value = 30
	hp_bar.value = 30
	hp_bar.show_percentage = false
	hp_bar.add_theme_stylebox_override("background", UIThemeScript.panel_style(Color("100d19"), Color("5d283d"), 9, 1))
	hp_row.add_child(hp_bar)
	hp_value_label = UIThemeScript.make_label("30/30", 23, Color("ff5867"), true)
	hp_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hp_row.add_child(hp_value_label)

	# Energy + secondary row
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 10)
	info.add_child(bottom)

	energy_label = UIThemeScript.make_label("ENERGÍA 0/0", 15, UIThemeScript.COLOR_CYAN, true)
	energy_label.uppercase = true
	energy_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bottom.add_child(energy_label)
	energy_cores = HBoxContainer.new()
	energy_cores.add_theme_constant_override("separation", 3)
	energy_cores.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bottom.add_child(energy_cores)

	bottom.add_child(UIThemeScript.make_hspacer())
	hand_label = UIThemeScript.make_label("MANO 0 · MAZO 0 · CEM 0", 13, UIThemeScript.COLOR_TEXT_DIM)
	hand_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	bottom.add_child(hand_label)

	_apply_display_scale()
	_refresh_energy_cores(0, 0)
	_apply_faction_style()


func set_display_scale(value: float) -> void:
	_display_scale = clampf(value, 0.72, 1.22)
	if is_node_ready():
		_apply_display_scale()


func _apply_display_scale() -> void:
	if _portrait_stack == null:
		return
	var s := _display_scale
	_portrait_stack.custom_minimum_size = Vector2(112.0, 112.0) * s
	name_label.add_theme_font_size_override("font_size", maxi(16, UIThemeScript.scale_font_size(roundi(25.0 * s))))
	subtitle_label.add_theme_font_size_override("font_size", maxi(11, UIThemeScript.scale_font_size(roundi(14.0 * s))))
	hp_bar.custom_minimum_size.y = 24.0 * s
	hp_value_label.add_theme_font_size_override("font_size", maxi(17, UIThemeScript.scale_font_size(roundi(23.0 * s))))
	shield_value_label.add_theme_font_size_override("font_size", maxi(15, UIThemeScript.scale_font_size(roundi(20.0 * s))))
	energy_label.add_theme_font_size_override("font_size", maxi(12, UIThemeScript.scale_font_size(roundi(15.0 * s))))
	hand_label.add_theme_font_size_override("font_size", maxi(10, UIThemeScript.scale_font_size(roundi(13.0 * s))))
	for child in energy_cores.get_children():
		child.custom_minimum_size = Vector2(22.0, 22.0) * s

func _make_shield_chip() -> PanelContainer:
	var chip := PanelContainer.new()
	var style := UIThemeScript.panel_style(Color(0.02, 0.10, 0.16, 0.92), UIThemeScript.with_alpha(UIThemeScript.COLOR_CYAN, 0.7), 8, 1)
	style.content_margin_left = 8
	style.content_margin_right = 10
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	chip.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.name = "Row"
	row.add_theme_constant_override("separation", 5)
	chip.add_child(row)
	var icon := UIThemeScript.make_icon(UIThemeScript.icon_path("shield"), 20)
	row.add_child(icon)
	var v := UIThemeScript.make_label("0", 20, UIThemeScript.COLOR_CYAN, true)
	v.name = "Value"
	v.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(v)
	var cap := UIThemeScript.make_label("ESCUDO", 10, UIThemeScript.COLOR_TEXT_DIM)
	cap.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	row.add_child(cap)
	chip.visible = false
	return chip

func configure(faction_name: String, player_side: bool) -> void:
	faction = str(faction_name).to_upper()
	is_player_side = player_side
	if is_node_ready():
		_apply_faction_style()
		queue_redraw()

func set_targetable(value: bool) -> void:
	targetable = value
	_apply_faction_style()
	if _frame != null:
		_frame.targetable = value
		_frame.queue_redraw()
	queue_redraw()

func set_turn_active(active: bool) -> void:
	_turn_active = active
	if _frame != null:
		_frame.turn_active = active
		_frame.queue_redraw()

func update_state(player_state, commander: Dictionary) -> void:
	commander_name = str(commander.get("name", "COMANDANTE"))
	commander_subtitle = "%s // %s" % [UIThemeScript.faction_name(faction), str(commander.get("tagline", ""))]
	name_label.text = commander_name
	subtitle_label.text = commander_subtitle
	var path := UIThemeScript.commander_path(faction)
	if ResourceLoader.exists(path):
		portrait.texture = load(path)

	var hp := int(player_state.hp)
	var max_hp := maxi(1, int(player_state.max_hp))
	var shield := int(player_state.shield)
	var energy := int(player_state.energy)
	var max_energy := int(player_state.max_energy)

	# Detect changes for feedback.
	if _last_hp >= 0:
		if hp < _last_hp:
			_play_hit(_last_hp - hp)
		elif hp > _last_hp:
			_play_heal(hp - _last_hp)
	if _last_shield >= 0 and shield != _last_shield:
		_play_shield(shield - _last_shield)
	_last_hp = hp
	_last_shield = shield

	_hp_current = hp
	_hp_max = max_hp
	_shield = shield
	_energy = energy
	_max_energy = max_energy

	hp_bar.max_value = max_hp
	hp_bar.value = clampi(hp, 0, max_hp)
	var ratio := float(hp) / float(max_hp)
	var hp_color := _hp_color(ratio)
	hp_bar.add_theme_stylebox_override("fill", UIThemeScript.panel_style(hp_color, UIThemeScript.with_alpha(hp_color, 0.7), 7, 0))
	hp_value_label.text = "%d/%d" % [hp, max_hp]
	hp_value_label.add_theme_color_override("font_color", hp_color)

	shield_chip.visible = true
	shield_value_label.text = str(shield)
	energy_label.text = "ENERGIA %d/%d" % [energy, max_energy]
	_refresh_energy_cores(energy, max_energy)
	hand_label.text = "MANO %d · MAZO %d · CEM %d" % [player_state.hand.size(), player_state.deck.size(), player_state.graveyard.size()]
	if _frame != null:
		_frame.faction = faction
		_frame.targetable = targetable
		_frame.turn_active = _turn_active
		_frame.hp_ratio = ratio
		_frame.shield_active = shield > 0
		_frame.queue_redraw()

func _hp_color(ratio: float) -> Color:
	if ratio <= 0.25:
		return UIThemeScript.COLOR_RED
	if ratio <= 0.5:
		return UIThemeScript.COLOR_GOLD
	return Color("ff4358")

func _apply_faction_style() -> void:
	var col := UIThemeScript.faction_color(faction)
	var border := UIThemeScript.COLOR_RED if targetable else UIThemeScript.with_alpha(col, 0.72)
	if portrait_frame != null:
		portrait_frame.add_theme_stylebox_override("panel", UIThemeScript.panel_style(
			Color(0.01, 0.03, 0.06, 0.96), border, 10, 2))
	if name_label != null:
		name_label.add_theme_color_override("font_color", UIThemeScript.COLOR_TEXT)
	if subtitle_label != null:
		subtitle_label.add_theme_color_override("font_color", UIThemeScript.with_alpha(col, 0.95))
	if energy_label != null:
		energy_label.add_theme_color_override("font_color", UIThemeScript.with_alpha(col, 0.95))
	if _frame != null:
		_frame.faction = faction
		_frame.targetable = targetable
		_frame.turn_active = _turn_active
		_frame.queue_redraw()

func _refresh_energy_cores(energy: int, max_energy: int) -> void:
	for c in energy_cores.get_children():
		c.queue_free()
	var total := maxi(10, max_energy)
	for i in range(total):
		var core := _EnergyCore.new()
		core.custom_minimum_size = Vector2(22, 22) * _display_scale
		core.active = i < energy
		core.faction = faction
		core.index = i
		energy_cores.add_child(core)

func _on_gui_input(event: InputEvent) -> void:
	var pressed := false
	var pointer_id := 0
	var from_touch := false
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		pressed = mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		pointer_id = st.index + 1
		pressed = st.pressed
		from_touch = true
	else:
		return
	# Ignore mouse events synthesized from an active touch pointer.
	if event is InputEventMouseButton:
		var since_touch := Time.get_ticks_msec() - _last_touch_release_ms
		if _active_pointer_from_touch or since_touch < TOUCH_MOUSE_SUPPRESS_MS:
			return
	if pressed:
		if _active_pointer_index >= 0 and _active_pointer_index != pointer_id:
			return
		_active_pointer_index = pointer_id
		_active_pointer_from_touch = from_touch
		commander_pressed.emit(is_player_side)
	elif _active_pointer_index == pointer_id:
		_active_pointer_index = -1
		_active_pointer_from_touch = false
		if from_touch:
			_last_touch_release_ms = Time.get_ticks_msec()

func _process(delta: float) -> void:
	_phase += delta
	# Smooth HP display.
	var target_hp := float(_hp_current)
	_hp_display = move_toward(_hp_display, target_hp, delta * maxf(8.0, float(_hp_max) * 0.6))
	if absf(_hp_display - target_hp) > 0.05:
		hp_bar.value = _hp_display
	if _flash_t > 0.0:
		_flash_t = maxf(0.0, _flash_t - delta)
	if _heal_t > 0.0:
		_heal_t = maxf(0.0, _heal_t - delta)
	if _shield_t > 0.0:
		_shield_t = maxf(0.0, _shield_t - delta)
	# Animate core pulse by redrawing frame occasionally.
	if _frame != null and fmod(_phase, 0.1) < delta:
		_frame.phase = _phase
		_frame.flash_t = _flash_t
		_frame.heal_t = _heal_t
		_frame.shield_t = _shield_t
		_frame.queue_redraw()

func _play_hit(_amount: int) -> void:
	_flash_t = 0.35

func _play_heal(_amount: int) -> void:
	_heal_t = 0.45

func _play_shield(_delta: int) -> void:
	_shield_t = 0.45

# ---------------------------------------------------------------------------
# Internal drawing helpers
# ---------------------------------------------------------------------------
class _CommanderFrame:
	extends Control
	var faction: String = "UNE"
	var targetable: bool = false
	var turn_active: bool = false
	var hp_ratio: float = 1.0
	var shield_active: bool = false
	var phase: float = 0.0
	var flash_t: float = 0.0
	var heal_t: float = 0.0
	var shield_t: float = 0.0
	var portrait_overlay: Control = null

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 40 or h < 40:
			return
		var col := UIThemeScript.faction_color(faction)
		var accent := UIThemeScript.faction_accent(faction)
		var base := UIThemeScript.faction_dark(faction).lerp(Color("0b1220"), 0.35)
		var border := UIThemeScript.COLOR_RED if targetable else UIThemeScript.with_alpha(col, 0.78)
		var pulse := 0.5 + 0.5 * sin(phase * (5.0 if targetable else 1.8))

		# Outer hull
		var outer := PackedVector2Array([Vector2(10, 0), Vector2(w - 10, 0), Vector2(w, 10), Vector2(w, h - 10), Vector2(w - 10, h), Vector2(10, h), Vector2(0, h - 10), Vector2(0, 10)])
		draw_colored_polygon(outer, Color(base.r, base.g, base.b, 0.96))
		# Inner plate
		var inset := 7.0
		var inner := PackedVector2Array([Vector2(10 + inset, inset), Vector2(w - 10 - inset, inset), Vector2(w - inset, 10 + inset), Vector2(w - inset, h - 10 - inset), Vector2(w - 10 - inset, h - inset), Vector2(10 + inset, h - inset), Vector2(inset, h - 10 - inset), Vector2(inset, 10 + inset)])
		draw_colored_polygon(inner, Color(0.03, 0.06, 0.11, 0.72))

		# Top accent plate
		var top_plate := PackedVector2Array([Vector2(16, 4), Vector2(w * 0.42, 4), Vector2(w * 0.39, 18), Vector2(24, 18)])
		draw_colored_polygon(top_plate, UIThemeScript.with_alpha(col, 0.10 + 0.06 * pulse))
		draw_polyline(_closed(top_plate), UIThemeScript.with_alpha(col, 0.35), 1.0, true)

		# Side rails
		draw_rect(Rect2(2, 18, 3, h - 36), UIThemeScript.with_alpha(col, 0.18 + 0.10 * pulse))
		draw_rect(Rect2(w - 5, 18, 3, h - 36), UIThemeScript.with_alpha(col, 0.18 + 0.10 * pulse))
		# Faction accent ticks
		for i in range(6):
			var y := 22.0 + i * ((h - 44.0) / 5.0)
			draw_line(Vector2(8, y), Vector2(18, y), UIThemeScript.with_alpha(accent, 0.25), 1.0, true)
			draw_line(Vector2(w - 18, y), Vector2(w - 8, y), UIThemeScript.with_alpha(accent, 0.18), 1.0, true)

		# Diagonal mechanical cuts
		draw_line(Vector2(w * 0.48, 8), Vector2(w * 0.52, 8), UIThemeScript.with_alpha(col, 0.5), 1.2, true)
		draw_line(Vector2(w - 120, h - 6), Vector2(w - 24, h - 6), UIThemeScript.with_alpha(col, 0.28), 1.0, true)
		draw_line(Vector2(24, h - 6), Vector2(96, h - 6), UIThemeScript.with_alpha(accent, 0.20), 1.0, true)

		# Corner brackets
		var ccol := UIThemeScript.with_alpha(border, 0.85)
		_corner(Vector2(6, 6), 1, 1, ccol)
		_corner(Vector2(w - 6, 6), -1, 1, ccol)
		_corner(Vector2(6, h - 6), 1, -1, ccol)
		_corner(Vector2(w - 6, h - 6), -1, -1, ccol)

		# Micro bolts
		for p in [Vector2(18, 10), Vector2(w - 18, 10), Vector2(18, h - 10), Vector2(w - 18, h - 10), Vector2(w * 0.5, 6), Vector2(w * 0.5, h - 6)]:
			draw_circle(p, 2.0, UIThemeScript.with_alpha(UIThemeScript.COLOR_METAL, 0.8))
			draw_circle(p, 1.0, UIThemeScript.with_alpha(col, 0.35))

		# Border
		draw_polyline(_closed(outer), border, 2.2 if targetable else 1.4, true)
		draw_polyline(_closed(inner), UIThemeScript.with_alpha(col, 0.20), 1.0, true)

		# Targetable glow
		if targetable:
			var glow := UIThemeScript.with_alpha(UIThemeScript.COLOR_RED, 0.08 + 0.10 * pulse)
			draw_colored_polygon(outer, glow)

		# Turn active indicator
		if turn_active:
			draw_rect(Rect2(14, h - 4, w - 28, 2), UIThemeScript.with_alpha(col, 0.35 + 0.35 * pulse))

		# State overlays
		if flash_t > 0.0:
			draw_colored_polygon(outer, Color(1.0, 0.15, 0.18, minf(0.22, flash_t * 0.8)))
		if heal_t > 0.0:
			draw_colored_polygon(outer, Color(0.2, 1.0, 0.55, minf(0.16, heal_t * 0.45)))
		if shield_t > 0.0:
			draw_colored_polygon(outer, Color(0.25, 0.85, 1.0, minf(0.14, shield_t * 0.4)))

		# Faction motif (subtle)
		_draw_motif(col, accent)

		# Shield edge glow
		if shield_active:
			draw_polyline(_closed(outer), UIThemeScript.with_alpha(UIThemeScript.COLOR_CYAN, 0.20 + 0.18 * pulse), 3.0, true)

		# Portrait frame overlay marker
		if portrait_overlay != null:
			portrait_overlay.faction = faction
			portrait_overlay.targetable = targetable
			portrait_overlay.phase = phase
			portrait_overlay.queue_redraw()

	func _draw_motif(col: Color, accent: Color) -> void:
		var w := size.x
		var h := size.y
		var mcol := UIThemeScript.with_alpha(col, 0.07)
		match faction:
			"UNE":
				for i in range(3):
					var x := w * 0.78 + i * 10
					draw_line(Vector2(x, 14), Vector2(x - 10, h - 14), mcol, 1.0, true)
				draw_line(Vector2(w * 0.72, h * 0.5), Vector2(w - 18, h * 0.5), UIThemeScript.with_alpha(accent, 0.10), 1.0, true)
			"XENOS":
				for i in range(4):
					var cx := w * 0.76 + float(i) * 14.0
					var cy := h * (0.3 if i % 2 == 0 else 0.7)
					draw_arc(Vector2(cx, cy), 10.0, 0.2, 2.8, 10, mcol, 1.0, true)
			"NEXUS":
				for i in range(5):
					var x := w * 0.72 + i * 12
					draw_line(Vector2(x, 16), Vector2(x, h - 16), mcol, 1.0, true)
					draw_line(Vector2(x, 16 + (i % 2) * 12), Vector2(x + 8, 16 + (i % 2) * 12), UIThemeScript.with_alpha(accent, 0.08), 1.0, true)
			_:
				draw_line(Vector2(w * 0.75, 16), Vector2(w - 20, h - 16), mcol, 1.0, true)

	func _corner(p: Vector2, sx: float, sy: float, col: Color) -> void:
		draw_line(p, p + Vector2(16.0 * sx, 0), col, 1.8, true)
		draw_line(p, p + Vector2(0, 16.0 * sy), col, 1.8, true)

	func _closed(pts: PackedVector2Array) -> PackedVector2Array:
		var out := PackedVector2Array(pts)
		out.append(pts[0])
		return out


class _PortraitOverlay:
	extends Control
	var faction: String = "UNE"
	var targetable: bool = false
	var phase: float = 0.0
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var col := UIThemeScript.faction_color(faction)
		var border := UIThemeScript.COLOR_RED if targetable else UIThemeScript.with_alpha(col, 0.85)
		var w := size.x
		var h := size.y
		# inner scanlines
		var y := 6
		while y < int(h - 6):
			draw_line(Vector2(4, y), Vector2(w - 4, y), Color(1, 1, 1, 0.025), 1.0)
			y += 6
		# corner marks
		for c in [Vector2(4, 4), Vector2(w - 4, 4), Vector2(4, h - 4), Vector2(w - 4, h - 4)]:
			var sx := 1.0 if c.x < w * 0.5 else -1.0
			var sy := 1.0 if c.y < h * 0.5 else -1.0
			draw_line(c, c + Vector2(12 * sx, 0), border, 1.4, true)
			draw_line(c, c + Vector2(0, 12 * sy), border, 1.4, true)
		# bottom faction tag bar
		draw_rect(Rect2(0, h - 5, w, 5), UIThemeScript.with_alpha(col, 0.45))
		# subtle pulse when targetable
		if targetable:
			var p := 0.4 + 0.4 * (0.5 + 0.5 * sin(phase * 6.0))
			draw_rect(Rect2(1, 1, w - 2, h - 2), UIThemeScript.with_alpha(UIThemeScript.COLOR_RED, p * 0.18), false, 2.0)


class _EnergyCore:
	extends Control
	var active: bool = false
	var faction: String = "UNE"
	var index: int = 0
	var _phase: float = 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_process(true)

	func _process(delta: float) -> void:
		_phase += delta
		if active and fmod(_phase, 0.12) < delta:
			queue_redraw()
		elif not active and _phase < delta * 2.0:
			queue_redraw()

	func _draw() -> void:
		var col := UIThemeScript.faction_color(faction)
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.42
		var pts := PackedVector2Array()
		for i in range(6):
			var a := deg_to_rad(-90.0 + i * 60.0)
			pts.append(c + Vector2(cos(a), sin(a)) * r)
		if active:
			var pulse := 0.78 + 0.22 * sin(_phase * 3.0 + float(index) * 0.45)
			draw_colored_polygon(pts, UIThemeScript.with_alpha(col, 0.28 * pulse))
			var outline := PackedVector2Array(pts)
			outline.append(pts[0])
			draw_polyline(outline, UIThemeScript.with_alpha(col, 0.95), 1.4, true)
			draw_circle(c, r * 0.32, UIThemeScript.with_alpha(Color.WHITE, 0.35 + 0.25 * pulse))
			draw_circle(c, r * 0.18, UIThemeScript.with_alpha(col, 0.95))
		else:
			var outline := PackedVector2Array(pts)
			outline.append(pts[0])
			draw_polyline(outline, UIThemeScript.with_alpha(UIThemeScript.COLOR_METAL, 0.55), 1.0, true)
			draw_circle(c, r * 0.14, UIThemeScript.with_alpha(UIThemeScript.COLOR_METAL, 0.35))
