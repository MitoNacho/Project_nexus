class_name UnitView
extends PanelContainer

## Compact battlefield unit representation.
##
## Presentation only: it mirrors a board unit dictionary produced by the combat
## engine. Clicking selects/attacks, long press (or right click) inspects.

signal pressed(board_index: int, is_player_side: bool)
signal inspect_requested(card: Dictionary)

const LONG_PRESS_SECONDS := 0.4
const VIEW_SIZE := Vector2(160, 180)
const TOUCH_MOUSE_SUPPRESS_MS := 500

var card_data: Dictionary = {}
var board_index: int = -1
var is_player_side: bool = true

var _selected: bool = false
var _targetable: bool = false
var _dimmed: bool = false
var _press_started: float = -1.0
var _long_press_fired: bool = false
var _active_pointer_index: int = -1
var _active_pointer_from_touch: bool = false
var _last_touch_release_ms: int = -TOUCH_MOUSE_SUPPRESS_MS * 2
var _pulse: float = 0.0

var _style: StyleBoxFlat
var _art: TextureRect
var _shade: ColorRect
var _tint: ColorRect
var _atk_chip: PanelContainer
var _hp_chip: PanelContainer
var _shield_chip: PanelContainer
var _atk_label: Label
var _hp_label: Label
var _shield_label: Label
var _name_label: Label
var _state_label: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	custom_minimum_size = VIEW_SIZE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	clip_contents = true
	_build()
	if not card_data.is_empty():
		refresh(card_data)
	gui_input.connect(_on_gui_input)
	resized.connect(func(): pivot_offset = size * 0.5)
	set_process(true)


func _build() -> void:
	_style = UITheme.panel_style(Color(0.04, 0.07, 0.13, 0.96), UITheme.COLOR_STROKE, 12, 2, 5)
	add_theme_stylebox_override("panel", _style)

	_art = TextureRect.new()
	_art.set_anchors_preset(Control.PRESET_FULL_RECT)
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_art)

	_tint = ColorRect.new()
	_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tint.color = Color(0.04, 0.07, 0.13, 0.25)
	_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_tint)

	_shade = ColorRect.new()
	_shade.anchor_left = 0.0
	_shade.anchor_right = 1.0
	_shade.anchor_top = 0.42
	_shade.anchor_bottom = 1.0
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shade)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 7)
	margin.add_theme_constant_override("margin_right", 7)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 6)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 3)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(vbox)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 4)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(top)

	_atk_chip = _make_chip(UITheme.icon_path("attack"), UITheme.COLOR_RED)
	_atk_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(_atk_chip)
	_atk_label = _atk_chip.get_child(0).get_child(1)

	top.add_child(UITheme.make_hspacer())

	_shield_chip = _make_chip(UITheme.icon_path("shield"), UITheme.COLOR_CYAN)
	_shield_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shield_chip.hide()
	top.add_child(_shield_chip)
	_shield_label = _shield_chip.get_child(0).get_child(1)

	_hp_chip = _make_chip(UITheme.icon_path("health"), UITheme.COLOR_GREEN)
	_hp_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(_hp_chip)
	_hp_label = _hp_chip.get_child(0).get_child(1)

	vbox.add_child(UITheme.make_vspacer())

	_state_label = UITheme.make_label("", 14, UITheme.COLOR_CYAN, true)
	_state_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_state_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_state_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_state_label.add_theme_constant_override("outline_size", 4)
	vbox.add_child(_state_label)

	var name_plate := PanelContainer.new()
	var plate_style := UITheme.panel_style(Color(0.02, 0.04, 0.08, 0.82), Color(0, 0, 0, 0), 7, 0)
	plate_style.content_margin_left = 5
	plate_style.content_margin_right = 5
	plate_style.content_margin_top = 1
	plate_style.content_margin_bottom = 2
	name_plate.add_theme_stylebox_override("panel", plate_style)
	name_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(name_plate)

	_name_label = UITheme.make_label("Unidad", 16, UITheme.COLOR_TEXT, true)
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_name_label.max_lines_visible = 2
	_name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_plate.add_child(_name_label)


func _make_chip(icon_path: String, color: Color) -> PanelContainer:
	var chip := PanelContainer.new()
	var style := UITheme.panel_style(Color(0.01, 0.03, 0.07, 0.94), UITheme.with_alpha(color, 0.85), 8, 1)
	style.content_margin_left = 4
	style.content_margin_right = 6
	style.content_margin_top = 0
	style.content_margin_bottom = 0
	chip.add_theme_stylebox_override("panel", style)
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Same layout contract as CardView: the icon and the value share a row so
	# they never overlap inside the PanelContainer.
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(row)
	row.add_child(UITheme.make_icon(icon_path, 18))
	var l := UITheme.make_label("0", 22, color, true)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(l)
	return chip


func set_unit(data: Dictionary, index: int, player_side: bool) -> void:
	card_data = data.duplicate(true)
	board_index = index
	is_player_side = player_side
	if not is_node_ready():
		return
	refresh(card_data)


func set_battlefield_size(width: float, height: float) -> void:
	var target_size := Vector2(maxf(92.0, width), maxf(88.0, height))
	custom_minimum_size = target_size
	var factor := clampf(minf(target_size.x / VIEW_SIZE.x, target_size.y / VIEW_SIZE.y), 0.78, 1.0)
	if _name_label != null:
		_name_label.add_theme_font_size_override("font_size",
			maxi(13, UITheme.scale_font_size(roundi(16.0 * factor))))
	if _state_label != null:
		_state_label.add_theme_font_size_override("font_size",
			maxi(11, UITheme.scale_font_size(roundi(14.0 * factor))))
	for label in [_atk_label, _hp_label, _shield_label]:
		if label != null:
			label.add_theme_font_size_override("font_size",
				maxi(18, UITheme.scale_font_size(roundi(22.0 * factor))))


func refresh(data: Dictionary) -> void:
	card_data = data.duplicate(true)
	if not is_node_ready():
		return
	var faction := str(data.get("faction", "NEUTRAL")).to_upper()
	var fcol := UITheme.faction_color(faction)
	var fdark := UITheme.faction_dark(faction)
	var rarity := str(data.get("rarity", "common")).to_lower()
	var rcol := UITheme.rarity_color(rarity)
	var ready_now := bool(data.get("can_attack", false))
	var summoned := bool(data.get("summoned_this_turn", false))

	var art_path := UITheme.art_path_for_card(data)
	if ResourceLoader.exists(art_path):
		_art.texture = load(art_path)
	# Keep faction color as a light wash; this layer used to nearly black out
	# the artwork on every unit after it entered the battlefield.
	_tint.color = UITheme.with_alpha(fdark, 0.04)
	_shade.color = UITheme.with_alpha(Color("050914"), 0.08)

	var border := fcol
	var width := 2
	if _selected:
		border = UITheme.COLOR_CYAN
		width = 3
	elif _targetable:
		border = UITheme.COLOR_RED
		width = 3
	elif ready_now:
		border = UITheme.COLOR_CYAN.lightened(0.1)
		width = 3
	elif rarity in ["epic", "legendary"]:
		border = rcol
		width = 2
	_style.border_color = border
	_style.set_border_width_all(width)
	_style.shadow_color = UITheme.with_alpha(border, 0.30 if ready_now or _selected or _targetable else 0.12)
	_style.shadow_size = 10 if (ready_now or _selected or _targetable) else 4
	_style.bg_color = UITheme.with_alpha(fdark, 0.96)

	_atk_label.text = str(int(data.get("attack", 0)))
	_hp_label.text = str(int(data.get("health", 0)))
	var shield := int(data.get("shield", 0))
	_shield_chip.visible = shield > 0
	_shield_label.text = str(shield)

	_name_label.text = str(data.get("name", "Unidad"))

	if ready_now:
		_state_label.text = "LISTA"
		_state_label.add_theme_color_override("font_color", UITheme.COLOR_CYAN)
	elif summoned:
		_state_label.text = "INVOCANDO"
		_state_label.add_theme_color_override("font_color", UITheme.COLOR_GOLD)
	else:
		_state_label.text = "AGOTADA"
		_state_label.add_theme_color_override("font_color", UITheme.COLOR_TEXT_FAINT)

	modulate = Color(1, 1, 1, 1)
	if _dimmed:
		modulate = Color(0.72, 0.76, 0.84, 0.92)
	queue_redraw()


func set_selected(value: bool) -> void:
	if _selected == value:
		return
	_selected = value
	refresh(card_data)


func set_targetable(value: bool) -> void:
	if _targetable == value:
		return
	_targetable = value
	refresh(card_data)


func set_dimmed(value: bool) -> void:
	_dimmed = value
	modulate = Color(0.72, 0.76, 0.84, 0.92) if value else Color(1, 1, 1, 1)


func _on_gui_input(event: InputEvent) -> void:
	var is_pressed := false
	var pointer_id := 0
	var from_touch := false
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			inspect_requested.emit(card_data)
			return
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		is_pressed = mb.pressed
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		pointer_id = st.index + 1
		is_pressed = st.pressed
		from_touch = true
	else:
		return

	if event is InputEventMouseButton:
		var since_touch := Time.get_ticks_msec() - _last_touch_release_ms
		if _active_pointer_from_touch or since_touch < TOUCH_MOUSE_SUPPRESS_MS:
			return
	if is_pressed:
		if _active_pointer_index >= 0 and _active_pointer_index != pointer_id:
			return
		_active_pointer_index = pointer_id
		_active_pointer_from_touch = from_touch
		_press_started = Time.get_ticks_msec() / 1000.0
		_long_press_fired = false
		return
	if _active_pointer_index != pointer_id:
		return
	_active_pointer_index = -1
	_active_pointer_from_touch = false
	if from_touch:
		_last_touch_release_ms = Time.get_ticks_msec()
	var held := Time.get_ticks_msec() / 1000.0 - _press_started
	if held >= LONG_PRESS_SECONDS or _long_press_fired:
		_long_press_fired = true
		inspect_requested.emit(card_data)
	else:
		pressed.emit(board_index, is_player_side)


func _process(delta: float) -> void:
	if _selected or _targetable:
		_pulse += delta
		queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w <= 1.0 or h <= 1.0:
		return
	if _selected or _targetable:
		var col := UITheme.COLOR_CYAN if _selected else UITheme.COLOR_RED
		var a := 0.55 + 0.30 * absf(sin(_pulse * 4.6))
		draw_rect(Rect2(Vector2(1, 1), Vector2(w - 2, h - 2)), UITheme.with_alpha(col, a), false, 2.5)
	if _targetable:
		var y := h - 22.0
		draw_line(Vector2(14, y), Vector2(34, y), UITheme.COLOR_RED, 3.0)
		draw_line(Vector2(w - 34, y), Vector2(w - 14, y), UITheme.COLOR_RED, 3.0)
	if bool(card_data.get("can_attack", false)) and not _dimmed:
		var arm := 12.0
		var col2 := UITheme.with_alpha(UITheme.COLOR_CYAN, 0.85)
		draw_line(Vector2(3, 3), Vector2(3 + arm, 3), col2, 2.0)
		draw_line(Vector2(3, 3), Vector2(3, 3 + arm), col2, 2.0)
		draw_line(Vector2(w - 3, 3), Vector2(w - 3 - arm, 3), col2, 2.0)
		draw_line(Vector2(w - 3, 3), Vector2(w - 3, 3 + arm), col2, 2.0)
