extends PanelContainer

## Reusable CCG card presentation. Data always comes from the runtime card
## dictionary loaded from JSON: this component never owns gameplay data.

signal card_pressed(card_index: int)
signal card_inspect_requested(card_data: Dictionary)

const BASE_SIZE := Vector2(176, 246)
const LONG_PRESS_SECONDS := 0.45
# Angular NEXUS frame proportions (all multiplied by the card UI scale).
const FRAME_CHAMFER := 12.0
const FRAME_INSET := 1.0
const FRAME_BORDER := 2.4

var card_index: int = -1
var card_data: Dictionary = {}

var _scale: float = 1.0
var _selected: bool = false
var _playable: bool = true
var _hovered: bool = false
var _owned: int = -1
var _press_started: float = -1.0
var _long_press_fired: bool = false
var _base_style: StyleBoxFlat
var _faction: String = "NEUTRAL"
var _rarity: String = "common"
var _ctype: String = "unit"

var _margin: MarginContainer
var _vbox: VBoxContainer
var _header: HBoxContainer
var _cost_panel: PanelContainer
var _cost_label: Label
var _name_label: Label
var _gem: TextureRect
var _art_panel: PanelContainer
var _art_rect: TextureRect
var _art_tint: ColorRect
var _art_shade: ColorRect
var _type_pill: PanelContainer
var _type_label: Label
var _ability_panel: PanelContainer
var _ability_label: Label
var _footer: HBoxContainer
var _atk_chip: PanelContainer
var _hp_chip: PanelContainer
var _atk_label: Label
var _hp_label: Label
var _tech_label: Label
var _owned_badge: PanelContainer
var _owned_label: Label
var _legendary_tween: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_build()
	if not card_data.is_empty():
		set_card(card_data, card_index)
	gui_input.connect(_on_gui_input)
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)


func _build() -> void:
	_base_style = StyleBoxFlat.new()
	_base_style.set_corner_radius_all(7)
	_base_style.bg_color = UITheme.faction_dark(_faction)
	_base_style.border_color = UITheme.rarity_color(_rarity)
	_base_style.set_border_width_all(2)
	_base_style.shadow_color = Color(0, 0, 0, 0.45)
	_base_style.shadow_size = 10
	_base_style.shadow_offset = Vector2(0, 4)
	add_theme_stylebox_override("panel", _base_style)

	_margin = MarginContainer.new()
	_margin.add_theme_constant_override("margin_left", 8)
	_margin.add_theme_constant_override("margin_right", 8)
	_margin.add_theme_constant_override("margin_top", 6)
	_margin.add_theme_constant_override("margin_bottom", 7)
	add_child(_margin)

	_vbox = VBoxContainer.new()
	_vbox.add_theme_constant_override("separation", 4)
	_margin.add_child(_vbox)

	_header = HBoxContainer.new()
	_header.add_theme_constant_override("separation", 5)
	_header.custom_minimum_size = Vector2(0, 34)
	_vbox.add_child(_header)

	_cost_panel = PanelContainer.new()
	_cost_panel.custom_minimum_size = Vector2(38, 34)
	_cost_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var cost_style := UITheme.angular_style(Color("06101f"), UITheme.COLOR_CYAN, 4, 2, 0.10)
	cost_style.content_margin_left = 2
	cost_style.content_margin_right = 2
	_cost_panel.add_theme_stylebox_override("panel", cost_style)
	_header.add_child(_cost_panel)
	_cost_label = UITheme.make_label("0", 22, UITheme.COLOR_CYAN, true)
	_cost_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cost_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cost_panel.add_child(_cost_label)

	_name_label = UITheme.make_label("Carta", 14, UITheme.COLOR_TEXT, true)
	_name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_name_label.max_lines_visible = 2
	_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_name_label.add_theme_constant_override("line_spacing", -2)
	_header.add_child(_name_label)

	_gem = TextureRect.new()
	_gem.custom_minimum_size = Vector2(20, 20)
	_gem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_gem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_gem.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_gem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_header.add_child(_gem)

	_art_panel = PanelContainer.new()
	_art_panel.custom_minimum_size = Vector2(0, 88)
	_art_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_art_panel.clip_contents = true
	var art_style := UITheme.panel_style(Color("03060c"), Color(0.3, 0.45, 0.65, 0.55), 3, 1)
	_art_panel.add_theme_stylebox_override("panel", art_style)
	_vbox.add_child(_art_panel)

	var art_holder := Control.new()
	art_holder.clip_contents = true
	art_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art_panel.add_child(art_holder)

	_art_rect = TextureRect.new()
	_art_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_art_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_art_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_holder.add_child(_art_rect)

	_art_tint = ColorRect.new()
	_art_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	_art_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art_tint.color = Color(0.1, 0.3, 0.6, 0.10)
	art_holder.add_child(_art_tint)

	_art_shade = ColorRect.new()
	_art_shade.anchor_left = 0.0
	_art_shade.anchor_right = 1.0
	_art_shade.anchor_top = 0.55
	_art_shade.anchor_bottom = 1.0
	_art_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art_shade.color = Color(0.01, 0.02, 0.05, 0.55)
	art_holder.add_child(_art_shade)

	_type_pill = PanelContainer.new()
	_type_pill.anchor_left = 0.0
	_type_pill.anchor_top = 1.0
	_type_pill.anchor_bottom = 1.0
	_type_pill.offset_left = 4
	_type_pill.offset_top = -22
	_type_pill.offset_bottom = -4
	_type_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pill_style := UITheme.angular_style(Color(0.02, 0.05, 0.10, 0.85), Color(0, 0, 0, 0), 3, 0, 0.18)
	pill_style.content_margin_left = 7
	pill_style.content_margin_right = 7
	pill_style.content_margin_top = 1
	pill_style.content_margin_bottom = 1
	_type_pill.add_theme_stylebox_override("panel", pill_style)
	art_holder.add_child(_type_pill)
	_type_label = UITheme.make_label("UNIDAD", 10, UITheme.COLOR_TEXT_DIM, true)
	_type_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_type_pill.add_child(_type_label)

	_ability_panel = PanelContainer.new()
	var abil_style := UITheme.panel_style(Color(0.02, 0.05, 0.10, 0.55), Color(0, 0, 0, 0), 4, 0)
	abil_style.content_margin_left = 7
	abil_style.content_margin_right = 7
	abil_style.content_margin_top = 3
	abil_style.content_margin_bottom = 3
	_ability_panel.add_theme_stylebox_override("panel", abil_style)
	_vbox.add_child(_ability_panel)
	_ability_label = UITheme.make_label("", 12, Color(0.85, 0.91, 1.0, 0.96))
	_ability_label.add_theme_font_override("font", UITheme.font_regular())
	_ability_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ability_label.max_lines_visible = 3
	_ability_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_ability_panel.add_child(_ability_label)

	_footer = HBoxContainer.new()
	_footer.add_theme_constant_override("separation", 4)
	_footer.custom_minimum_size = Vector2(0, 30)
	_vbox.add_child(_footer)

	_atk_chip = _make_chip(UITheme.icon_path("attack"), UITheme.COLOR_RED)
	_footer.add_child(_atk_chip)
	_atk_label = _atk_chip.get_child(1)
	_footer.add_child(UITheme.make_hspacer())

	_tech_label = UITheme.make_label("TECNOLOGÍA", 11, UITheme.COLOR_VIOLET, true)
	_tech_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tech_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tech_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_footer.add_child(_tech_label)

	_hp_chip = _make_chip(UITheme.icon_path("health"), UITheme.COLOR_GREEN)
	_footer.add_child(_hp_chip)
	_hp_label = _hp_chip.get_child(1)

	_owned_badge = PanelContainer.new()
	_owned_badge.anchor_left = 1.0
	_owned_badge.anchor_right = 1.0
	_owned_badge.anchor_top = 0.0
	_owned_badge.anchor_bottom = 0.0
	_owned_badge.offset_left = -50
	_owned_badge.offset_top = 4
	_owned_badge.offset_right = -6
	_owned_badge.offset_bottom = 28
	_owned_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var own_style := UITheme.angular_style(Color(0.02, 0.05, 0.10, 0.9), UITheme.COLOR_GOLD, 4, 1, 0.10)
	own_style.content_margin_left = 4
	own_style.content_margin_right = 4
	_owned_badge.add_theme_stylebox_override("panel", own_style)
	_owned_badge.hide()
	art_holder.add_child(_owned_badge)
	_owned_label = UITheme.make_label("x0", 13, UITheme.COLOR_GOLD, true)
	_owned_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_owned_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_owned_badge.add_child(_owned_label)

	_set_ignore_mouse_recursive(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(func(): pivot_offset = size * 0.5)
	_apply_scale()


func _set_ignore_mouse_recursive(node: Node) -> void:
	for child in node.get_children():
		if child is Control:
			(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		_set_ignore_mouse_recursive(child)


func _make_chip(icon_path: String, color: Color) -> PanelContainer:
	var chip := PanelContainer.new()
	var style := UITheme.angular_style(Color(0.03, 0.06, 0.11, 0.85), UITheme.with_alpha(color, 0.55), 4, 1, 0.14)
	style.content_margin_left = 5
	style.content_margin_right = 7
	style.content_margin_top = 1
	style.content_margin_bottom = 1
	chip.add_theme_stylebox_override("panel", style)
	var icon := UITheme.make_icon(icon_path, 15)
	chip.add_child(icon)
	var l := UITheme.make_label("0", 15, color, true)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	chip.add_child(l)
	return chip


func set_card(data: Dictionary, index: int = -1) -> void:
	card_data = data.duplicate(true)
	card_index = index
	if not is_node_ready():
		return
	_faction = str(data.get("faction", "NEUTRAL")).to_upper()
	_rarity = str(data.get("rarity", "common")).to_lower()
	_ctype = str(data.get("type", "unit")).to_lower()

	var fcol := UITheme.faction_color(_faction)
	var fdark := UITheme.faction_dark(_faction)
	var rcol := UITheme.rarity_color(_rarity)

	_cost_label.text = str(int(data.get("cost", 0)))
	_cost_label.add_theme_color_override("font_color", fcol.lightened(0.25))
	var cost_style := UITheme.angular_style(Color("040b15"), fcol, 4, 2, 0.10)
	cost_style.content_margin_left = 2
	cost_style.content_margin_right = 2
	_cost_panel.add_theme_stylebox_override("panel", cost_style)

	_name_label.text = str(data.get("name", "Carta"))
	_type_label.text = "%s · %s" % [UITheme.faction_name(_faction), UITheme.type_name(_ctype).to_upper()]
	_type_label.add_theme_color_override("font_color", fcol)
	_ability_label.text = str(data.get("text", "")).strip_edges()
	if _ability_label.text == "":
		_ability_label.text = "Sin efecto adicional."
	_ability_label.add_theme_color_override("font_color", UITheme.COLOR_TEXT_DIM)

	var art_path := UITheme.art_path_for_card(data)
	if ResourceLoader.exists(art_path):
		_art_rect.texture = load(art_path)
	_art_tint.color = UITheme.with_alpha(fcol, 0.10)
	_art_shade.color = UITheme.with_alpha(UITheme.faction_dark(_faction).darkened(0.4), 0.28)

	_gem.texture = load(UITheme.rarity_icon_path(_rarity)) if ResourceLoader.exists(UITheme.rarity_icon_path(_rarity)) else null

	if _ctype == "unit":
		_atk_label.text = str(int(data.get("attack", 0)))
		_hp_label.text = str(int(data.get("health", 0)))
		_atk_chip.show()
		_hp_chip.show()
		_tech_label.hide()
	else:
		_atk_chip.hide()
		_hp_chip.hide()
		_tech_label.show()
		_tech_label.text = "TECNOLOGÍA"

	_base_style.bg_color = Color(fdark.r, fdark.g, fdark.b, 0.97)
	_base_style.border_color = rcol
	_base_style.set_corner_radius_all(7)
	_base_style.set_border_width_all(3 if _rarity in ["epic", "legendary"] else 2)
	_base_style.shadow_color = UITheme.with_alpha(rcol, 0.30 if _rarity == "legendary" else 0.16)
	_base_style.shadow_size = 14 if _rarity == "legendary" else 10

	if _rarity == "legendary":
		_start_legendary_glow()
	else:
		_stop_legendary_glow()
	queue_redraw()
	set_playable(_playable)


func set_ui_scale(s: float) -> void:
	_scale = clampf(s, 0.55, 2.4)
	if is_node_ready():
		_apply_scale()


func _apply_scale() -> void:
	var s := _scale
	custom_minimum_size = BASE_SIZE * s
	_margin.add_theme_constant_override("margin_left", int(8 * s))
	_margin.add_theme_constant_override("margin_right", int(8 * s))
	_margin.add_theme_constant_override("margin_top", int(6 * s))
	_margin.add_theme_constant_override("margin_bottom", int(7 * s))
	_vbox.add_theme_constant_override("separation", maxi(2, int(4 * s)))
	_header.custom_minimum_size = Vector2(0, 34 * s)
	_cost_panel.custom_minimum_size = Vector2(38 * s, 34 * s)
	_cost_label.add_theme_font_size_override("font_size", maxi(12, UITheme.scale_font_size(int(22 * s))))
	_name_label.add_theme_font_size_override("font_size", maxi(10, UITheme.scale_font_size(int(14 * s))))
	_gem.custom_minimum_size = Vector2(20 * s, 20 * s)
	_art_panel.custom_minimum_size = Vector2(0, 88 * s)
	_type_label.add_theme_font_size_override("font_size", maxi(8, UITheme.scale_font_size(int(10 * s))))
	_ability_label.add_theme_font_size_override("font_size", maxi(9, UITheme.scale_font_size(int(12 * s))))
	_ability_label.max_lines_visible = 3 if s > 0.8 else 2
	_footer.custom_minimum_size = Vector2(0, 30 * s)
	_atk_label.add_theme_font_size_override("font_size", maxi(10, UITheme.scale_font_size(int(15 * s))))
	_hp_label.add_theme_font_size_override("font_size", maxi(10, UITheme.scale_font_size(int(15 * s))))
	_tech_label.add_theme_font_size_override("font_size", maxi(8, UITheme.scale_font_size(int(11 * s))))
	for chip in [_atk_chip, _hp_chip]:
		var style: StyleBoxFlat = chip.get_theme_stylebox("panel")
		style.content_margin_left = maxi(3, int(5 * s))
		style.content_margin_right = maxi(4, int(7 * s))
		chip.get_child(0).custom_minimum_size = Vector2(15 * s, 15 * s)
	_owned_badge.offset_left = -50 * s
	_owned_badge.offset_top = 4 * s
	_owned_badge.offset_right = -6 * s
	_owned_badge.offset_bottom = 28 * s
	_owned_label.add_theme_font_size_override("font_size", maxi(9, UITheme.scale_font_size(int(13 * s))))
	queue_redraw()


func set_playable(playable: bool) -> void:
	_playable = playable
	if not is_node_ready():
		return
	modulate = Color(1, 1, 1, 1) if playable else Color(0.78, 0.80, 0.84, 0.96)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if playable else Control.CURSOR_ARROW


func set_selected(selected: bool) -> void:
	if _selected == selected:
		return
	_selected = selected
	queue_redraw()
	var target := Vector2(1.055, 1.055) if selected else Vector2(1.0, 1.0)
	if UIFx.reduced_motion:
		scale = target
	else:
		var t := create_tween()
		t.tween_property(self, "scale", target, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func set_owned(count: int) -> void:
	_owned = count
	if not is_node_ready():
		return
	_owned_badge.visible = count >= 0
	_owned_label.text = "x%d" % maxi(0, count)
	var col := UITheme.COLOR_GOLD if count > 0 else UITheme.COLOR_RED
	_owned_label.add_theme_color_override("font_color", col)


func get_card_data() -> Dictionary:
	return card_data.duplicate(true)


func _on_mouse_entered() -> void:
	_hovered = true
	if _selected:
		return
	if not UIFx.reduced_motion:
		var t := create_tween()
		t.tween_property(self, "scale", Vector2(1.03, 1.03), 0.1)
	queue_redraw()


func _on_mouse_exited() -> void:
	_hovered = false
	if not _selected:
		var t := create_tween()
		t.tween_property(self, "scale", Vector2(1.0, 1.0), 0.1)
	queue_redraw()


func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			card_inspect_requested.emit(card_data)
			return
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			_press_started = Time.get_ticks_msec() / 1000.0
			_long_press_fired = false
		else:
			var held := Time.get_ticks_msec() / 1000.0 - _press_started
			if held >= LONG_PRESS_SECONDS or _long_press_fired:
				_long_press_fired = true
				card_inspect_requested.emit(card_data)
			else:
				card_pressed.emit(card_index)
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_press_started = Time.get_ticks_msec() / 1000.0
			_long_press_fired = false
		else:
			var held2 := Time.get_ticks_msec() / 1000.0 - _press_started
			if held2 >= LONG_PRESS_SECONDS or _long_press_fired:
				_long_press_fired = true
				card_inspect_requested.emit(card_data)
			else:
				card_pressed.emit(card_index)


func _start_legendary_glow() -> void:
	if UIFx.reduced_motion:
		return
	if _legendary_tween != null and _legendary_tween.is_valid():
		return
	_legendary_tween = create_tween().set_loops()
	_legendary_tween.tween_property(_art_tint, "color:a", 0.26, 1.4).set_trans(Tween.TRANS_SINE)
	_legendary_tween.tween_property(_art_tint, "color:a", 0.08, 1.4).set_trans(Tween.TRANS_SINE)


func _stop_legendary_glow() -> void:
	if _legendary_tween != null and _legendary_tween.is_valid():
		_legendary_tween.kill()
	_legendary_tween = null


## Chamfered octagon (closed outline) used by the angular NEXUS frame.
func _chamfered_points(rect: Rect2, chamfer: float) -> PackedVector2Array:
	var c := clampf(chamfer, 1.0, minf(rect.size.x, rect.size.y) * 0.4)
	var l := rect.position.x
	var t := rect.position.y
	var r := rect.end.x
	var b := rect.end.y
	var pts := PackedVector2Array([
		Vector2(l + c, t), Vector2(r - c, t), Vector2(r, t + c),
		Vector2(r, b - c), Vector2(r - c, b), Vector2(l + c, b),
		Vector2(l, b - c), Vector2(l, t + c),
	])
	pts.append(pts[0])
	return pts


## Maps a descendant Control into this card's drawing space. Positions are
## accumulated without global transforms so hover/selection scaling is not
## applied twice.
func _local_rect(control: Control) -> Rect2:
	var offset := Vector2.ZERO
	var node: Node = control
	while node != null and node != self:
		if node is Control:
			offset += (node as Control).position
		node = node.get_parent()
	return Rect2(offset, control.size)


func _draw() -> void:
	if not is_node_ready():
		return
	var w := size.x
	var h := size.y
	if w <= 0.0 or h <= 0.0:
		return
	var s := _scale
	var rcol := UITheme.rarity_color(_rarity)
	var fcol := UITheme.faction_color(_faction)
	var fdark := UITheme.faction_dark(_faction)
	var chamfer := FRAME_CHAMFER * s
	var pad := 3.0 * s
	var inner := Rect2(Vector2(pad, pad), Vector2(w - pad * 2.0, h - pad * 2.0))
	if inner.size.x <= 2.0 or inner.size.y <= 2.0:
		return

	# Header plate: a cut-metal band behind the cost/name row.
	var header_bottom := (6.0 + 34.0) * s + pad
	var band := Rect2(inner.position,
		Vector2(inner.size.x, clampf(header_bottom - inner.position.y, 0.0, inner.size.y)))
	if band.size.y > 1.0:
		var band_pts := PackedVector2Array([
			Vector2(band.position.x + chamfer * 0.6, band.position.y),
			Vector2(band.end.x - chamfer * 0.6, band.position.y),
			Vector2(band.end.x, band.position.y + chamfer * 0.6),
			Vector2(band.end.x, band.end.y),
			Vector2(band.position.x, band.end.y),
			Vector2(band.position.x, band.position.y + chamfer * 0.6),
		])
		draw_colored_polygon(band_pts, UITheme.with_alpha(fcol.lerp(fdark, 0.5), 0.22))
		draw_line(Vector2(band.position.x + chamfer, band.end.y),
			Vector2(band.end.x - chamfer * 0.5, band.end.y),
			UITheme.with_alpha(fcol, 0.55), maxf(1.0, 1.6 * s), true)
		# Downward chevron closing the faction underline.
		draw_polyline(PackedVector2Array([
			Vector2(band.end.x - chamfer * 0.5, band.end.y),
			Vector2(band.end.x - chamfer * 0.5 - 4.0 * s, band.end.y + 4.0 * s),
		]), UITheme.with_alpha(fcol, 0.55), maxf(1.0, 1.4 * s), true)

	# Double frame: rarity on the stylebox border, faction chamfer inside.
	draw_polyline(_chamfered_points(inner, chamfer * 0.7),
		UITheme.with_alpha(fcol, 0.62 if _selected else 0.40),
		maxf(1.0, FRAME_BORDER * s * 0.55), true)

	# Art window frame plus rarity ticks on its top-left and bottom-right.
	var art := _local_rect(_art_panel)
	if art.size.x > 2.0 and art.size.y > 2.0:
		var art_chamfer := chamfer * 0.5
		draw_polyline(_chamfered_points(art, art_chamfer), UITheme.with_alpha(fcol, 0.85),
			maxf(1.0, FRAME_BORDER * s), true)
		var tick := 8.0 * s
		var tick_col := UITheme.with_alpha(rcol, 0.9)
		draw_line(art.position + Vector2(art_chamfer, 0.0),
			art.position + Vector2(art_chamfer + tick, 0.0),
			tick_col, maxf(1.0, FRAME_BORDER * s), true)
		draw_line(art.end + Vector2(-art_chamfer, 0.0),
			art.end + Vector2(-art_chamfer - tick, 0.0),
			tick_col, maxf(1.0, FRAME_BORDER * s), true)

	# Footer divider with a central diamond notch.
	var footer := _local_rect(_footer)
	if footer.size.y > 1.0:
		var fy := footer.position.y - 2.0 * s
		draw_line(Vector2(inner.position.x + chamfer, fy), Vector2(w * 0.5 - 6.0 * s, fy),
			UITheme.with_alpha(fcol, 0.30), maxf(1.0, 1.0 * s), true)
		draw_line(Vector2(w * 0.5 + 6.0 * s, fy), Vector2(inner.end.x - chamfer, fy),
			UITheme.with_alpha(fcol, 0.30), maxf(1.0, 1.0 * s), true)
		var dm := 3.0 * s
		draw_colored_polygon(PackedVector2Array([
			Vector2(w * 0.5, fy - dm), Vector2(w * 0.5 + dm, fy),
			Vector2(w * 0.5, fy + dm), Vector2(w * 0.5 - dm, fy),
		]), UITheme.with_alpha(fcol, 0.7))

	# Corner brackets keep the NEXUS signature aligned to the chamfers.
	var arm := 11.0 * s
	var bracket_col := UITheme.with_alpha(rcol, 0.85 if _selected else 0.55)
	for corner in [
		[Vector2(pad, pad), Vector2(1, 1)],
		[Vector2(w - pad, pad), Vector2(-1, 1)],
		[Vector2(pad, h - pad), Vector2(1, -1)],
		[Vector2(w - pad, h - pad), Vector2(-1, -1)],
	]:
		var p: Vector2 = corner[0]
		var d: Vector2 = corner[1]
		draw_line(p, p + Vector2(arm * d.x, 0), bracket_col, maxf(1.0, 1.8 * s), true)
		draw_line(p, p + Vector2(0, arm * d.y), bracket_col, maxf(1.0, 1.8 * s), true)

	# Interior tech marks for technologies.
	if _ctype == "technology":
		var base_y := h - (38.0 * s)
		for i in range(3):
			var x := 12.0 * s + i * 9.0 * s
			draw_line(Vector2(x, base_y), Vector2(x, base_y + 5.0 * s),
				UITheme.with_alpha(fcol, 0.35), 1.0)

	if _selected:
		draw_polyline(_chamfered_points(Rect2(Vector2(1, 1), Vector2(w - 2, h - 2)), chamfer),
			UITheme.with_alpha(UITheme.COLOR_CYAN, 0.9), maxf(1.5, 2.5 * s), true)
	if _rarity == "legendary":
		var pulse := 0.55 + 0.25 * sin(Time.get_ticks_msec() / 320.0)
		draw_polyline(_chamfered_points(Rect2(Vector2(1, 1), Vector2(w - 2, h - 2)), chamfer),
			UITheme.with_alpha(UITheme.COLOR_GOLD, pulse), maxf(1.0, 1.8 * s), true)


func _process(_delta: float) -> void:
	if _rarity == "legendary" and _selected:
		queue_redraw()
