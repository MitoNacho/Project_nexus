extends Control

## Combat screen: presentation layer over CombatEngine.
##
## The engine resolves every action first. This script only mirrors the
## resulting state and plays decorative effects from the returned events, so
## animations can never change a match outcome.

const UIThemeScript = preload("res://scripts/ui/ui_theme.gd")
const CardViewScene = preload("res://scenes/components/card_view.tscn")
const CardViewScript = preload("res://scripts/ui/card_view.gd")
const UnitViewScript = preload("res://scripts/ui/unit_view.gd")
const CardDatabaseScript = preload("res://scripts/cards/card_database.gd")
const CombatEngineScript = preload("res://scripts/core/combat_engine.gd")
const AIControllerScript = preload("res://scripts/ai/ai_controller.gd")
const DeckSystemScript = preload("res://scripts/systems/deck_system.gd")
const EconomySystemScript = preload("res://scripts/systems/economy_system.gd")
const ProgressionSystemScript = preload("res://scripts/systems/progression_system.gd")
const SettingsSystemScript = preload("res://scripts/systems/settings_system.gd")
const BoardBackdropScript = preload("res://scripts/ui/board_backdrop.gd")
const DeployFieldScript = preload("res://scripts/ui/deploy_field.gd")
const CommanderHullScript = preload("res://scripts/ui/commander_hull.gd")
const CommanderPanelScript = preload("res://scripts/ui/commander_panel.gd")
const SfxScript = preload("res://scripts/audio/sfx.gd")

const TOUCH_MOUSE_SUPPRESS_MS := 500

const COMMANDERS := {
	"UNE": {"name": "ALMIRANTE VOSS", "tagline": "Flota de la Unión Terrestre"},
	"XENOS": {"name": "REINA KHARA", "tagline": "Enjambre biológico"},
	"NEXUS": {"name": "NÚCLEO PRIME", "tagline": "Inteligencia autónoma"},
	"NEUTRAL": {"name": "COMANDANTE LIBRE", "tagline": "Fuerzas independientes"},
}

var engine
var db
var ai
var selected_hand_index: int = -1
var selected_attacker_index: int = -1
var ai_enabled: bool = true
var ai_difficulty: String = "normal"
var status_text: String = ""
var log_lines: Array = []
var match_id: String = ""
var reward_granted: bool = false
var visual_fx_enabled: bool = true

var _settings
var _choice_panel: PanelContainer
var _choice_title: Label
var _choice_body: Label
var _choice_card_holder: CenterContainer
var _choice_buttons_box: HBoxContainer
var _busy: bool = false
var _ai_run_token: int = 0
var _end_banner_shown: bool = false
var _overlay: Control
var _player_faction: String = "UNE"
var _enemy_faction: String = "XENOS"
var _player_views: Array = []
var _enemy_views: Array = []
var _hand_views: Array = []
var _draw_anim_token: int = 0
var _pending_opening_deal: bool = false
var _opening_deal_active: bool = false
var _turn_announced: bool = false
var _restart_confirm_layer: Control = null
var _board_backdrop: Control = null
var _player_deploy_field: Control = null
var _enemy_deploy_field: Control = null
var _player_portrait_frame: Control = null
var _enemy_portrait_frame: Control = null

# Layout refs
var root_box: VBoxContainer
var top_bar: HBoxContainer
var _combat_title: Label
var _combat_subtitle: Label
var _turn_pill: PanelContainer
var turn_label: Label
var turn_sub_label: Label
var turn_state_label: Label
var status_label: Label
var target_hint_label: Label
var end_turn_btn: Button
var back_btn: Button
var restart_btn: Button
var difficulty_btn: OptionButton
var fx_btn: Button
var log_btn: Button
var settings_btn: Button
var log_panel: PanelContainer
var log_label: RichTextLabel
var hand_scroll: ScrollContainer
var player_hand_box: HBoxContainer
var min_cost_label: Label
var draw_pile_count: Label
var energy_value_label: Label

var enemy_commander_panel: PanelContainer
var player_commander_panel: PanelContainer
var enemy_portrait: TextureRect
var player_portrait: TextureRect
var enemy_commander_name: Label
var player_commander_name: Label
var enemy_commander_tag: Label
var player_commander_tag: Label
var enemy_hp_label: Label
var player_hp_label: Label
var enemy_hp_bar: ProgressBar
var player_hp_bar: ProgressBar
var enemy_shield_chip: PanelContainer
var player_shield_chip: PanelContainer
var enemy_shield_label: Label
var player_shield_label: Label
var enemy_energy_label: Label
var player_energy_label: Label
var enemy_pips: HBoxContainer
var player_pips: HBoxContainer
var enemy_hand_label: Label
var player_hand_label: Label
var enemy_board_box: Control
var player_board_box: Control
var enemy_board_scroll: ScrollContainer
var player_board_scroll: ScrollContainer
var enemy_board_empty: Label
var player_board_empty: Label
var enemy_board_header: HBoxContainer
var player_board_header: HBoxContainer
var enemy_board_count: Label
var player_board_count: Label
var enemy_board_zone: PanelContainer
var player_board_zone: PanelContainer
var fx_layer: Control
var banner_layer: Control

var _enemy_cmd_style: StyleBoxFlat
var _player_cmd_style: StyleBoxFlat
var _enemy_cmd_targetable: bool = false
var _player_cmd_targetable: bool = false
var _player_hull: Control = null
var _enemy_hull: Control = null
var _safe_container: MarginContainer
var _divider_panel: PanelContainer
var _divider_margin: MarginContainer
var _divider_vbox: VBoxContainer
var _divider_info_row: HBoxContainer
var _hand_panel: PanelContainer
var _action_col: VBoxContainer
var _energy_orb: PanelContainer
var _deck_pile: PanelContainer
var _wide_layout: bool = false
var _compact_layout: bool = false
var _very_short_layout: bool = false
var _hand_card_scale: float = 1.37
var _last_rendered_hand_scale: float = -1.0
var _battlefield_unit_height: float = 180.0
var _player_commander_pointer: int = -1
var _enemy_commander_pointer: int = -1
var _player_commander_pointer_from_touch: bool = false
var _enemy_commander_pointer_from_touch: bool = false
var _player_touch_release_ms: int = -TOUCH_MOUSE_SUPPRESS_MS * 2
var _enemy_touch_release_ms: int = -TOUCH_MOUSE_SUPPRESS_MS * 2


func _ready() -> void:
	_settings = SettingsSystemScript.load_and_apply()
	visual_fx_enabled = _settings.visual_fx_enabled()
	UITheme.apply_theme(self)
	_build_ui()
	_start_new_game()


# ---------------------------------------------------------------------------
# Layout
# ---------------------------------------------------------------------------

func _build_ui() -> void:
	anchor_right = 1
	anchor_bottom = 1
	mouse_filter = Control.MOUSE_FILTER_STOP

	var bg := TextureRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	if ResourceLoader.exists("res://assets/backgrounds/arena_orbit.webp"):
		bg.texture = load("res://assets/backgrounds/arena_orbit.webp")
	elif ResourceLoader.exists("res://assets/backgrounds/board_bg.png"):
		bg.texture = load("res://assets/backgrounds/board_bg.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var tint := ColorRect.new()
	tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	tint.color = Color(0.01, 0.03, 0.07, 0.20)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tint)

	# Depth dressing over the painted backdrop: hangar structure, faction
	# atmosphere and the central confrontation seam.
	_board_backdrop = BoardBackdropScript.new()
	_board_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_board_backdrop.configure(_player_faction, _enemy_faction)
	add_child(_board_backdrop)

	_safe_container = MarginContainer.new()
	_safe_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		_safe_container.add_theme_constant_override("margin_" + side, 12)
	add_child(_safe_container)

	root_box = VBoxContainer.new()
	root_box.add_theme_constant_override("separation", 0)
	_safe_container.add_child(root_box)

	_build_top_bar()
	_build_commander_strip(false)
	_build_board_zone(false)
	_build_divider()
	_build_board_zone(true)
	_build_commander_strip(true)
	_build_hand_area()

	fx_layer = Control.new()
	fx_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx_layer.z_index = 25
	add_child(fx_layer)

	banner_layer = Control.new()
	banner_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	banner_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner_layer.z_index = 40
	add_child(banner_layer)

	_build_choice_panel()
	_build_log_panel()
	get_viewport().size_changed.connect(_apply_battlefield_layout)
	_apply_battlefield_layout()


func _build_choice_panel() -> void:
	# Built once. The panel is reused for every pending decision so a choice
	# can always be presented and resolved (no orphaned nodes, no stuck game).
	_choice_panel = PanelContainer.new()
	_choice_panel.anchor_left = 0.15
	_choice_panel.anchor_right = 0.85
	_choice_panel.anchor_top = 0.28
	_choice_panel.anchor_bottom = 0.72
	_choice_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_choice_panel.add_theme_stylebox_override("panel", UITheme.panel_style(
		Color(0.03, 0.06, 0.12, 0.98), UITheme.COLOR_CYAN, 16, 3, 18))
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_choice_panel.add_child(margin)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(vbox)

	_choice_title = UITheme.make_label("DECISIÓN", 28, UITheme.COLOR_CYAN, true)
	_choice_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_choice_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_choice_title)

	_choice_body = UITheme.make_label("", 18, UITheme.COLOR_TEXT)
	_choice_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_choice_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_choice_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_choice_body)

	_choice_card_holder = CenterContainer.new()
	_choice_card_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_choice_card_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_choice_card_holder)

	_choice_buttons_box = HBoxContainer.new()
	_choice_buttons_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_choice_buttons_box.add_theme_constant_override("separation", 10)
	_choice_buttons_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_choice_buttons_box)

	banner_layer.add_child(_choice_panel)
	_choice_panel.visible = false


func _apply_battlefield_layout() -> void:
	if root_box == null or not is_instance_valid(root_box):
		return
	var viewport_size := get_viewport_rect().size
	if viewport_size.x < 1.0 or viewport_size.y < 1.0:
		return
	_wide_layout = viewport_size.x >= viewport_size.y * 1.10
	_compact_layout = _wide_layout and viewport_size.y < 1100.0
	_very_short_layout = _compact_layout and viewport_size.y < 840.0
	var inset := 9 if _wide_layout else 12
	var separation := 0 if _wide_layout and not _compact_layout else (2 if _very_short_layout else 3)
	for side in ["left", "right", "top", "bottom"]:
		_safe_container.add_theme_constant_override("margin_" + side, inset)
	root_box.add_theme_constant_override("separation", separation)
	if _wide_layout:
		back_btn.custom_minimum_size.x = 100.0
		_combat_title.text = "PROJECT NEXUS  //  COMBATE"
		_combat_title.add_theme_font_size_override("font_size", UITheme.scale_font_size(25))
		_combat_subtitle.show()
		difficulty_btn.custom_minimum_size.x = 126.0
		difficulty_btn.add_theme_font_size_override("font_size", UITheme.scale_font_size(16))
		_turn_pill.custom_minimum_size.x = 118.0
		turn_label.add_theme_font_size_override("font_size", UITheme.scale_font_size(20))
		turn_sub_label.add_theme_font_size_override("font_size", UITheme.scale_font_size(14))
		fx_btn.custom_minimum_size.x = 58.0
		end_turn_btn.text = "FINALIZAR TURNO  ››"
		var content_h := viewport_size.y - float(inset * 2)
		var separation_h := float(separation * 6)
		var header_h := clampf(content_h * 0.046, 38.0, 58.0)
		var commander_h := 156.0
		var board_h := 218.0
		var divider_h := clampf(content_h * 0.056, 30.0, 74.0)
		if _very_short_layout:
			header_h = 38.0
			commander_h = 88.0
			board_h = 116.0
			divider_h = 30.0
		elif _compact_layout:
			commander_h = clampf(content_h * 0.135, 108.0, 156.0)
			board_h = clampf(content_h * 0.17, 140.0, 150.0)
		else:
			# The expanded logical landscape viewport has the same 1280 px
			# height as portrait, so the approved 218 px board row fits. The
			# surplus formerly assigned to the hand is returned to the boards;
			# deployed units stay fully visible at their Phase 15.1 size.
			commander_h = 156.0
			board_h = 218.0
		var hand_h := content_h - header_h - commander_h * 2.0 - board_h * 2.0 - divider_h - separation_h
		if _very_short_layout:
			hand_h = maxf(210.0, hand_h)
		elif _compact_layout:
			hand_h = maxf(220.0, hand_h)
		else:
			hand_h = maxf(380.0, hand_h)
		top_bar.custom_minimum_size.y = header_h
		enemy_commander_panel.custom_minimum_size.y = commander_h
		player_commander_panel.custom_minimum_size.y = commander_h
		var commander_scale := clampf(commander_h / 124.0, 0.72, 1.22)
		if enemy_commander_panel.has_method("set_display_scale"):
			enemy_commander_panel.call("set_display_scale", commander_scale)
		if player_commander_panel.has_method("set_display_scale"):
			player_commander_panel.call("set_display_scale", commander_scale)
		enemy_board_zone.custom_minimum_size.y = board_h
		player_board_zone.custom_minimum_size.y = board_h
		# The board title is decorative; in a genuinely short viewport the
		# whole row is needed for the unit face.
		if enemy_board_header != null:
			enemy_board_header.visible = not _very_short_layout
		if player_board_header != null:
			player_board_header.visible = not _very_short_layout
		_divider_panel.custom_minimum_size.y = divider_h
		if _divider_margin != null:
			_divider_margin.add_theme_constant_override(
				"margin_top", 0 if _very_short_layout else 1)
			_divider_margin.add_theme_constant_override(
				"margin_bottom", 0 if _very_short_layout else 1)
		if _divider_vbox != null:
			_divider_vbox.add_theme_constant_override("separation", 1)
		if _divider_info_row != null:
			_divider_info_row.add_theme_constant_override("separation", 1 if _very_short_layout else 14)
		turn_state_label.add_theme_font_size_override("font_size", UITheme.scale_font_size(16 if _very_short_layout else 20))
		status_label.add_theme_font_size_override("font_size", UITheme.scale_font_size(13 if _very_short_layout else 16))
		target_hint_label.add_theme_font_size_override("font_size", UITheme.scale_font_size(11 if _very_short_layout else 12))
		_hand_panel.custom_minimum_size.y = hand_h
		var min_card_scale := 0.70 if _very_short_layout else 0.78
		_hand_card_scale = clampf((hand_h - 16.0) / 272.0, min_card_scale, 1.45)
		# The unit row loses the zone margin and header to its own frame. The
		# real box height is applied in _layout_board_units(); this value only
		# caps it for unusually tall content.
		_battlefield_unit_height = maxf(88.0, board_h - 12.0)
		_deck_pile.custom_minimum_size.x = 92.0
		_action_col.custom_minimum_size.x = 228.0
		_action_col.alignment = BoxContainer.ALIGNMENT_CENTER
		_energy_orb.custom_minimum_size.y = 40.0 if _very_short_layout else 56.0
		var button_h := 44.0 if _very_short_layout else 48.0
		var button_font := 12 if _very_short_layout else 17
		end_turn_btn.custom_minimum_size = Vector2(0, 60.0 if _very_short_layout else 72.0)
		for button in [restart_btn, log_btn, settings_btn]:
			button.custom_minimum_size = Vector2(0, button_h)
			button.add_theme_font_size_override("font_size", UITheme.scale_font_size(button_font))
		end_turn_btn.add_theme_font_size_override("font_size", UITheme.scale_font_size(20 if _very_short_layout else 24))
		status_label.add_theme_font_size_override("font_size", UITheme.scale_font_size(15 if _very_short_layout else 19))
		target_hint_label.add_theme_font_size_override("font_size", UITheme.scale_font_size(12 if _very_short_layout else 15))
	else:
		if enemy_board_header != null:
			enemy_board_header.visible = true
		if player_board_header != null:
			player_board_header.visible = true
		if _divider_margin != null:
			_divider_margin.add_theme_constant_override("margin_top", 2)
			_divider_margin.add_theme_constant_override("margin_bottom", 2)
		if _divider_vbox != null:
			_divider_vbox.add_theme_constant_override("separation", 3)
		if _divider_info_row != null:
			_divider_info_row.add_theme_constant_override("separation", 3)
		turn_state_label.add_theme_font_size_override("font_size", UITheme.scale_font_size(24))
		back_btn.custom_minimum_size.x = 84.0
		_combat_title.text = "NEXUS // COMBATE"
		_combat_title.add_theme_font_size_override("font_size", UITheme.scale_font_size(17))
		_combat_subtitle.hide()
		difficulty_btn.custom_minimum_size.x = 88.0
		difficulty_btn.add_theme_font_size_override("font_size", UITheme.scale_font_size(12))
		_turn_pill.custom_minimum_size.x = 88.0
		turn_label.add_theme_font_size_override("font_size", UITheme.scale_font_size(16))
		turn_sub_label.add_theme_font_size_override("font_size", UITheme.scale_font_size(12))
		fx_btn.custom_minimum_size.x = 42.0
		top_bar.custom_minimum_size.y = 54.0
		enemy_commander_panel.custom_minimum_size.y = 129.0
		player_commander_panel.custom_minimum_size.y = 129.0
		if enemy_commander_panel.has_method("set_display_scale"):
			enemy_commander_panel.call("set_display_scale", 1.0)
		if player_commander_panel.has_method("set_display_scale"):
			player_commander_panel.call("set_display_scale", 1.0)
		enemy_board_zone.custom_minimum_size.y = 218.0
		player_board_zone.custom_minimum_size.y = 218.0
		_divider_panel.custom_minimum_size.y = 52.0
		_hand_panel.custom_minimum_size.y = 385.0
		_hand_card_scale = 1.37
		_battlefield_unit_height = 180.0
		_deck_pile.custom_minimum_size.x = 78.0
		_action_col.custom_minimum_size.x = 126.0
		_energy_orb.custom_minimum_size.y = 62.0
		end_turn_btn.text = "FIN TURNO  ››"
		end_turn_btn.custom_minimum_size = Vector2(126, 62)
		for button in [restart_btn, log_btn, settings_btn]:
			button.custom_minimum_size = Vector2(126, 48)
			button.add_theme_font_size_override("font_size", UITheme.scale_font_size(13))
		end_turn_btn.add_theme_font_size_override("font_size", UITheme.scale_font_size(15))
		status_label.add_theme_font_size_override("font_size", UITheme.scale_font_size(15))
		target_hint_label.add_theme_font_size_override("font_size", UITheme.scale_font_size(12))
	if is_instance_valid(_enemy_deploy_field):
		_enemy_deploy_field.queue_redraw()
	if is_instance_valid(_player_deploy_field):
		_player_deploy_field.queue_redraw()
	_layout_enemy_board()
	_layout_player_board()
	# Resizing changes the card footprint. Rebuild only when the scale actually
	# changed so the current hand never keeps stale (and clipped) geometry.
	if engine != null and absf(_hand_card_scale - _last_rendered_hand_scale) > 0.005:
		_render_hand()


func _build_top_bar() -> void:
	top_bar = HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 8)
	root_box.add_child(top_bar)

	back_btn = Button.new()
	back_btn.text = "☰ MENÚ"
	back_btn.custom_minimum_size = Vector2(100, 48)
	back_btn.focus_mode = Control.FOCUS_NONE
	UITheme.style_button(back_btn, "secondary")
	back_btn.pressed.connect(_on_back)
	top_bar.add_child(back_btn)

	var title_box := VBoxContainer.new()
	title_box.add_theme_constant_override("separation", -3)
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(title_box)
	_combat_title = UITheme.make_label("PROJECT NEXUS  //  COMBATE", 25, UITheme.COLOR_TEXT, true)
	_combat_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_box.add_child(_combat_title)
	_combat_subtitle = UITheme.make_label("PROTOCOLO DE CONFRONTACIÓN ORBITAL", 13, UITheme.COLOR_CYAN)
	_combat_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_box.add_child(_combat_subtitle)

	difficulty_btn = OptionButton.new()
	difficulty_btn.add_item("FÁCIL", 0)
	difficulty_btn.add_item("NORMAL", 1)
	difficulty_btn.add_item("DIFÍCIL", 2)
	difficulty_btn.select(1)
	difficulty_btn.custom_minimum_size = Vector2(126, 48)
	difficulty_btn.focus_mode = Control.FOCUS_NONE
	UITheme.style_option(difficulty_btn)
	difficulty_btn.add_theme_font_size_override("font_size", UITheme.scale_font_size(16))
	difficulty_btn.item_selected.connect(_on_difficulty_selected)
	top_bar.add_child(difficulty_btn)

	var turn_pill := PanelContainer.new()
	_turn_pill = turn_pill
	turn_pill.custom_minimum_size = Vector2(118, 0)
	var pill_style := UITheme.angular_style(Color("061322"), UITheme.with_alpha(UITheme.COLOR_CYAN, 0.68), 10, 2, 0.08)
	pill_style.content_margin_left = 10
	pill_style.content_margin_right = 10
	pill_style.content_margin_top = 3
	pill_style.content_margin_bottom = 3
	turn_pill.add_theme_stylebox_override("panel", pill_style)
	top_bar.add_child(turn_pill)
	var turn_box := VBoxContainer.new()
	turn_box.add_theme_constant_override("separation", -4)
	turn_pill.add_child(turn_box)
	turn_label = UITheme.make_label("TURNO 1", 20, UITheme.COLOR_CYAN, true)
	turn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	turn_box.add_child(turn_label)
	turn_sub_label = UITheme.make_label("TU TURNO", 14, UITheme.COLOR_TEXT_DIM, true)
	turn_sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	turn_box.add_child(turn_sub_label)

	fx_btn = Button.new()
	fx_btn.text = "FX"
	fx_btn.toggle_mode = true
	fx_btn.button_pressed = visual_fx_enabled
	fx_btn.custom_minimum_size = Vector2(58, 48)
	fx_btn.focus_mode = Control.FOCUS_NONE
	fx_btn.tooltip_text = "Activar o desactivar efectos visuales"
	UITheme.style_button(fx_btn, "secondary")
	fx_btn.toggled.connect(_on_fx_toggled)
	top_bar.add_child(fx_btn)


func _build_commander_strip(is_player: bool) -> void:
	var panel = CommanderPanelScript.new()
	# The framed portrait and single-line health rail remain visible at every
	# viewport size; landscape mode applies a measured display scale below.
	panel.custom_minimum_size = Vector2(0, 136)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.configure(_player_faction if is_player else _enemy_faction, is_player)
	root_box.add_child(panel)

	# Keep legacy hull/style refs for compatibility with old code paths.
	var hull: Control = panel
	var style := UITheme.panel_style(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 0, 0)

	if is_player:
		player_commander_panel = panel
		_player_cmd_style = style
		_player_hull = hull
		_player_portrait_frame = panel.portrait_frame
		player_portrait = panel.portrait
		player_commander_name = panel.name_label
		player_commander_tag = panel.subtitle_label
		player_hp_bar = panel.hp_bar
		player_hp_label = panel.hp_value_label
		player_shield_chip = panel.shield_chip
		player_shield_label = panel.shield_value_label
		player_energy_label = panel.energy_label
		player_pips = panel.energy_cores
		player_hand_label = panel.hand_label
		panel.gui_input.connect(func(ev): _on_commander_gui_input(ev, true))
	else:
		enemy_commander_panel = panel
		_enemy_cmd_style = style
		_enemy_hull = hull
		_enemy_portrait_frame = panel.portrait_frame
		enemy_portrait = panel.portrait
		enemy_commander_name = panel.name_label
		enemy_commander_tag = panel.subtitle_label
		enemy_hp_bar = panel.hp_bar
		enemy_hp_label = panel.hp_value_label
		enemy_shield_chip = panel.shield_chip
		enemy_shield_label = panel.shield_value_label
		enemy_energy_label = panel.energy_label
		enemy_pips = panel.energy_cores
		enemy_hand_label = panel.hand_label
		panel.gui_input.connect(func(ev): _on_commander_gui_input(ev, false))


func _make_shield_chip() -> PanelContainer:
	var chip := PanelContainer.new()
	var style := UITheme.panel_style(Color(0.02, 0.06, 0.12, 0.9), UITheme.with_alpha(UITheme.COLOR_CYAN, 0.5), 8, 1)
	style.content_margin_left = 6
	style.content_margin_right = 8
	style.content_margin_top = 1
	style.content_margin_bottom = 1
	chip.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	chip.add_child(row)
	row.add_child(UITheme.make_icon(UITheme.icon_path("shield"), 15))
	var l := UITheme.make_label("0", 14, UITheme.COLOR_CYAN, true)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(l)
	chip.hide()
	return chip


func _build_board_zone(is_player: bool) -> void:
	var zone := PanelContainer.new()
	zone.size_flags_vertical = Control.SIZE_EXPAND_FILL
	zone.custom_minimum_size = Vector2(0, 218)
	var border_col := UITheme.with_alpha(UITheme.faction_color(_player_faction if is_player else _enemy_faction), 0.32)
	zone.add_theme_stylebox_override("panel", UITheme.panel_style(Color(0.02, 0.05, 0.1, 0.30), border_col, 9, 1, 6))
	root_box.add_child(zone)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 7)
	zone.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	margin.add_child(vbox)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	vbox.add_child(header)
	if is_player:
		player_board_header = header
	else:
		enemy_board_header = header
	var label := UITheme.make_label("TU DESPLIEGUE" if is_player else "ZONA ENEMIGA", 16,
		UITheme.faction_color(_player_faction if is_player else _enemy_faction), true)
	header.add_child(label)
	header.add_child(UITheme.make_hspacer())
	var count_label := UITheme.make_label("0 / 5 PLATAFORMAS", 14, UITheme.COLOR_TEXT_FAINT, true)
	header.add_child(count_label)

	# Stack: holographic deployment pads behind the unit row, with the empty-state
	# text centered on the same surface. Both pads and units live inside the
	# scroll content so their 5-slot layout stays aligned at any width.
	var stack := Control.new()
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(stack)

	var board_scroll := ScrollContainer.new()
	board_scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	board_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	board_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UITheme.style_scroll(board_scroll)
	stack.add_child(board_scroll)

	var content := Control.new()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.custom_minimum_size = Vector2.ZERO
	board_scroll.add_child(content)

	var field: Control = DeployFieldScript.new()
	field.set_anchors_preset(Control.PRESET_FULL_RECT)
	field.configure(_player_faction if is_player else _enemy_faction, is_player)
	content.add_child(field)

	var board_box := Control.new()
	board_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	board_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(board_box)

	var empty := UITheme.make_label("", 14, UITheme.COLOR_TEXT_FAINT)
	empty.set_anchors_preset(Control.PRESET_FULL_RECT)
	empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Overlaid on the deployment surface; clearing unit views never frees it.
	stack.add_child(empty)

	if is_player:
		player_board_zone = zone
		player_board_box = board_box
		player_board_scroll = board_scroll
		player_board_empty = empty
		player_board_count = count_label
		_player_deploy_field = field
		board_box.resized.connect(_layout_player_board)
	else:
		enemy_board_zone = zone
		enemy_board_box = board_box
		enemy_board_scroll = board_scroll
		enemy_board_empty = empty
		enemy_board_count = count_label
		_enemy_deploy_field = field
		board_box.resized.connect(_layout_enemy_board)


func _build_divider() -> void:
	var panel := PanelContainer.new()
	_divider_panel = panel
	panel.add_theme_stylebox_override("panel", UITheme.angular_style(
		Color(0.02, 0.08, 0.14, 0.88), UITheme.with_alpha(UITheme.COLOR_CYAN, 0.72), 10, 2, 0.08))
	root_box.add_child(panel)
	var margin := MarginContainer.new()
	_divider_margin = margin
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 2)
	margin.add_theme_constant_override("margin_bottom", 2)
	panel.add_child(margin)
	var vbox := VBoxContainer.new()
	_divider_vbox = vbox
	vbox.add_theme_constant_override("separation", 3)
	margin.add_child(vbox)
	var line_top := ColorRect.new()
	line_top.color = UITheme.with_alpha(UITheme.COLOR_CYAN, 0.55)
	line_top.custom_minimum_size = Vector2(0, 1)
	vbox.add_child(line_top)
	turn_state_label = UITheme.make_label("PARTIDA INICIADA", 24, UITheme.COLOR_CYAN, true)
	turn_state_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(turn_state_label)
	# Status and guidance share one row in landscape so the turn rail keeps a
	# compact height without dropping either line; portrait stacks them again.
	var info_row := HBoxContainer.new()
	_divider_info_row = info_row
	info_row.add_theme_constant_override("separation", 14)
	vbox.add_child(info_row)
	status_label = UITheme.make_label("TU TURNO", 17, UITheme.COLOR_TEXT, true)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	status_label.size_flags_horizontal = Control.SIZE_FILL
	info_row.add_child(status_label)
	target_hint_label = UITheme.make_label("Selecciona una carta o unidad para actuar.", 13, UITheme.COLOR_TEXT)
	target_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	target_hint_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	target_hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_row.add_child(target_hint_label)
	var line_bottom := ColorRect.new()
	line_bottom.color = UITheme.with_alpha(UITheme.COLOR_VIOLET, 0.45)
	line_bottom.custom_minimum_size = Vector2(0, 1)
	vbox.add_child(line_bottom)


func _build_hand_area() -> void:
	var panel := PanelContainer.new()
	_hand_panel = panel
	panel.custom_minimum_size = Vector2(0, 385)
	panel.add_theme_stylebox_override("panel", UITheme.panel_style(
		Color("06111f", 0.94), UITheme.with_alpha(UITheme.COLOR_CYAN, 0.68), 14, 2, 12))
	root_box.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 4)
	panel.add_child(margin)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	margin.add_child(row)

	# Draw pile
	var pile := PanelContainer.new()
	_deck_pile = pile
	pile.custom_minimum_size = Vector2(78, 0)
	pile.add_theme_stylebox_override("panel", UITheme.panel_style(
		Color("07101e", 0.96), UITheme.with_alpha(UITheme.COLOR_VIOLET, 0.68), 12, 2, 8))
	row.add_child(pile)
	var pile_v := VBoxContainer.new()
	pile_v.alignment = BoxContainer.ALIGNMENT_CENTER
	pile_v.add_theme_constant_override("separation", 2)
	pile.add_child(pile_v)
	var pile_icon := UITheme.make_icon(UITheme.icon_path("deck"), 34)
	pile_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pile_v.add_child(pile_icon)
	draw_pile_count = UITheme.make_label("0", 24, UITheme.COLOR_TEXT, true)
	draw_pile_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pile_v.add_child(draw_pile_count)
	var pile_l := UITheme.make_label("MAZO", 10, UITheme.COLOR_TEXT_DIM)
	pile_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pile_v.add_child(pile_l)
	min_cost_label = UITheme.make_label("MÍN 0", 10, UITheme.COLOR_TEXT_FAINT)
	min_cost_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pile_v.add_child(min_cost_label)

	# Hand
	var hand_side := VBoxContainer.new()
	hand_side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hand_side.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(hand_side)

	hand_scroll = ScrollContainer.new()
	hand_scroll.tooltip_text = "Toca una carta · mantén pulsada para ampliarla"
	hand_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hand_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	hand_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	UITheme.style_scroll(hand_scroll)
	hand_side.add_child(hand_scroll)
	player_hand_box = HBoxContainer.new()
	player_hand_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	player_hand_box.add_theme_constant_override("separation", 7)
	player_hand_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	hand_scroll.add_child(player_hand_box)

	# End turn column
	var action_col := VBoxContainer.new()
	_action_col = action_col
	action_col.custom_minimum_size = Vector2(156, 0)
	action_col.add_theme_constant_override("separation", 5)
	row.add_child(action_col)

	var orb := PanelContainer.new()
	_energy_orb = orb
	orb.custom_minimum_size = Vector2(0, 62)
	var orb_style := UITheme.panel_style(Color(0.02, 0.08, 0.16, 0.95), UITheme.with_alpha(UITheme.COLOR_CYAN, 0.8), 12, 2, 8)
	orb.add_theme_stylebox_override("panel", orb_style)
	action_col.add_child(orb)
	var orb_row := HBoxContainer.new()
	orb_row.alignment = BoxContainer.ALIGNMENT_CENTER
	orb_row.add_theme_constant_override("separation", 6)
	orb.add_child(orb_row)
	orb_row.add_child(UITheme.make_icon(UITheme.icon_path("energy"), 26))
	var orb_box := VBoxContainer.new()
	orb_box.add_theme_constant_override("separation", -6)
	orb_row.add_child(orb_box)
	energy_value_label = UITheme.make_label("0/0", 24, UITheme.COLOR_CYAN, true)
	orb_box.add_child(energy_value_label)
	var orb_l := UITheme.make_label("ENERGÍA", 9, UITheme.COLOR_TEXT_DIM)
	orb_box.add_child(orb_l)

	end_turn_btn = Button.new()
	end_turn_btn.text = "FINALIZAR TURNO  ››"
	end_turn_btn.custom_minimum_size = Vector2(156, 66)
	end_turn_btn.size_flags_vertical = Control.SIZE_FILL
	end_turn_btn.focus_mode = Control.FOCUS_NONE
	end_turn_btn.add_theme_font_size_override("font_size", UITheme.scale_font_size(24))
	UITheme.style_button(end_turn_btn, "primary")
	end_turn_btn.pressed.connect(_on_end_turn)
	action_col.add_child(end_turn_btn)

	restart_btn = Button.new()
	restart_btn.text = "↻  REINICIAR"
	restart_btn.custom_minimum_size = Vector2(156, 48)
	restart_btn.focus_mode = Control.FOCUS_NONE
	UITheme.style_button(restart_btn, "secondary")
	restart_btn.add_theme_font_size_override("font_size", UITheme.scale_font_size(14))
	restart_btn.pressed.connect(_confirm_restart_match)
	action_col.add_child(restart_btn)

	# Secondary actions live in the hand column: the footer row is removed so
	# the 720x1280 portrait layout fits even when both boards are full.
	log_btn = Button.new()
	log_btn.text = "▤  REGISTRO"
	log_btn.custom_minimum_size = Vector2(156, 48)
	log_btn.focus_mode = Control.FOCUS_NONE
	UITheme.style_button(log_btn, "secondary")
	log_btn.add_theme_font_size_override("font_size", UITheme.scale_font_size(13))
	log_btn.pressed.connect(_toggle_log)
	action_col.add_child(log_btn)

	settings_btn = Button.new()
	settings_btn.text = "⚙  AJUSTES"
	settings_btn.custom_minimum_size = Vector2(156, 48)
	settings_btn.focus_mode = Control.FOCUS_NONE
	UITheme.style_button(settings_btn, "secondary")
	settings_btn.add_theme_font_size_override("font_size", UITheme.scale_font_size(13))
	settings_btn.pressed.connect(_open_settings)
	action_col.add_child(settings_btn)


func _build_log_panel() -> void:
	log_panel = PanelContainer.new()
	log_panel.anchor_left = 1.0
	log_panel.anchor_right = 1.0
	log_panel.anchor_top = 1.0
	log_panel.anchor_bottom = 1.0
	log_panel.offset_left = -408
	log_panel.offset_top = -470
	log_panel.offset_right = -16
	log_panel.offset_bottom = -64
	log_panel.z_index = 35
	log_panel.add_theme_stylebox_override("panel", UITheme.panel_style(
		Color(0.02, 0.05, 0.1, 0.96), UITheme.with_alpha(UITheme.COLOR_CYAN, 0.55), 12, 1, 10))
	log_panel.hide()
	add_child(log_panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	log_panel.add_child(margin)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	margin.add_child(vbox)
	var head := HBoxContainer.new()
	vbox.add_child(head)
	head.add_child(UITheme.make_label("REGISTRO DE COMBATE", 14, UITheme.COLOR_CYAN, true))
	head.add_child(UITheme.make_hspacer())
	var close_btn := Button.new()
	close_btn.text = "CERRAR"
	close_btn.custom_minimum_size = Vector2(80, 48)
	close_btn.focus_mode = Control.FOCUS_NONE
	UITheme.style_button(close_btn, "secondary")
	close_btn.add_theme_font_size_override("font_size", UITheme.scale_font_size(12))
	close_btn.pressed.connect(_toggle_log)
	head.add_child(close_btn)
	log_label = RichTextLabel.new()
	log_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_label.bbcode_enabled = false
	log_label.scroll_following = true
	log_label.add_theme_font_override("normal_font", UITheme.font_regular())
	log_label.add_theme_font_size_override("normal_font_size", UITheme.scale_font_size(14))
	log_label.add_theme_color_override("default_color", Color(0.82, 0.89, 1.0, 0.92))
	vbox.add_child(log_label)


func _toggle_log() -> void:
	log_panel.visible = not log_panel.visible
	if log_panel.visible:
		_render_log()


# ---------------------------------------------------------------------------
# Match setup
# ---------------------------------------------------------------------------

func _start_new_game() -> void:
	_ai_run_token += 1
	_busy = false
	_end_banner_shown = false
	_turn_announced = false
	selected_hand_index = -1
	selected_attacker_index = -1
	_overlay = null
	_clear_restart_confirm()
	if banner_layer != null:
		for c in banner_layer.get_children():
			if c == _choice_panel:
				continue # Reused decision panel: built once, never freed between matches.
			banner_layer.remove_child(c)
			c.queue_free()
		if _choice_panel != null and is_instance_valid(_choice_panel):
			_choice_panel.visible = false
	if log_panel != null:
		log_panel.hide()

	db = CardDatabaseScript.new()
	var load_res: Dictionary = db.load_from_file("res://data/cards/core_set.json")
	if not bool(load_res.get("ok", false)):
		status_text = "Error cargando cartas: %s" % str(load_res.get("errors", []))
		_update_ui()
		return

	ai = AIControllerScript.new()
	engine = CombatEngineScript.new()

	var p0_deck := _load_player_deck()
	var p1_deck := _load_ai_deck(p0_deck)
	if p0_deck.size() != 30 or p1_deck.size() != 30:
		status_text = "No se pudieron construir mazos válidos."
		_update_ui()
		return

	_player_faction = _deck_faction(p0_deck, "UNE")
	_enemy_faction = _deck_faction(p1_deck, "XENOS")
	if not COMMANDERS.has(_player_faction):
		_player_faction = "NEUTRAL"
	if not COMMANDERS.has(_enemy_faction):
		_enemy_faction = "NEUTRAL"
	_apply_battlefield_identity()

	var seed := int(Time.get_unix_time_from_system()) % 1000000
	match_id = "match_%d_%d" % [seed, randi() % 100000]
	reward_granted = false
	var res: Dictionary = engine.setup_game(p0_deck, p1_deck, seed, 0)
	log_lines.clear()
	if res.get("ok", false):
		status_text = "Partida iniciada. Tu turno."
		_log("Partida iniciada (seed %d)." % seed)
		_log("Dificultad IA: %s" % ai_difficulty)
	else:
		status_text = "Error al iniciar: %s" % str(res)
	var should_animate_opening := bool(res.get("ok", false)) and _fx_enabled() and not UIFx.reduced_motion
	_pending_opening_deal = should_animate_opening
	_update_ui()
	if should_animate_opening:
		call_deferred("_play_opening_deal")


## Pushes the current faction pairing into the decorative battlefield layers.
func _apply_battlefield_identity() -> void:
	if _board_backdrop != null and is_instance_valid(_board_backdrop):
		_board_backdrop.configure(_player_faction, _enemy_faction)
	if _player_deploy_field != null and is_instance_valid(_player_deploy_field):
		_player_deploy_field.configure(_player_faction, true)
	if _enemy_deploy_field != null and is_instance_valid(_enemy_deploy_field):
		_enemy_deploy_field.configure(_enemy_faction, false)
	if player_commander_panel != null and is_instance_valid(player_commander_panel) and player_commander_panel.has_method("configure"):
		player_commander_panel.configure(_player_faction, true)
	if enemy_commander_panel != null and is_instance_valid(enemy_commander_panel) and enemy_commander_panel.has_method("configure"):
		enemy_commander_panel.configure(_enemy_faction, false)
	if _player_hull != null and is_instance_valid(_player_hull) and _player_hull != player_commander_panel and _player_hull.has_method("configure"):
		_player_hull.configure(_player_faction, true)
	if _enemy_hull != null and is_instance_valid(_enemy_hull) and _enemy_hull != enemy_commander_panel and _enemy_hull.has_method("configure"):
		_enemy_hull.configure(_enemy_faction, false)
	_apply_decor_motion()


## Ambient motion follows the same settings as the rest of the visual effects.
func _apply_decor_motion() -> void:
	var motion := _fx_enabled() and not UIFx.reduced_motion
	if _board_backdrop != null and is_instance_valid(_board_backdrop):
		_board_backdrop.set_motion_enabled(motion)
	if _player_deploy_field != null and is_instance_valid(_player_deploy_field):
		_player_deploy_field.set_motion_enabled(motion)
	if _enemy_deploy_field != null and is_instance_valid(_enemy_deploy_field):
		_enemy_deploy_field.set_motion_enabled(motion)


func _load_player_deck() -> Array:
	var decks = DeckSystemScript.new()
	decks.load_state()
	var deck_def: Dictionary = decks.get_selected_deck()
	if deck_def.is_empty() and decks.list_decks().size() > 0:
		deck_def = decks.list_decks()[0]
	var raw: Array = []
	if not deck_def.is_empty():
		raw = decks.build_runtime_deck(deck_def, db)
	if raw.size() != 30:
		raw = _build_fallback_deck("UNE")
	return raw


func _load_ai_deck(player_deck: Array) -> Array:
	var player_faction := _deck_faction(player_deck, "UNE")
	var ai_faction := "XENOS"
	if player_faction == "XENOS":
		ai_faction = "UNE"
	elif player_faction == "NEXUS":
		ai_faction = "UNE"
	return _build_fallback_deck(ai_faction)


## Dominant non-neutral faction in a runtime deck. Presentation only: the
## commander portrait, card frame accents and deploy pads use it, while the
## engine keeps its own card-level faction data untouched.
func _deck_faction(deck: Array, fallback: String = "NEUTRAL") -> String:
	var counts := {}
	for card_any in deck:
		if typeof(card_any) != TYPE_DICTIONARY:
			continue
		var card: Dictionary = card_any
		var f := str(card.get("faction", "")).to_upper()
		if f == "" or f == "NEUTRAL":
			continue
		counts[f] = int(counts.get(f, 0)) + 1
	var best := fallback
	var best_count := 0
	for f in counts.keys():
		var c := int(counts[f])
		if c > best_count:
			best = str(f)
			best_count = c
	return best


func _build_fallback_deck(faction: String) -> Array:
	var pool: Array = []
	for c in db.get_all_cards():
		var cf := str((c as Dictionary).get("faction", ""))
		if cf == faction or cf == "NEUTRAL":
			pool.append(c)
	pool.sort_custom(func(a, b): return str((a as Dictionary).get("id", "")) < str((b as Dictionary).get("id", "")))
	var out: Array = []
	if pool.is_empty():
		return out
	for i in range(30):
		out.append((pool[i % pool.size()] as Dictionary).duplicate(true))
	return out


# ---------------------------------------------------------------------------
# State rendering
# ---------------------------------------------------------------------------

func _update_ui() -> void:
	if engine == null:
		if turn_label:
			turn_label.text = "SIN PARTIDA"
		if status_label:
			status_label.text = status_text
		return
	_sync_pending_choice_ui()
	_consume_private_reveals_for_player()

	var p0 = engine.state.players[0]
	var p1 = engine.state.players[1]

	turn_label.text = "TURNO %d" % engine.state.turn_number
	var player_turn: bool = engine.state.current_player_index == 0
	turn_sub_label.text = "TU TURNO" if player_turn else "TURNO ENEMIGO"
	turn_sub_label.add_theme_color_override("font_color", UITheme.COLOR_CYAN if player_turn else UITheme.COLOR_RED)
	turn_state_label.text = "TU TURNO" if player_turn else "TURNO ENEMIGO"
	turn_state_label.add_theme_color_override("font_color", UITheme.COLOR_CYAN if player_turn else UITheme.COLOR_RED)

	_update_commander(true, p0)
	_update_commander(false, p1)
	if player_commander_panel != null and player_commander_panel.has_method("set_turn_active"):
		player_commander_panel.call("set_turn_active", player_turn)
	if enemy_commander_panel != null and enemy_commander_panel.has_method("set_turn_active"):
		enemy_commander_panel.call("set_turn_active", not player_turn)

	# Always clickable during an active match; the handler validates timing.
	end_turn_btn.disabled = engine.state.is_ended()
	energy_value_label.text = "%d/%d" % [p0.energy, p0.max_energy]
	draw_pile_count.text = str(p0.deck.size())
	min_cost_label.text = "MÍN %d" % _min_hand_cost(p0)

	status_label.text = status_text
	_render_hand()
	_render_boards()
	_render_log()

	if engine.state.is_ended():
		var winner := int(engine.state.winner_index)
		if winner == 0:
			status_text = "Victoria. Has derrotado al comandante enemigo."
			status_label.text = status_text
			_show_end_banner(true)
		else:
			status_text = "Derrota. Tu comandante ha caído."
			status_label.text = status_text
			_show_end_banner(false)
		target_hint_label.text = "Partida finalizada."
		_grant_match_rewards_if_needed(winner)
		end_turn_btn.disabled = true
	else:
		_update_target_hint()


func _update_commander(is_player: bool, p) -> void:
	var panel = player_commander_panel if is_player else enemy_commander_panel
	var faction := _player_faction if is_player else _enemy_faction
	var commander: Dictionary = COMMANDERS.get(faction, COMMANDERS["NEUTRAL"])
	if panel != null and is_instance_valid(panel) and panel.has_method("update_state"):
		panel.configure(faction, is_player)
		panel.update_state(p, commander)
		return
	# Fallback (should not happen): keep minimal labels updated.
	var name_label := player_commander_name if is_player else enemy_commander_name
	var tag := player_commander_tag if is_player else enemy_commander_tag
	if name_label != null:
		name_label.text = str(commander.get("name", "COMANDANTE"))
	if tag != null:
		tag.text = "%s // %s" % [UITheme.faction_name(faction), str(commander.get("tagline", ""))]


func _refresh_pips(box: HBoxContainer, energy: int, max_energy: int) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()
	var total := maxi(10, max_energy)
	for i in range(total):
		var pip := Panel.new()
		pip.custom_minimum_size = Vector2(9, 12)
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := UITheme.panel_style(
			UITheme.COLOR_CYAN if i < energy else Color(0.1, 0.16, 0.26, 0.9),
			UITheme.with_alpha(UITheme.COLOR_CYAN, 0.5 if i < energy else 0.16), 3, 1)
		pip.add_theme_stylebox_override("panel", sb)
		box.add_child(pip)


func _render_hand() -> void:
	_last_rendered_hand_scale = _hand_card_scale
	_clear_box(player_hand_box)
	_hand_views.clear()
	if engine == null:
		return
	var p0 = engine.state.players[0]
	var hide_for_opening_deal := _pending_opening_deal and _fx_enabled() and not UIFx.reduced_motion
	for i in range(p0.hand.size()):
		var card: Dictionary = p0.hand[i]
		var cv = CardViewScene.instantiate()
		cv.set_ui_scale(_hand_card_scale)
		cv.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		player_hand_box.add_child(cv)
		cv.set_card(card, i)
		var can_play := false
		var needs_target := false
		if engine.state.current_player_index == 0 and not engine.state.is_ended():
			var check: Dictionary = engine.validator.can_play_card(0, i, {}) if engine.validator != null else {"ok": false}
			can_play = bool(check.get("ok", false)) or str(check.get("reason", "")) == "target_required"
			needs_target = _card_needs_target(card)
		cv.set_playable(can_play)
		cv.set_selected(i == selected_hand_index)
		cv.set_owned(-1)
		cv.card_pressed.connect(_on_hand_card_pressed)
		cv.card_inspect_requested.connect(_open_card_view)
		if needs_target and can_play and i != selected_hand_index:
			cv.tooltip_text = "Requiere objetivo"
		# Opening deal: keep real hand cards hidden until the draw animation reveals them one by one.
		if hide_for_opening_deal:
			cv.modulate.a = 0.0
		_hand_views.append(cv)


func _render_boards() -> void:
	_clear_box(enemy_board_box)
	_clear_box(player_board_box)
	_enemy_views.clear()
	_player_views.clear()
	if engine == null:
		return

	var p1 = engine.state.players[1]
	enemy_board_empty.visible = p1.board.is_empty()
	for i in range(p1.board.size()):
		var uv = UnitViewScript.new()
		uv.set_unit(p1.board[i], i, false)
		uv.pressed.connect(_on_board_unit_pressed)
		uv.inspect_requested.connect(_open_card_view)
		enemy_board_box.add_child(uv)
		_enemy_views.append(uv)
	enemy_board_count.text = "%d / 5 PLATAFORMAS" % p1.board.size()

	var p0 = engine.state.players[0]
	player_board_empty.visible = p0.board.is_empty()
	for i in range(p0.board.size()):
		var uv2 = UnitViewScript.new()
		uv2.set_unit(p0.board[i], i, true)
		uv2.pressed.connect(_on_board_unit_pressed)
		uv2.inspect_requested.connect(_open_card_view)
		player_board_box.add_child(uv2)
		_player_views.append(uv2)
	player_board_count.text = "%d / 5 PLATAFORMAS" % p0.board.size()

	_layout_enemy_board()
	_layout_player_board()
	_apply_highlights()


func _layout_player_board() -> void:
	_layout_board_units(player_board_box, _player_views)


func _layout_enemy_board() -> void:
	_layout_board_units(enemy_board_box, _enemy_views)


func _layout_board_units(box: Control, views: Array) -> void:
	if box == null or not is_instance_valid(box):
		return
	var content := box.get_parent() as Control
	var scroll := content.get_parent() as ScrollContainer if content != null else null
	if scroll != null and content != null:
		var target_w := minf(maxf(scroll.size.x, 1.0),
			maxf(1.0, get_viewport_rect().size.x - 24.0))
		content.custom_minimum_size.x = target_w
		content.size = Vector2(target_w, scroll.size.y)
		box.size = content.size
	var w := box.size.x
	var h := box.size.y
	if w <= 1.0 or h <= 1.0:
		return
	var slot_w := w / float(DeployFieldScript.PAD_COUNT)
	for i in range(views.size()):
		var v = views[i]
		if v == null or not is_instance_valid(v):
			continue
		var uv := v as Control
		if uv.has_method("set_battlefield_size"):
			uv.call("set_battlefield_size", minf(160.0, slot_w - 12.0),
				minf(_battlefield_unit_height, maxf(90.0, h - 4.0)))
		var card_size := uv.get_combined_minimum_size()
		if card_size.x <= 0.0 or card_size.y <= 0.0:
			card_size = uv.custom_minimum_size
		uv.size = card_size
		var cx := slot_w * (float(i) + 0.5)
		uv.position = Vector2(cx - card_size.x * 0.5, (h - card_size.y) * 0.5)


func _apply_highlights() -> void:
	var player_pad_targets: Array[int] = []
	var enemy_pad_targets: Array[int] = []
	for v in _player_views:
		if is_instance_valid(v):
			v.set_selected(v.board_index == selected_attacker_index)
			v.set_targetable(false)
	for v in _enemy_views:
		if is_instance_valid(v):
			v.set_selected(false)
			v.set_targetable(false)

	_set_commander_targetable(true, false)
	_set_commander_targetable(false, false)

	if engine == null or engine.state.is_ended():
		_sync_deploy_field_states(player_pad_targets, enemy_pad_targets)
		return

	if selected_attacker_index >= 0:
		player_pad_targets.append(selected_attacker_index)
		for v in _enemy_views:
			if is_instance_valid(v):
				v.set_targetable(true)
				enemy_pad_targets.append(v.board_index)
		_set_commander_targetable(false, true)
		_sync_deploy_field_states(player_pad_targets, enemy_pad_targets)
		return

	if selected_hand_index < 0 or selected_hand_index >= engine.state.players[0].hand.size():
		_sync_deploy_field_states(player_pad_targets, enemy_pad_targets)
		return
	var card: Dictionary = engine.state.players[0].hand[selected_hand_index]
	var spec := _selected_target_spec(card)
	match spec:
		"enemy_unit_or_commander", "enemy_unit":
			for v in _enemy_views:
				if is_instance_valid(v):
					v.set_targetable(true)
					enemy_pad_targets.append(v.board_index)
			if spec == "enemy_unit_or_commander":
				_set_commander_targetable(false, true)
		"enemy_commander":
			_set_commander_targetable(false, true)
		"friendly_unit", "friendly_unit_or_commander":
			for v in _player_views:
				if is_instance_valid(v):
					v.set_targetable(true)
					player_pad_targets.append(v.board_index)
			if spec == "friendly_unit_or_commander":
				_set_commander_targetable(true, true)
		"friendly_commander":
			_set_commander_targetable(true, true)
	_sync_deploy_field_states(player_pad_targets, enemy_pad_targets)


func _sync_deploy_field_states(player_targets: Array[int], enemy_targets: Array[int]) -> void:
	if _player_deploy_field != null and is_instance_valid(_player_deploy_field):
		_player_deploy_field.set_slot_states(engine.state.players[0].board.size() if engine != null else 0,
			selected_attacker_index, player_targets)
	if _enemy_deploy_field != null and is_instance_valid(_enemy_deploy_field):
		_enemy_deploy_field.set_slot_states(engine.state.players[1].board.size() if engine != null else 0,
			-1, enemy_targets)


func _set_commander_targetable(is_player: bool, targetable: bool) -> void:
	var panel := player_commander_panel if is_player else enemy_commander_panel
	if panel == null:
		return
	if is_player:
		_player_cmd_targetable = targetable
	else:
		_enemy_cmd_targetable = targetable
	if panel.has_method("set_targetable"):
		panel.call("set_targetable", targetable)
	# Legacy fallback for old hull/style nodes.
	var style := _player_cmd_style if is_player else _enemy_cmd_style
	var hull := _player_hull if is_player else _enemy_hull
	var faction := _player_faction if is_player else _enemy_faction
	if style != null:
		style.border_color = UITheme.COLOR_RED if targetable else UITheme.with_alpha(UITheme.faction_color(faction), 0.65)
		style.set_border_width_all(3 if targetable else 1)
	if hull != null and is_instance_valid(hull) and hull != panel and hull.has_method("set_targetable"):
		hull.call("set_targetable", targetable)


func _update_target_hint() -> void:
	if selected_attacker_index >= 0:
		var attacker: Dictionary = engine.state.players[0].board[selected_attacker_index]
		target_hint_label.text = "%s lista para atacar · elige una unidad enemiga o su comandante" % str(attacker.get("name", "Unidad"))
	elif selected_hand_index >= 0 and selected_hand_index < engine.state.players[0].hand.size():
		var card: Dictionary = engine.state.players[0].hand[selected_hand_index]
		if _card_needs_target(card):
			target_hint_label.text = "%s · elige un objetivo resaltado" % str(card.get("name", "Carta"))
		else:
			target_hint_label.text = "%s seleccionada" % str(card.get("name", "Carta"))
	elif engine.state.current_player_index == 0:
		target_hint_label.text = "Toca una carta o unidad · mantén pulsada para ampliar"
	else:
		target_hint_label.text = "La IA está resolviendo su turno."


func _render_log() -> void:
	if log_label == null:
		return
	log_label.clear()
	var start := maxi(0, log_lines.size() - 40)
	for i in range(start, log_lines.size()):
		log_label.append_text(str(log_lines[i]) + "\n")


func _log(msg: String) -> void:
	log_lines.append(msg)
	if log_lines.size() > 120:
		log_lines = log_lines.slice(log_lines.size() - 120, log_lines.size())
	if log_label != null and log_panel != null and log_panel.visible:
		_render_log()


func _min_hand_cost(p) -> int:
	var best := 99
	for card in p.hand:
		best = mini(best, int((card as Dictionary).get("cost", 0)))
	return 0 if best == 99 else best


func _clear_box(box: Node) -> void:
	if box == null:
		return
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()


# ---------------------------------------------------------------------------
# Player input
# ---------------------------------------------------------------------------

func _on_hand_card_pressed(index: int) -> void:
	if _busy or _opening_deal_active or engine == null or engine.state.is_ended() or engine.state.current_player_index != 0:
		return
	if not engine.state.pending_choice.is_empty():
		status_text = "Resuelve la decisión pendiente antes de jugar cartas."
		_update_ui()
		return
	if index < 0 or index >= engine.state.players[0].hand.size():
		return
	var card: Dictionary = engine.state.players[0].hand[index]
	if selected_hand_index == index:
		selected_hand_index = -1
		status_text = "Selección cancelada."
		_update_ui()
		return

	selected_hand_index = index
	selected_attacker_index = -1
	SfxScript.play(self, "select", -12.0)
	status_text = "Carta seleccionada: %s" % str(card.get("name", ""))
	var ctype := str(card.get("type", ""))
	if ctype == "technology" and not _card_needs_target(card):
		_update_ui()
		_play_card_async(index, {})
		return
	if ctype == "unit":
		# Units without targets can be deployed directly; targeted units wait for a target.
		if not _card_needs_target(card):
			_update_ui()
			_play_card_async(index, {})
			return
	_update_ui()


func _on_board_unit_pressed(board_index: int, is_player_side: bool) -> void:
	if _busy or _opening_deal_active or engine == null or engine.state.is_ended() or engine.state.current_player_index != 0:
		return
	if not engine.state.pending_choice.is_empty():
		status_text = "Resuelve la decisión pendiente antes de atacar."
		_update_ui()
		return

	if is_player_side:
		if selected_hand_index >= 0:
			var card: Dictionary = engine.state.players[0].hand[selected_hand_index]
			if _card_needs_target(card) and _selected_target_spec(card).begins_with("friendly"):
				_play_card_async(selected_hand_index, {"type": "unit", "player_index": 0, "board_index": board_index})
				return
		var unit: Dictionary = engine.state.players[0].board[board_index]
		if selected_attacker_index == board_index:
			selected_attacker_index = -1
			status_text = "Ataque cancelado."
			_update_ui()
			return
		if not bool(unit.get("can_attack", false)):
			status_text = "%s no puede atacar este turno." % str(unit.get("name", "Unidad"))
			_update_ui()
			return
		selected_attacker_index = board_index
		selected_hand_index = -1
		SfxScript.play(self, "select", -12.0)
		status_text = "Atacante seleccionado: %s" % str(unit.get("name", "unidad"))
		_update_ui()
		return

	# Enemy side
	if selected_hand_index >= 0:
		var card2: Dictionary = engine.state.players[0].hand[selected_hand_index]
		if _card_needs_target(card2) and _selected_target_spec(card2).begins_with("enemy"):
			_play_card_async(selected_hand_index, {"type": "unit", "player_index": 1, "board_index": board_index})
			return
	if selected_attacker_index >= 0:
		_attack_async(selected_attacker_index, {"type": "unit", "player_index": 1, "board_index": board_index})
		return
	status_text = "Selecciona una unidad atacante o una carta con objetivo."
	_update_ui()


func _on_commander_gui_input(event: InputEvent, is_player_side: bool) -> void:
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
	var active_pointer := _player_commander_pointer if is_player_side else _enemy_commander_pointer
	var pointer_from_touch := _player_commander_pointer_from_touch if is_player_side else _enemy_commander_pointer_from_touch
	var release_ms := _player_touch_release_ms if is_player_side else _enemy_touch_release_ms
	# Ignore mouse events synthesized from an active touch pointer.
	if event is InputEventMouseButton:
		var since_touch := Time.get_ticks_msec() - release_ms
		if pointer_from_touch or since_touch < TOUCH_MOUSE_SUPPRESS_MS:
			return
	if pressed:
		if active_pointer >= 0 and active_pointer != pointer_id:
			return
		if is_player_side:
			_player_commander_pointer = pointer_id
			_player_commander_pointer_from_touch = from_touch
		else:
			_enemy_commander_pointer = pointer_id
			_enemy_commander_pointer_from_touch = from_touch
	elif active_pointer == pointer_id:
		if is_player_side:
			_player_commander_pointer = -1
			_player_commander_pointer_from_touch = false
			if from_touch:
				_player_touch_release_ms = Time.get_ticks_msec()
		else:
			_enemy_commander_pointer = -1
			_enemy_commander_pointer_from_touch = false
			if from_touch:
				_enemy_touch_release_ms = Time.get_ticks_msec()
	if not pressed:
		return
	if _busy or _opening_deal_active or engine == null or engine.state.is_ended() or engine.state.current_player_index != 0:
		return

	if selected_hand_index >= 0:
		var card: Dictionary = engine.state.players[0].hand[selected_hand_index]
		var spec := _selected_target_spec(card)
		if is_player_side and spec.begins_with("friendly") and spec.contains("commander"):
			_play_card_async(selected_hand_index, {"type": "commander", "player_index": 0})
			return
		if not is_player_side and (spec == "enemy_commander" or spec == "enemy_unit_or_commander"):
			_play_card_async(selected_hand_index, {"type": "commander", "player_index": 1})
			return

	if not is_player_side and selected_attacker_index >= 0:
		_attack_async(selected_attacker_index, {"type": "commander", "player_index": 1})
		return
	status_text = "Selecciona una unidad atacante o una carta con objetivo."
	_update_ui()


func _on_end_turn() -> void:
	if engine == null or engine.state.is_ended():
		return
	if engine.state.current_player_index != 0:
		status_text = "No es tu turno."
		_update_ui()
		return
	if _busy or _opening_deal_active:
		status_text = "Espera a que termine la acción actual."
		_update_ui()
		return
	var before_refs: Array = _snapshot_hand_refs(0)
	var log_before: int = engine.state.event_log.size()
	var res: Dictionary = engine.end_turn(0)
	if res.get("ok", false):
		_log("Terminas tu turno.")
		SfxScript.play(self, "end_turn", -8.0)
		selected_hand_index = -1
		selected_attacker_index = -1
		status_text = "Turno del enemigo..."
		_update_ui()
		if _fx_enabled():
			_announce_turn("TURNO ENEMIGO", UITheme.COLOR_RED, "La IA eval?a sus opciones")
		_maybe_run_ai()
	else:
		status_text = "No se pudo terminar turno: %s" % str(res.get("reason", ""))
		_update_ui()

func _on_difficulty_selected(idx: int) -> void:
	match idx:
		0:
			ai_difficulty = "easy"
		1:
			ai_difficulty = "normal"
		2:
			ai_difficulty = "hard"
	_log("Dificultad IA: %s" % ai_difficulty)
	status_text = "Dificultad de IA: %s" % ["Fácil", "Normal", "Difícil"][idx]
	_update_ui()


func _on_fx_toggled(pressed: bool) -> void:
	visual_fx_enabled = pressed
	fx_btn.text = "FX"
	if _settings != null:
		_settings.set_value("visual_fx", pressed)
	_apply_decor_motion()
	status_text = "Efectos visuales activados." if pressed else "Efectos visuales desactivados."
	_update_ui()


func _open_settings() -> void:
	if _overlay != null and is_instance_valid(_overlay):
		return
	_overlay = UIOverlay.open_settings(self, _settings, _on_settings_changed)


func _on_settings_changed() -> void:
	visual_fx_enabled = _settings.visual_fx_enabled()
	fx_btn.set_pressed_no_signal(visual_fx_enabled)
	_apply_decor_motion()


func _open_card_view(card: Dictionary) -> void:
	if _overlay != null and is_instance_valid(_overlay):
		return
	if card.is_empty():
		return
	var owned := -1
	_overlay = UIOverlay.open_card(self, card, 1.55, owned)


func _on_back() -> void:
	if UIFx.reduced_motion:
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
	else:
		UIFx.fade_to_scene(get_tree(), "res://scenes/main_menu.tscn")


## Restarting mid-match discards the current duel, so it asks first. The
## confirmation covers the board and blocks input until it is resolved.
func _confirm_restart_match() -> void:
	if _restart_confirm_layer != null and is_instance_valid(_restart_confirm_layer):
		return
	if engine != null and engine.state.is_ended():
		_start_new_game()
		return
	_restart_confirm_layer = Control.new()
	_restart_confirm_layer.name = "RestartConfirm"
	_restart_confirm_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_restart_confirm_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_restart_confirm_layer.z_index = 70
	add_child(_restart_confirm_layer)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.01, 0.02, 0.05, 0.74)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_restart_confirm_layer.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_restart_confirm_layer.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(460, 0)
	panel.add_theme_stylebox_override("panel", UITheme.panel_style(
		Color(0.03, 0.06, 0.11, 0.98), UITheme.COLOR_RED, 10, 2, 20))
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 26)
	margin.add_theme_constant_override("margin_right", 26)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 20)
	panel.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	margin.add_child(box)

	var title := UITheme.make_label("REINICIAR PARTIDA", 26, UITheme.COLOR_GOLD, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	var body := UITheme.make_label(
		"Se perderá el progreso de esta partida. ¿Quieres reiniciar?", 17, UITheme.COLOR_TEXT_DIM)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.custom_minimum_size = Vector2(0, 52)
	box.add_child(body)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)

	var cancel := Button.new()
	cancel.text = "CANCELAR"
	cancel.custom_minimum_size = Vector2(160, 52)
	cancel.focus_mode = Control.FOCUS_NONE
	UITheme.style_button(cancel, "secondary")
	cancel.pressed.connect(_clear_restart_confirm)
	row.add_child(cancel)

	var confirm := Button.new()
	confirm.text = "SÍ, REINICIAR"
	confirm.custom_minimum_size = Vector2(190, 52)
	confirm.focus_mode = Control.FOCUS_NONE
	UITheme.style_button(confirm, "danger")
	confirm.pressed.connect(_do_restart_match)
	row.add_child(confirm)

	if _fx_enabled() and not UIFx.reduced_motion:
		panel.modulate.a = 0.0
		var t := panel.create_tween()
		t.tween_property(panel, "modulate:a", 1.0, 0.12)


func _clear_restart_confirm() -> void:
	if _restart_confirm_layer != null and is_instance_valid(_restart_confirm_layer):
		_restart_confirm_layer.queue_free()
	_restart_confirm_layer = null


func _do_restart_match() -> void:
	_clear_restart_confirm()
	_start_new_game()


# ---------------------------------------------------------------------------
# Actions + effects
# ---------------------------------------------------------------------------

func _play_card_async(hand_index: int, target: Dictionary) -> void:
	if _busy or engine == null:
		return
	if hand_index < 0 or hand_index >= engine.state.players[0].hand.size():
		return
	_busy = true
	var card: Dictionary = engine.state.players[0].hand[hand_index].duplicate(true)
	# Remember where the card was before the UI rebuilds the hand, so the
	# deployment animation can travel from the real card position.
	var source_pos := Vector2.INF
	if hand_index < _hand_views.size():
		var hand_view = _hand_views[hand_index]
		if is_instance_valid(hand_view) and hand_view.is_inside_tree():
			source_pos = hand_view.get_global_rect().get_center()
	var before := _snapshot_instances()
	var hand_before: Array = _snapshot_hand_refs(0)
	var log_before: int = engine.state.event_log.size()
	var res: Dictionary = engine.play_card(0, hand_index, target)
	if not bool(res.get("ok", false)):
		status_text = "No se pudo jugar: %s" % _reason_text(str(res.get("reason", "")))
		_busy = false
		_update_ui()
		return

	selected_hand_index = -1
	selected_attacker_index = -1
	_log("Juegas %s." % str(card.get("name", "carta")))
	status_text = "%s desplegada." % str(card.get("name", "Carta"))
	# Technology cards cue from _technology_fx, which also covers AI plays.
	if str(card.get("type", "")) != "technology":
		SfxScript.play(self, "summon", -6.0)
	var events: Array = res.get("events", [])
	_play_event_cues(events)
	if str(card.get("type", "")) == "technology":
		await _technology_fx(card)
	elif _fx_enabled():
		UIFx.screen_flash(self, UITheme.faction_color(str(card.get("faction", "NEUTRAL"))), 0.16, 0.28)
	await _animate_events(events)
	await _animate_deaths(before)
	_update_ui()
	if bool(res.get("ok", false)) and str(card.get("type", "")) == "unit":
		var new_id := int((res.get("unit", {}) as Dictionary).get("instance_id", -1))
		await _animate_summon(new_id, source_pos)
	# Animate real draws caused by card effects (e.g. draw technologies/units).
	await _animate_player_draws_from_log(log_before, hand_before)
	_busy = false
	if engine.state.is_ended():
		_update_ui()
	else:
		_maybe_run_ai()


func _attack_async(attacker_index: int, target: Dictionary) -> void:
	if _busy or engine == null:
		return
	_busy = true
	var attacker: Dictionary = engine.state.players[0].board[attacker_index].duplicate(true)
	var before := _snapshot_instances()
	var res: Dictionary = engine.attack(0, attacker_index, target)
	if not bool(res.get("ok", false)):
		status_text = "Ataque inválido: %s" % _reason_text(str(res.get("reason", "")))
		_busy = false
		_update_ui()
		return
	selected_attacker_index = -1
	var target_name := "el comandante enemigo"
	if str(target.get("type", "")) == "unit":
		var t_idx := int(target.get("board_index", -1))
		if t_idx >= 0 and t_idx < engine.state.players[1].board.size():
			target_name = str(engine.state.players[1].board[t_idx].get("name", "unidad"))
	_log("%s ataca a %s." % [str(attacker.get("name", "Unidad")), target_name])
	status_text = "Ataque resuelto."
	SfxScript.play(self, "attack", -4.0)
	_play_event_cues(res.get("events", []))
	await _animate_attack(attacker_index, target, res, true)
	await _animate_deaths(before)
	_update_ui()
	_busy = false
	if engine.state.is_ended():
		_update_ui()
	else:
		_maybe_run_ai()


func _maybe_run_ai() -> void:
	if engine == null or not ai_enabled or engine.state.is_ended():
		return
	if engine.state.current_player_index != 1:
		_busy = false
		return
	var token := _ai_run_token
	_busy = true
	await get_tree().create_timer(0.30).timeout
	if token != _ai_run_token:
		return
	await _run_ai_turn(token)
	if token != _ai_run_token:
		return
	_busy = false
	_update_ui()
	if not engine.state.is_ended() and engine.state.current_player_index == 0:
		status_text = "Tu turno. Selecciona una acción."
		_update_ui()
		if _fx_enabled():
			_announce_turn("TU TURNO", UITheme.COLOR_CYAN, "Turno %d" % engine.state.turn_number)


func _run_ai_turn(token: int) -> void:
	var safety := 40
	while not engine.state.is_ended() and engine.state.current_player_index == 1 and safety > 0:
		if token != _ai_run_token:
			return
		safety -= 1
		# Resolve pending choices/reveals deterministically for AI (no private info leak).
		if not engine.state.pending_choice.is_empty() and int(engine.state.pending_choice.get("player_index", -1)) == 1:
			var rc: Dictionary = engine.resolve_pending_choice_for_ai()
			_log("IA resuelve una decisión de juego." if rc.get("ok", false) else "IA no pudo resolver una decisión.")
			_update_ui()
			await get_tree().create_timer(0.10).timeout
			continue
		if not engine.state.pending_reveals.is_empty():
			engine.consume_pending_reveals_for_player(1)
		var action: Dictionary = ai.choose_action(engine, 1, ai_difficulty)
		var t := str(action.get("type", "end_turn"))
		if t == "resolve_choice":
			engine.resolve_pending_choice_for_ai()
			_update_ui()
			await get_tree().create_timer(0.10).timeout
			continue
		if t == "play_card":
			var hand_idx := int(action.get("hand_index", -1))
			if hand_idx < 0 or hand_idx >= engine.state.players[1].hand.size():
				engine.end_turn(1)
				break
			var card: Dictionary = engine.state.players[1].hand[hand_idx].duplicate(true)
			var before := _snapshot_instances()
			var r: Dictionary = engine.play_card(1, hand_idx, action.get("target", {}))
			if r.get("ok", false):
				_log("IA juega %s." % str(card.get("name", "carta")))
				status_text = "La IA juega %s." % str(card.get("name", "carta"))
				if str(card.get("type", "")) != "technology":
					SfxScript.play(self, "summon", -8.0)
				_play_event_cues(r.get("events", []))
				if str(card.get("type", "")) == "technology":
					await _technology_fx(card, false)
					if token != _ai_run_token:
						return
				await _animate_events(r.get("events", []), false)
				if token != _ai_run_token:
					return
				await _animate_deaths(before)
				if token != _ai_run_token:
					return
				_update_ui()
				if str(card.get("type", "")) == "unit":
					var new_id := int((r.get("unit", {}) as Dictionary).get("instance_id", -1))
					var reserve_pos := Vector2.INF
					if enemy_commander_panel != null and is_instance_valid(enemy_commander_panel):
						reserve_pos = enemy_commander_panel.get_global_rect().get_center()
					await _animate_summon(new_id, reserve_pos, 0.22)
					if token != _ai_run_token:
						return
				await get_tree().create_timer(0.22).timeout
			else:
				engine.end_turn(1)
				_log("IA termina turno.")
				break
		elif t == "attack":
			var att_idx := int(action.get("attacker_board_index", -1))
			var target: Dictionary = action.get("target", {})
			var before2 := _snapshot_instances()
			var r2: Dictionary = engine.attack(1, att_idx, target)
			if r2.get("ok", false):
				_log("IA ataca.")
				status_text = "La IA ataca."
				SfxScript.play(self, "attack", -8.0)
				_play_event_cues(r2.get("events", []))
				await _animate_attack(att_idx, target, r2, false)
				if token != _ai_run_token:
					return
				await _animate_deaths(before2)
				if token != _ai_run_token:
					return
				_update_ui()
				await get_tree().create_timer(0.22).timeout
			else:
				engine.end_turn(1)
				_log("IA termina turno.")
				break
		else:
			engine.end_turn(1)
			break
	if token != _ai_run_token:
		return
	var before_refs: Array = _snapshot_hand_refs(0)
	var log_before: int = engine.state.event_log.size()
	if not engine.state.is_ended() and engine.state.current_player_index == 1:
		engine.end_turn(1)
	_log("La IA termina su turno.")
	if token != _ai_run_token:
		return
	# Animate only real player draws caused by turn start (no burn/fatigue fakes).
	await _animate_player_draws_from_log(log_before, before_refs)
	if token != _ai_run_token:
		return
	_update_ui()


func _snapshot_instances() -> Dictionary:
	var snap := {}
	for v in _player_views:
		if is_instance_valid(v):
			snap[int(v.card_data.get("instance_id", -1))] = v
	for v in _enemy_views:
		if is_instance_valid(v):
			snap[int(v.card_data.get("instance_id", -1))] = v
	return snap


func _live_instance_ids() -> Dictionary:
	var live := {}
	if engine == null:
		return live
	for pi in [0, 1]:
		for unit in engine.state.players[pi].board:
			live[int((unit as Dictionary).get("instance_id", -1))] = true
	return live


func _animate_deaths(before: Dictionary) -> void:
	if before.is_empty():
		return
	var live := _live_instance_ids()
	var died := false
	for id in before.keys():
		if live.has(id):
			continue
		var v = before[id]
		if not is_instance_valid(v):
			continue
		if not died:
			SfxScript.play(self, "destroy", -6.0)
		died = true
		if _fx_enabled():
			_death_fx(v)
	if died and _fx_enabled():
		await get_tree().create_timer(0.26).timeout


func _death_fx(view: Control) -> void:
	var center := view.get_global_rect().get_center()
	UIFx.float_text(fx_layer, center, "DESTRUIDO", UITheme.COLOR_RED, 18, 46.0, 0.7)
	UIFx.burst(fx_layer, center, UITheme.COLOR_RED, 14, 150.0)
	UIFx.ring(fx_layer, center, UITheme.COLOR_RED, 62.0, 0.4)
	var t := view.create_tween()
	t.set_parallel(true)
	t.tween_property(view, "modulate:a", 0.0, 0.24)
	t.tween_property(view, "scale", Vector2(0.72, 0.72), 0.24)


func _find_unit_view(instance_id: int) -> Control:
	for v in _player_views:
		if is_instance_valid(v) and int(v.card_data.get("instance_id", -1)) == instance_id:
			return v
	for v in _enemy_views:
		if is_instance_valid(v) and int(v.card_data.get("instance_id", -1)) == instance_id:
			return v
	return null



func _snapshot_hand_refs(player_index: int) -> Array:
	var refs: Array = []
	if engine == null or player_index < 0 or player_index >= engine.state.players.size():
		return refs
	for c in engine.state.players[player_index].hand:
		refs.append(c)
	return refs


func _new_hand_cards_since(before_refs: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if engine == null:
		return out
	for c in engine.state.players[0].hand:
		var seen := false
		for b in before_refs:
			if b == c:
				seen = true
				break
		if not seen:
			out.append((c as Dictionary).duplicate(true))
	return out


func _collect_draw_feedback_events(log_start: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if engine == null:
		return out
	for i in range(maxi(0, log_start), engine.state.event_log.size()):
		var ev: Dictionary = engine.state.event_log[i]
		if int(ev.get("player_index", -1)) != 0:
			continue
		var t := str(ev.get("type", ""))
		if t == "card_drawn" or t == "card_burned" or t == "fatigue":
			out.append(ev.duplicate(true))
	return out


func _show_draw_notice(text: String, color: Color) -> void:
	if draw_pile_count == null or not is_instance_valid(draw_pile_count):
		return
	var center := draw_pile_count.get_global_rect().get_center()
	UIFx.float_text(fx_layer, center, text, color, 20, 52.0, 0.9)
	SfxScript.play(self, "draw", -10.0)


func _animate_opening_deal() -> void:
	if engine == null or not _fx_enabled():
		return
	var cards: Array[Dictionary] = []
	for c in engine.state.players[0].hand:
		cards.append((c as Dictionary).duplicate(true))
	if cards.is_empty():
		return
	await _animate_drawn_cards_to_hand(cards, true)


func _play_opening_deal() -> void:
	if not _pending_opening_deal or engine == null or engine.state.is_ended():
		_pending_opening_deal = false
		_opening_deal_active = false
		return
	# Wait a frame so hand layout is ready and hidden cards are in place.
	await get_tree().process_frame
	if not is_inside_tree() or engine == null or not _pending_opening_deal:
		_pending_opening_deal = false
		_opening_deal_active = false
		return
	_opening_deal_active = true
	# Clear pending before animating so incidental UI refreshes do not hide cards again.
	_pending_opening_deal = false
	await _animate_opening_deal()
	_opening_deal_active = false
	if is_inside_tree() and engine != null and not engine.state.is_ended():
		_update_ui()


func _animate_drawn_cards_to_hand(cards: Array[Dictionary], is_opening: bool = false) -> void:
	# Cards are already in engine state and rendered in hand; animate ghosts from deck
	# to their hand positions and hide the real hand cards until reveal.
	if cards.is_empty() or not _fx_enabled() or UIFx.reduced_motion:
		return
	if draw_pile_count == null or not is_instance_valid(draw_pile_count):
		return
	if not is_inside_tree() or fx_layer == null or not is_instance_valid(fx_layer):
		return
	var source := draw_pile_count.get_global_rect().get_center()
	var used: Dictionary = {}
	for i in range(cards.size()):
		if not is_inside_tree() or engine == null:
			return
		var card: Dictionary = cards[i]
		var target_view: Control = _find_unrevealed_hand_view_for(card, used)
		if target_view == null or not is_instance_valid(target_view):
			continue
		used[target_view.get_instance_id()] = true
		var target_center := target_view.get_global_rect().get_center()
		target_view.modulate.a = 0.0
		var ghost = CardViewScene.instantiate()
		fx_layer.add_child(ghost)
		ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ghost.set_ui_scale(_hand_card_scale)
		ghost.set_card(card)
		ghost.reset_size()
		ghost.pivot_offset = ghost.size * 0.5
		ghost.z_index = 45
		var layer_pos := fx_layer.global_position
		ghost.position = source - layer_pos - ghost.size * 0.5
		ghost.scale = Vector2(0.28, 0.28)
		ghost.modulate.a = 0.0
		ghost.rotation_degrees = -10.0 + float(i % 3) * 4.0
		SfxScript.play(self, "draw", -10.0)
		UIFx.ring(fx_layer, source, UITheme.COLOR_GOLD, 42.0, 0.28)
		UIFx.burst(fx_layer, source, UITheme.COLOR_CYAN, 8, 90.0)
		var dest: Vector2 = target_center - layer_pos - ghost.size * 0.5
		var travel := 0.28
		var tw := ghost.create_tween()
		tw.set_parallel(true)
		tw.tween_property(ghost, "modulate:a", 1.0, 0.08)
		tw.tween_property(ghost, "position", dest, travel).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(ghost, "scale", Vector2(1.0, 1.0), travel).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(ghost, "rotation_degrees", 0.0, travel).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		await tw.finished
		if not is_instance_valid(self):
			if is_instance_valid(ghost):
				ghost.queue_free()
			return
		if is_instance_valid(target_view):
			target_view.modulate.a = 1.0
			UIFx.pulse(target_view, 1.04, 0.16)
			if fx_layer != null and is_instance_valid(fx_layer) and target_view.is_inside_tree():
				UIFx.ring(fx_layer, target_view.get_global_rect().get_center(), UITheme.COLOR_CYAN, 52.0, 0.28)
		if is_instance_valid(ghost):
			ghost.queue_free()
		if is_opening:
			await get_tree().create_timer(0.06).timeout
		else:
			await get_tree().create_timer(0.04).timeout


func _find_unrevealed_hand_view_for(card: Dictionary, used: Dictionary) -> Control:
	var wanted_id := str(card.get("id", ""))
	for v in _hand_views:
		if v == null or not is_instance_valid(v):
			continue
		if used.has(v.get_instance_id()):
			continue
		if str(v.card_data.get("id", "")) == wanted_id:
			return v
	# Fallback: first unused.
	for v in _hand_views:
		if v == null or not is_instance_valid(v):
			continue
		if not used.has(v.get_instance_id()):
			return v
	return null


func _animate_player_draws_from_log(log_start: int, before_refs: Array) -> void:
	if engine == null:
		return
	var feedback := _collect_draw_feedback_events(log_start)
	var new_cards := _new_hand_cards_since(before_refs)
	# Show non-hand-entry feedback (burn/fatigue) even if no cards entered.
	for ev in feedback:
		var t := str(ev.get("type", ""))
		if t == "card_burned":
			_show_draw_notice("MANO LLENA: carta quemada", UITheme.COLOR_GOLD)
		elif t == "fatigue":
			_show_draw_notice("FATIGA: mazo vac?o", UITheme.COLOR_RED)
	if new_cards.is_empty():
		return
	# Re-render hand so views exist for the new cards, then animate only the new ones.
	_update_ui()
	await _animate_drawn_cards_to_hand(new_cards, false)


## Deployment animation. When the source position is known, a full card travels
## from the hand (or the enemy reserve) to the slot, fades into the unit and
## settles with a ring and label. The engine has already resolved the play; this
## only reflects the new state.
func _animate_summon(instance_id: int, from_global: Vector2 = Vector2.INF,
		travel_time: float = 0.30) -> void:
	if not _fx_enabled() or instance_id < 0:
		return
	var found := _find_unit_view(instance_id)
	if found == null:
		return
	var center := found.get_global_rect().get_center()
	var base_scale := found.scale
	found.scale = base_scale * 0.82
	found.modulate.a = 0.0
	var traveling := from_global != Vector2.INF and not UIFx.reduced_motion
	if traveling:
		var ghost := _spawn_summon_ghost(found.card_data, from_global, center, travel_time)
		await get_tree().create_timer(travel_time).timeout
		if ghost != null and is_instance_valid(ghost):
			ghost.queue_free()
	if not is_instance_valid(found):
		return
	UIFx.ring(fx_layer, center, UITheme.COLOR_CYAN, 70.0, 0.45)
	UIFx.float_text(fx_layer, center, "DESPLEGADA", UITheme.COLOR_CYAN, 18, 50.0, 0.7)
	var t := found.create_tween()
	t.set_parallel(true)
	t.tween_property(found, "scale", base_scale, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(found, "modulate:a", 1.0, 0.18)


## Temporary card view that flies from `from_global` to `target_global` and
## frees itself. Lives in the FX layer, ignores input, and never touches the
## hand or board containers.
func _spawn_summon_ghost(card: Dictionary, from_global: Vector2, target_global: Vector2,
		travel_time: float) -> Control:
	if fx_layer == null or not is_instance_valid(fx_layer):
		return null
	var ghost = CardViewScene.instantiate()
	fx_layer.add_child(ghost)
	# CardView._ready() claims input; the travelling ghost must never do so.
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ghost.set_ui_scale(1.35)
	ghost.set_card(card)
	ghost.reset_size()
	ghost.pivot_offset = ghost.size * 0.5
	ghost.z_index = 45
	var layer_pos := fx_layer.global_position
	var start: Vector2 = from_global - layer_pos - ghost.size * 0.5
	var finish: Vector2 = target_global - layer_pos - ghost.size * 0.5
	ghost.position = start
	var t := ghost.create_tween()
	t.set_parallel(true)
	t.tween_property(ghost, "position", finish, travel_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	t.tween_property(ghost, "scale", Vector2(0.58, 0.58), travel_time).set_trans(Tween.TRANS_CUBIC)
	t.tween_property(ghost, "modulate:a", 0.0, travel_time * 0.35).set_delay(travel_time * 0.65)
	t.chain().tween_callback(ghost.queue_free)
	return ghost


func _animate_attack(attacker_index: int, target: Dictionary, res: Dictionary, actor_is_player: bool) -> void:
	if not _fx_enabled():
		return
	var actor_idx := 0 if actor_is_player else 1
	var views: Array = _player_views if actor_is_player else _enemy_views
	var attacker_view: Control = null
	if attacker_index >= 0 and attacker_index < views.size():
		attacker_view = views[attacker_index]
	var target_player := int(target.get("player_index", 1 - actor_idx))
	var target_view: Control = null
	var target_pos := Vector2.ZERO
	if str(target.get("type", "")) == "unit":
		var enemy_views: Array = _enemy_views if actor_is_player else _player_views
		var ti := int(target.get("board_index", -1))
		if ti >= 0 and ti < enemy_views.size():
			target_view = enemy_views[ti]
			target_pos = target_view.get_global_rect().get_center()
		else:
			return
	else:
		var cmd_panel: Control = enemy_commander_panel if actor_is_player else player_commander_panel
		target_pos = cmd_panel.get_global_rect().get_center()

	if _fx_enabled() and attacker_view != null:
		var origin := attacker_view.position
		var dx := clampf((target_pos.x - attacker_view.get_global_rect().get_center().x) * 0.18, -40.0, 40.0)
		var dy := -30.0 if actor_is_player else 30.0
		var lunge := attacker_view.create_tween()
		lunge.tween_property(attacker_view, "position", origin + Vector2(dx, dy), 0.10).set_trans(Tween.TRANS_QUAD)
		lunge.tween_property(attacker_view, "position", origin, 0.16).set_trans(Tween.TRANS_QUAD)

	if _fx_enabled() and target_view != null:
		UIFx.hit_jolt(target_view, 0.06)
		UIFx.flash(target_view, Color(1, 0.15, 0.2, 0.35), 0.25)
	if attacker_view != null:
		var fcol := UITheme.faction_color(str(attacker_view.card_data.get("faction", "NEUTRAL")))
		_attack_beam(attacker_view.get_global_rect().get_center(), target_pos, fcol)
		UIFx.burst(fx_layer, target_pos, fcol, 15, 190.0)
		UIFx.ring(fx_layer, target_pos, fcol, 58.0, 0.36)
	UIFx.screen_flash(self, UITheme.COLOR_RED, 0.10, 0.18)

	var events: Array = res.get("events", [])
	for ev in events:
		var d: Dictionary = ev
		if str(d.get("type", "")) == "attack_commander":
			_commander_hit_fx(target_player, int(d.get("damage", 0)))
		elif str(d.get("type", "")) == "attack_unit":
			if target_view != null:
				UIFx.float_text(fx_layer, target_pos, "-%d" % int(d.get("damage_to_target", 0)),
					UITheme.COLOR_RED, 24)
			if attacker_view != null:
				UIFx.float_text(fx_layer, attacker_view.get_global_rect().get_center(),
					"-%d" % int(d.get("damage_to_attacker", 0)), UITheme.COLOR_GOLD, 20)
	await get_tree().create_timer(0.34).timeout


func _animate_events(events: Array, actor_is_player: bool = true) -> void:
	if events.is_empty() or not _fx_enabled():
		return
	for ev in events:
		var d: Dictionary = ev
		var t := str(d.get("type", ""))
		match t:
			"damage_unit":
				var v := _view_for(int(d.get("target_player", -1)), int(d.get("board_index", -1)))
				if v != null:
					var center := v.get_global_rect().get_center()
					var amount := int(d.get("amount", 0))
					UIFx.float_text(fx_layer, center, "-%d" % amount, UITheme.COLOR_RED, 24)
					UIFx.hit_jolt(v, 0.05)
					UIFx.flash(v, Color(1, 0.12, 0.18, 0.32), 0.24)
					UIFx.burst(fx_layer, center, UITheme.COLOR_RED, 9, 120.0)
				if _fx_enabled():
					await get_tree().create_timer(0.09).timeout
			"damage_commander":
				_commander_hit_fx(int(d.get("target_player", -1)), int(d.get("amount", 0)))
				if _fx_enabled():
					await get_tree().create_timer(0.12).timeout
			"shield_absorbed":
				_commander_shield_fx(int(d.get("player_index", -1)), -int(d.get("absorbed", 0)))
			"heal_unit":
				var v2 := _view_for(int(d.get("target_player", -1)), int(d.get("board_index", -1)))
				if v2 != null:
					var c2 := v2.get_global_rect().get_center()
					UIFx.float_text(fx_layer, c2, "+%d" % int(d.get("amount", 0)), UITheme.COLOR_GREEN, 24)
					UIFx.ring(fx_layer, c2, UITheme.COLOR_GREEN, 55.0, 0.4)
				if _fx_enabled():
					await get_tree().create_timer(0.1).timeout
			"heal_commander":
				_commander_heal_fx(int(d.get("target_player", -1)), int(d.get("amount", 0)))
			"shield_unit":
				var v3 := _view_for(int(d.get("target_player", -1)), int(d.get("board_index", -1)))
				if v3 != null:
					var c3 := v3.get_global_rect().get_center()
					UIFx.float_text(fx_layer, c3, "ESCUDO +%d" % int(d.get("amount", 0)), UITheme.COLOR_CYAN, 18)
					UIFx.ring(fx_layer, c3, UITheme.COLOR_CYAN, 52.0, 0.4)
			"buff_unit":
				var v4 := _view_for(int(d.get("target_player", -1)), int(d.get("board_index", -1)))
				if v4 != null:
					UIFx.float_text(fx_layer, v4.get_global_rect().get_center(),
						"+%d/+%d" % [int(d.get("attack", 0)), int(d.get("health", 0))], UITheme.COLOR_GOLD, 20)
			"shield_commander":
				_commander_shield_fx(int(d.get("target_player", -1)), int(d.get("amount", 0)))
			"draw":
				if actor_is_player:
					UIFx.float_text(fx_layer, draw_pile_count.get_global_rect().get_center(), "+1",
						UITheme.COLOR_GOLD, 22, 40.0, 0.6)
			_:
				pass


## Maps resolved engine events to optional audio cues. Cues are fire-and-forget
## presentation: they never wait, never alter resolution, and follow the master
## volume rather than the visual-effects toggle.
func _play_event_cues(events: Array) -> void:
	for ev in events:
		if typeof(ev) != TYPE_DICTIONARY:
			continue
		var t := str((ev as Dictionary).get("type", ""))
		match t:
			"attack_commander", "attack_unit", "damage_unit", "damage_commander":
				SfxScript.play(self, "impact", -8.0)
			"heal_unit", "heal_commander":
				SfxScript.play(self, "heal", -8.0)
			"shield_unit", "shield_commander", "shield_absorbed":
				SfxScript.play(self, "shield", -8.0)
			"draw":
				SfxScript.play(self, "draw", -10.0)
			_:
				pass
func _technology_fx(card: Dictionary, actor_is_player: bool = true) -> void:
	# Audio is independent of the visual-effects toggle.
	SfxScript.play(self, "technology", -5.0)
	if not _fx_enabled():
		return
	var faction := str(card.get("faction", "NEUTRAL")).to_upper()
	var col := UITheme.faction_color(faction)
	UIFx.screen_flash(self, col, 0.24, 0.32)
	var art_path := UITheme.art_path_for_card(card)
	if ResourceLoader.exists(art_path):
		var holder := Control.new()
		holder.set_anchors_preset(Control.PRESET_FULL_RECT)
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.z_index = 45
		add_child(holder)
		var frame := Panel.new()
		frame.size = Vector2(300, 225)
		frame.position = Vector2(360, 590) - frame.size * 0.5
		frame.add_theme_stylebox_override("panel", UITheme.panel_style(
			Color(0.02, 0.05, 0.1, 0.95), col, 14, 2, 12))
		holder.add_child(frame)
		var tex := TextureRect.new()
		tex.texture = load(art_path)
		tex.set_anchors_preset(Control.PRESET_FULL_RECT)
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		frame.add_child(tex)
		var name_l := UITheme.make_label(str(card.get("name", "Tecnología")), 20, Color.WHITE, true)
		name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_l.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		name_l.offset_top = -46
		name_l.offset_bottom = -8
		name_l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		name_l.add_theme_constant_override("outline_size", 5)
		frame.add_child(name_l)
		holder.modulate.a = 0.0
		var t := holder.create_tween()
		t.set_parallel(true)
		t.tween_property(holder, "modulate:a", 1.0, 0.14)
		t.tween_property(frame, "scale", Vector2(1.06, 1.06), 0.4)
		t.chain().tween_property(holder, "modulate:a", 0.0, 0.22)
		t.chain().tween_callback(holder.queue_free)
	var center := Vector2(360, 590)
	UIFx.ring(fx_layer, center, col, 180.0, 0.55)
	UIFx.burst(fx_layer, center, col, 22, 210.0)
	UIFx.float_text(fx_layer, center + Vector2(0, -120), "TECNOLOGÍA", col, 22, 30.0, 0.7)
	await get_tree().create_timer(0.55).timeout


func _view_for(player_index: int, board_index: int) -> Control:
	if player_index == 0:
		if board_index >= 0 and board_index < _player_views.size():
			var v = _player_views[board_index]
			return v if is_instance_valid(v) else null
	elif player_index == 1:
		if board_index >= 0 and board_index < _enemy_views.size():
			var v = _enemy_views[board_index]
			return v if is_instance_valid(v) else null
	return null


const MANUAL_TARGET_SPECS: Array[String] = [
	"enemy_unit_or_commander", "enemy_unit", "enemy_commander",
	"friendly_unit", "friendly_commander", "friendly_unit_or_commander",
]


func _card_needs_target(card: Dictionary) -> bool:
	# Same classification as ActionValidator: self, AoE and "none" are resolved
	# automatically by the engine and never open manual target selection.
	for eff in card.get("effects", []):
		if typeof(eff) != TYPE_DICTIONARY:
			continue
		var spec := str((eff as Dictionary).get("target", ""))
		if spec in MANUAL_TARGET_SPECS:
			return true
	return false


func _selected_target_spec(card: Dictionary) -> String:
	for eff in card.get("effects", []):
		if typeof(eff) != TYPE_DICTIONARY:
			continue
		var spec := str((eff as Dictionary).get("target", ""))
		if spec in MANUAL_TARGET_SPECS:
			return spec
	return ""


func _enlarged_card_scale() -> float:
	# Both consultation panels use roughly 80-88% of the viewport and reserve
	# room for the title and actions. Keep the real card proportions and cap the
	# scale so the art and rules text stay readable without clipping.
	var view := get_viewport_rect().size
	var usable_w := maxf(240.0, view.x * 0.80 - 72.0)
	var usable_h := maxf(300.0, view.y * 0.88 - 150.0)
	var base: Vector2 = CardViewScript.BASE_SIZE
	return clampf(minf(usable_w / base.x, usable_h / base.y), 1.2, 2.4)


func _set_choice_panel_enlarged(enlarged: bool) -> void:
	if _choice_panel == null:
		return
	if enlarged:
		_choice_panel.anchor_left = 0.10
		_choice_panel.anchor_right = 0.90
		_choice_panel.anchor_top = 0.06
		_choice_panel.anchor_bottom = 0.94
	else:
		_choice_panel.anchor_left = 0.15
		_choice_panel.anchor_right = 0.85
		_choice_panel.anchor_top = 0.28
		_choice_panel.anchor_bottom = 0.72


func _add_enlarged_card_view(parent: Node, card: Dictionary) -> Control:
	# Independent read-only instance. CardView keeps rendering from the real
	# card dictionary; no screenshot or alternate illustration is generated.
	var view = CardViewScene.instantiate()
	view.set_ui_scale(_enlarged_card_scale())
	view.card_data = card.duplicate(true)
	view.set_playable(false)
	parent.add_child(view)
	# CardView._ready() claims mouse input for hand interaction. This instance
	# is consult-only and must not intercept the decision buttons.
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return view


func _clear_choice_card_view() -> void:
	if _choice_card_holder == null:
		return
	for c in _choice_card_holder.get_children():
		_choice_card_holder.remove_child(c)
		c.queue_free()


func _sync_pending_choice_ui() -> void:
	if engine == null or _choice_panel == null:
		return
	_clear_choice_card_view()
	var pc: Dictionary = engine.state.pending_choice
	if pc.is_empty() or int(pc.get("player_index", -1)) != 0:
		_choice_panel.visible = false
		return
	var t := str(pc.get("type", ""))
	_set_choice_panel_enlarged(t == "look_top_deck")
	_choice_panel.visible = true
	for c in _choice_buttons_box.get_children():
		_choice_buttons_box.remove_child(c)
		c.queue_free()
	_choice_title.text = "DECISIÓN"
	if t == "look_top_deck":
		# Use the card snapshotted by the engine when the choice was created.
		# The identity is rendered by a real CardView, not by the body label.
		var top: Dictionary = pc.get("card", {})
		_choice_body.text = "Reconocimiento: carta superior de tu mazo"
		if not top.is_empty():
			_add_enlarged_card_view(_choice_card_holder, top)
		_add_choice_button("MANTENER ARRIBA", func(): _resolve_choice({"option":"keep_top"}))
		_add_choice_button("MOVER AL FONDO", func(): _resolve_choice({"option":"move_bottom"}), "secondary")
	elif t == "optional_fusion":
		_choice_body.text = "Evolución/Singularidad: elige una unidad aliada con EVOLUCIONAR para fusionar o cancela."
		var cands: Array = pc.get("candidates", [])
		for iid_v in cands:
			var iid := int(iid_v)
			var u: Dictionary = engine.board.get_unit_by_instance(0, iid)
			if u.is_empty():
				continue
			var label := "%s (ATQ %d / VIDA %d)" % [str(u.get("name","Unidad")), int(u.get("attack",0)), int(u.get("health",0))]
			_add_choice_button(label, _resolve_choice.bind({"target_instance_id": iid}))
		_add_choice_button("NO FUSIONAR", func(): _resolve_choice({"skip": true}), "secondary")
	else:
		_choice_body.text = "Decisión pendiente."
		_add_choice_button("CONTINUAR", func(): _resolve_choice({"skip": true}), "secondary")


func _add_choice_button(text: String, cb: Callable, variant: String = "primary") -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(220, 48)
	b.focus_mode = Control.FOCUS_NONE
	UITheme.style_button(b, variant)
	b.pressed.connect(cb)
	_choice_buttons_box.add_child(b)


func _resolve_choice(choice: Dictionary) -> void:
	if engine == null:
		return
	var res: Dictionary = engine.resolve_pending_choice(choice)
	if not bool(res.get("ok", false)):
		status_text = "No se pudo resolver la decisión: %s" % str(res.get("reason", ""))
	_update_ui()
	if engine != null and engine.state.pending_choice.is_empty() and not engine.state.is_ended() and engine.state.current_player_index == 1 and ai_enabled:
		_maybe_run_ai()


func _consume_private_reveals_for_player() -> void:
	if engine == null:
		return
	var reveals: Array = engine.consume_pending_reveals_for_player(0)
	for rev_v in reveals:
		if typeof(rev_v) != TYPE_DICTIONARY:
			continue
		var rev: Dictionary = rev_v
		if str(rev.get("type", "")) == "reveal_random_enemy_hand":
			var card: Dictionary = rev.get("card", {})
			_show_private_reveal("ESCANEO", "Carta revelada de la mano enemiga (solo tú la ves).", card)


func _show_private_reveal(title: String, body: String, card: Dictionary = {}) -> void:
	# Hotseat privacy gate: require explicit confirmation before showing private info.
	# Use a blocking modal-like overlay panel.
	if banner_layer == null:
		return
	var blocker := PanelContainer.new()
	blocker.anchor_left = 0.15
	blocker.anchor_right = 0.85
	blocker.anchor_top = 0.2
	blocker.anchor_bottom = 0.75
	blocker.add_theme_stylebox_override("panel", UITheme.panel_style(Color(0.03,0.05,0.09,0.98), UITheme.COLOR_CYAN, 16, 2, 18))
	banner_layer.add_child(blocker)
	var m := MarginContainer.new()
	for side in ["left","right","top","bottom"]: m.add_theme_constant_override("margin_"+side, 14)
	blocker.add_child(m)
	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 10); m.add_child(vb)
	var t := UITheme.make_label(title, 28, UITheme.COLOR_CYAN, true); t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; vb.add_child(t)
	var hint := UITheme.make_label("Solo jugador activo. Confirma que el rival no está mirando.", 16, UITheme.COLOR_TEXT); hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; vb.add_child(hint)
	var body_label := UITheme.make_label("", 18, UITheme.COLOR_GOLD); body_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; body_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; body_label.visible=false; vb.add_child(body_label)
	# Empty and hidden until the privacy gate is confirmed: no card identity is
	# rendered before the owner explicitly asks to see it.
	var card_holder := CenterContainer.new(); card_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL; card_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE; card_holder.visible = false; vb.add_child(card_holder)
	var reveal_btn := Button.new(); reveal_btn.text = "MOSTRAR INFORMACIÓN"; reveal_btn.custom_minimum_size=Vector2(260,50); reveal_btn.focus_mode=Control.FOCUS_NONE; UITheme.style_button(reveal_btn, "primary"); vb.add_child(reveal_btn)
	var close_btn := Button.new(); close_btn.text = "OCULTAR"; close_btn.custom_minimum_size=Vector2(220,46); close_btn.focus_mode=Control.FOCUS_NONE; UITheme.style_button(close_btn, "secondary"); close_btn.visible=false; vb.add_child(close_btn)
	reveal_btn.pressed.connect(func():
		body_label.text = body
		body_label.visible = true
		reveal_btn.visible = false
		close_btn.visible = true
		if not card.is_empty():
			# Expand only after confirmation so the private card has room.
			blocker.anchor_left = 0.10
			blocker.anchor_right = 0.90
			blocker.anchor_top = 0.06
			blocker.anchor_bottom = 0.94
			card_holder.visible = true
			_add_enlarged_card_view(card_holder, card)
	)
	close_btn.pressed.connect(func(): blocker.queue_free())

func _reason_text(reason: String) -> String:
	match reason:
		"not_enough_energy":
			return "energía insuficiente"
		"board_full":
			return "tablero lleno"
		"target_required":
			return "objetivo requerido"
		"invalid_target":
			return "objetivo inválido"
		"attacker_cannot_attack":
			return "la unidad no puede atacar"
		"attacker_already_attacked":
			return "la unidad ya atacó"
		"not_your_turn":
			return "no es tu turno"
		_:
			return reason


# ---------------------------------------------------------------------------
# Feedback, banners, rewards
# ---------------------------------------------------------------------------

func _commander_panel_for(player_index: int) -> Control:
	return player_commander_panel if player_index == 0 else enemy_commander_panel


func _commander_portrait_for(player_index: int) -> Control:
	return player_portrait if player_index == 0 else enemy_portrait


func _commander_portrait_frame_for(player_index: int) -> Control:
	return _player_portrait_frame if player_index == 0 else _enemy_portrait_frame


## Damage reaction: portrait flash/jolt, impact ring and floating number. The
## real HP value is already resolved by the engine; this only reflects it.
func _commander_hit_fx(player_index: int, amount: int) -> void:
	if not _fx_enabled() or amount <= 0:
		return
	var panel := _commander_panel_for(player_index)
	var portrait := _commander_portrait_for(player_index)
	if panel == null or not is_instance_valid(panel):
		return
	var center := panel.get_global_rect().get_center()
	UIFx.float_text(fx_layer, center, "-%d" % amount, UITheme.COLOR_RED, 30)
	UIFx.hit_jolt(panel, 0.04)
	UIFx.flash(panel, Color(1, 0.1, 0.15, 0.30), 0.3)
	if portrait != null and is_instance_valid(portrait):
		UIFx.hit_jolt(portrait, 0.07)
		UIFx.flash(portrait, Color(1, 0.10, 0.14, 0.52), 0.34)
		var pframe := _commander_portrait_frame_for(player_index)
		if pframe != null and is_instance_valid(pframe):
			UIFx.flash(pframe, Color(1, 0.16, 0.2, 0.42), 0.3)
		UIFx.ring(fx_layer, portrait.get_global_rect().get_center(), UITheme.COLOR_RED, 74.0, 0.4)


## Healing reaction: soft green wash, ascending motes and a recovery ring.
func _commander_heal_fx(player_index: int, amount: int) -> void:
	if not _fx_enabled() or amount <= 0:
		return
	var panel := _commander_panel_for(player_index)
	var portrait := _commander_portrait_for(player_index)
	if panel == null or not is_instance_valid(panel):
		return
	var center := panel.get_global_rect().get_center()
	UIFx.float_text(fx_layer, center, "+%d" % amount, UITheme.COLOR_GREEN, 28)
	UIFx.flash(panel, Color(0.2, 1.0, 0.55, 0.18), 0.34)
	if portrait != null and is_instance_valid(portrait):
		UIFx.flash(portrait, Color(0.25, 1.0, 0.6, 0.34), 0.36)
		var pframe := _commander_portrait_frame_for(player_index)
		if pframe != null and is_instance_valid(pframe):
			UIFx.flash(pframe, Color(0.25, 1.0, 0.6, 0.30), 0.34)
		var c := portrait.get_global_rect().get_center()
		UIFx.ring(fx_layer, c, UITheme.COLOR_GREEN, 78.0, 0.5)
		UIFx.burst(fx_layer, c, UITheme.COLOR_GREEN, 12, 110.0)


## Shield reaction: cyan energy ring around the portrait and a signed amount.
## A negative amount means the shield absorbed damage.
func _commander_shield_fx(player_index: int, amount: int) -> void:
	if not _fx_enabled() or amount == 0:
		return
	var panel := _commander_panel_for(player_index)
	var portrait := _commander_portrait_for(player_index)
	if panel == null or not is_instance_valid(panel):
		return
	var label_text := ("ESCUDO -%d" % -amount) if amount < 0 else ("ESCUDO +%d" % amount)
	UIFx.float_text(fx_layer, panel.get_global_rect().get_center(), label_text, UITheme.COLOR_CYAN, 22)
	if portrait != null and is_instance_valid(portrait):
		var c := portrait.get_global_rect().get_center()
		UIFx.flash(portrait, Color(0.2, 0.9, 1.0, 0.34), 0.32)
		UIFx.ring(fx_layer, c, UITheme.COLOR_CYAN, 84.0, 0.5)
		UIFx.burst(fx_layer, c, UITheme.COLOR_CYAN, 10, 90.0)


## Directional energy projectile for attacks. Purely decorative; the engine
## already resolved damage before this is called.
func _attack_beam(from_global: Vector2, to_global: Vector2, color: Color) -> void:
	if not _fx_enabled() or fx_layer == null:
		return
	if UIFx.reduced_motion:
		_spawn_impact_fx(to_global, color)
		return
	var layer_pos := fx_layer.global_position
	var from := from_global - layer_pos
	var to := to_global - layer_pos
	var angle := (to - from).angle()
	var dist := from.distance_to(to)
	var travel := clampf(dist / 2200.0, 0.12, 0.22)

	var projectile := Node2D.new()
	projectile.position = from
	projectile.rotation = angle
	projectile.z_index = 40
	fx_layer.add_child(projectile)

	var halo := Panel.new()
	halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	halo.size = Vector2(54, 24)
	halo.position = Vector2(-27, -12)
	halo.pivot_offset = halo.size * 0.5
	halo.add_theme_stylebox_override("panel", UITheme.panel_style(
		UITheme.with_alpha(color, 0.18), UITheme.with_alpha(color.lightened(0.35), 0.45), 12, 1))
	projectile.add_child(halo)

	var trail := Line2D.new()
	trail.width = 10.0
	trail.default_color = UITheme.with_alpha(color, 0.45)
	trail.antialiased = true
	trail.begin_cap_mode = Line2D.LINE_CAP_ROUND
	trail.end_cap_mode = Line2D.LINE_CAP_ROUND
	trail.points = PackedVector2Array([Vector2(-52, 0), Vector2(-6, 0)])
	projectile.add_child(trail)

	var core := Panel.new()
	core.mouse_filter = Control.MOUSE_FILTER_IGNORE
	core.size = Vector2(34, 12)
	core.position = Vector2(-17, -6)
	core.pivot_offset = core.size * 0.5
	core.add_theme_stylebox_override("panel", UITheme.panel_style(
		UITheme.with_alpha(Color.WHITE, 0.95), UITheme.with_alpha(color.lightened(0.5), 0.95), 6, 1))
	projectile.add_child(core)

	var spark := Panel.new()
	spark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spark.size = Vector2(10, 10)
	spark.position = Vector2(8, -5)
	spark.pivot_offset = spark.size * 0.5
	spark.add_theme_stylebox_override("panel", UITheme.panel_style(
		UITheme.with_alpha(Color.WHITE, 1.0), UITheme.with_alpha(color, 0.0), 5, 0))
	projectile.add_child(spark)

	var t := projectile.create_tween()
	t.set_parallel(true)
	t.tween_property(projectile, "position", to, travel).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_property(halo, "modulate:a", 0.85, travel * 0.35)
	t.tween_property(trail, "width", 14.0, travel * 0.5)
	t.chain().tween_callback(func():
		_spawn_impact_fx(to_global, color)
		if is_instance_valid(projectile):
			projectile.queue_free())


func _spawn_impact_fx(global_pos: Vector2, color: Color) -> void:
	if not _fx_enabled() or fx_layer == null:
		return
	UIFx.burst(fx_layer, global_pos, color.lightened(0.25), 28, 320.0)
	UIFx.burst(fx_layer, global_pos, Color.WHITE, 10, 180.0)
	UIFx.ring(fx_layer, global_pos, color.lightened(0.2), 96.0, 0.42)
	UIFx.ring(fx_layer, global_pos, Color.WHITE, 44.0, 0.22)
	UIFx.screen_flash(self, UITheme.with_alpha(color, 0.35), 0.16, 0.22)
	if UIFx.reduced_motion:
		return
	var layer_pos := fx_layer.global_position
	var shock := Panel.new()
	shock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shock.size = Vector2(24, 24)
	shock.position = global_pos - layer_pos - shock.size * 0.5
	shock.pivot_offset = shock.size * 0.5
	shock.add_theme_stylebox_override("panel", UITheme.panel_style(
		UITheme.with_alpha(color, 0.10), UITheme.with_alpha(color.lightened(0.35), 0.95), 12, 2))
	shock.z_index = 34
	fx_layer.add_child(shock)
	var t := shock.create_tween()
	t.set_parallel(true)
	t.tween_property(shock, "size", Vector2(180, 180), 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(shock, "position", global_pos - layer_pos - Vector2(90, 90), 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(shock, "modulate:a", 0.0, 0.34)
	t.chain().tween_callback(shock.queue_free)
	# Hot core flash
	var core := Panel.new()
	core.mouse_filter = Control.MOUSE_FILTER_IGNORE
	core.size = Vector2(34, 34)
	core.position = global_pos - layer_pos - core.size * 0.5
	core.pivot_offset = core.size * 0.5
	core.add_theme_stylebox_override("panel", UITheme.panel_style(
		UITheme.with_alpha(Color.WHITE, 0.9), UITheme.with_alpha(color, 0.0), 17, 0))
	core.z_index = 36
	fx_layer.add_child(core)
	var ct := core.create_tween()
	ct.set_parallel(true)
	ct.tween_property(core, "scale", Vector2(2.2, 2.2), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	ct.tween_property(core, "modulate:a", 0.0, 0.22)
	ct.chain().tween_callback(core.queue_free)


func _fx_enabled() -> bool:
	if not visual_fx_enabled:
		return false
	if _settings != null and not _settings.visual_fx_enabled():
		return false
	return true


func _announce_turn(text: String, color: Color, subtitle: String) -> void:
	SfxScript.play(self, "turn", -10.0)
	UIFx.banner(self, text, color, subtitle)


func _show_end_banner(victory: bool) -> void:
	if _end_banner_shown or banner_layer == null:
		return
	_end_banner_shown = true
	var accent := UITheme.COLOR_GOLD if victory else UITheme.COLOR_RED
	SfxScript.play(self, "victory" if victory else "defeat", -4.0)
	var panel := PanelContainer.new()
	panel.anchor_left = 0.08
	panel.anchor_right = 0.92
	panel.anchor_top = 0.28
	panel.anchor_bottom = 0.72
	panel.add_theme_stylebox_override("panel", UITheme.panel_style(
		Color(0.03, 0.06, 0.11, 0.97), accent, 20, 2, 22))
	banner_layer.add_child(panel)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	panel.add_child(margin)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(vbox)

	var art := TextureRect.new()
	art.custom_minimum_size = Vector2(0, 190)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var banner_path := "res://assets/ui/banner_victory.png" if victory else "res://assets/ui/banner_defeat.png"
	if ResourceLoader.exists(banner_path):
		art.texture = load(banner_path)
	vbox.add_child(art)

	var title := UITheme.make_label("VICTORIA" if victory else "DERROTA", 46, accent, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	title.add_theme_constant_override("outline_size", 8)
	vbox.add_child(title)

	var subtitle := UITheme.make_label(
		"El comandante enemigo ha caído." if victory else "Tu comandante ha sido derrotado.",
		18, UITheme.COLOR_TEXT)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(subtitle)

	var result := "win" if victory else "loss"
	var reward := int((_economy_config().get("rewards", {}) as Dictionary).get(result, 0))
	var reward_label := UITheme.make_label("Recompensa: +%d CG" % reward, 17, UITheme.COLOR_GOLD, true)
	reward_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(reward_label)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	vbox.add_child(row)

	var lobby_btn := Button.new()
	lobby_btn.text = "VOLVER AL MENÚ"
	lobby_btn.custom_minimum_size = Vector2(200, 52)
	lobby_btn.focus_mode = Control.FOCUS_NONE
	UITheme.style_button(lobby_btn, "secondary")
	lobby_btn.pressed.connect(_on_back)
	row.add_child(lobby_btn)

	var again_btn := Button.new()
	again_btn.text = "REVANCHA"
	again_btn.custom_minimum_size = Vector2(170, 52)
	again_btn.focus_mode = Control.FOCUS_NONE
	UITheme.style_button(again_btn, "primary")
	again_btn.pressed.connect(_start_new_game)
	row.add_child(again_btn)

	panel.modulate.a = 0.0
	if _fx_enabled() and not UIFx.reduced_motion:
		var t := panel.create_tween()
		t.tween_property(panel, "modulate:a", 1.0, 0.28)
		UIFx.screen_flash(self, accent, 0.28, 0.5)
		UIFx.burst(fx_layer, Vector2(360, 520), accent, 40, 320.0)
	else:
		panel.modulate.a = 1.0


func _economy_config() -> Dictionary:
	var eco = EconomySystemScript.new()
	eco.load_config("res://data/economy_config.json")
	return eco.config


func _grant_match_rewards_if_needed(winner: int) -> void:
	if reward_granted or match_id == "":
		return
	reward_granted = true
	var eco = EconomySystemScript.new()
	eco.load_config("res://data/economy_config.json")
	eco.load_state()
	var result := "win" if winner == 0 else "loss"
	var reward_res: Dictionary = eco.reward_match(result, match_id)
	eco.save_state()
	var prog = ProgressionSystemScript.new()
	prog.load_state()
	prog.record_match(result)
	prog.save_state()
	if reward_res.get("ok", false):
		var bal: int = int(reward_res.get("balance", 0))
		var gained: int = int((eco.config.get("rewards", {}) as Dictionary).get(result, 0))
		_log("Recompensa aplicada (%s): +%d CG. Balance: %d CG" % [result, gained, bal])
