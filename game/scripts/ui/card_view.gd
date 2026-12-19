extends PanelContainer

## Reusable CCG card presentation. Data always comes from the runtime card
## dictionary loaded from JSON: this component never owns gameplay data.

signal card_pressed(card_index: int)
signal card_inspect_requested(card_data: Dictionary)

const BASE_SIZE := Vector2(176, 272)
const LONG_PRESS_SECONDS := 0.45
const TOUCH_MOUSE_SUPPRESS_MS := 500
# Angular NEXUS frame proportions (all multiplied by the card UI scale).
const FRAME_CHAMFER := 12.0
const FRAME_INSET := 1.0
const FRAME_BORDER := 2.4
# Card-face readability knobs. These affect presentation only.
const TEXT_ABILITY_COLOR := Color("dce8f8")
const ABILITY_PANEL_ALPHA := 0.86
const ABILITY_FONT_SIZE := 14
const CHIP_ICON_SIZE := 15.0
const BASE_ART_HEIGHT := 109.0
const BASE_ABILITY_HEIGHT := 54.0
const MIN_ART_HEIGHT := 48.0
const MIN_ABILITY_FONT_SIZE := 10

class DescriptionInk extends Control:
	var copy: String = ""
	var face: Font
	var font_size: int = 12
	var ink: Color = Color("dce8f8")

	func _draw() -> void:
		if copy.is_empty() or face == null:
			return
		face.draw_multiline_string(get_canvas_item(), Vector2(0, face.get_ascent(font_size)), copy,
			HORIZONTAL_ALIGNMENT_LEFT, size.x, font_size, -1, ink)

var card_index: int = -1
var card_data: Dictionary = {}

var _scale: float = 1.0
var _selected: bool = false
var _playable: bool = true
var _hovered: bool = false
var _owned: int = -1
var _press_started: float = -1.0
var _long_press_fired: bool = false
var _active_pointer_index: int = -1
var _active_pointer_from_touch: bool = false
var _last_touch_release_ms: int = -TOUCH_MOUSE_SUPPRESS_MS * 2
var _base_style: StyleBoxFlat
var _faction: String = "NEUTRAL"
var _rarity: String = "common"
var _ctype: String = "unit"
var _title_font_base: int = 13
var _full_title: String = "Carta"
var _ability_lines: int = 2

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
var _faction_sigil: TextureRect
var _type_label: Label
var _identity_style: StyleBoxFlat
var _ability_panel: PanelContainer
var _ability_header: Label
var _ability_body_holder: Control
var _ability_label: Label
var _description_overlay: DescriptionInk
var _footer: HBoxContainer
var _atk_chip: PanelContainer
var _hp_chip: PanelContainer
var _atk_label: Label
var _hp_label: Label
var _tech_icon: TextureRect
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
	_base_style.set_corner_radius_all(5)
	_base_style.bg_color = Color("111a25")
	_base_style.border_color = UITheme.rarity_color(_rarity)
	_base_style.set_border_width_all(2)
	_base_style.shadow_color = Color(0, 0, 0, 0.45)
	_base_style.shadow_size = 14
	_base_style.shadow_offset = Vector2(0, 5)
	add_theme_stylebox_override("panel", _base_style)

	_margin = MarginContainer.new()
	_margin.add_theme_constant_override("margin_left", 8)
	_margin.add_theme_constant_override("margin_right", 8)
	_margin.add_theme_constant_override("margin_top", 4)
	_margin.add_theme_constant_override("margin_bottom", 4)
	add_child(_margin)

	_vbox = VBoxContainer.new()
	_vbox.add_theme_constant_override("separation", 2)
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

	_name_label = UITheme.make_label("Carta", 13, UITheme.COLOR_TEXT, true)
	_name_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_name_label.max_lines_visible = 2
	_name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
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
	_art_panel.custom_minimum_size = Vector2(0, 120)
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
	_type_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_type_pill.custom_minimum_size = Vector2(0, 22)
	_identity_style = UITheme.angular_style(Color("111e2c"), UITheme.COLOR_STROKE, 5, 1, 0.10)
	_identity_style.content_margin_left = 5
	_identity_style.content_margin_right = 6
	_identity_style.content_margin_top = 1
	_identity_style.content_margin_bottom = 1
	_type_pill.add_theme_stylebox_override("panel", _identity_style)
	_vbox.add_child(_type_pill)
	var identity_row := HBoxContainer.new()
	identity_row.add_theme_constant_override("separation", 5)
	identity_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_type_pill.add_child(identity_row)
	_faction_sigil = TextureRect.new()
	_faction_sigil.custom_minimum_size = Vector2(17, 17)
	_faction_sigil.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_faction_sigil.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_faction_sigil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	identity_row.add_child(_faction_sigil)
	_type_label = UITheme.make_label("UNIDAD", 11, Color("c3d2ea"), true)
	_type_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_type_label.clip_text = true
	_type_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	identity_row.add_child(_type_label)

	_ability_panel = PanelContainer.new()
	_ability_panel.custom_minimum_size = Vector2(0, 43)
	_ability_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ability_panel.add_theme_stylebox_override("panel", UITheme.panel_style(
		Color("07111d"), Color("53687d"), 4, 1))
	_vbox.add_child(_ability_panel)
	var ability_margin := MarginContainer.new()
	ability_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		ability_margin.add_theme_constant_override("margin_" + side, 4)
	_ability_panel.add_child(ability_margin)
	var ability_content := VBoxContainer.new()
	ability_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ability_content.add_theme_constant_override("separation", 0)
	ability_margin.add_child(ability_content)
	var ability_header_row := HBoxContainer.new()
	ability_header_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ability_header_row.add_theme_constant_override("separation", 4)
	ability_content.add_child(ability_header_row)
	ability_header_row.add_child(UITheme.make_icon(UITheme.icon_path("spark"), 10))
	_ability_header = UITheme.make_label("CAPACIDAD", 8, UITheme.COLOR_CYAN, true)
	_ability_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ability_header_row.add_child(_ability_header)
	_ability_label = UITheme.make_label("", ABILITY_FONT_SIZE, TEXT_ABILITY_COLOR)
	_ability_label.add_theme_font_override("font", UITheme.font_regular())
	_ability_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_ability_label.add_theme_constant_override("outline_size", 1)
	_ability_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ability_label.max_lines_visible = 0
	_ability_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_ability_label.clip_text = false
	_ability_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ability_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_ability_label.z_index = 5
	_ability_label.custom_minimum_size.y = ABILITY_FONT_SIZE * 2
	_ability_body_holder = _ability_label
	_ability_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_ability_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ability_label.z_index = 20
	# Keep Label's accessible text/line metrics; DescriptionInk paints it above
	# the panel after Godot's nested container clips have been applied.
	_ability_label.hide()
	add_child(_ability_label)
	_description_overlay = DescriptionInk.new()
	_description_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_description_overlay.clip_contents = true
	_description_overlay.z_index = 21
	_description_overlay.face = UITheme.font_regular()
	add_child(_description_overlay)

	_footer = HBoxContainer.new()
	_footer.add_theme_constant_override("separation", 4)
	_footer.custom_minimum_size = Vector2(0, 30)
	_vbox.add_child(_footer)

	_atk_chip = _make_chip(UITheme.icon_path("attack"), UITheme.COLOR_RED)
	_footer.add_child(_atk_chip)
	_atk_label = _atk_chip.get_child(0).get_child(1)
	_footer.add_child(UITheme.make_hspacer())

	_tech_icon = UITheme.make_icon(UITheme.icon_path("spark"), 17)
	_footer.add_child(_tech_icon)
	_tech_label = UITheme.make_label("TECNOLOGÍA", 11, UITheme.COLOR_VIOLET, true)
	_tech_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tech_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tech_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_footer.add_child(_tech_label)

	_hp_chip = _make_chip(UITheme.icon_path("health"), UITheme.COLOR_GREEN)
	_footer.add_child(_hp_chip)
	_hp_label = _hp_chip.get_child(0).get_child(1)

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
	var style := UITheme.angular_style(Color(0.03, 0.06, 0.11, 0.94), UITheme.with_alpha(color, 0.8), 4, 1, 0.14)
	style.content_margin_left = 5
	style.content_margin_right = 7
	style.content_margin_top = 1
	style.content_margin_bottom = 1
	chip.add_theme_stylebox_override("panel", style)

	# PanelContainer stacks every child in the same rect, so the icon and the
	# number must share an HBoxContainer or the number is painted over the icon.
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(row)

	var icon := UITheme.make_icon(icon_path, int(CHIP_ICON_SIZE))
	row.add_child(icon)
	var l := UITheme.make_label("0", 15, color, true)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(l)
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

	_full_title = str(data.get("name", "Carta")).strip_edges()
	_name_label.text = _full_title
	_type_label.text = "%s · %s" % [UITheme.faction_name(_faction), UITheme.type_name(_ctype).to_upper()]
	_type_label.add_theme_color_override("font_color", fcol)
	var card_text := str(data.get("text", "")).strip_edges()
	_ability_header.text = _keyword_label(card_text, _ctype)
	var separator := card_text.find(":")
	_ability_label.text = card_text.substr(separator + 1).strip_edges() if separator >= 0 and separator <= 24 else card_text
	if _ability_label.text == "":
		_ability_label.text = "Sin efecto adicional."
	_ability_label.add_theme_color_override("font_color", TEXT_ABILITY_COLOR)
	_description_overlay.copy = _ability_label.text
	_description_overlay.ink = TEXT_ABILITY_COLOR

	var art_path := UITheme.art_path_for_card(data)
	if ResourceLoader.exists(art_path):
		_art_rect.texture = load(art_path)
	_art_tint.color = UITheme.with_alpha(fcol, 0.10)
	_art_shade.color = UITheme.with_alpha(UITheme.faction_dark(_faction).darkened(0.4), 0.28)
	_faction_sigil.texture = load(UITheme.faction_sigil_path(_faction))
	_identity_style.bg_color = UITheme.with_alpha(fdark.lightened(0.14), 0.92)
	_identity_style.border_color = UITheme.with_alpha(fcol, 0.72)
	_ability_header.add_theme_color_override("font_color", UITheme.faction_accent(_faction))
	var ability_style := _ability_panel.get_theme_stylebox("panel") as StyleBoxFlat
	ability_style.border_color = UITheme.with_alpha(rcol if _rarity in ["epic", "legendary"] else fcol, 0.72)

	_gem.texture = load(UITheme.rarity_icon_path(_rarity)) if ResourceLoader.exists(UITheme.rarity_icon_path(_rarity)) else null

	if _ctype == "unit":
		_atk_label.text = str(int(data.get("attack", 0)))
		_hp_label.text = str(int(data.get("health", 0)))
		_atk_chip.show()
		_hp_chip.show()
		_tech_icon.hide()
		_tech_label.hide()
	else:
		_atk_chip.hide()
		_hp_chip.hide()
		_tech_icon.show()
		_tech_label.show()
		_tech_label.text = "TECNOLOGÍA"
		_tech_label.add_theme_color_override("font_color", rcol if _rarity in ["epic", "legendary"] else fcol)

	_base_style.bg_color = Color(fdark.r, fdark.g, fdark.b, 0.97)
	_base_style.border_color = rcol
	_base_style.set_corner_radius_all(5)
	_base_style.set_border_width_all(3 if _rarity in ["epic", "legendary"] else 2)
	_base_style.shadow_color = UITheme.with_alpha(rcol, 0.30 if _rarity == "legendary" else 0.16)
	_base_style.shadow_size = 14 if _rarity == "legendary" else 10

	if _rarity == "legendary":
		_start_legendary_glow()
	else:
		_stop_legendary_glow()
	_refresh_content_geometry()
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
	_margin.add_theme_constant_override("margin_top", int(4 * s))
	_margin.add_theme_constant_override("margin_bottom", int(4 * s))
	_vbox.add_theme_constant_override("separation", maxi(1, int(2 * s)))
	_header.custom_minimum_size = Vector2(0, 34 * s)
	_cost_panel.custom_minimum_size = Vector2(38 * s, 34 * s)
	_cost_label.add_theme_font_size_override("font_size", maxi(12, UITheme.scale_font_size(int(24 * s))))
	_name_label.add_theme_font_size_override("font_size", maxi(10, UITheme.scale_font_size(int(_title_font_base * s))))
	_gem.custom_minimum_size = Vector2(20 * s, 20 * s)
	_art_panel.custom_minimum_size = Vector2(0, BASE_ART_HEIGHT * s)
	_type_pill.custom_minimum_size = Vector2(0, 22 * s)
	_faction_sigil.custom_minimum_size = Vector2(17 * s, 17 * s)
	_type_label.add_theme_font_size_override("font_size", maxi(8, UITheme.scale_font_size(int(12 * s))))
	_ability_panel.custom_minimum_size = Vector2(0, BASE_ABILITY_HEIGHT * s)
	_ability_header.add_theme_font_size_override("font_size", maxi(7, UITheme.scale_font_size(int(8 * s))))
	_ability_label.add_theme_font_size_override("font_size", maxi(10, UITheme.scale_font_size(int(ABILITY_FONT_SIZE * s))))
	_ability_label.max_lines_visible = 0
	_footer.custom_minimum_size = Vector2(0, 30 * s)
	_atk_label.add_theme_font_size_override("font_size", maxi(10, UITheme.scale_font_size(int(17 * s))))
	_hp_label.add_theme_font_size_override("font_size", maxi(10, UITheme.scale_font_size(int(17 * s))))
	_tech_label.add_theme_font_size_override("font_size", maxi(8, UITheme.scale_font_size(int(11 * s))))
	_tech_icon.custom_minimum_size = Vector2(17 * s, 17 * s)
	for chip in [_atk_chip, _hp_chip]:
		var style: StyleBoxFlat = chip.get_theme_stylebox("panel")
		style.content_margin_left = maxi(3, int(5 * s))
		style.content_margin_right = maxi(4, int(7 * s))
		var row: HBoxContainer = chip.get_child(0)
		row.add_theme_constant_override("separation", maxi(1, int(3 * s)))
		var icon: Control = row.get_child(0)
		icon.custom_minimum_size = Vector2(CHIP_ICON_SIZE * s, CHIP_ICON_SIZE * s)
	_owned_badge.offset_left = -50 * s
	_owned_badge.offset_top = 4 * s
	_owned_badge.offset_right = -6 * s
	_owned_badge.offset_bottom = 28 * s
	_owned_label.add_theme_font_size_override("font_size", maxi(9, UITheme.scale_font_size(int(13 * s))))
	_refresh_content_geometry()
	queue_redraw()


func _refresh_content_geometry() -> void:
	if _ability_label == null or _art_panel == null or _ability_panel == null:
		return
	var s := _scale
	var body_text := _ability_label.text.strip_edges()
	# Account for the card gutter, ability-panel padding and its border. The old
	# estimate used nearly the whole card width, so labels wrapped one line more
	# than the fixed four-line cap allowed and silently lost the final words.
	var usable_width := (BASE_SIZE.x - 16.0 - 8.0 - 16.0) * s
	var font := UITheme.font_regular()
	var header_font_size := maxi(7, UITheme.scale_font_size(int(8 * s)))
	var header_height := maxf(10.0 * s, header_font_size * 1.25)
	var panel_capacity := (BASE_ABILITY_HEIGHT + BASE_ART_HEIGHT - MIN_ART_HEIGHT) * s
	var fixed_panel_height := 10.0 * s + 2.0 * s + header_height
	var chosen_font_size := maxi(MIN_ABILITY_FONT_SIZE,
		UITheme.scale_font_size(int(ABILITY_FONT_SIZE * s)))
	var body_height := 0.0
	var required_panel_height := panel_capacity + 1.0
	_ability_lines = 1
	# Choose the largest readable font that lets the measured paragraph fit
	# inside the available rules area while preserving a minimum art window.
	for base_size in range(ABILITY_FONT_SIZE, MIN_ABILITY_FONT_SIZE - 1, -1):
		var candidate_size := maxi(MIN_ABILITY_FONT_SIZE,
			UITheme.scale_font_size(int(base_size * s)))
		var measured := font.get_multiline_string_size(body_text,
			HORIZONTAL_ALIGNMENT_LEFT, usable_width, candidate_size)
		var line_height := maxf(1.0, font.get_height(candidate_size))
		var candidate_lines := maxi(1, ceili((measured.y - 0.5) / line_height))
		var candidate_body_height := maxf(line_height, measured.y) + 2.0 * s
		var candidate_panel_height := maxf(BASE_ABILITY_HEIGHT * s,
			fixed_panel_height + candidate_body_height)
		chosen_font_size = candidate_size
		_ability_lines = candidate_lines
		body_height = candidate_body_height
		required_panel_height = candidate_panel_height
		if candidate_panel_height <= panel_capacity:
			break
	_ability_label.add_theme_font_size_override("font_size", chosen_font_size)
	_description_overlay.font_size = chosen_font_size
	_description_overlay.copy = body_text
	_description_overlay.queue_redraw()
	_ability_label.max_lines_visible = 0
	_ability_label.clip_text = false
	_ability_body_holder.custom_minimum_size.y = body_height
	_ability_label.custom_minimum_size.y = body_height
	_ability_panel.custom_minimum_size.y = minf(panel_capacity, required_panel_height)
	var ability_extra := _ability_panel.custom_minimum_size.y - BASE_ABILITY_HEIGHT * s
	_art_panel.custom_minimum_size.y = maxf(MIN_ART_HEIGHT * s,
		BASE_ART_HEIGHT * s - ability_extra)
	var title_fit := _fit_title(_full_title, s)
	_title_font_base = int(title_fit.get("font_size", 10))
	_name_label.text = str(title_fit.get("text", _full_title))
	_name_label.custom_minimum_size.y = 34.0 * s
	_name_label.add_theme_font_size_override("font_size",
		maxi(10, UITheme.scale_font_size(int(_title_font_base * s))))
	_name_label.max_lines_visible = 2


func _measure_wrapped_lines(text: String, font: Font, font_size: int, width: float) -> int:
	if text.is_empty() or font == null or width <= 0.0:
		return 1
	var line_count := 1
	var current_width := 0.0
	var space_width := font.get_string_size(" ", HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
	for word in text.split(" ", false):
		var word_width := font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
		if current_width > 0.0 and current_width + space_width + word_width > width:
			line_count += 1
			current_width = word_width
		else:
			current_width += (space_width if current_width > 0.0 else 0.0) + word_width
		if current_width > width:
			line_count += ceili(current_width / width) - 1
			current_width = fmod(current_width, width)
	return maxi(1, line_count)


func _fit_title(title: String, s: float) -> Dictionary:
	var font := UITheme.font_bold()
	var available_width := (BASE_SIZE.x - 16.0 - 38.0 - 20.0 - 10.0) * s * 0.92
	var words := title.split(" ", false)
	for candidate in range(16, 8, -1):
		var scaled_size := maxi(10, UITheme.scale_font_size(int(candidate * s)))
		if font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, scaled_size).x <= available_width:
			return {"font_size": candidate, "text": title}
	# Prefer an explicit, balanced two-line heading over auto-wrap that can grow
	# into the art or rules panel. Leave a small width guard for font/theme metrics.
	for candidate in range(12, 8, -1):
		var scaled_size := maxi(10, UITheme.scale_font_size(int(candidate * s)))
		var best_break := -1
		var best_width := INF
		for split in range(1, words.size()):
			var first_line := " ".join(words.slice(0, split))
			var second_line := " ".join(words.slice(split))
			var first_width := font.get_string_size(first_line, HORIZONTAL_ALIGNMENT_LEFT, -1.0, scaled_size).x
			var second_width := font.get_string_size(second_line, HORIZONTAL_ALIGNMENT_LEFT, -1.0, scaled_size).x
			var line_width := maxf(first_width, second_width)
			if line_width < best_width:
				best_width = line_width
				best_break = split
		if best_break >= 0 and best_width <= available_width:
			return {"font_size": candidate,
				"text": "%s\n%s" % [" ".join(words.slice(0, best_break)), " ".join(words.slice(best_break))]}
	return {"font_size": 9, "text": title}


func set_playable(playable: bool) -> void:
	_playable = playable
	if not is_node_ready():
		return
	modulate = Color(1, 1, 1, 1) if playable else Color(0.88, 0.90, 0.95, 0.98)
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


func _keyword_label(card_text: String, card_type: String) -> String:
	var separator := card_text.find(":")
	if separator >= 0 and separator <= 24:
		return card_text.substr(0, separator).strip_edges().to_upper()
	return "PROTOCOLO" if card_type != "unit" else "DESCRIPCIÓN"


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
	var pressed := false
	var pointer_id := 0
	var from_touch := false
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			card_inspect_requested.emit(card_data)
			return
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		pressed = mb.pressed
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		pointer_id = st.index + 1
		pressed = st.pressed
		from_touch = true
	else:
		return
	# Some browsers synthesize mouse events from touch events. Ignore the
	# synthetic mouse sequence while a touch pointer is active and briefly
	# after it is released.
	if event is InputEventMouseButton:
		var since_touch := Time.get_ticks_msec() - _last_touch_release_ms
		if _active_pointer_from_touch or since_touch < TOUCH_MOUSE_SUPPRESS_MS:
			return
	if pressed:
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

	_draw_cost_insignia(fcol, s)
	_draw_faction_signature(inner, fcol, s)
	_draw_rarity_finish(inner, rcol, s)
	if _ctype == "technology":
		_draw_tech_seal(fcol, s)

	if _selected:
		draw_polyline(_chamfered_points(Rect2(Vector2(1, 1), Vector2(w - 2, h - 2)), chamfer),
			UITheme.with_alpha(UITheme.COLOR_CYAN, 0.9), maxf(1.5, 2.5 * s), true)
	if _rarity == "legendary":
		var pulse := 0.55 + 0.25 * sin(Time.get_ticks_msec() / 320.0)
		draw_polyline(_chamfered_points(Rect2(Vector2(1, 1), Vector2(w - 2, h - 2)), chamfer),
			UITheme.with_alpha(UITheme.COLOR_GOLD, pulse), maxf(1.0, 1.8 * s), true)


## Energy insignia around the cost badge: a faction ring with a diamond core
## and two feed lines, so the cost reads as a component instead of a chip.
func _draw_cost_insignia(fcol: Color, s: float) -> void:
	var cp := _local_rect(_cost_panel)
	if cp.size.y <= 2.0:
		return
	var cc := cp.get_center()
	var r := cp.size.y * 0.54
	draw_circle(cc, r, UITheme.with_alpha(fcol, 0.10))
	draw_arc(cc, r, 0.0, TAU, 24, UITheme.with_alpha(fcol, 0.5), maxf(1.0, 1.2 * s), true)
	for i in range(4):
		var ang := PI * 0.5 * float(i)
		draw_line(cc + Vector2(cos(ang), sin(ang)) * (r + 1.0),
			cc + Vector2(cos(ang), sin(ang)) * (r + 4.0 * s),
			UITheme.with_alpha(fcol, 0.45), maxf(1.0, 1.1 * s), true)
	var d := maxf(2.0, 3.0 * s)
	draw_colored_polygon(PackedVector2Array([
		cc + Vector2(0, -d), cc + Vector2(d, 0), cc + Vector2(0, d), cc + Vector2(-d, 0),
	]), UITheme.with_alpha(fcol, 0.55))


## Faction manufacturing signatures on the frame margins. These are structural
## details (rivets, organic ridges, circuit traces), not gameplay indicators.
func _draw_faction_signature(inner: Rect2, fcol: Color, s: float) -> void:
	var left := inner.position.x + 2.0 * s
	var right := inner.end.x - 2.0 * s
	var top := inner.position.y + 48.0 * s
	var bottom := inner.end.y - 46.0 * s
	if bottom <= top:
		return
	match _faction:
		"UNE":
			# Riveted armour plates: paired rivets and short welded seams.
			for i in range(4):
				var y := lerpf(top, bottom, 0.14 + float(i) * 0.24)
				draw_circle(Vector2(left + 1.5 * s, y), 1.5 * s, UITheme.with_alpha(fcol, 0.55))
				draw_circle(Vector2(right - 1.5 * s, y), 1.5 * s, UITheme.with_alpha(fcol, 0.55))
				draw_circle(Vector2(left + 1.5 * s, y), 0.6 * s, UITheme.with_alpha(Color.WHITE, 0.35))
				draw_circle(Vector2(right - 1.5 * s, y), 0.6 * s, UITheme.with_alpha(Color.WHITE, 0.35))
			draw_line(Vector2(left + 6.0 * s, top), Vector2(left + 6.0 * s, bottom),
				UITheme.with_alpha(fcol, 0.10), maxf(1.0, 1.0 * s), true)
			# Tactical red service stripe near the header.
			draw_line(Vector2(left + 12.0 * s, inner.position.y + 3.0 * s),
				Vector2(left + 30.0 * s, inner.position.y + 3.0 * s),
				UITheme.with_alpha(UITheme.COLOR_RED, 0.55), maxf(1.0, 2.0 * s), true)
		"XENOS":
			# Organic ridges: stacked arcs with irregular growth nubs.
			for i in range(3):
				var ay := lerpf(top, bottom, 0.22 + float(i) * 0.26)
				var rr := (8.0 + float(i) * 5.0) * s
				draw_arc(Vector2(left + rr * 0.4, ay), rr, -1.15, 1.15, 10,
					UITheme.with_alpha(fcol, 0.32 - float(i) * 0.06), maxf(1.0, 1.5 * s), true)
				draw_arc(Vector2(right - rr * 0.4, ay + 12.0 * s), rr, PI - 1.15, PI + 1.15, 10,
					UITheme.with_alpha(UITheme.faction_accent(_faction), 0.28 - float(i) * 0.05),
					maxf(1.0, 1.4 * s), true)
				draw_circle(Vector2(left + rr * 0.4 + rr, ay), 1.2 * s,
					UITheme.with_alpha(UITheme.faction_accent(_faction), 0.45))
			# Biological vein running along the right edge.
			draw_line(Vector2(right - 3.0 * s, top + 6.0 * s),
				Vector2(right - 1.0 * s, bottom - 6.0 * s),
				UITheme.with_alpha(fcol, 0.22), maxf(1.0, 1.6 * s), true)
		_:
			# NEXUS circuit traces: right-angled paths with terminal nodes.
			var trace_col := UITheme.with_alpha(fcol, 0.30)
			for i in range(2):
				var y := lerpf(top, bottom, 0.26 + float(i) * 0.36)
				draw_polyline(PackedVector2Array([
					Vector2(left + 1.0 * s, y),
					Vector2(left + 7.0 * s, y),
					Vector2(left + 7.0 * s, y + 6.0 * s),
					Vector2(left + 11.0 * s, y + 6.0 * s),
				]), trace_col, maxf(1.0, 1.1 * s), true)
				draw_circle(Vector2(left + 11.0 * s, y + 6.0 * s), 1.2 * s,
					UITheme.with_alpha(fcol, 0.6))
				draw_polyline(PackedVector2Array([
					Vector2(right - 1.0 * s, y + 14.0 * s),
					Vector2(right - 7.0 * s, y + 14.0 * s),
					Vector2(right - 7.0 * s, y + 20.0 * s),
					Vector2(right - 11.0 * s, y + 20.0 * s),
				]), trace_col, maxf(1.0, 1.1 * s), true)
				draw_circle(Vector2(right - 11.0 * s, y + 20.0 * s), 1.2 * s,
					UITheme.with_alpha(fcol, 0.6))


## Rarity finishing pass. Rarity is expressed through manufacturing detail,
## not only border colour: brushed metal, secondary light, energy nodes, and a
## gold filigree crest for legendaries.
func _draw_rarity_finish(inner: Rect2, rcol: Color, s: float) -> void:
	var w := size.x
	match _rarity:
		"rare":
			draw_polyline(_chamfered_points(inner.grow(-4.0 * s), FRAME_CHAMFER * s * 0.5),
				UITheme.with_alpha(rcol, 0.30), maxf(1.0, 1.1 * s), true)
			for side in [-1.0, 1.0]:
				var x: float = w * 0.5 + float(side) * (inner.size.x * 0.5 - 26.0 * s)
				draw_line(Vector2(x, inner.end.y - 12.0 * s),
					Vector2(x + side * 10.0 * s, inner.end.y - 18.0 * s),
					UITheme.with_alpha(rcol, 0.55), maxf(1.0, 1.4 * s), true)
		"epic":
			# Energy nodes at the chamfer corners plus edge conduits.
			var corners := [
				Vector2(inner.position.x + 6.0 * s, inner.position.y + 6.0 * s),
				Vector2(inner.end.x - 6.0 * s, inner.position.y + 6.0 * s),
				Vector2(inner.position.x + 6.0 * s, inner.end.y - 6.0 * s),
				Vector2(inner.end.x - 6.0 * s, inner.end.y - 6.0 * s),
			]
			for p in corners:
				var d := 3.2 * s
				draw_colored_polygon(PackedVector2Array([
					p + Vector2(0, -d), p + Vector2(d, 0), p + Vector2(0, d), p + Vector2(-d, 0),
				]), UITheme.with_alpha(rcol, 0.65))
				draw_circle(p, 1.2 * s, UITheme.with_alpha(Color.WHITE, 0.55))
			draw_line(Vector2(inner.position.x + 5.0 * s, inner.position.y + 52.0 * s),
				Vector2(inner.position.x + 5.0 * s, inner.end.y - 46.0 * s),
				UITheme.with_alpha(rcol, 0.18), maxf(1.0, 1.0 * s), true)
			draw_line(Vector2(inner.end.x - 5.0 * s, inner.position.y + 52.0 * s),
				Vector2(inner.end.x - 5.0 * s, inner.end.y - 46.0 * s),
				UITheme.with_alpha(rcol, 0.18), maxf(1.0, 1.0 * s), true)
		"legendary":
			# Gold filigree crest over the header and fan brackets at the base.
			var cx := w * 0.5
			var top_y := inner.position.y + 42.0 * s
			draw_arc(Vector2(cx, top_y + 7.0 * s), 12.0 * s, PI + 0.35, TAU - 0.35,
				14, UITheme.with_alpha(rcol, 0.75), maxf(1.0, 1.6 * s), true)
			draw_circle(Vector2(cx, top_y + 7.0 * s - 12.0 * s), 1.8 * s,
				UITheme.with_alpha(rcol, 0.9))
			for side in [-1.0, 1.0]:
				draw_arc(Vector2(cx + side * 44.0 * s, inner.end.y - 30.0 * s), 10.0 * s,
					-PI * 0.5 + side * 0.5, PI * 0.5 + side * 0.5, 12,
					UITheme.with_alpha(rcol, 0.5), maxf(1.0, 1.4 * s), true)
				draw_line(Vector2(cx + side * 22.0 * s, inner.end.y - 30.0 * s),
					Vector2(cx + side * 34.0 * s, inner.end.y - 30.0 * s),
					UITheme.with_alpha(rcol, 0.55), maxf(1.0, 1.2 * s), true)
			# Shimmer accents along the long edges.
			for i in range(3):
				var y := inner.position.y + (78.0 + float(i) * 42.0) * s
				if y > inner.end.y - 54.0 * s:
					break
				draw_line(Vector2(inner.position.x + 3.0 * s, y),
					Vector2(inner.position.x + 8.0 * s, y),
					UITheme.with_alpha(rcol, 0.35), maxf(1.0, 1.0 * s), true)
				draw_line(Vector2(inner.end.x - 8.0 * s, y),
					Vector2(inner.end.x - 3.0 * s, y),
					UITheme.with_alpha(rcol, 0.35), maxf(1.0, 1.0 * s), true)
		_:
			# Common: restrained brushed-metal strokes, no extra ornament.
			for i in range(2):
				var y := inner.end.y - (20.0 + float(i) * 7.0) * s
				draw_line(Vector2(inner.position.x + 8.0 * s, y),
					Vector2(inner.position.x + 20.0 * s, y),
					UITheme.with_alpha(rcol, 0.16), maxf(1.0, 1.0 * s), true)


## Central technology seal behind the type line, replacing unit statistics.
func _draw_tech_seal(fcol: Color, s: float) -> void:
	var footer := _local_rect(_footer)
	if footer.size.y <= 2.0:
		return
	var c := Vector2(size.x * 0.5, footer.get_center().y)
	var r := minf(footer.size.y * 0.42, 12.0 * s)
	var hex := PackedVector2Array()
	for i in range(7):
		var ang := -PI * 0.5 + TAU * float(i) / 6.0
		hex.append(c + Vector2(cos(ang), sin(ang)) * r)
	draw_polyline(hex, UITheme.with_alpha(fcol, 0.55), maxf(1.0, 1.2 * s), true)
	draw_circle(c, maxf(1.0, 1.6 * s), UITheme.with_alpha(fcol, 0.65))


func _process(_delta: float) -> void:
	if _ability_label != null and _ability_panel != null and is_instance_valid(_ability_panel):
		var panel_rect := _ability_panel.get_global_rect()
		var label_position := get_global_transform().affine_inverse() \
			* (panel_rect.position + Vector2(8.0, 15.0) * _scale)
		var label_size := Vector2(maxf(1.0, panel_rect.size.x - 14.0 * _scale),
			maxf(1.0, panel_rect.size.y - 19.0 * _scale))
		if not _description_overlay.position.is_equal_approx(label_position) \
			or not _description_overlay.size.is_equal_approx(label_size):
			_ability_label.position = label_position
			_ability_label.size = label_size
			_description_overlay.position = label_position
			_description_overlay.size = label_size
			_description_overlay.queue_redraw()
	if _rarity == "legendary" and _selected:
		queue_redraw()
