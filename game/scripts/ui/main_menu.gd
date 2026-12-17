extends Control

## Main menu: entry point to combat and the meta hub.
##
## The screen is built in code so the layout adapts to any window size while
## keeping touch targets at or above 48 px. All values shown (credits, level,
## active deck) are read from the existing persistence systems; nothing here
## changes gameplay data.

const UIThemeScript = preload("res://scripts/ui/ui_theme.gd")
const SettingsSystemScript = preload("res://scripts/systems/settings_system.gd")
const EconomySystemScript = preload("res://scripts/systems/economy_system.gd")
const ProgressionSystemScript = preload("res://scripts/systems/progression_system.gd")
const DeckSystemScript = preload("res://scripts/systems/deck_system.gd")
const CollectionSystemScript = preload("res://scripts/systems/collection_system.gd")
const CardDatabaseScript = preload("res://scripts/cards/card_database.gd")

const FACTIONS := ["UNE", "XENOS", "NEXUS"]
const SHOWCASE := {
	"UNE": {
		"name": "ALMIRANTE VOSS",
		"tagline": "FLOTA DE LA UNIÓN TERRESTRE",
		"desc": "Disciplina, blindaje y fuego orbital.",
	},
	"XENOS": {
		"name": "REINA KHARA",
		"tagline": "ENJAMBRE BIOLÓGICO",
		"desc": "Adaptación, veneno y crecimiento.",
	},
	"NEXUS": {
		"name": "NÚCLEO PRIME",
		"tagline": "INTELIGENCIA AUTÓNOMA",
		"desc": "Protocolos, energía y predicción.",
	},
}

var settings
var economy
var progression
var decks
var collection
var db

var _overlay: Control
var _menu_buttons: Array[Button] = []
var _showcase_index: int = 0
var _showcase_timer: float = 0.0
var _fx_enabled: bool = true
var _logo_fx_holder: Control
var _logo_edge_glow: TextureRect
var _logo_glow_tween: Tween
const CYBER_VECTOR_FONT_PATH := "res://assets/fonts/CyberVector.ttf"

var commander_art: TextureRect
var commander_name: Label
var commander_tag: Label
var commander_desc: Label
var credits_label: Label
var level_label: Label
var deck_label: Label


func _ready() -> void:
	settings = SettingsSystemScript.load_and_apply()
	_fx_enabled = settings.visual_fx_enabled()
	UITheme.apply_theme(self)
	_load_data()
	_build_ui()
	_refresh_meta_labels()
	_entrance_anim()
	set_process(true)


func _load_data() -> void:
	economy = EconomySystemScript.new()
	economy.load_config("res://data/economy_config.json")
	economy.load_state()
	progression = ProgressionSystemScript.new()
	progression.load_state()
	decks = DeckSystemScript.new()
	decks.load_state()
	collection = CollectionSystemScript.new()
	collection.load_state()
	db = CardDatabaseScript.new()
	db.load_from_file("res://data/cards/core_set.json")


# ---------------------------------------------------------------------------
# Layout
# ---------------------------------------------------------------------------

func _build_ui() -> void:
	anchor_right = 1.0
	anchor_bottom = 1.0
	mouse_filter = Control.MOUSE_FILTER_STOP

	add_child(UITheme.make_screen_background("res://assets/backgrounds/menu_bg.png",
		Color(0.01, 0.02, 0.06, 0.30)))
	add_child(_build_decor())

	var safe := MarginContainer.new()
	safe.set_anchors_preset(Control.PRESET_FULL_RECT)
	safe.add_theme_constant_override("margin_left", 18)
	safe.add_theme_constant_override("margin_right", 18)
	safe.add_theme_constant_override("margin_top", 14)
	safe.add_theme_constant_override("margin_bottom", 12)
	add_child(safe)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	safe.add_child(column)

	column.add_child(_build_top_bar())
	column.add_child(_build_hero())
	column.add_child(_build_menu_block())
	column.add_child(_build_footer())


func _build_decor() -> Control:
	var layer := Control.new()
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var top_line := ColorRect.new()
	top_line.color = UITheme.with_alpha(UITheme.COLOR_CYAN, 0.55)
	top_line.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_line.custom_minimum_size = Vector2(0, 2)
	layer.add_child(top_line)

	var bottom_line := ColorRect.new()
	bottom_line.color = UITheme.with_alpha(UITheme.COLOR_VIOLET, 0.35)
	bottom_line.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom_line.custom_minimum_size = Vector2(0, 1)
	layer.add_child(bottom_line)

	# Faint drifting motes give the screen life without costing draw calls.
	if not UIFx.reduced_motion:
		for i in range(7):
			var mote := PanelContainer.new()
			var size := 3 + (i % 3) * 2
			mote.custom_minimum_size = Vector2(size, size)
			var glow := UITheme.panel_style(UITheme.with_alpha(
				UITheme.COLOR_CYAN if i % 2 == 0 else UITheme.COLOR_VIOLET, 0.8),
				Color(0, 0, 0, 0), size, 0)
			mote.add_theme_stylebox_override("panel", glow)
			mote.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var x := 0.08 + 0.13 * i
			mote.anchor_left = x
			mote.anchor_right = x
			mote.anchor_top = 0.55 + 0.05 * (i % 3)
			mote.anchor_bottom = mote.anchor_top
			layer.add_child(mote)
			var t := mote.create_tween().set_loops()
			t.tween_property(mote, "modulate:a", 0.15, 1.6 + 0.3 * i)
			t.tween_property(mote, "modulate:a", 0.85, 1.6 + 0.3 * i)
			var drift := mote.create_tween().set_loops()
			drift.tween_property(mote, "position:y", mote.position.y - 26.0, 3.0 + 0.5 * i) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			drift.tween_property(mote, "position:y", mote.position.y, 3.0 + 0.5 * i) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return layer


func _build_top_bar() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)

	var level_chip := UITheme.make_stat_chip(UITheme.icon_path("trophy"), "NV 1", UITheme.COLOR_VIOLET, 18)
	level_chip.custom_minimum_size = Vector2(104, 44)
	row.add_child(level_chip)
	level_label = level_chip.get_child(0).get_child(1)
	level_label.custom_minimum_size = Vector2(54, 0)

	row.add_child(UITheme.make_hspacer())

	var credit_chip := UITheme.make_stat_chip(UITheme.icon_path("credit"), "0 CG", UITheme.COLOR_GOLD, 18)
	credit_chip.custom_minimum_size = Vector2(112, 44)
	row.add_child(credit_chip)
	credits_label = credit_chip.get_child(0).get_child(1)
	credits_label.custom_minimum_size = Vector2(64, 0)

	var settings_btn := Button.new()
	settings_btn.text = "AJUSTES"
	settings_btn.custom_minimum_size = Vector2(96, 44)
	settings_btn.focus_mode = Control.FOCUS_NONE
	settings_btn.add_theme_font_size_override("font_size", UITheme.scale_font_size(14))
	UITheme.style_button(settings_btn, "secondary")
	settings_btn.pressed.connect(_open_settings)
	row.add_child(settings_btn)
	return row


func _build_hero() -> Control:
	var hero := HBoxContainer.new()
	hero.add_theme_constant_override("separation", 8)
	hero.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var brand := VBoxContainer.new()
	brand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	brand.alignment = BoxContainer.ALIGNMENT_CENTER
	brand.add_theme_constant_override("separation", 8)
	hero.add_child(brand)

	var logo_wrap := Control.new()
	logo_wrap.custom_minimum_size = Vector2(0, 300)
	logo_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	logo_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo_wrap.clip_contents = false
	brand.add_child(logo_wrap)

	var logo := TextureRect.new()
	logo.name = "Logo"
	logo.set_anchors_preset(Control.PRESET_FULL_RECT)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists("res://assets/ui/logo.png"):
		logo.texture = load("res://assets/ui/logo.png")
	logo_wrap.add_child(logo)

	var logo_edge := TextureRect.new()
	logo_edge.name = "LogoEdgeGlow"
	logo_edge.set_anchors_preset(Control.PRESET_FULL_RECT)
	logo_edge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo_edge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo_edge.texture = logo.texture
	logo_edge.modulate = Color(0.35, 0.95, 1.0, 0.0)
	var edge_mat := ShaderMaterial.new()
	edge_mat.shader = _make_logo_edge_shader()
	logo_edge.material = edge_mat
	logo_wrap.add_child(logo_edge)
	_build_logo_fx(logo_wrap, logo_edge)

	var title := Label.new()
	title.text = "PROJECT NEXUS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", UITheme.scale_font_size(60))
	title.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0, 1.0))
	title.add_theme_constant_override("outline_size", 2)
	title.add_theme_color_override("font_outline_color", Color(0.10, 0.45, 0.75, 0.55))
	if ResourceLoader.exists(CYBER_VECTOR_FONT_PATH):
		title.add_theme_font_override("font", load(CYBER_VECTOR_FONT_PATH))
	brand.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "TACTICAL CARD PROTOCOL"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.add_theme_font_size_override("font_size", UITheme.scale_font_size(40))
	subtitle.add_theme_color_override("font_color", UITheme.COLOR_CYAN)
	if ResourceLoader.exists(CYBER_VECTOR_FONT_PATH):
		subtitle.add_theme_font_override("font", load(CYBER_VECTOR_FONT_PATH))
	brand.add_child(subtitle)

	# Commander showcase column (fades when it rotates).
	var showcase := VBoxContainer.new()
	showcase.custom_minimum_size = Vector2(168, 0)
	showcase.alignment = BoxContainer.ALIGNMENT_END
	showcase.add_theme_constant_override("separation", 2)
	hero.add_child(showcase)

	var art_panel := PanelContainer.new()
	art_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var style := UITheme.panel_style(UITheme.with_alpha(UITheme.COLOR_BG, 0.55),
		UITheme.with_alpha(UITheme.COLOR_CYAN, 0.35), 16, 1, 0)
	art_panel.add_theme_stylebox_override("panel", style)
	showcase.add_child(art_panel)

	commander_art = TextureRect.new()
	commander_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	commander_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	commander_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	commander_art.custom_minimum_size = Vector2(150, 190)
	art_panel.add_child(commander_art)

	commander_name = UITheme.make_label("ALMIRANTA VOSS", 14, UITheme.COLOR_TEXT, true)
	commander_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	showcase.add_child(commander_name)
	commander_tag = UITheme.make_label("FLOTA U.N.E.", 10, UITheme.COLOR_CYAN, true)
	commander_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	showcase.add_child(commander_tag)
	commander_desc = UITheme.make_label("", 10, UITheme.COLOR_TEXT_FAINT)
	commander_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	commander_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	commander_desc.custom_minimum_size = Vector2(0, 26)
	showcase.add_child(commander_desc)
	_apply_showcase(0)
	return hero


func _build_menu_block() -> Control:
	var wrap := CenterContainer.new()
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(360, 0)
	var style := UITheme.panel_style(Color(0.03, 0.07, 0.14, 0.90),
		UITheme.with_alpha(UITheme.COLOR_CYAN, 0.35), 18, 1, 10)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 14
	style.content_margin_bottom = 14
	panel.add_theme_stylebox_override("panel", style)
	wrap.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 9)
	panel.add_child(vbox)

	var play := _menu_button("JUGAR", "Combate contra la IA", "primary", 64)
	play.add_theme_font_size_override("font_size", UITheme.scale_font_size(24))
	play.pressed.connect(_on_play)
	vbox.add_child(play)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	vbox.add_child(row)

	var collection_btn := _menu_button("COLECCIÓN", "Cartas y mazos", "secondary", 56)
	collection_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	collection_btn.pressed.connect(_on_collection)
	row.add_child(collection_btn)

	var packs_btn := _menu_button("SOBRES", "Abrir expansión", "gold", 56)
	packs_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	packs_btn.pressed.connect(_on_packs)
	row.add_child(packs_btn)

	var missions_btn := _menu_button("MISIONES", "Progreso y recompensas", "secondary", 54)
	missions_btn.pressed.connect(_on_missions)
	vbox.add_child(missions_btn)

	var quit_btn := _menu_button("SALIR", "", "danger", 50)
	quit_btn.pressed.connect(_on_quit)
	vbox.add_child(quit_btn)

	deck_label = UITheme.make_label("", 12, UITheme.COLOR_TEXT_FAINT)
	deck_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	deck_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(deck_label)
	return wrap


func _menu_button(text: String, hint: String, variant: String, height: int) -> Button:
	var btn := Button.new()
	btn.text = text if hint == "" else "%s   ·   %s" % [text, hint]
	btn.custom_minimum_size = Vector2(0, height)
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size",
		UITheme.scale_font_size(19 if hint == "" else 17))
	btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.style_button(btn, variant)
	_menu_buttons.append(btn)
	return btn


func _build_footer() -> Control:
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 8)
	var version := UITheme.make_label("LEVEL 1 · BUILD 2026", 10, UITheme.COLOR_TEXT_FAINT, true)
	footer.add_child(version)
	footer.add_child(UITheme.make_hspacer())
	var platforms := UITheme.make_label("WINDOWS · ANDROID · OFFLINE", 10,
		UITheme.COLOR_TEXT_FAINT, true)
	footer.add_child(platforms)
	return footer


# ---------------------------------------------------------------------------
# Data labels
# ---------------------------------------------------------------------------

func _refresh_meta_labels() -> void:
	var profile: Dictionary = progression.get_profile()
	if level_label != null:
		level_label.text = "NV %d" % int(profile.get("level", 1))
	if credits_label != null:
		credits_label.text = "%d CG" % economy.get_balance()
	if deck_label == null:
		return
	var deck: Dictionary = decks.get_selected_deck()
	if deck.is_empty():
		deck_label.text = "Sin mazo activo · la colección creará uno inicial."
		deck_label.add_theme_color_override("font_color", UITheme.COLOR_TEXT_FAINT)
		return
	var count: int = (deck.get("cards", []) as Array).size()
	deck_label.text = "MAZO ACTIVO · %s · %d/30" % [str(deck.get("name", "Mazo")), count]
	deck_label.add_theme_color_override("font_color",
		UITheme.COLOR_GREEN if count == 30 else UITheme.COLOR_GOLD)


func _apply_showcase(index: int) -> void:
	var faction: String = FACTIONS[index % FACTIONS.size()]
	var info: Dictionary = SHOWCASE[faction]
	if commander_art != null:
		commander_art.texture = load(UITheme.commander_path(faction))
	if commander_name != null:
		commander_name.text = str(info["name"])
	if commander_tag != null:
		commander_tag.text = str(info["tagline"])
		commander_tag.add_theme_color_override("font_color", UITheme.faction_color(faction))
	if commander_desc != null:
		commander_desc.text = str(info["desc"])


func _process(delta: float) -> void:
	if UIFx.reduced_motion or commander_art == null:
		return
	_showcase_timer += delta
	if _showcase_timer < 5.0:
		return
	_showcase_timer = 0.0
	var next := (_showcase_index + 1) % FACTIONS.size()
	var t := create_tween()
	t.tween_property(commander_art, "modulate:a", 0.0, 0.22)
	t.tween_callback(func():
		_showcase_index = next
		_apply_showcase(next))
	t.tween_property(commander_art, "modulate:a", 1.0, 0.3)


# ---------------------------------------------------------------------------
# Actions
# ---------------------------------------------------------------------------

func _on_play() -> void:
	var deck: Dictionary = decks.get_selected_deck()
	if not deck.is_empty() and (deck.get("cards", []) as Array).size() == 30:
		_go("res://scenes/combat.tscn")
		return
	# No usable deck yet: route to the deck builder, which provisions starter
	# decks from owned cards. This never fabricates cards silently.
	UIThemeScript.pending_meta_tab = "decks"
	UIThemeScript.pending_meta_notice = "Selecciona o crea un mazo de 30 cartas para combatir."
	_go("res://scenes/meta.tscn")


func _on_collection() -> void:
	UIThemeScript.pending_meta_tab = "collection"
	_go("res://scenes/meta.tscn")


func _on_packs() -> void:
	UIThemeScript.pending_meta_tab = "packs"
	_go("res://scenes/meta.tscn")


func _on_missions() -> void:
	UIThemeScript.pending_meta_tab = "missions"
	_go("res://scenes/meta.tscn")


func _open_settings() -> void:
	if _overlay != null and is_instance_valid(_overlay):
		return
	_overlay = UIOverlay.open_settings(self, settings, _on_settings_changed)


func _on_settings_changed() -> void:
	_fx_enabled = settings.visual_fx_enabled()
	_start_logo_fx()


func _build_logo_fx(target: Control, edge_glow: TextureRect) -> void:
	_logo_fx_holder = target
	_logo_edge_glow = edge_glow
	_start_logo_fx()


func _make_logo_edge_shader() -> Shader:
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec2 px = TEXTURE_PIXEL_SIZE;
	float a = tex.a;
	float max_a = 0.0;
	max_a = max(max_a, texture(TEXTURE, UV + vec2(px.x, 0.0)).a);
	max_a = max(max_a, texture(TEXTURE, UV + vec2(-px.x, 0.0)).a);
	max_a = max(max_a, texture(TEXTURE, UV + vec2(0.0, px.y)).a);
	max_a = max(max_a, texture(TEXTURE, UV + vec2(0.0, -px.y)).a);
	max_a = max(max_a, texture(TEXTURE, UV + vec2(px.x, px.y)).a);
	max_a = max(max_a, texture(TEXTURE, UV + vec2(-px.x, px.y)).a);
	max_a = max(max_a, texture(TEXTURE, UV + vec2(px.x, -px.y)).a);
	max_a = max(max_a, texture(TEXTURE, UV + vec2(-px.x, -px.y)).a);
	float edge = clamp(max_a - a, 0.0, 1.0);
	float inner = smoothstep(0.05, 0.65, a) * (1.0 - smoothstep(0.65, 1.0, a));
	float glow = max(edge * 1.4, inner * 0.12);
	vec3 rim = vec3(0.45, 0.95, 1.0);
	COLOR = vec4(rim, glow * tex.a + edge * 0.35);
}
"""
	return shader


func _start_logo_fx() -> void:
	if _logo_glow_tween != null and is_instance_valid(_logo_glow_tween):
		_logo_glow_tween.kill()
	if _logo_edge_glow == null:
		return
	var active := _fx_enabled and not UIFx.reduced_motion
	_logo_edge_glow.visible = true
	if not active:
		_logo_edge_glow.modulate = Color(0.35, 0.95, 1.0, 0.20)
		return
	_logo_edge_glow.modulate = Color(0.35, 0.95, 1.0, 0.18)
	_logo_glow_tween = create_tween().set_loops()
	_logo_glow_tween.tween_property(_logo_edge_glow, "modulate:a", 0.72, 1.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_logo_glow_tween.tween_property(_logo_edge_glow, "modulate:a", 0.18, 1.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _go(path: String) -> void:
	if UIFx.reduced_motion or not _fx_enabled:
		var err := get_tree().change_scene_to_file(path)
		if err != OK:
			_show_error(path, err)
		return
	UIFx.fade_to_scene(get_tree(), path)


func _on_quit() -> void:
	get_tree().quit()


func _show_error(path: String, err: int) -> void:
	var dlg := AcceptDialog.new()
	dlg.dialog_text = "No se pudo abrir %s (error %d)" % [path, err]
	dlg.title = "Project Nexus"
	add_child(dlg)
	dlg.popup_centered()


# ---------------------------------------------------------------------------
# Entrance
# ---------------------------------------------------------------------------

func _entrance_anim() -> void:
	if UIFx.reduced_motion:
		return
	modulate.a = 0.0
	UIFx.fade_in(self, 0.30)
	_start_logo_fx()
	if commander_art != null:
		commander_art.modulate.a = 0.0
		var t := create_tween()
		t.tween_property(commander_art, "modulate:a", 1.0, 0.5).set_delay(0.2)
	for i in range(_menu_buttons.size()):
		var btn := _menu_buttons[i]
		btn.modulate.a = 0.0
		var start := btn.position
		var t2 := btn.create_tween()
		t2.tween_interval(0.06 + 0.05 * i)
		t2.tween_property(btn, "modulate:a", 1.0, 0.18)
