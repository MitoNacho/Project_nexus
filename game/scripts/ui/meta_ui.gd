class_name MetaUI
extends Control

## Meta hub: collection, deck builder, card packs and progression.
##
## Presentation layer only. Every value shown here comes from the existing
## systems (CardDatabase, CollectionSystem, DeckSystem, EconomySystem,
## ProgressionSystem); this screen never redefines gameplay rules.

const CardViewScene = preload("res://scenes/components/card_view.tscn")
const CardDatabaseScript = preload("res://scripts/cards/card_database.gd")
const CollectionSystemScript = preload("res://scripts/systems/collection_system.gd")
const DeckSystemScript = preload("res://scripts/systems/deck_system.gd")
const EconomySystemScript = preload("res://scripts/systems/economy_system.gd")
const PackSystemScript = preload("res://scripts/systems/pack_system.gd")
const ProgressionSystemScript = preload("res://scripts/systems/progression_system.gd")
const SettingsSystemScript = preload("res://scripts/systems/settings_system.gd")

const TABS := ["collection", "decks", "packs", "missions"]

const DEV_TEST_DECK_TAG := "dev_test_deck_v1"
const DEV_TEST_DECKS := [
	{
		"id": "dev_test_une",
		"name": "U.N.E. — Escuadrón de Vanguardia",
		"faction": "UNE",
		"tag": DEV_TEST_DECK_TAG,
		"new_cards": [
			"une_vanguard_scout", "une_assault_rifleman", "une_field_medic", "une_tactical_officer", "une_heavy_gunner",
			"une_infiltration_commando", "une_armored_guardian", "une_orbital_sniper", "une_siege_tank", "une_war_machine"
		],
		"extra_cards": [
			"une_soldier", "une_marine", "une_sniper", "une_shield_guard", "une_repair_nanites",
			"une_orbital_strike", "une_supply_drop", "une_soldier", "une_marine", "une_shield_guard"
		],
	},
	{
		"id": "dev_test_xenos",
		"name": "XENOS — Enjambre Evolutivo",
		"faction": "XENOS",
		"tag": DEV_TEST_DECK_TAG,
		"new_cards": [
			"xenos_parasitic_larva", "xenos_swarm_hatchling", "xenos_acid_spitter", "xenos_hunter_predator", "xenos_armored_beast",
			"xenos_devastator", "xenos_hive_queen", "xenos_corrosive_cloud", "xenos_swarm_alpha", "xenos_evolved_matriarch"
		],
		"extra_cards": [
			"xenos_larva", "xenos_broodling", "xenos_stinger", "xenos_acid_spray", "xenos_swarm_frenzy",
			"xenos_regeneration", "xenos_larva", "xenos_broodling", "xenos_stinger", "xenos_acid_spray"
		],
	},
	{
		"id": "dev_test_nexus",
		"name": "NEXUS — Protocolo Singularidad",
		"faction": "NEXUS",
		"tag": DEV_TEST_DECK_TAG,
		"new_cards": [
			"nexus_scout_drone", "nexus_synthetic_unit", "nexus_combat_drone", "nexus_systems_engineer", "nexus_data_guardian",
			"nexus_mechanical_replicator", "nexus_intelligence_core", "nexus_autonomous_sentinel", "nexus_architect", "nexus_prime"
		],
		"extra_cards": [
			"nexus_drone", "nexus_assembler", "nexus_sentinel", "nexus_guardian", "nexus_pulse",
			"nexus_reboot", "nexus_data_surge", "nexus_drone", "nexus_assembler", "nexus_sentinel"
		],
	},
]

static var pending_tab: String = ""
static var pending_notice: String = ""

var db
var collection
var decks
var economy
var progression
var settings

# Header
var balance_label: Label
var profile_label: Label
var status_label: Label
var tab_buttons: Dictionary = {}
var panels: Dictionary = {}
var active_tab: String = "collection"

# Collection
var collection_grid: GridContainer
var collection_card_scale: float = 1.52
var collection_layout: BoxContainer
var collection_grid_column: VBoxContainer
var collection_preview_column: VBoxContainer
var search_edit: LineEdit
var faction_filter: OptionButton
var rarity_filter: OptionButton
var type_filter: OptionButton
var collection_count_label: Label
var preview_card_view
var preview_name_label: Label
var preview_meta_label: Label
var preview_owned_label: Label
var preview_text_label: RichTextLabel
var preview_inspect_btn: Button
var selected_preview: Dictionary = {}
var dev_mode_toggle: CheckButton = null

# Deck builder
var deck_list: ItemList
var deck_name_edit: LineEdit
var deck_faction_option: OptionButton
var deck_count_label: Label
var deck_cards_list: ItemList
var deck_catalog_box: VBoxContainer
var deck_detail_title: Label
var deck_validation_label: Label
var deck_delete_dialog: ConfirmationDialog
var _deck_panel_layout: BoxContainer
var _deck_panel_scroll: ScrollContainer
var _deck_column_frames: Array[PanelContainer] = []
var _pending_delete_id: String = ""

# Packs
var pack_price_label: Label
var pack_buy_btn: Button
var pack_art: TextureRect
var pack_results_box: HBoxContainer
var pack_results_hint: Label
var _pack_busy: bool = false
var _pack_reveal_layer: Control
var _pack_reveal_cards: Array[Dictionary] = []
var _pack_reveal_index: int = 0
var _pack_reveal_card_view: Control
var _pack_reveal_title: Label
var _pack_reveal_counter: Label
var _pack_reveal_prev: Button
var _pack_reveal_next: Button

# Missions
var missions_box: VBoxContainer

# Overlays
var fx_layer: Control
var _overlay: Control


func _ready() -> void:
	UITheme.apply_theme(self)
	_load_systems()
	_build_ui()
	var requested: String = UITheme.pending_meta_tab
	UITheme.pending_meta_tab = ""
	if not panels.has(requested):
		requested = "collection"
	_show_tab(requested)
	get_viewport().size_changed.connect(_on_collection_viewport_resized)
	call_deferred("_update_collection_layout")
	if UITheme.pending_meta_notice != "":
		_set_status(UITheme.pending_meta_notice, UITheme.COLOR_GOLD)
		UITheme.pending_meta_notice = ""
	UIFx.fade_in(self, 0.22)


# ---------------------------------------------------------------------------
# Data
# ---------------------------------------------------------------------------

func _load_systems() -> void:
	db = CardDatabaseScript.new()
	db.load_from_file("res://data/cards/core_set.json")
	collection = CollectionSystemScript.new()
	collection.load_state()
	decks = DeckSystemScript.new()
	decks.load_state()
	economy = EconomySystemScript.new()
	economy.load_config("res://data/economy_config.json")
	economy.load_state()
	progression = ProgressionSystemScript.new()
	progression.load_state()
	settings = SettingsSystemScript.load_and_apply()
	_ensure_starter_profile()


func _ensure_starter_profile() -> void:
	# New or incomplete local profiles receive the basic starter pool so the
	# deck builder is usable offline. Existing progress is never removed.
	if collection.unique_cards() < 4:
		var starter: Array = []
		for card in db.get_all_cards():
			var rarity: String = str((card as Dictionary).get("rarity", ""))
			if rarity == "common" or rarity == "rare":
				starter.append(str((card as Dictionary).get("id", "")))
		collection.grant_starter_collection(starter)
		collection.save_state()

	var created := false
	for faction in ["UNE", "XENOS", "NEXUS"]:
		if _has_valid_deck_for(faction):
			continue
		var ids := _auto_deck_ids(faction)
		if ids.size() == 30:
			decks.create_deck(_default_deck_name(faction), faction, ids)
			created = true
	var test_decks_changed := _ensure_dev_test_decks()
	if created or test_decks_changed:
		decks.save_state()

	# Keep the selected deck valid for combat.
	var selected: Dictionary = decks.get_selected_deck()
	if selected.is_empty() or int((selected.get("cards", []) as Array).size()) != 30:
		for deck in decks.list_decks():
			var d: Dictionary = deck
			if int((d.get("cards", []) as Array).size()) == 30:
				decks.select_deck(str(d.get("id", "")))
				decks.save_state()
				break


func _has_valid_deck_for(faction: String) -> bool:
	for deck in decks.list_decks():
		var d: Dictionary = deck
		if str(d.get("faction", "")) == faction and int((d.get("cards", []) as Array).size()) == 30:
			return true
	return false


func _default_deck_name(faction: String) -> String:
	match faction:
		"UNE":
			return "Escuadrón U.N.E."
		"XENOS":
			return "Enjambre XENOS"
		"NEXUS":
			return "Protocolo NEXUS"
		_:
			return "Mazo %s" % faction


func _auto_deck_ids(faction: String) -> Array:
	var pool: Array = []
	for card_any in db.get_all_cards():
		var card: Dictionary = card_any
		var cf: String = str(card.get("faction", ""))
		if cf == faction or cf == "NEUTRAL":
			pool.append(card)
	pool.sort_custom(func(a, b):
		var da: Dictionary = a
		var dbb: Dictionary = b
		var ta: int = 0 if str(da.get("type", "")) == "unit" else 1
		var tb: int = 0 if str(dbb.get("type", "")) == "unit" else 1
		if ta != tb:
			return ta < tb
		return int(da.get("cost", 0)) < int(dbb.get("cost", 0)))
	var out: Array = []
	for card_any in pool:
		var card: Dictionary = card_any
		var cid: String = str(card.get("id", ""))
		var owned: int = _available_count_for_deck(cid)
		if owned <= 0:
			continue
		var max_copies: int = 1 if str(card.get("rarity", "")) == "legendary" else 2
		var copies: int = mini(max_copies, owned)
		for i in range(copies):
			if out.size() >= DeckSystem.MAX_DECK_SIZE:
				break
			out.append(cid)
		if out.size() >= DeckSystem.MAX_DECK_SIZE:
			break
	return out


func _dev_unlock_enabled() -> bool:
	return settings != null and settings.dev_unlock_all_cards()


func _available_count_for_deck(card_id: String) -> int:
	return collection.get_available_count(card_id, _dev_unlock_enabled(), 2)


func _is_card_available(card_id: String) -> bool:
	return collection.is_card_available(card_id, _dev_unlock_enabled())


func _build_dev_test_deck_cards(spec: Dictionary) -> Array:
	var out: Array = []
	for raw in spec.get("new_cards", []):
		var cid := str(raw)
		if not db.has_card(cid):
			push_warning("Dev test deck missing card: %s" % cid)
			return []
		out.append(cid)
		out.append(cid)
	for raw in spec.get("extra_cards", []):
		var cid := str(raw)
		if not db.has_card(cid):
			push_warning("Dev test deck missing extra card: %s" % cid)
			return []
		out.append(cid)
	if out.size() != DeckSystem.MAX_DECK_SIZE:
		push_warning("Dev test deck wrong size for %s: %d" % [str(spec.get("id", "")), out.size()])
		return []
	return out


func _find_dev_test_deck(spec: Dictionary) -> Dictionary:
	var target_id := str(spec.get("id", ""))
	var target_name := str(spec.get("name", ""))
	for deck_any in decks.list_decks():
		var deck: Dictionary = deck_any
		if str(deck.get("id", "")) == target_id:
			return deck
		if str(deck.get("dev_tag", "")) == DEV_TEST_DECK_TAG and str(deck.get("name", "")) == target_name:
			return deck
	return {}


func _ensure_dev_test_decks() -> bool:
	var changed := false
	for spec_any in DEV_TEST_DECKS:
		var spec: Dictionary = spec_any
		var cards := _build_dev_test_deck_cards(spec)
		if cards.is_empty():
			continue
		var existing := _find_dev_test_deck(spec)
		if existing.is_empty():
			var deck := {
				"id": str(spec.get("id", "")),
				"name": str(spec.get("name", "")),
				"faction": str(spec.get("faction", "")),
				"cards": cards.duplicate(),
				"dev_tag": DEV_TEST_DECK_TAG,
			}
			decks.decks.append(deck)
			if decks.selected_deck_id == "":
				decks.selected_deck_id = str(deck.get("id", ""))
			changed = true
			continue
		var needs_update := str(existing.get("name", "")) != str(spec.get("name", "")) \
			or str(existing.get("faction", "")) != str(spec.get("faction", "")) \
			or str(existing.get("dev_tag", "")) != DEV_TEST_DECK_TAG \
			or (existing.get("cards", []) as Array) != cards
		if needs_update:
			for i in range(decks.decks.size()):
				var d: Dictionary = decks.decks[i]
				var same := str(d.get("id", "")) == str(existing.get("id", ""))
				if not same and str(d.get("dev_tag", "")) == DEV_TEST_DECK_TAG and str(d.get("name", "")) == str(spec.get("name", "")):
					same = true
				if same:
					d["id"] = str(existing.get("id", spec.get("id", "")))
					d["name"] = str(spec.get("name", ""))
					d["faction"] = str(spec.get("faction", ""))
					d["cards"] = cards.duplicate()
					d["dev_tag"] = DEV_TEST_DECK_TAG
					decks.decks[i] = d
					changed = true
					break
	return changed


func _save_progress() -> void:
	collection.save_state()
	decks.save_state()
	economy.save_state()
	progression.save_state()


func _set_status(text: String, color: Color = UITheme.COLOR_TEXT_DIM) -> void:
	if status_label == null:
		return
	status_label.text = text
	status_label.add_theme_color_override("font_color", color)


# ---------------------------------------------------------------------------
# Layout
# ---------------------------------------------------------------------------

func _build_ui() -> void:
	anchor_right = 1.0
	anchor_bottom = 1.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(UITheme.make_screen_background("res://assets/backgrounds/menu_bg.png",
		Color(0.01, 0.02, 0.05, 0.62)))
	var decoration := _build_decoration()
	add_child(decoration)

	var safe := MarginContainer.new()
	safe.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		safe.add_theme_constant_override("margin_" + side, 12)
	add_child(safe)

	var root_box := VBoxContainer.new()
	root_box.add_theme_constant_override("separation", 8)
	safe.add_child(root_box)

	root_box.add_child(_build_header())
	root_box.add_child(_build_tabs())

	var content := Control.new()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_box.add_child(content)

	panels["collection"] = _build_collection_panel()
	panels["decks"] = _build_decks_panel()
	panels["packs"] = _build_packs_panel()
	panels["missions"] = _build_missions_panel()
	for key in panels.keys():
		var panel: Control = panels[key]
		panel.set_anchors_preset(Control.PRESET_FULL_RECT)
		content.add_child(panel)

	status_label = UITheme.make_label("Sistemas en línea.", 15, UITheme.COLOR_TEXT_DIM)
	status_label.custom_minimum_size = Vector2(0, 24)
	status_label.clip_text = true
	root_box.add_child(status_label)

	fx_layer = Control.new()
	fx_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx_layer.z_index = 80
	add_child(fx_layer)

	decks.save_state()


func _build_decoration() -> Control:
	var layer := Control.new()
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top := ColorRect.new()
	top.color = UITheme.with_alpha(UITheme.COLOR_CYAN, 0.14)
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.custom_minimum_size = Vector2(0, 2)
	layer.add_child(top)
	var line := ColorRect.new()
	line.color = UITheme.with_alpha(UITheme.COLOR_VIOLET, 0.10)
	line.anchor_left = 0.0
	line.anchor_right = 1.0
	line.anchor_top = 0.985
	line.anchor_bottom = 0.985
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(line)
	return layer


func _build_header() -> Control:
	var panel := PanelContainer.new()
	var style := UITheme.panel_style(Color(0.03, 0.07, 0.14, 0.93), UITheme.with_alpha(UITheme.COLOR_CYAN, 0.35), 14, 1, 8)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", style)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	panel.add_child(row)

	var back := Button.new()
	back.text = "‹ MENÚ"
	back.custom_minimum_size = Vector2(84, 48)
	back.focus_mode = Control.FOCUS_NONE
	UITheme.style_button(back, "secondary")
	back.add_theme_font_size_override("font_size", UITheme.scale_font_size(15))
	back.pressed.connect(_on_back)
	row.add_child(back)

	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", -6)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.clip_contents = true
	titles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(titles)
	var title := UITheme.make_label("CENTRO DE MANDO", 22, UITheme.COLOR_TEXT, true)
	titles.add_child(title)
	var subtitle := UITheme.make_label("COLECCIÓN · MAZOS · SOBRES · MISIONES", 10,
		UITheme.COLOR_TEXT_DIM)
	titles.add_child(subtitle)

	var balance_chip := UITheme.make_stat_chip(UITheme.icon_path("credit"), "0", UITheme.COLOR_GOLD, 18)
	balance_chip.custom_minimum_size = Vector2(102, 48)
	row.add_child(balance_chip)
	balance_label = balance_chip.get_child(0).get_child(1)
	balance_label.custom_minimum_size = Vector2(56, 0)

	var profile_chip := PanelContainer.new()
	var pstyle := UITheme.panel_style(Color(0.02, 0.05, 0.1, 0.86), UITheme.with_alpha(UITheme.COLOR_CYAN, 0.4), 10, 1)
	pstyle.content_margin_left = 8
	pstyle.content_margin_right = 8
	pstyle.content_margin_top = 4
	pstyle.content_margin_bottom = 4
	profile_chip.add_theme_stylebox_override("panel", pstyle)
	row.add_child(profile_chip)
	var prow := HBoxContainer.new()
	prow.add_theme_constant_override("separation", 6)
	profile_chip.add_child(prow)
	prow.add_child(UITheme.make_icon(UITheme.icon_path("trophy"), 20))
	profile_label = UITheme.make_label("NV 1", 13, UITheme.COLOR_TEXT, true)
	prow.add_child(profile_label)

	var settings_btn := Button.new()
	settings_btn.text = "AJUSTES"
	settings_btn.custom_minimum_size = Vector2(84, 48)
	settings_btn.focus_mode = Control.FOCUS_NONE
	UITheme.style_button(settings_btn, "secondary")
	settings_btn.add_theme_font_size_override("font_size", UITheme.scale_font_size(14))
	settings_btn.pressed.connect(_open_settings)
	row.add_child(settings_btn)
	return panel


func _build_tabs() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var defs := [
		["collection", "COLECCIÓN"],
		["decks", "MAZOS"],
		["packs", "SOBRES"],
		["missions", "MISIONES"],
	]
	for entry in defs:
		var tab_id: String = str(entry[0])
		var btn := Button.new()
		btn.text = str(entry[1])
		btn.toggle_mode = true
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(0, 48)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.add_theme_font_size_override("font_size", UITheme.scale_font_size(17))
		UITheme.style_button(btn, "tab")
		btn.pressed.connect(_on_tab_pressed.bind(tab_id))
		row.add_child(btn)
		tab_buttons[tab_id] = btn
	return row


func _on_tab_pressed(tab_id: String) -> void:
	_show_tab(tab_id)


func _show_tab(tab_id: String) -> void:
	active_tab = tab_id
	for key in panels.keys():
		(panels[key] as Control).visible = key == tab_id
	for key in tab_buttons.keys():
		var btn: Button = tab_buttons[key]
		btn.button_pressed = key == tab_id
		UITheme.style_tab(btn, key == tab_id)
	_refresh_header()
	match tab_id:
		"collection":
			_refresh_collection()
		"decks":
			_refresh_decks()
		"packs":
			_refresh_packs()
		"missions":
			_refresh_missions()


# ---------------------------------------------------------------------------
# Collection
# ---------------------------------------------------------------------------

func _build_collection_panel() -> Control:
	collection_layout = BoxContainer.new()
	collection_layout.vertical = get_viewport_rect().size.x < 800.0
	collection_layout.add_theme_constant_override("separation", 10)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 2.6
	left.add_theme_constant_override("separation", 6)
	collection_grid_column = left
	collection_layout.add_child(left)

	var filters := HBoxContainer.new()
	filters.add_theme_constant_override("separation", 6)
	left.add_child(filters)

	search_edit = LineEdit.new()
	search_edit.placeholder_text = "Buscar carta..."
	search_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search_edit.custom_minimum_size = Vector2(112, 48)
	UITheme.style_line_edit(search_edit)
	search_edit.text_changed.connect(func(_t: String): _refresh_collection())
	filters.add_child(search_edit)

	faction_filter = OptionButton.new()
	for label in ["Todas", "UNE", "XENOS", "NEXUS", "NEUTRAL"]:
		faction_filter.add_item(label)
	faction_filter.custom_minimum_size = Vector2(96, 48)
	UITheme.style_option(faction_filter)
	faction_filter.item_selected.connect(func(_i: int): _refresh_collection())
	filters.add_child(faction_filter)

	rarity_filter = OptionButton.new()
	for label in ["Todas", "Común", "Rara", "Épica", "Legendaria"]:
		rarity_filter.add_item(label)
	rarity_filter.custom_minimum_size = Vector2(100, 48)
	UITheme.style_option(rarity_filter)
	rarity_filter.add_theme_font_size_override("font_size", UITheme.scale_font_size(14))
	rarity_filter.item_selected.connect(func(_i: int): _refresh_collection())
	filters.add_child(rarity_filter)

	type_filter = OptionButton.new()
	for label in ["Todo", "Unidad", "Tecnología"]:
		type_filter.add_item(label)
	type_filter.custom_minimum_size = Vector2(108, 48)
	UITheme.style_option(type_filter)
	type_filter.add_theme_font_size_override("font_size", UITheme.scale_font_size(14))
	type_filter.item_selected.connect(func(_i: int): _refresh_collection())
	filters.add_child(type_filter)

	collection_count_label = UITheme.make_label("0 cartas", 13, UITheme.COLOR_TEXT_FAINT)
	left.add_child(collection_count_label)

	var dev_row := HBoxContainer.new()
	dev_row.add_theme_constant_override("separation", 8)
	left.add_child(dev_row)
	dev_mode_toggle = CheckButton.new()
	dev_mode_toggle.text = "MODO DESARROLLADOR: TODAS LAS CARTAS"
	dev_mode_toggle.focus_mode = Control.FOCUS_NONE
	dev_mode_toggle.button_pressed = _dev_unlock_enabled()
	dev_mode_toggle.add_theme_font_size_override("font_size", UITheme.scale_font_size(13))
	dev_mode_toggle.toggled.connect(_on_dev_mode_toggled)
	dev_row.add_child(dev_mode_toggle)
	var dev_hint := UITheme.make_label("Solo pruebas locales. No modifica la colección real.", 11, UITheme.COLOR_TEXT_FAINT)
	dev_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	dev_row.add_child(dev_hint)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UITheme.style_scroll(scroll)
	left.add_child(scroll)
	collection_grid = GridContainer.new()
	collection_grid.columns = 2
	collection_grid.add_theme_constant_override("h_separation", 8)
	collection_grid.add_theme_constant_override("v_separation", 8)
	collection_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var grid_center := CenterContainer.new()
	grid_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_center.add_child(collection_grid)
	scroll.add_child(grid_center)

	var right := VBoxContainer.new()
	# Keep the preview column compact enough to fit beside the three-column
	# collection grid on a 720 px portrait canvas, including the safe margins.
	right.custom_minimum_size = Vector2(0 if collection_layout.vertical else 198, 0)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL if collection_layout.vertical else Control.SIZE_FILL
	right.add_theme_constant_override("separation", 4)
	collection_preview_column = right
	collection_layout.add_child(right)

	var preview_panel := PanelContainer.new()
	preview_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var pstyle := UITheme.panel_style(Color(0.03, 0.07, 0.13, 0.94), UITheme.with_alpha(UITheme.COLOR_VIOLET, 0.45), 14, 1, 6)
	pstyle.content_margin_left = 8
	pstyle.content_margin_right = 8
	pstyle.content_margin_top = 8
	pstyle.content_margin_bottom = 8
	preview_panel.add_theme_stylebox_override("panel", pstyle)
	right.add_child(preview_panel)

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 5)
	pv.alignment = BoxContainer.ALIGNMENT_CENTER
	preview_panel.add_child(pv)
	pv.add_child(UITheme.make_label("FICHA SELECCIONADA", 12, UITheme.COLOR_VIOLET, true))

	var card_center := CenterContainer.new()
	pv.add_child(card_center)
	preview_card_view = CardViewScene.instantiate()
	preview_card_view.set_ui_scale(0.98)
	card_center.add_child(preview_card_view)

	preview_name_label = UITheme.make_label("Selecciona una carta", 17, UITheme.COLOR_TEXT, true)
	preview_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	preview_name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pv.add_child(preview_name_label)
	preview_meta_label = UITheme.make_label("", 12, UITheme.COLOR_TEXT_DIM)
	preview_meta_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	preview_meta_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pv.add_child(preview_meta_label)
	preview_owned_label = UITheme.make_label("", 13, UITheme.COLOR_GOLD, true)
	preview_owned_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pv.add_child(preview_owned_label)
	preview_text_label = UITheme.make_rich_label("", 13, Color(0.86, 0.92, 1.0, 0.95))
	preview_text_label.custom_minimum_size = Vector2(0, 58)
	preview_text_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pv.add_child(preview_text_label)
	preview_inspect_btn = Button.new()
	preview_inspect_btn.text = "VER CARTA"
	preview_inspect_btn.custom_minimum_size = Vector2(0, 48)
	preview_inspect_btn.focus_mode = Control.FOCUS_NONE
	UITheme.style_button(preview_inspect_btn, "secondary")
	preview_inspect_btn.add_theme_font_size_override("font_size", UITheme.scale_font_size(15))
	preview_inspect_btn.pressed.connect(func():
		if not selected_preview.is_empty():
			_open_card_overlay(selected_preview))
	pv.add_child(preview_inspect_btn)
	return collection_layout


func _refresh_collection() -> void:
	if collection_grid == null:
		return
	_update_collection_layout()
	for child in collection_grid.get_children():
		collection_grid.remove_child(child)
		child.queue_free()

	var query := ""
	if search_edit != null:
		query = search_edit.text.strip_edges().to_lower()
	var faction := "Todas"
	if faction_filter != null:
		faction = faction_filter.get_item_text(faction_filter.selected)
	var rarity_idx := 0
	if rarity_filter != null:
		rarity_idx = rarity_filter.selected
	var rarity_keys := ["", "common", "rare", "epic", "legendary"]
	var rarity := ""
	if rarity_idx >= 0 and rarity_idx < rarity_keys.size():
		rarity = rarity_keys[rarity_idx]
	var ctype := ""
	if type_filter != null:
		ctype = ["", "unit", "technology"][type_filter.selected]

	var shown := 0
	var owned_unique := 0
	var total_cards: int = collection.total_cards()
	var dev_unlock := _dev_unlock_enabled()
	for card_any in db.get_all_cards():
		var card: Dictionary = card_any
		var cid: String = str(card.get("id", ""))
		var cf: String = str(card.get("faction", ""))
		if faction != "Todas" and cf != faction:
			continue
		if rarity != "" and str(card.get("rarity", "")) != rarity:
			continue
		if ctype != "" and str(card.get("type", "")) != ctype:
			continue
		var name_l := str(card.get("name", "")).to_lower()
		if query != "" and not name_l.contains(query) and not cid.to_lower().contains(query):
			continue
		shown += 1
		var owned: int = collection.get_count(cid)
		var available: bool = owned > 0 or dev_unlock
		if owned > 0:
			owned_unique += 1
		var cv = CardViewScene.instantiate()
		collection_grid.add_child(cv)
		cv.set_ui_scale(collection_card_scale)
		cv.set_card(card, -1)
		cv.set_owned(owned)
		cv.set_playable(available)
		cv.card_pressed.connect(_on_collection_card_pressed.bind(card))
		cv.card_inspect_requested.connect(_open_card_overlay)
		if dev_unlock and owned <= 0:
			cv.tooltip_text = "Desbloqueada por modo desarrollador (no poseída)"
		elif owned <= 0:
			cv.tooltip_text = "No poseída · consíguela en sobres"

	var mode_note := " · DEV: todas disponibles" if dev_unlock else ""
	collection_count_label.text = "%d cartas · %d únicas poseídas · %d totales%s" % [shown, owned_unique, total_cards, mode_note]
	if selected_preview.is_empty() or not _matches_filters(selected_preview, faction, rarity, ctype, query):
		var first: Dictionary = {}
		for card_any in db.get_all_cards():
			var card: Dictionary = card_any
			if _matches_filters(card, faction, rarity, ctype, query):
				first = card
				break
		if not first.is_empty():
			_show_preview(first)
		else:
			selected_preview = {}
			preview_name_label.text = "Sin resultados"
			preview_meta_label.text = ""
			preview_owned_label.text = ""
			preview_text_label.text = ""
	elif not selected_preview.is_empty():
		_show_preview(selected_preview)


func _update_collection_layout() -> void:
	if collection_grid == null:
		return
	var viewport_width := get_viewport_rect().size.x
	collection_card_scale = 1.52 if viewport_width >= 800.0 else 1.24
	collection_layout.vertical = viewport_width < 800.0
	# In portrait the grid stacks above the preview, so its column must claim
	# the remaining vertical space; otherwise the scroll collapses to 0 px.
	collection_grid_column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	collection_preview_column.custom_minimum_size.x = 0.0 if collection_layout.vertical else 198.0
	collection_preview_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL if collection_layout.vertical else Control.SIZE_FILL
	var grid_lane_width := viewport_width - 24.0
	if not collection_layout.vertical:
		grid_lane_width -= 10.0 + 198.0
	var card_width := 176.0 * collection_card_scale
	var columns := maxi(1, floori((grid_lane_width + 8.0) / (card_width + 8.0)))
	if collection_grid.columns != columns:
		collection_grid.columns = columns
	for child in collection_grid.get_children():
		if child.has_method("set_ui_scale"):
			child.set_ui_scale(collection_card_scale)


func _on_collection_viewport_resized() -> void:
	_update_collection_layout()
	_update_deck_panel_layout()


func _matches_filters(card: Dictionary, faction: String, rarity: String, ctype: String, query: String) -> bool:
	if faction != "Todas" and str(card.get("faction", "")) != faction:
		return false
	if rarity != "" and str(card.get("rarity", "")) != rarity:
		return false
	if ctype != "" and str(card.get("type", "")) != ctype:
		return false
	if query != "":
		var name_l := str(card.get("name", "")).to_lower()
		var id_l := str(card.get("id", "")).to_lower()
		if not name_l.contains(query) and not id_l.contains(query):
			return false
	return true


func _on_collection_card_pressed(_index: int, card: Dictionary) -> void:
	_show_preview(card)
	if UIFx.reduced_motion:
		return
	UIFx.pulse(preview_card_view, 1.03, 0.2)


func _show_preview(card: Dictionary) -> void:
	selected_preview = card.duplicate(true)
	preview_card_view.set_card(selected_preview, -1)
	var cid: String = str(card.get("id", ""))
	var owned: int = collection.get_count(cid)
	var dev_unlock := _dev_unlock_enabled()
	preview_card_view.set_owned(owned)
	preview_card_view.set_playable(owned > 0 or dev_unlock)
	preview_name_label.text = str(card.get("name", "Carta"))
	var faction: String = str(card.get("faction", "NEUTRAL")).to_upper()
	var rarity: String = str(card.get("rarity", "common")).to_lower()
	var ctype: String = str(card.get("type", "unit")).to_lower()
	preview_meta_label.text = "%s · %s · %s" % [
		UITheme.faction_name(faction), UITheme.type_name(ctype), UITheme.rarity_name(rarity)]
	preview_meta_label.add_theme_color_override("font_color", UITheme.rarity_color(rarity))
	if owned > 0:
		preview_owned_label.text = "POSEÍDAS: %d" % owned
		preview_owned_label.add_theme_color_override("font_color", UITheme.COLOR_GOLD)
	elif dev_unlock:
		preview_owned_label.text = "DISPONIBLE POR MODO DESARROLLADOR (no poseída)"
		preview_owned_label.add_theme_color_override("font_color", UITheme.COLOR_CYAN)
	else:
		preview_owned_label.text = "POSEÍDAS: 0"
		preview_owned_label.add_theme_color_override("font_color", UITheme.COLOR_RED)
	var body: String = str(card.get("text", "")).strip_edges()
	if body == "":
		body = "Sin efecto adicional."
	preview_text_label.text = body


func _open_card_overlay(card: Dictionary) -> void:
	if _overlay != null and is_instance_valid(_overlay):
		return
	var cid: String = str(card.get("id", ""))
	_overlay = UIOverlay.open_card(self, card, 1.55, collection.get_count(cid))


# ---------------------------------------------------------------------------
# Deck builder
# ---------------------------------------------------------------------------

func _build_decks_panel() -> Control:
	_deck_panel_scroll = ScrollContainer.new()
	_deck_panel_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_deck_panel_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	UITheme.style_scroll(_deck_panel_scroll)
	_deck_panel_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_deck_panel_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_deck_panel_layout = BoxContainer.new()
	_deck_panel_layout.add_theme_constant_override("separation", 12)
	_deck_panel_layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_deck_panel_layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_deck_panel_scroll.add_child(_deck_panel_layout)

	# Deck list column
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 8)
	_deck_panel_layout.add_child(_make_deck_column_frame(left, UITheme.COLOR_CYAN))
	left.add_child(_section_title("TUS MAZOS", UITheme.COLOR_CYAN))
	deck_list = ItemList.new()
	deck_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	deck_list.custom_minimum_size = Vector2(0, 280)
	deck_list.add_theme_font_size_override("font_size", UITheme.scale_font_size(20))
	deck_list.add_theme_constant_override("v_separation", 6)
	deck_list.add_theme_color_override("font_color", UITheme.COLOR_TEXT)
	deck_list.add_theme_color_override("font_selected_color", Color.WHITE)
	deck_list.add_theme_stylebox_override("panel", UITheme.panel_style(Color("081321"), Color("29415c"), 12, 1))
	deck_list.add_theme_stylebox_override("selected", UITheme.panel_style(Color("123553"), UITheme.COLOR_CYAN, 10, 2))
	deck_list.add_theme_stylebox_override("selected_focus", UITheme.panel_style(Color("123553"), UITheme.COLOR_CYAN, 10, 2))
	deck_list.item_selected.connect(func(_i: int): _refresh_deck_detail(); _refresh_deck_catalog())
	left.add_child(deck_list)

	var left_row := HBoxContainer.new()
	left_row.add_theme_constant_override("separation", 5)
	left.add_child(left_row)
	var new_btn := Button.new()
	new_btn.text = "NUEVO"
	new_btn.custom_minimum_size = Vector2(0, 56)
	new_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	new_btn.focus_mode = Control.FOCUS_NONE
	UITheme.style_button(new_btn, "secondary")
	new_btn.add_theme_font_size_override("font_size", UITheme.scale_font_size(17))
	new_btn.pressed.connect(_on_new_deck)
	left_row.add_child(new_btn)
	var del_btn := Button.new()
	del_btn.text = "BORRAR"
	del_btn.custom_minimum_size = Vector2(0, 56)
	del_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	del_btn.focus_mode = Control.FOCUS_NONE
	UITheme.style_button(del_btn, "danger")
	del_btn.add_theme_font_size_override("font_size", UITheme.scale_font_size(17))
	del_btn.pressed.connect(_on_delete_deck)
	left_row.add_child(del_btn)

	var use_btn := Button.new()
	use_btn.text = "USAR EN COMBATE"
	use_btn.custom_minimum_size = Vector2(0, 58)
	use_btn.focus_mode = Control.FOCUS_NONE
	UITheme.style_button(use_btn, "primary")
	use_btn.add_theme_font_size_override("font_size", UITheme.scale_font_size(18))
	use_btn.pressed.connect(_on_select_deck)
	left.add_child(use_btn)

	# Editor column
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.size_flags_stretch_ratio = 1.15
	mid.add_theme_constant_override("separation", 8)
	_deck_panel_layout.add_child(_make_deck_column_frame(mid, UITheme.COLOR_VIOLET))
	deck_detail_title = _section_title("EDITOR", UITheme.COLOR_CYAN)
	mid.add_child(deck_detail_title)
	deck_name_edit = LineEdit.new()
	deck_name_edit.placeholder_text = "Nombre del mazo"
	deck_name_edit.custom_minimum_size = Vector2(0, 48)
	UITheme.style_line_edit(deck_name_edit)
	mid.add_child(deck_name_edit)

	var fac_row := HBoxContainer.new()
	fac_row.add_theme_constant_override("separation", 6)
	mid.add_child(fac_row)
	deck_faction_option = OptionButton.new()
	for label in ["UNE", "XENOS", "NEXUS"]:
		deck_faction_option.add_item(label)
	deck_faction_option.custom_minimum_size = Vector2(116, 48)
	UITheme.style_option(deck_faction_option)
	fac_row.add_child(deck_faction_option)
	deck_count_label = UITheme.make_label("0 / 30", 20, UITheme.COLOR_GOLD, true)
	deck_count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	fac_row.add_child(deck_count_label)
	fac_row.add_child(UITheme.make_hspacer())

	deck_cards_list = ItemList.new()
	deck_cards_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	deck_cards_list.custom_minimum_size = Vector2(0, 240)
	deck_cards_list.add_theme_font_size_override("font_size", UITheme.scale_font_size(19))
	deck_cards_list.add_theme_constant_override("v_separation", 5)
	deck_cards_list.add_theme_color_override("font_color", UITheme.COLOR_TEXT)
	deck_cards_list.add_theme_stylebox_override("panel", UITheme.panel_style(Color("081321"), Color("4b385e"), 12, 1))
	deck_cards_list.add_theme_stylebox_override("selected", UITheme.panel_style(Color("29213f"), UITheme.COLOR_VIOLET, 10, 2))
	deck_cards_list.add_theme_stylebox_override("selected_focus", UITheme.panel_style(Color("29213f"), UITheme.COLOR_VIOLET, 10, 2))
	mid.add_child(deck_cards_list)

	deck_validation_label = UITheme.make_label("", 16, UITheme.COLOR_TEXT_FAINT)
	deck_validation_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	deck_validation_label.custom_minimum_size = Vector2(0, 28)
	mid.add_child(deck_validation_label)

	var edit_actions := HBoxContainer.new()
	edit_actions.add_theme_constant_override("separation", 5)
	mid.add_child(edit_actions)
	var auto_btn := Button.new()
	auto_btn.text = "AUTOCOMPLETAR"
	auto_btn.custom_minimum_size = Vector2(0, 56)
	auto_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	auto_btn.focus_mode = Control.FOCUS_NONE
	UITheme.style_button(auto_btn, "secondary")
	auto_btn.add_theme_font_size_override("font_size", UITheme.scale_font_size(17))
	auto_btn.pressed.connect(_on_autocomplete_deck)
	edit_actions.add_child(auto_btn)
	var remove_btn := Button.new()
	remove_btn.text = "QUITAR"
	remove_btn.custom_minimum_size = Vector2(0, 56)
	remove_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	remove_btn.focus_mode = Control.FOCUS_NONE
	UITheme.style_button(remove_btn, "secondary")
	remove_btn.add_theme_font_size_override("font_size", UITheme.scale_font_size(17))
	remove_btn.pressed.connect(_on_remove_from_deck)
	edit_actions.add_child(remove_btn)
	var save_btn := Button.new()
	save_btn.text = "GUARDAR"
	save_btn.custom_minimum_size = Vector2(0, 56)
	save_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_btn.focus_mode = Control.FOCUS_NONE
	UITheme.style_button(save_btn, "primary")
	save_btn.add_theme_font_size_override("font_size", UITheme.scale_font_size(17))
	save_btn.pressed.connect(_on_save_deck)
	edit_actions.add_child(save_btn)

	# Catalog column
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 1.05
	right.add_theme_constant_override("separation", 8)
	_deck_panel_layout.add_child(_make_deck_column_frame(right, UITheme.COLOR_GREEN))
	right.add_child(_section_title("AÑADIR DESDE COLECCIÓN", UITheme.COLOR_CYAN))
	var hint := UITheme.make_label("Toca una carta para verla ampliada. Usa + para añadirla al mazo.", 16, UITheme.COLOR_TEXT_FAINT)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(hint)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UITheme.style_scroll(scroll)
	right.add_child(scroll)
	deck_catalog_box = VBoxContainer.new()
	deck_catalog_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deck_catalog_box.add_theme_constant_override("separation", 4)
	scroll.add_child(deck_catalog_box)

	deck_delete_dialog = ConfirmationDialog.new()
	deck_delete_dialog.title = "Eliminar mazo"
	deck_delete_dialog.ok_button_text = "ELIMINAR"
	deck_delete_dialog.cancel_button_text = "CANCELAR"
	deck_delete_dialog.confirmed.connect(_confirm_delete_deck)
	add_child(deck_delete_dialog)
	_update_deck_panel_layout()
	return _deck_panel_scroll


func _make_deck_column_frame(content: Control, accent: Color) -> PanelContainer:
	var frame := PanelContainer.new()
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var frame_color := UITheme.with_alpha(accent, 0.42)
	frame.add_theme_stylebox_override("panel", UITheme.panel_style(
		Color("07111d"), frame_color, 14, 1, 5))
	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 9)
	frame.add_child(margin)
	margin.add_child(content)
	_deck_column_frames.append(frame)
	return frame


func _update_deck_panel_layout() -> void:
	if _deck_panel_layout == null or _deck_panel_scroll == null:
		return
	var stacked := get_viewport_rect().size.x < 800.0
	_deck_panel_layout.vertical = stacked
	_deck_panel_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if stacked else ScrollContainer.SCROLL_MODE_DISABLED
	if _deck_column_frames.size() == 3:
		_deck_column_frames[0].custom_minimum_size.x = 0.0 if stacked else 252.0
		_deck_column_frames[1].custom_minimum_size.x = 0.0 if stacked else 0.0
		_deck_column_frames[2].custom_minimum_size.x = 0.0 if stacked else 0.0


func _section_title(text: String, color: Color) -> Label:
	var label := UITheme.make_label(text, 18, color, true)
	label.uppercase = true
	return label


func _current_deck_id() -> String:
	if deck_list == null:
		return ""
	var selected: PackedInt32Array = deck_list.get_selected_items()
	if selected.size() == 0:
		return ""
	return str(deck_list.get_item_metadata(selected[0]))


func _current_deck() -> Dictionary:
	var id := _current_deck_id()
	if id == "":
		return {}
	return decks.get_deck(id)


func _refresh_decks(select_id: String = "") -> void:
	if deck_list == null:
		return
	deck_list.clear()
	var list: Array = decks.list_decks()
	var want := select_id
	if want == "":
		want = decks.selected_deck_id
	var selected_idx := -1
	for i in range(list.size()):
		var deck: Dictionary = list[i]
		var id: String = str(deck.get("id", ""))
		var mark := "★ " if id == want else "   "
		var count: int = int((deck.get("cards", []) as Array).size())
		deck_list.add_item("%s%s  (%d/30)" % [mark, str(deck.get("name", id)), count])
		deck_list.set_item_metadata(i, id)
		if id == want:
			selected_idx = i
	if selected_idx < 0 and list.size() > 0:
		selected_idx = 0
	if selected_idx >= 0:
		deck_list.select(selected_idx)
	_refresh_deck_detail()
	_refresh_deck_catalog()


func _refresh_deck_detail() -> void:
	if deck_cards_list == null:
		return
	deck_cards_list.clear()
	var deck := _current_deck()
	if deck.is_empty():
		deck_name_edit.text = ""
		deck_count_label.text = "0 / 30"
		deck_validation_label.text = "Selecciona o crea un mazo."
		deck_detail_title.text = "EDITOR"
		return
	deck_name_edit.text = str(deck.get("name", ""))
	var faction: String = str(deck.get("faction", "UNE"))
	for i in range(deck_faction_option.item_count):
		if deck_faction_option.get_item_text(i) == faction:
			deck_faction_option.select(i)
	var cards: Array = deck.get("cards", [])
	var counts: Dictionary = {}
	for raw in cards:
		var cid: String = str(raw)
		counts[cid] = int(counts.get(cid, 0)) + 1
	var ordered := counts.keys()
	ordered.sort()
	for cid_any in ordered:
		var cid: String = str(cid_any)
		var card: Dictionary = db.get_card(cid)
		var cname: String = str(card.get("name", cid))
		var cost: int = int(card.get("cost", 0))
		deck_cards_list.add_item("%s  ·  coste %d  ×%d" % [cname, cost, int(counts[cid])])
	var total := cards.size()
	deck_count_label.text = "%d / 30" % total
	deck_count_label.add_theme_color_override("font_color",
		UITheme.COLOR_GREEN if total == 30 else UITheme.COLOR_GOLD)
	deck_detail_title.text = "EDITOR · %s" % faction
	_validate_current_deck(false)


func _validate_current_deck(announce: bool) -> void:
	var deck := _current_deck()
	if deck.is_empty():
		deck_validation_label.text = ""
		return
	var candidate := deck.duplicate(true)
	candidate["name"] = deck_name_edit.text.strip_edges()
	candidate["faction"] = deck_faction_option.get_item_text(deck_faction_option.selected)
	var result: Dictionary = decks.validate_deck(candidate, db, collection, _dev_unlock_enabled())
	if bool(result.get("ok", false)):
		deck_validation_label.text = "Mazo válido · listo para combate."
		deck_validation_label.add_theme_color_override("font_color", UITheme.COLOR_GREEN)
		if announce:
			_set_status("Mazo válido y guardado.", UITheme.COLOR_GREEN)
	else:
		var errors: Array = result.get("errors", [])
		var first: String = _deck_error_text(str(errors[0])) if errors.size() > 0 else "mazo incompleto"
		deck_validation_label.text = "Pendiente: %s" % first
		deck_validation_label.add_theme_color_override("font_color", UITheme.COLOR_GOLD)
		if announce:
			_set_status("Mazo no válido: %s" % first, UITheme.COLOR_GOLD)


func _deck_error_text(code: String) -> String:
	if code.begins_with("deck_size_must_be_"):
		return "faltan cartas (30 exactas)"
	if code.begins_with("too_many_copies:"):
		return "demasiadas copias de una carta"
	if code.begins_with("faction_mismatch:"):
		return "carta de otra facción"
	if code.begins_with("not_owned_enough:"):
		return "no posees suficientes copias"
	if code.begins_with("unknown_card:"):
		return "carta desconocida"
	return code


func _refresh_deck_catalog() -> void:
	if deck_catalog_box == null:
		return
	for child in deck_catalog_box.get_children():
		deck_catalog_box.remove_child(child)
		child.queue_free()
	var deck := _current_deck()
	if deck.is_empty():
		return
	var faction: String = deck_faction_option.get_item_text(deck_faction_option.selected)
	var cards: Array = deck.get("cards", [])
	var counts: Dictionary = {}
	for raw in cards:
		var cid: String = str(raw)
		counts[cid] = int(counts.get(cid, 0)) + 1
	var pool: Array = []
	for card_any in db.get_all_cards():
		var card: Dictionary = card_any
		var cf: String = str(card.get("faction", ""))
		if cf != faction and cf != "NEUTRAL":
			continue
		var cid: String = str(card.get("id", ""))
		if not _is_card_available(cid):
			continue
		pool.append(card)
	pool.sort_custom(func(a, b):
		var da: Dictionary = a
		var dbb: Dictionary = b
		if str(da.get("type", "")) != str(dbb.get("type", "")):
			return str(da.get("type", "")) < str(dbb.get("type", ""))
		if int(da.get("cost", 0)) != int(dbb.get("cost", 0)):
			return int(da.get("cost", 0)) < int(dbb.get("cost", 0))
		return str(da.get("name", "")) < str(dbb.get("name", "")))
	for card_any in pool:
		var card: Dictionary = card_any
		var cid: String = str(card.get("id", ""))
		var owned: int = collection.get_count(cid)
		var available: int = _available_count_for_deck(cid)
		var used: int = int(counts.get(cid, 0))
		var is_dev_test := str(deck.get("dev_tag", "")) == DEV_TEST_DECK_TAG
		var max_copies: int = 2 if is_dev_test else (1 if str(card.get("rarity", "")) == "legendary" else 2)
		var limit: int = mini(available, max_copies)
		var row := HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", 4)
		deck_catalog_box.add_child(row)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 58)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.focus_mode = Control.FOCUS_NONE
		var availability := "%d/%d" % [used, limit]
		if _dev_unlock_enabled() and owned < limit:
			availability = "%d/%d DEV" % [used, limit]
		btn.text = "%s   ·   %d CE   ·   %s" % [str(card.get("name", cid)), int(card.get("cost", 0)), availability]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_font_size_override("font_size", UITheme.scale_font_size(18))
		btn.tooltip_text = "Toca para ver la carta ampliada"
		UITheme.style_button(btn, "secondary")
		btn.pressed.connect(_on_deck_catalog_card_pressed.bind(cid))
		row.add_child(btn)

		var add_btn := Button.new()
		add_btn.text = "+"
		add_btn.custom_minimum_size = Vector2(56, 58)
		add_btn.focus_mode = Control.FOCUS_NONE
		add_btn.tooltip_text = "Añadir al mazo"
		add_btn.add_theme_font_size_override("font_size", UITheme.scale_font_size(24))
		UITheme.style_button(add_btn, "primary")
		var full: bool = used >= max_copies or cards.size() >= 30
		add_btn.disabled = full
		if not full:
			add_btn.pressed.connect(_on_add_to_deck.bind(cid))
		row.add_child(add_btn)

func _on_new_deck() -> void:
	var n: int = decks.list_decks().size() + 1
	var faction: String = deck_faction_option.get_item_text(deck_faction_option.selected) if deck_faction_option != null else "UNE"
	var deck: Dictionary = decks.create_deck("Mazo %d" % n, faction, [])
	decks.save_state()
	_refresh_decks(str(deck.get("id", "")))
	_set_status("Mazo creado. Añade cartas o usa AUTOCOMPLETAR.", UITheme.COLOR_CYAN)


func _on_delete_deck() -> void:
	var id := _current_deck_id()
	if id == "":
		_set_status("Selecciona un mazo para borrar.", UITheme.COLOR_GOLD)
		return
	_pending_delete_id = id
	var deck: Dictionary = decks.get_deck(id)
	deck_delete_dialog.dialog_text = "¿Eliminar el mazo «%s»? Esta acción no se puede deshacer." % str(deck.get("name", id))
	deck_delete_dialog.popup_centered(Vector2i(420, 160))


func _confirm_delete_deck() -> void:
	if _pending_delete_id == "":
		return
	decks.delete_deck(_pending_delete_id)
	decks.save_state()
	_pending_delete_id = ""
	_refresh_decks()
	_set_status("Mazo eliminado.", UITheme.COLOR_TEXT_DIM)


func _on_select_deck() -> void:
	var id := _current_deck_id()
	if id == "":
		_set_status("Selecciona un mazo.", UITheme.COLOR_GOLD)
		return
	var deck: Dictionary = decks.get_deck(id)
	var result: Dictionary = decks.validate_deck(deck, db, collection, _dev_unlock_enabled())
	if not bool(result.get("ok", false)):
		_set_status("El mazo no es válido todavía.", UITheme.COLOR_GOLD)
		return
	decks.select_deck(id)
	decks.save_state()
	_refresh_decks(id)
	_set_status("Mazo seleccionado para el próximo combate.", UITheme.COLOR_GREEN)


func _on_autocomplete_deck() -> void:
	var deck := _current_deck()
	if deck.is_empty():
		_set_status("Selecciona un mazo.", UITheme.COLOR_GOLD)
		return
	var faction: String = deck_faction_option.get_item_text(deck_faction_option.selected)
	var ids := _auto_deck_ids(faction)
	if ids.size() < 30:
		if _dev_unlock_enabled():
			_set_status("No hay cartas disponibles para completar el mazo.", UITheme.COLOR_GOLD)
		else:
			_set_status("No hay suficientes cartas poseídas para 30. Abre sobres.", UITheme.COLOR_GOLD)
		return
	decks.update_deck(str(deck.get("id", "")), deck_name_edit.text.strip_edges(), faction, ids)
	decks.save_state()
	_refresh_decks(str(deck.get("id", "")))
	_set_status("Mazo completado automáticamente con 30 cartas.", UITheme.COLOR_GREEN)


func _on_deck_catalog_card_pressed(card_id: String) -> void:
	var card: Dictionary = db.get_card(card_id)
	if card.is_empty():
		return
	_open_card_overlay(card)


func _on_add_to_deck(card_id: String) -> void:
	var deck := _current_deck()
	if deck.is_empty():
		_set_status("Selecciona un mazo primero.", UITheme.COLOR_GOLD)
		return
	var cards: Array = (deck.get("cards", []) as Array).duplicate()
	if cards.size() >= 30:
		_set_status("El mazo ya tiene 30 cartas.", UITheme.COLOR_GOLD)
		return
	var faction: String = deck_faction_option.get_item_text(deck_faction_option.selected)
	var card: Dictionary = db.get_card(card_id)
	if card.is_empty():
		return
	if str(card.get("faction", "")) != faction and str(card.get("faction", "")) != "NEUTRAL":
		_set_status("Esa carta pertenece a otra facción.", UITheme.COLOR_GOLD)
		return
	var used := 0
	for raw in cards:
		if str(raw) == card_id:
			used += 1
	var is_dev_test := str(deck.get("dev_tag", "")) == DEV_TEST_DECK_TAG
	var max_copies: int = 2 if is_dev_test else (1 if str(card.get("rarity", "")) == "legendary" else 2)
	if used >= max_copies:
		_set_status("Límite de copias alcanzado para esa carta.", UITheme.COLOR_GOLD)
		return
	cards.append(card_id)
	decks.update_deck(str(deck.get("id", "")), deck_name_edit.text.strip_edges(), faction, cards)
	decks.save_state()
	_refresh_decks(str(deck.get("id", "")))
	_set_status("Carta añadida: %s" % str(card.get("name", card_id)), UITheme.COLOR_CYAN)


func _on_remove_from_deck() -> void:
	var deck := _current_deck()
	if deck.is_empty():
		return
	var selected: PackedInt32Array = deck_cards_list.get_selected_items()
	if selected.size() == 0:
		_set_status("Selecciona una carta del mazo para quitarla.", UITheme.COLOR_GOLD)
		return
	# The list is grouped by card id, so rebuild from the original order.
	var cards: Array = (deck.get("cards", []) as Array).duplicate()
	var counts: Dictionary = {}
	for raw in cards:
		var cid: String = str(raw)
		counts[cid] = int(counts.get(cid, 0)) + 1
	var ordered: Array = counts.keys()
	ordered.sort()
	var index := int(selected[0])
	if index < 0 or index >= ordered.size():
		return
	var target_id: String = str(ordered[index])
	for i in range(cards.size() - 1, -1, -1):
		if str(cards[i]) == target_id:
			cards.remove_at(i)
			break
	var faction: String = deck_faction_option.get_item_text(deck_faction_option.selected)
	decks.update_deck(str(deck.get("id", "")), deck_name_edit.text.strip_edges(), faction, cards)
	decks.save_state()
	_refresh_decks(str(deck.get("id", "")))
	_set_status("Carta quitada del mazo.", UITheme.COLOR_TEXT_DIM)


func _on_save_deck() -> void:
	var deck := _current_deck()
	if deck.is_empty():
		return
	var name: String = deck_name_edit.text.strip_edges()
	if name == "":
		name = str(deck.get("name", "Mazo"))
	var faction: String = deck_faction_option.get_item_text(deck_faction_option.selected)
	decks.update_deck(str(deck.get("id", "")), name, faction, deck.get("cards", []))
	decks.save_state()
	_validate_current_deck(true)
	_refresh_decks(str(deck.get("id", "")))


# ---------------------------------------------------------------------------
# Packs
# ---------------------------------------------------------------------------

func _build_packs_panel() -> Control:
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	root.add_child(top)

	var showcase := PanelContainer.new()
	showcase.custom_minimum_size = Vector2(270, 0)
	var style := UITheme.panel_style(Color(0.03, 0.07, 0.14, 0.9), UITheme.with_alpha(UITheme.COLOR_VIOLET, 0.6), 16, 1, 10)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	showcase.add_theme_stylebox_override("panel", style)
	top.add_child(showcase)

	var scol := VBoxContainer.new()
	scol.add_theme_constant_override("separation", 6)
	scol.alignment = BoxContainer.ALIGNMENT_CENTER
	showcase.add_child(scol)
	scol.add_child(UITheme.make_label("SOBRE BÁSICO", 18, UITheme.COLOR_VIOLET, true))
	var art_center := CenterContainer.new()
	scol.add_child(art_center)
	pack_art = TextureRect.new()
	pack_art.custom_minimum_size = Vector2(220, 300)
	pack_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pack_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pack_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists("res://assets/ui/pack_basic.png"):
		pack_art.texture = load("res://assets/ui/pack_basic.png")
	art_center.add_child(pack_art)
	pack_art.resized.connect(func(): pack_art.pivot_offset = pack_art.size * 0.5)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 8)
	top.add_child(right)
	right.add_child(UITheme.make_label("EXPANSIÓN NEXUS · SERIE 01", 14, UITheme.COLOR_CYAN, true))
	var desc := UITheme.make_label("Cinco cartas por sobre, con al menos una Rara o superior garantizada. Contenido generado por el sistema de sobres existente.", 16, UITheme.COLOR_TEXT_DIM)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(desc)

	var price_panel := PanelContainer.new()
	var pp := UITheme.panel_style(Color(0.04, 0.09, 0.16, 0.9), UITheme.with_alpha(UITheme.COLOR_GOLD, 0.55), 12, 1)
	pp.content_margin_left = 14
	pp.content_margin_right = 14
	pp.content_margin_top = 8
	pp.content_margin_bottom = 8
	price_panel.add_theme_stylebox_override("panel", pp)
	right.add_child(price_panel)
	var prow := HBoxContainer.new()
	prow.add_theme_constant_override("separation", 8)
	price_panel.add_child(prow)
	prow.add_child(UITheme.make_icon(UITheme.icon_path("credit"), 26))
	pack_price_label = UITheme.make_label("500 CG", 30, UITheme.COLOR_GOLD, true)
	prow.add_child(pack_price_label)
	prow.add_child(UITheme.make_hspacer())
	prow.add_child(UITheme.make_label("5 CARTAS", 16, UITheme.COLOR_TEXT_DIM, true))

	var odds := UITheme.make_label("Rarezas: 70% Común · 22% Rara · 7% Épica · 1% Legendaria", 14, UITheme.COLOR_TEXT_FAINT)
	odds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(odds)

	pack_buy_btn = Button.new()
	pack_buy_btn.text = "COMPRAR Y ABRIR SOBRE"
	pack_buy_btn.custom_minimum_size = Vector2(0, 62)
	pack_buy_btn.focus_mode = Control.FOCUS_NONE
	pack_buy_btn.add_theme_font_size_override("font_size", UITheme.scale_font_size(20))
	UITheme.style_button(pack_buy_btn, "primary")
	pack_buy_btn.pressed.connect(_on_open_pack)
	right.add_child(pack_buy_btn)
	right.add_child(UITheme.make_label("Los Créditos Galácticos son virtuales. Sin compras reales.", 12, UITheme.COLOR_TEXT_FAINT))
	right.add_child(UITheme.make_vspacer())

	var reveal_title := HBoxContainer.new()
	reveal_title.add_theme_constant_override("separation", 8)
	root.add_child(reveal_title)
	reveal_title.add_child(UITheme.make_label("CARTAS OBTENIDAS", 14, UITheme.COLOR_CYAN, true))
	pack_results_hint = UITheme.make_label("Abre un sobre para revelar cartas.", 12, UITheme.COLOR_TEXT_FAINT)
	reveal_title.add_child(pack_results_hint)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UITheme.style_scroll(scroll)
	root.add_child(scroll)
	pack_results_box = HBoxContainer.new()
	pack_results_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pack_results_box.add_theme_constant_override("separation", 8)
	pack_results_box.alignment = BoxContainer.ALIGNMENT_CENTER
	scroll.add_child(pack_results_box)
	return root


func _show_pack_reveal(cards: Array, selected_index: int = 0) -> void:
	if cards.is_empty():
		return
	if _pack_reveal_layer != null and is_instance_valid(_pack_reveal_layer):
		_pack_reveal_layer.queue_free()
	var prepared_cards: Array[Dictionary] = []
	for card_any in cards:
		if typeof(card_any) == TYPE_DICTIONARY:
			prepared_cards.append((card_any as Dictionary).duplicate(true))
	_pack_reveal_cards = prepared_cards
	if _pack_reveal_cards.is_empty():
		return
	_pack_reveal_index = clampi(selected_index, 0, _pack_reveal_cards.size() - 1)

	_pack_reveal_layer = Control.new()
	_pack_reveal_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pack_reveal_layer.z_index = 100
	_pack_reveal_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_pack_reveal_layer)

	var scrim := ColorRect.new()
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.005, 0.012, 0.03, 0.94)
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	_pack_reveal_layer.add_child(scrim)

	var panel := PanelContainer.new()
	panel.anchor_left = 0.035
	panel.anchor_right = 0.965
	panel.anchor_top = 0.025
	panel.anchor_bottom = 0.975
	panel.add_theme_stylebox_override("panel", UITheme.panel_style(
		Color(0.025, 0.05, 0.1, 0.99), UITheme.with_alpha(UITheme.COLOR_CYAN, 0.65), 18, 2, 16))
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_pack_reveal_layer.add_child(panel)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	panel.add_child(margin)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	margin.add_child(content)

	var header := HBoxContainer.new()
	content.add_child(header)
	_pack_reveal_title = UITheme.make_label("REVELACIÓN DEL SOBRE", 24, UITheme.COLOR_CYAN, true)
	header.add_child(_pack_reveal_title)
	header.add_child(UITheme.make_hspacer())
	_pack_reveal_counter = UITheme.make_label("1 / 5", 20, UITheme.COLOR_GOLD, true)
	header.add_child(_pack_reveal_counter)
	content.add_child(UITheme.make_separator(UITheme.with_alpha(UITheme.COLOR_CYAN, 0.35), 1))

	var card_center := CenterContainer.new()
	card_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(card_center)
	_pack_reveal_card_view = CardViewScene.instantiate()
	_pack_reveal_card_view.set_ui_scale(1.9)
	_pack_reveal_card_view.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_pack_reveal_card_view.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_pack_reveal_card_view.card_inspect_requested.connect(_open_card_overlay)
	card_center.add_child(_pack_reveal_card_view)

	var navigation := HBoxContainer.new()
	navigation.add_theme_constant_override("separation", 10)
	content.add_child(navigation)
	_pack_reveal_prev = Button.new()
	_pack_reveal_prev.text = "‹ ANTERIOR"
	_pack_reveal_prev.custom_minimum_size = Vector2(150, 56)
	_pack_reveal_prev.focus_mode = Control.FOCUS_NONE
	UITheme.style_button(_pack_reveal_prev, "secondary")
	_pack_reveal_prev.pressed.connect(func(): _update_pack_reveal(_pack_reveal_index - 1))
	navigation.add_child(_pack_reveal_prev)
	var nav_spacer := Control.new()
	nav_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	navigation.add_child(nav_spacer)
	_pack_reveal_next = Button.new()
	_pack_reveal_next.text = "SIGUIENTE ›"
	_pack_reveal_next.custom_minimum_size = Vector2(150, 56)
	_pack_reveal_next.focus_mode = Control.FOCUS_NONE
	UITheme.style_button(_pack_reveal_next, "primary")
	_pack_reveal_next.pressed.connect(func(): _update_pack_reveal(_pack_reveal_index + 1))
	navigation.add_child(_pack_reveal_next)

	var close_btn := Button.new()
	close_btn.text = "CERRAR Y VER EL RESUMEN DEL SOBRE"
	close_btn.custom_minimum_size = Vector2(0, 56)
	close_btn.focus_mode = Control.FOCUS_NONE
	UITheme.style_button(close_btn, "gold")
	close_btn.pressed.connect(_close_pack_reveal)
	content.add_child(close_btn)

	_update_pack_reveal(_pack_reveal_index)
	if _fx_enabled() and not UIFx.reduced_motion:
		UIFx.fade_in(_pack_reveal_layer, 0.18)


func _update_pack_reveal(index: int) -> void:
	if _pack_reveal_cards.is_empty() or _pack_reveal_card_view == null:
		return
	_pack_reveal_index = clampi(index, 0, _pack_reveal_cards.size() - 1)
	var card: Dictionary = _pack_reveal_cards[_pack_reveal_index]
	_pack_reveal_card_view.set_card(card, _pack_reveal_index)
	_pack_reveal_card_view.set_owned(collection.get_count(str(card.get("id", ""))))
	_pack_reveal_card_view.set_playable(true)
	var rarity := str(card.get("rarity", "common")).to_lower()
	_pack_reveal_title.text = "%s · %s" % [
		UITheme.rarity_name(rarity).to_upper(), str(card.get("name", "Carta"))]
	_pack_reveal_title.add_theme_color_override("font_color", UITheme.rarity_color(rarity))
	_pack_reveal_counter.text = "CARTA %d / %d" % [_pack_reveal_index + 1, _pack_reveal_cards.size()]
	_pack_reveal_prev.disabled = _pack_reveal_index <= 0
	_pack_reveal_next.disabled = _pack_reveal_index >= _pack_reveal_cards.size() - 1


func _close_pack_reveal() -> void:
	if _pack_reveal_layer != null and is_instance_valid(_pack_reveal_layer):
		_pack_reveal_layer.queue_free()
	_pack_reveal_layer = null
	_pack_reveal_card_view = null
	_pack_reveal_prev = null
	_pack_reveal_next = null
	_pack_reveal_title = null
	_pack_reveal_counter = null


func _on_pack_thumbnail_pressed(_signal_index: int, pack_index: int) -> void:
	_show_pack_reveal(_pack_reveal_cards, pack_index)


func _refresh_packs() -> void:
	if pack_price_label == null:
		return
	var price: int = economy.pack_price()
	pack_price_label.text = "%d CG" % price
	pack_buy_btn.text = "COMPRAR Y ABRIR (%d CG)" % price
	var afford: bool = economy.can_afford(price)
	pack_buy_btn.disabled = not afford or _pack_busy
	if afford:
		pack_results_hint.text = "Saldo actual: %d CG · listo para abrir." % economy.get_balance()
	else:
		pack_results_hint.text = "Saldo insuficiente (%d CG). Juega partidas o reclama misiones." % economy.get_balance()


func _on_open_pack() -> void:
	if _pack_busy:
		return
	var price: int = economy.pack_price()
	if not economy.can_afford(price):
		_set_status("Créditos insuficientes. Necesitas %d CG." % price, UITheme.COLOR_RED)
		_refresh_packs()
		return
	_pack_busy = true
	pack_buy_btn.disabled = true
	_set_status("Abriendo sobre...", UITheme.COLOR_CYAN)
	if _fx_enabled():
		UIFx.pulse(pack_art, 1.08, 0.35)
		var flash_tween := pack_art.create_tween()
		flash_tween.tween_interval(0.12)
		flash_tween.tween_callback(func(): UIFx.screen_flash(self, UITheme.COLOR_VIOLET, 0.2, 0.4))
		await get_tree().create_timer(0.35).timeout
	else:
		await get_tree().process_frame

	var spend: Dictionary = economy.spend_credits(price, "pack_basic")
	if not bool(spend.get("ok", false)):
		_pack_busy = false
		_set_status("No se pudo completar la compra.", UITheme.COLOR_RED)
		_refresh_packs()
		return

	var rng := RandomNumberGenerator.new()
	rng.seed = int(Time.get_unix_time_from_system()) + randi() % 100000
	var result: Dictionary = PackSystemScript.open_pack(db, economy.config, rng)
	if not bool(result.get("ok", false)):
		economy.add_credits(price, "pack_refund")
		economy.save_state()
		_pack_busy = false
		_set_status("El sobre no pudo generarse; créditos devueltos.", UITheme.COLOR_RED)
		_refresh_packs()
		return

	var cards: Array = result.get("cards", [])
	_close_pack_reveal()
	_pack_reveal_cards.clear()
	for child in pack_results_box.get_children():
		pack_results_box.remove_child(child)
		child.queue_free()

	for i in range(cards.size()):
		var card: Dictionary = cards[i]
		var cid: String = str(card.get("id", ""))
		_pack_reveal_cards.append(card.duplicate(true))
		collection.add_card(cid, 1)
		var cv = CardViewScene.instantiate()
		pack_results_box.add_child(cv)
		cv.set_ui_scale(0.78)
		cv.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		cv.set_card(card, -1)
		cv.set_owned(collection.get_count(cid))
		cv.card_pressed.connect(_on_pack_thumbnail_pressed.bind(i))
		var rarity: String = str(card.get("rarity", "common"))
		if _fx_enabled():
			cv.modulate.a = 0.0
			cv.scale = Vector2(0.72, 0.72)
			await get_tree().process_frame
			cv.pivot_offset = cv.size * 0.5
			var t := cv.create_tween()
			t.set_parallel(true)
			t.tween_property(cv, "modulate:a", 1.0, 0.18).set_delay(0.10 * i)
			t.tween_property(cv, "scale", Vector2.ONE, 0.22).set_delay(0.10 * i).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			if rarity in ["epic", "legendary"]:
				var center_global: Vector2 = cv.get_global_rect().get_center()
				UIFx.ring(fx_layer, center_global, UITheme.rarity_color(rarity), 86.0, 0.5)
				UIFx.float_text(fx_layer, center_global + Vector2(0, -100),
					UITheme.rarity_name(rarity).to_upper(), UITheme.rarity_color(rarity), 20, 46.0, 0.7)
		if rarity == "legendary" and _fx_enabled():
			UIFx.burst(fx_layer, cv.get_global_rect().get_center(), UITheme.COLOR_GOLD, 26, 220.0)

	collection.save_state()
	economy.save_state()
	pack_results_hint.text = "Sobre abierto: -%d CG · %d cartas añadidas." % [price, cards.size()]
	_set_status("Sobre abierto. Nuevas cartas añadidas a la colección.", UITheme.COLOR_GREEN)
	if _fx_enabled():
		await get_tree().create_timer(0.28).timeout
	_pack_busy = false
	_refresh_header()
	_refresh_packs()
	_refresh_collection()
	_show_pack_reveal(_pack_reveal_cards)


# ---------------------------------------------------------------------------
# Missions / progression
# ---------------------------------------------------------------------------

func _build_missions_panel() -> Control:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UITheme.style_scroll(scroll)
	missions_box = VBoxContainer.new()
	missions_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	missions_box.add_theme_constant_override("separation", 10)
	scroll.add_child(missions_box)
	return scroll


func _refresh_missions() -> void:
	if missions_box == null:
		return
	for child in missions_box.get_children():
		missions_box.remove_child(child)
		child.queue_free()

	var profile: Dictionary = progression.get_profile()
	var level: int = int(profile.get("level", 1))
	var xp: int = int(profile.get("xp", 0))
	var xp_next: int = int(profile.get("xp_to_next", 100))
	var wins: int = int(profile.get("wins", 0))
	var losses: int = int(profile.get("losses", 0))
	var total: int = int(profile.get("total_matches", 0))

	var profile_panel := PanelContainer.new()
	var pstyle := UITheme.panel_style(Color(0.03, 0.08, 0.15, 0.94), UITheme.with_alpha(UITheme.COLOR_CYAN, 0.45), 15, 1, 8)
	pstyle.content_margin_left = 14
	pstyle.content_margin_right = 14
	pstyle.content_margin_top = 12
	pstyle.content_margin_bottom = 12
	profile_panel.add_theme_stylebox_override("panel", pstyle)
	missions_box.add_child(profile_panel)

	var prow := HBoxContainer.new()
	prow.add_theme_constant_override("separation", 14)
	profile_panel.add_child(prow)

	var badge := PanelContainer.new()
	badge.custom_minimum_size = Vector2(78, 78)
	var bstyle := UITheme.panel_style(Color(0.04, 0.12, 0.2, 0.95), UITheme.COLOR_CYAN, 39, 2, 8)
	badge.add_theme_stylebox_override("panel", bstyle)
	prow.add_child(badge)
	var badge_v := VBoxContainer.new()
	badge_v.alignment = BoxContainer.ALIGNMENT_CENTER
	badge.add_child(badge_v)
	var level_l := UITheme.make_label(str(level), 30, UITheme.COLOR_CYAN, true)
	level_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge_v.add_child(level_l)
	var level_cap := UITheme.make_label("NIVEL", 10, UITheme.COLOR_TEXT_DIM, true)
	level_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge_v.add_child(level_cap)

	var pv := VBoxContainer.new()
	pv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pv.add_theme_constant_override("separation", 4)
	prow.add_child(pv)
	pv.add_child(UITheme.make_label(str(profile.get("player_name", "Comandante")).to_upper(), 22, UITheme.COLOR_TEXT, true))
	pv.add_child(UITheme.make_label("Perfil local · progreso guardado en el dispositivo", 13, UITheme.COLOR_TEXT_FAINT))
	var xp_row := HBoxContainer.new()
	xp_row.add_theme_constant_override("separation", 8)
	pv.add_child(xp_row)
	var xp_bar := ProgressBar.new()
	xp_bar.min_value = 0
	xp_bar.max_value = maxi(1, xp_next)
	xp_bar.value = clampi(xp, 0, xp_next)
	xp_bar.custom_minimum_size = Vector2(0, 20)
	xp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	xp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_progress(xp_bar, UITheme.COLOR_CYAN)
	xp_row.add_child(xp_bar)
	var xp_label := UITheme.make_label("%d / %d XP" % [xp, xp_next], 14, UITheme.COLOR_CYAN, true)
	xp_row.add_child(xp_label)

	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 8)
	prow.add_child(stats)
	stats.add_child(_stat_block("VICTORIAS", wins, UITheme.COLOR_GREEN))
	stats.add_child(_stat_block("DERROTAS", losses, UITheme.COLOR_RED))
	stats.add_child(_stat_block("PARTIDAS", total, UITheme.COLOR_TEXT))

	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 8)
	missions_box.add_child(title_row)
	title_row.add_child(_section_title("MISIONES ACTIVAS", UITheme.COLOR_CYAN))
	title_row.add_child(UITheme.make_hspacer())
	title_row.add_child(UITheme.make_label("Recompensas reclamables al completar objetivos", 12, UITheme.COLOR_TEXT_FAINT))

	var missions: Dictionary = progression.get_missions()
	for key in ["daily", "weekly"]:
		if not missions.has(key):
			continue
		var mission: Dictionary = missions[key]
		missions_box.add_child(_mission_card(key, mission))
	missions_box.add_child(UITheme.make_vspacer())


func _stat_block(label: String, value: int, color: Color) -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(92, 54)
	var style := UITheme.panel_style(Color(0.02, 0.05, 0.1, 0.86), UITheme.with_alpha(color, 0.4), 9, 1)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	panel.add_theme_stylebox_override("panel", style)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(v)
	var l := UITheme.make_label(str(value), 22, color, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	var c := UITheme.make_label(label, 10, UITheme.COLOR_TEXT_FAINT, true)
	c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(c)
	return panel


func _mission_card(key: String, mission: Dictionary) -> Control:
	var panel := PanelContainer.new()
	var style := UITheme.panel_style(Color(0.03, 0.07, 0.13, 0.92), UITheme.with_alpha(UITheme.COLOR_VIOLET, 0.4), 13, 1, 6)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", style)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)

	var kind := "DIARIA" if key == "daily" else "SEMANAL"
	var kind_color := UITheme.COLOR_CYAN if key == "daily" else UITheme.COLOR_VIOLET
	var icon_frame := PanelContainer.new()
	icon_frame.custom_minimum_size = Vector2(52, 52)
	var istyle := UITheme.panel_style(Color(0.02, 0.05, 0.1, 0.9), UITheme.with_alpha(kind_color, 0.5), 26, 1)
	icon_frame.add_theme_stylebox_override("panel", istyle)
	row.add_child(icon_frame)
	var icon_center := CenterContainer.new()
	icon_frame.add_child(icon_center)
	icon_center.add_child(UITheme.make_icon(UITheme.icon_path("trophy"), 28))

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 3)
	row.add_child(info)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	info.add_child(head)
	head.add_child(UITheme.make_label(str(mission.get("description", "")), 18, UITheme.COLOR_TEXT, true))
	var kind_label := UITheme.make_label(kind, 11, kind_color, true)
	kind_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(kind_label)

	var progress: int = int(mission.get("progress", 0))
	var target: int = maxi(1, int(mission.get("target", 1)))
	var bar := ProgressBar.new()
	bar.min_value = 0
	bar.max_value = target
	bar.value = clampi(progress, 0, target)
	bar.custom_minimum_size = Vector2(0, 16)
	UITheme.style_progress(bar, kind_color)
	info.add_child(bar)
	info.add_child(UITheme.make_label("Progreso %d / %d" % [mini(progress, target), target], 12, UITheme.COLOR_TEXT_DIM))

	var reward := VBoxContainer.new()
	reward.custom_minimum_size = Vector2(132, 0)
	reward.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(reward)
	var reward_label := UITheme.make_label("+%d CG" % int(mission.get("reward", 0)), 22, UITheme.COLOR_GOLD, true)
	reward_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reward.add_child(reward_label)

	var claimed: bool = bool(mission.get("claimed", false))
	var complete: bool = progress >= target
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(120, 48)
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", UITheme.scale_font_size(14))
	if claimed:
		btn.text = "RECLAMADA"
		btn.disabled = true
		UITheme.style_button(btn, "tab")
	elif complete:
		btn.text = "RECLAMAR"
		UITheme.style_button(btn, "gold")
		btn.pressed.connect(_on_claim_mission.bind(key))
	else:
		btn.text = "EN PROGRESO"
		btn.disabled = true
		UITheme.style_button(btn, "tab")
	reward.add_child(btn)
	return panel


func _on_claim_mission(key: String) -> void:
	var result: Dictionary = progression.claim_mission(key)
	if not bool(result.get("ok", false)):
		_set_status("No se pudo reclamar la misión.", UITheme.COLOR_GOLD)
		return
	var reward: int = int(result.get("reward", 0))
	economy.add_credits(reward, "mission_%s" % key)
	economy.save_state()
	progression.save_state()
	_set_status("Misión reclamada: +%d CG." % reward, UITheme.COLOR_GREEN)
	_refresh_header()
	_refresh_missions()
	if _fx_enabled():
		UIFx.float_text(fx_layer, get_viewport_rect().size * Vector2(0.5, 0.4),
			"+%d CG" % reward, UITheme.COLOR_GOLD, 34, 80.0, 0.9)


# ---------------------------------------------------------------------------
# Header / navigation / overlays
# ---------------------------------------------------------------------------

func _refresh_header() -> void:
	if balance_label == null:
		return
	balance_label.text = "%d CG" % economy.get_balance()
	var profile: Dictionary = progression.get_profile()
	profile_label.text = "NV %d" % int(profile.get("level", 1))


func _fx_enabled() -> bool:
	if settings == null:
		return not UIFx.reduced_motion
	return settings.visual_fx_enabled()


func _open_settings() -> void:
	if _overlay != null and is_instance_valid(_overlay):
		return
	_overlay = UIOverlay.open_settings(self, settings, _on_settings_changed)


func _on_settings_changed() -> void:
	pass


func _on_dev_mode_toggled(enabled: bool) -> void:
	if settings == null:
		return
	settings.set_dev_unlock_all_cards(enabled)
	if dev_mode_toggle != null:
		dev_mode_toggle.button_pressed = settings.dev_unlock_all_cards()
	_refresh_collection()
	_refresh_deck_catalog()
	_validate_current_deck(false)
	if enabled:
		_set_status("Modo desarrollador activo: todas las cartas disponibles para pruebas.", UITheme.COLOR_CYAN)
	else:
		_set_status("Modo desarrollador desactivado: se aplica la colección normal.", UITheme.COLOR_TEXT_DIM)


func _on_back() -> void:
	if UIFx.reduced_motion:
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
	else:
		UIFx.fade_to_scene(get_tree(), "res://scenes/main_menu.tscn")
