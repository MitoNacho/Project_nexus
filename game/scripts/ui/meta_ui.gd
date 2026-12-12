extends Control

const CardDatabaseScript = preload("res://scripts/cards/card_database.gd")
const CollectionSystemScript = preload("res://scripts/systems/collection_system.gd")
const DeckSystemScript = preload("res://scripts/systems/deck_system.gd")
const EconomySystemScript = preload("res://scripts/systems/economy_system.gd")
const PackSystemScript = preload("res://scripts/systems/pack_system.gd")
const ProgressionSystemScript = preload("res://scripts/systems/progression_system.gd")
const SaveSystemScript = preload("res://scripts/systems/save_system.gd")

var db
var collection
var decks
var economy
var progression

var info_label: Label
var cards_list: ItemList
var deck_list: ItemList
var deck_cards_list: ItemList
var faction_option: OptionButton
var deck_name_edit: LineEdit
var status_label: Label
var search_edit: LineEdit
var faction_filter: OptionButton
var rarity_filter: OptionButton
var type_filter: OptionButton

func _ready() -> void:
	_build_ui()
	_load_all()
	_refresh_all()

func _build_ui() -> void:
	var bg: ColorRect = ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.05, 0.07, 0.13, 1)
	add_child(bg)
	var root_box: VBoxContainer = VBoxContainer.new()
	root_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_box.offset_left = 10; root_box.offset_top = 10; root_box.offset_right = -10; root_box.offset_bottom = -10
	root_box.add_theme_constant_override("separation", 8)
	add_child(root_box)

	var top: HBoxContainer = HBoxContainer.new()
	root_box.add_child(top)
	var back: Button = Button.new(); back.text = "Volver"; back.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/main_menu.tscn")); top.add_child(back)
	var title := Label.new(); title.text = "Colección / Mazos / Sobres / Progreso"; title.size_flags_horizontal = Control.SIZE_EXPAND_FILL; title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; top.add_child(title)
	var save_btn: Button = Button.new(); save_btn.text = "Guardar"; save_btn.pressed.connect(_save_all); top.add_child(save_btn)

	info_label = Label.new(); info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; root_box.add_child(info_label)
	status_label = Label.new(); status_label.modulate = Color(0.8,1,0.8,1); status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; root_box.add_child(status_label)

	var tabs: HBoxContainer = HBoxContainer.new(); tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL; tabs.add_theme_constant_override("separation", 10); root_box.add_child(tabs)

		# left: collection
	var left: VBoxContainer = VBoxContainer.new(); left.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tabs.add_child(left)
	left.add_child(_lbl("Coleccion (doble click para anadir al mazo)"))
	var filter_row: HBoxContainer = HBoxContainer.new(); left.add_child(filter_row)
	search_edit = LineEdit.new(); search_edit.placeholder_text = "Buscar..."; search_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL; search_edit.text_changed.connect(func(_t): _refresh_collection()); filter_row.add_child(search_edit)
	faction_filter = OptionButton.new()
	for x in ["ALL","UNE","XENOS","NEXUS","NEUTRAL"]:
		faction_filter.add_item(x)
	faction_filter.item_selected.connect(func(_i): _refresh_collection())
	filter_row.add_child(faction_filter)
	rarity_filter = OptionButton.new()
	for x in ["ALL","common","rare","epic","legendary"]:
		rarity_filter.add_item(x)
	rarity_filter.item_selected.connect(func(_i): _refresh_collection())
	filter_row.add_child(rarity_filter)
	type_filter = OptionButton.new()
	for x in ["ALL","unit","technology"]:
		type_filter.add_item(x)
	type_filter.item_selected.connect(func(_i): _refresh_collection())
	filter_row.add_child(type_filter)
	cards_list = ItemList.new(); cards_list.size_flags_vertical = Control.SIZE_EXPAND_FILL; cards_list.item_activated.connect(_on_collection_activated); left.add_child(cards_list)
	var grant_btn: Button = Button.new(); grant_btn.text = "Dar starter (2 copias de todo)"; grant_btn.pressed.connect(_grant_starter); left.add_child(grant_btn)

	# middle: deck editor
	var mid: VBoxContainer = VBoxContainer.new(); mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tabs.add_child(mid)
	mid.add_child(_lbl("Mazos"))
	deck_list = ItemList.new(); deck_list.custom_minimum_size = Vector2(0,120); deck_list.item_selected.connect(_on_deck_selected); mid.add_child(deck_list)
	var deck_row: HBoxContainer = HBoxContainer.new(); mid.add_child(deck_row)
	deck_name_edit = LineEdit.new(); deck_name_edit.placeholder_text = "Nombre mazo"; deck_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL; deck_row.add_child(deck_name_edit)
	faction_option = OptionButton.new(); faction_option.add_item("UNE"); faction_option.add_item("XENOS"); faction_option.add_item("NEXUS"); deck_row.add_child(faction_option)
	var deck_actions: HBoxContainer = HBoxContainer.new(); mid.add_child(deck_actions)
	for t in [["Nuevo", _new_deck], ["Guardar mazo", _save_current_deck], ["Borrar", _delete_deck], ["Seleccionar", _select_deck]]:
		var b: Button = Button.new(); b.text = t[0]; b.pressed.connect(t[1]); deck_actions.add_child(b)
	mid.add_child(_lbl("Cartas del mazo (doble click para quitar)"))
	deck_cards_list = ItemList.new(); deck_cards_list.size_flags_vertical = Control.SIZE_EXPAND_FILL; deck_cards_list.item_activated.connect(_on_deck_card_activated); mid.add_child(deck_cards_list)

	# right: packs/progression
	var right: VBoxContainer = VBoxContainer.new(); right.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tabs.add_child(right)
	right.add_child(_lbl("Economía / Sobres"))
	var pack_btn := Button.new(); pack_btn.text = "Comprar sobre básico (500 CG)"; pack_btn.pressed.connect(_buy_pack); right.add_child(pack_btn)
	var open_info := Label.new(); open_info.name = "PackResult"; open_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; open_info.text = "Aquí aparecerán las cartas del sobre."; right.add_child(open_info)
	right.add_child(_lbl("Progresión"))
	var claim_daily := Button.new(); claim_daily.text = "Reclamar misión diaria"; claim_daily.pressed.connect(func(): _claim_mission("daily")); right.add_child(claim_daily)
	var claim_weekly := Button.new(); claim_weekly.text = "Reclamar misión semanal"; claim_weekly.pressed.connect(func(): _claim_mission("weekly")); right.add_child(claim_weekly)

func _lbl(t:String) -> Label:
	var l: Label = Label.new(); l.text = t; return l

func _load_all() -> void:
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
	_ensure_defaults()

func _ensure_defaults() -> void:
	if collection.total_cards() == 0:
		# starter: 2 copies of all UNE + neutral
		var ids: Array = []
		for c in db.cards_by_faction("UNE"): ids.append(str((c as Dictionary).get("id","")))
		for c in db.cards_by_faction("NEUTRAL"): ids.append(str((c as Dictionary).get("id","")))
		collection.grant_starter_collection(ids)
		# also some XENOS/NEXUS for testing
		for c in db.cards_by_faction("XENOS"): collection.add_card(str((c as Dictionary).get("id","")), 1)
		for c in db.cards_by_faction("NEXUS"): collection.add_card(str((c as Dictionary).get("id","")), 1)
	if decks.list_decks().size() == 0:
		var deck: Dictionary = decks.create_deck("Mazo UNE Inicial", "UNE", [])
		var card_ids: Array = []
		var pool: Array = []
		for c in db.cards_by_faction("UNE"): pool.append(c)
		for c in db.cards_by_faction("NEUTRAL"): pool.append(c)
		var i: int = 0
		while card_ids.size() < 30 and pool.size() > 0:
			var card: Dictionary = pool[i % pool.size()]
			var id: String = str(card.get("id",""))
			var copies: int = 0
			for x in card_ids:
				if str(x) == id: copies += 1
			var max_copies: int = 1 if str(card.get("rarity","")) == "legendary" else 2
			if copies < max_copies and collection.get_count(id) >= copies + 1:
				card_ids.append(id)
			i += 1
			if i > 400: break
		deck["cards"] = card_ids
		decks.update_deck(str(deck.get("id","")), str(deck.get("name","")), "UNE", card_ids)
		decks.select_deck(str(deck.get("id","")))
	if economy.get_balance() <= 0 and economy.transactions.is_empty():
		economy.add_credits(1000, "starter_bonus")
	_save_all()

func _save_all() -> void:
	collection.save_state()
	decks.save_state()
	economy.save_state()
	progression.save_state()
	status_label.text = "Guardado."

func _refresh_all() -> void:
	_refresh_info()
	_refresh_collection()
	_refresh_decks()

func _refresh_info() -> void:
	var p: Dictionary = progression.get_profile()
	var m: Dictionary = progression.get_missions()
	var daily: Dictionary = m.get("daily", {})
	var weekly: Dictionary = m.get("weekly", {})
	info_label.text = "CG: %d | Nivel: %d | XP: %d/%d | Victorias: %d | Derrotas: %d | Cartas: %d\nDiaria: %s (%d/%d) reclamada=%s | Semanal: %s (%d/%d) reclamada=%s" % [
		economy.get_balance(), int(p.get("level",1)), int(p.get("xp",0)), int(p.get("xp_to_next",100)), int(p.get("wins",0)), int(p.get("losses",0)), collection.total_cards(),
		str(daily.get("description","")), int(daily.get("progress",0)), int(daily.get("target",1)), str(daily.get("claimed",false)),
		str(weekly.get("description","")), int(weekly.get("progress",0)), int(weekly.get("target",1)), str(weekly.get("claimed",false))
	]

func _refresh_collection() -> void:
	cards_list.clear()
	var q: String = search_edit.text.strip_edges().to_lower() if search_edit != null else ""
	var ff: String = faction_filter.get_item_text(faction_filter.selected) if faction_filter != null else "ALL"
	var rf: String = rarity_filter.get_item_text(rarity_filter.selected) if rarity_filter != null else "ALL"
	var tf: String = type_filter.get_item_text(type_filter.selected) if type_filter != null else "ALL"
	for c in db.all_cards():
		var d: Dictionary = c
		var id: String = str(d.get("id",""))
		var name_s: String = str(d.get("name",""))
		var fac_s: String = str(d.get("faction",""))
		var rar_s: String = str(d.get("rarity",""))
		var typ_s: String = str(d.get("type",""))
		if ff != "ALL" and fac_s != ff: continue
		if rf != "ALL" and rar_s != rf: continue
		if tf != "ALL" and typ_s != tf: continue
		if q != "" and not name_s.to_lower().contains(q) and not id.to_lower().contains(q): continue
		var count: int = int(collection.get_count(id))
		var label: String = "[%s] %s (%s/%s) x%d - %s" % [fac_s, name_s, typ_s, rar_s, count, id]
		cards_list.add_item(label)
		cards_list.set_item_metadata(cards_list.item_count - 1, id)

func _refresh_decks() -> void:
	deck_list.clear()
	var selected: String = decks.selected_deck_id
	var selected_idx: int = -1
	for i in range(decks.list_decks().size()):
		var d: Dictionary = decks.list_decks()[i]
		var id: String = str(d.get("id",""))
		var name: String = str(d.get("name",""))
		var fac: String = str(d.get("faction",""))
		var count: int = (d.get("cards", []) as Array).size()
		var mark: String = "*" if id == selected else " "
		deck_list.add_item("%s %s [%s] (%d)" % [mark, name, fac, count])
		deck_list.set_item_metadata(i, id)
		if id == selected:
			selected_idx = i
	if selected_idx >= 0:
		deck_list.select(selected_idx)
		_on_deck_selected(selected_idx)
	elif deck_list.item_count > 0:
		deck_list.select(0)
		_on_deck_selected(0)

func _current_deck() -> Dictionary:
	var sel: PackedInt32Array = deck_list.get_selected_items()
	if sel.size() == 0: return {}
	var id := str(deck_list.get_item_metadata(sel[0]))
	return decks.get_deck(id)

func _on_deck_selected(index: int) -> void:
	var id: String = str(deck_list.get_item_metadata(index))
	var d: Dictionary = decks.get_deck(id)
	deck_name_edit.text = str(d.get("name", ""))
	var fac: String = str(d.get("faction", "UNE"))
	for i in range(faction_option.item_count):
		if faction_option.get_item_text(i) == fac:
			faction_option.select(i)
	_refresh_deck_cards(d)

func _refresh_deck_cards(deck: Dictionary) -> void:
	deck_cards_list.clear()
	for raw in deck.get("cards", []):
		var id: String = str(raw)
		var c: Dictionary = db.get_card(id)
		var name: String = str(c.get("name", id)) if not c.is_empty() else id
		deck_cards_list.add_item(name)
		deck_cards_list.set_item_metadata(deck_cards_list.item_count - 1, id)

func _on_collection_activated(index: int) -> void:
	var card_id: String = str(cards_list.get_item_metadata(index))
	var deck: Dictionary = _current_deck()
	if deck.is_empty():
		status_label.text = "Crea o selecciona un mazo primero."; return
	var cards: Array = (deck.get("cards", []) as Array).duplicate()
	cards.append(card_id)
	deck["cards"] = cards
	var v: Dictionary = decks.validate_deck(deck, db, collection)
	# allow adding even if invalid? better reject invalid
	if not v.get("ok", false):
		status_label.text = "No se puede añadir: %s" % str(v.get("errors", []))
		return
	decks.update_deck(str(deck.get("id","")), str(deck.get("name","")), str(deck.get("faction","")), cards)
	_save_all(); _refresh_all(); status_label.text = "Carta añadida."

func _on_deck_card_activated(index: int) -> void:
	var deck: Dictionary = _current_deck()
	if deck.is_empty(): return
	var cards: Array = (deck.get("cards", []) as Array).duplicate()
	if index < 0 or index >= cards.size(): return
	cards.remove_at(index)
	decks.update_deck(str(deck.get("id","")), str(deck.get("name","")), str(deck.get("faction","")), cards)
	_save_all(); _refresh_all(); status_label.text = "Carta quitada."

func _new_deck() -> void:
	var fac: String = faction_option.get_item_text(faction_option.selected)
	var d: Dictionary = decks.create_deck(deck_name_edit.text if deck_name_edit.text != "" else "Nuevo mazo", fac, [])
	decks.select_deck(str(d.get("id","")))
	_save_all(); _refresh_all(); status_label.text = "Mazo creado."

func _save_current_deck() -> void:
	var deck: Dictionary = _current_deck()
	if deck.is_empty(): return
	var fac: String = faction_option.get_item_text(faction_option.selected)
	var cards: Array = (deck.get("cards", []) as Array).duplicate()
	deck["faction"] = fac
	deck["name"] = deck_name_edit.text
	var v: Dictionary = decks.validate_deck(deck, db, collection)
	if not v.get("ok", false):
		status_label.text = "Mazo inválido: %s" % str(v.get("errors", []))
		# still save draft
		decks.update_deck(str(deck.get("id","")), deck_name_edit.text, fac, cards)
		_save_all(); _refresh_all(); return
	decks.update_deck(str(deck.get("id","")), deck_name_edit.text, fac, cards)
	_save_all(); _refresh_all(); status_label.text = "Mazo guardado y válido."

func _delete_deck() -> void:
	var deck: Dictionary = _current_deck()
	if deck.is_empty(): return
	decks.delete_deck(str(deck.get("id","")))
	_save_all(); _refresh_all(); status_label.text = "Mazo borrado."

func _select_deck() -> void:
	var deck: Dictionary = _current_deck()
	if deck.is_empty(): return
	decks.select_deck(str(deck.get("id","")))
	_save_all(); _refresh_all(); status_label.text = "Mazo seleccionado para combate."

func _grant_starter() -> void:
	for c in db.all_cards():
		collection.add_card(str((c as Dictionary).get("id","")), 2)
	_save_all(); _refresh_all(); status_label.text = "Starter/debug: +2 copias de todas las cartas."

func _buy_pack() -> void:
	var price: int = economy.pack_price()
	if not economy.can_afford(price):
		status_label.text = "No tienes suficientes CG."; return
	var spend: Dictionary = economy.spend_credits(price, "buy_pack")
	if not spend.get("ok", false):
		status_label.text = "Compra fallida: %s" % str(spend.get("reason","")); return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var res: Dictionary = PackSystemScript.open_pack(db, economy.config, rng)
	if not res.get("ok", false):
		status_label.text = "Error abriendo sobre."; return
	var cards: Array = res.get("cards", [])
	var names: Array = []
	for c in cards:
		var d: Dictionary = c
		collection.add_card(str(d.get("id","")), 1)
		names.append("%s [%s]" % [str(d.get("name","")), str(d.get("rarity",""))])
	get_node("VBox/HBoxContainer/VBox2/Label2" if false else ".") # noop
	# find PackResult label
	var pack_label := _find_pack_result_label()
	if pack_label != null:
		pack_label.text = "Sobre abierto:\n" + "\n".join(names)
	status_label.text = "Sobre comprado por %d CG." % price
	_save_all(); _refresh_all()

func _find_pack_result_label() -> Label:
	return _find_by_name(self, "PackResult") as Label

func _find_by_name(node: Node, node_name: String) -> Node:
	if node.name == node_name:
		return node
	for child in node.get_children():
		var found := _find_by_name(child, node_name)
		if found != null:
			return found
	return null

func _claim_mission(key: String) -> void:
	var res: Dictionary = progression.claim_mission(key)
	if not res.get("ok", false):
		status_label.text = "No se pudo reclamar misión: %s" % str(res.get("reason","")); return
	economy.add_credits(int(res.get("reward", 0)), "mission_reward", {"mission": key})
	_save_all(); _refresh_all(); status_label.text = "Misión reclamada. +%d CG" % int(res.get("reward", 0))
