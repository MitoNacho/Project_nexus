extends Control

## Combat UI - connects player actions to CombatEngine.
## Built mostly in code to keep scene simple and avoid fragile .tscn edits.

const CardViewScene = preload("res://scenes/components/card_view.tscn")
const CardDatabaseScript = preload("res://scripts/cards/card_database.gd")
const CombatEngineScript = preload("res://scripts/core/combat_engine.gd")
const AIControllerScript = preload("res://scripts/ai/ai_controller.gd")
const DeckSystemScript = preload("res://scripts/systems/deck_system.gd")
const EconomySystemScript = preload("res://scripts/systems/economy_system.gd")
const ProgressionSystemScript = preload("res://scripts/systems/progression_system.gd")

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

# UI refs
var top_bar: HBoxContainer
var enemy_hp_label: Label
var enemy_energy_label: Label
var enemy_hand_label: Label
var enemy_board_box: HBoxContainer
var player_board_box: HBoxContainer
var player_hand_box: HBoxContainer
var player_hp_label: Label
var player_energy_label: Label
var player_hand_label: Label
var turn_label: Label
var status_label: Label
var end_turn_btn: Button
var back_btn: Button
var restart_btn: Button
var difficulty_btn: OptionButton
var log_label: RichTextLabel
var target_hint_label: Label


func _ready() -> void:
	_build_ui()
	_start_new_game()


func _build_ui() -> void:
	anchor_right = 1
	anchor_bottom = 1
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.04, 0.06, 0.12, 1)
	add_child(bg)

	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 8
	root.offset_top = 8
	root.offset_right = -8
	root.offset_bottom = -8
	root.add_theme_constant_override("separation", 6)
	add_child(root)

	top_bar = HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 8)
	root.add_child(top_bar)

	back_btn = Button.new()
	back_btn.text = "Menú"
	back_btn.pressed.connect(_on_back)
	top_bar.add_child(back_btn)

	restart_btn = Button.new()
	restart_btn.text = "Reiniciar"
	restart_btn.pressed.connect(_start_new_game)
	top_bar.add_child(restart_btn)

	difficulty_btn = OptionButton.new()
	difficulty_btn.add_item("Fácil", 0)
	difficulty_btn.add_item("Normal", 1)
	difficulty_btn.add_item("Difícil", 2)
	difficulty_btn.select(1)
	difficulty_btn.item_selected.connect(_on_difficulty_selected)
	top_bar.add_child(difficulty_btn)

	turn_label = Label.new()
	turn_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	turn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top_bar.add_child(turn_label)

	end_turn_btn = Button.new()
	end_turn_btn.text = "Terminar turno"
	end_turn_btn.custom_minimum_size = Vector2(160, 44)
	end_turn_btn.pressed.connect(_on_end_turn)
	top_bar.add_child(end_turn_btn)

	var enemy_panel := _make_panel("ENEMY")
	root.add_child(enemy_panel)
	var enemy_v = enemy_panel.get_node("VBox")
	enemy_hp_label = enemy_v.get_node("HP")
	enemy_energy_label = enemy_v.get_node("Energy")
	enemy_hand_label = enemy_v.get_node("Hand")

	var enemy_board_label := Label.new()
	enemy_board_label.text = "Tablero enemigo (toca una unidad enemiga para atacar)"
	root.add_child(enemy_board_label)
	enemy_board_box = HBoxContainer.new()
	enemy_board_box.custom_minimum_size = Vector2(0, 130)
	enemy_board_box.add_theme_constant_override("separation", 6)
	root.add_child(_wrap_scroll(enemy_board_box, 140))

	status_label = Label.new()
	status_label.text = "Bienvenido a Project Nexus"
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(status_label)

	target_hint_label = Label.new()
	target_hint_label.text = ""
	target_hint_label.modulate = Color(0.6, 1.0, 0.8, 1)
	root.add_child(target_hint_label)

	var player_board_label := Label.new()
	player_board_label.text = "Tu tablero (toca tu unidad para atacar)"
	root.add_child(player_board_label)
	player_board_box = HBoxContainer.new()
	player_board_box.custom_minimum_size = Vector2(0, 130)
	player_board_box.add_theme_constant_override("separation", 6)
	root.add_child(_wrap_scroll(player_board_box, 140))

	var player_panel := _make_panel("PLAYER")
	root.add_child(player_panel)
	var player_v = player_panel.get_node("VBox")
	player_hp_label = player_v.get_node("HP")
	player_energy_label = player_v.get_node("Energy")
	player_hand_label = player_v.get_node("Hand")

	var hand_label := Label.new()
	hand_label.text = "Tu mano (toca una carta para jugarla)"
	root.add_child(hand_label)
	player_hand_box = HBoxContainer.new()
	player_hand_box.custom_minimum_size = Vector2(0, 180)
	player_hand_box.add_theme_constant_override("separation", 6)
	root.add_child(_wrap_scroll(player_hand_box, 190))

	log_label = RichTextLabel.new()
	log_label.custom_minimum_size = Vector2(0, 90)
	log_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_label.scroll_following = true
	root.add_child(log_label)


func _make_panel(title: String) -> PanelContainer:
	var panel := PanelContainer.new()
	var v := VBoxContainer.new()
	v.name = "VBox"
	panel.add_child(v)
	var t := Label.new()
	t.text = title
	t.name = "Title"
	v.add_child(t)
	var hp := Label.new(); hp.name = "HP"; v.add_child(hp)
	var en := Label.new(); en.name = "Energy"; v.add_child(en)
	var hand := Label.new(); hand.name = "Hand"; v.add_child(hand)
	return panel


func _wrap_scroll(content: Control, min_h: int) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, min_h)
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.add_child(content)
	return sc


func _start_new_game() -> void:
	db = CardDatabaseScript.new()
	var load_res: Dictionary = db.load_from_file("res://data/cards/core_set.json")
	if not load_res.get("ok", false):
		status_text = "Error cargando cartas: %s" % str(load_res.get("errors", []))
		_update_ui()
		return
	engine = CombatEngineScript.new()
	ai = AIControllerScript.new()
	selected_hand_index = -1
	selected_attacker_index = -1
	log_lines.clear()
	match_id = "m_%d_%d" % [Time.get_unix_time_from_system(), randi() % 100000]
	reward_granted = false

	var p0_deck := _load_player_deck()
	var p1_deck := _build_deck_for_faction("XENOS")
	var sr: Dictionary = engine.setup_game(p0_deck, p1_deck, int(Time.get_unix_time_from_system()) % 100000, 0)
	if not sr.get("ok", false):
		status_text = "No se pudo iniciar partida: %s" % str(sr.get("reason", ""))
	else:
		status_text = "Partida iniciada. Tu turno. Dificultad: %s" % ai_difficulty
		_log("Partida iniciada. UNE vs XENOS. IA: %s" % ai_difficulty)
	_update_ui()


func _load_player_deck() -> Array:
	var ds = DeckSystemScript.new()
	ds.load_state()
	var deck_def: Dictionary = ds.get_selected_deck()
	if deck_def.is_empty():
		return _build_deck_for_faction("UNE")
	var runtime: Array = ds.build_runtime_deck(deck_def, db)
	if runtime.size() != 30:
		# fallback
		return _build_deck_for_faction(str(deck_def.get("faction", "UNE")))
	return runtime


func _build_deck_for_faction(faction: String) -> Array:
	var pool: Array = db.cards_by_faction(faction)
	var neutral: Array = db.cards_by_faction("NEUTRAL")
	for c in neutral:
		pool.append(c)
	var deck: Array = []
	if pool.is_empty():
		return deck
	var i := 0
	while deck.size() < 30:
		var card: Dictionary = (pool[i % pool.size()] as Dictionary).duplicate(true)
		var copies := 0
		for d in deck:
			if str((d as Dictionary).get("id", "")) == str(card.get("id", "")):
				copies += 1
		var max_copies := 1 if str(card.get("rarity", "")) == "legendary" else 2
		if copies < max_copies:
			deck.append(card)
		i += 1
		if i > 200:
			break
	return deck


func _update_ui() -> void:
	if engine == null:
		turn_label.text = "Sin partida"
		status_label.text = status_text
		return
	var p0 = engine.state.players[0]
	var p1 = engine.state.players[1]
	turn_label.text = "Turno %d | Jugador %d" % [engine.state.turn_number, engine.state.current_player_index + 1]
	enemy_hp_label.text = "HP: %d / %d  Escudo: %d" % [p1.hp, p1.max_hp, p1.shield]
	enemy_energy_label.text = "Energía: %d / %d" % [p1.energy, p1.max_energy]
	enemy_hand_label.text = "Cartas en mano: %d  Mazo: %d" % [p1.hand.size(), p1.deck.size()]
	player_hp_label.text = "HP: %d / %d  Escudo: %d" % [p0.hp, p0.max_hp, p0.shield]
	player_energy_label.text = "Energía: %d / %d" % [p0.energy, p0.max_energy]
	player_hand_label.text = "Cartas en mano: %d  Mazo: %d" % [p0.hand.size(), p0.deck.size()]
	status_label.text = status_text
	end_turn_btn.disabled = engine.state.is_ended() or engine.state.current_player_index != 0
	_render_hand()
	_render_boards()
	_render_log()
	if engine.state.is_ended():
		var winner := int(engine.state.winner_index)
		if winner == 0:
			status_label.text = "Victoria. Has derrotado al comandante enemigo."
		else:
			status_label.text = "Derrota. Tu comandante ha caído."
		target_hint_label.text = "Partida finalizada."
		_grant_match_rewards_if_needed(winner)
	elif selected_attacker_index >= 0:
		target_hint_label.text = "Atacante seleccionado: slot %d. Toca una unidad enemiga o el comandante enemigo." % selected_attacker_index
	elif selected_hand_index >= 0:
		target_hint_label.text = "Carta seleccionada: mano %d. Toca objetivo si hace falta o se jugará al tablero." % selected_hand_index
	else:
		target_hint_label.text = ""


func _clear_box(box: Node) -> void:
	for c in box.get_children():
		c.queue_free()


func _render_hand() -> void:
	_clear_box(player_hand_box)
	if engine == null:
		return
	var p0 = engine.state.players[0]
	for i in range(p0.hand.size()):
		var card: Dictionary = p0.hand[i]
		var cv = CardViewScene.instantiate()
		player_hand_box.add_child(cv)
		cv.set_card(card, i)
		var can_play := false
		if engine.state.current_player_index == 0 and not engine.state.is_ended():
			var check: Dictionary = engine.validator.can_play_card(0, i, {})
			can_play = check.get("ok", false) or str(check.get("reason", "")) == "target_required"
		cv.set_playable(can_play)
		cv.card_pressed.connect(_on_hand_card_pressed)
		if i == selected_hand_index:
			cv.modulate = Color(0.7, 1.0, 0.7, 1)


func _render_boards() -> void:
	_clear_box(enemy_board_box)
	_clear_box(player_board_box)
	if engine == null:
		return
	var enemy_cmd := Button.new()
	enemy_cmd.text = "Comandante enemigo\nHP %d\nEscudo %d" % [engine.state.players[1].hp, engine.state.players[1].shield]
	enemy_cmd.custom_minimum_size = Vector2(160, 120)
	enemy_cmd.pressed.connect(_on_enemy_commander_pressed)
	enemy_board_box.add_child(enemy_cmd)

	for i in range(engine.state.players[1].board.size()):
		var unit: Dictionary = engine.state.players[1].board[i]
		var b := Button.new()
		b.custom_minimum_size = Vector2(140, 120)
		b.text = "%s\nATK %d  HP %d\nEscudo %d" % [str(unit.get("name", "Unit")), int(unit.get("attack", 0)), int(unit.get("health", 0)), int(unit.get("shield", 0))]
		b.pressed.connect(func(): _on_enemy_unit_pressed(i))
		enemy_board_box.add_child(b)

	for i in range(engine.state.players[0].board.size()):
		var unit: Dictionary = engine.state.players[0].board[i]
		var b := Button.new()
		b.custom_minimum_size = Vector2(140, 120)
		var ready := bool(unit.get("can_attack", false)) and int(unit.get("attacks_this_turn", 0)) < 1
		b.text = "%s\nATK %d  HP %d\nEscudo %d\n%s" % [str(unit.get("name", "Unit")), int(unit.get("attack", 0)), int(unit.get("health", 0)), int(unit.get("shield", 0)), "LISTO" if ready else "ESPERA"]
		if i == selected_attacker_index:
			b.modulate = Color(0.7, 1.0, 0.7, 1)
		b.pressed.connect(func(): _on_player_unit_pressed(i))
		player_board_box.add_child(b)


func _render_log() -> void:
	log_label.clear()
	var start := maxi(0, log_lines.size() - 12)
	for i in range(start, log_lines.size()):
		log_label.append_text(str(log_lines[i]) + "\n")


func _log(msg: String) -> void:
	log_lines.append(msg)
	if log_lines.size() > 100:
		log_lines = log_lines.slice(log_lines.size() - 100, log_lines.size())


func _on_hand_card_pressed(index: int) -> void:
	if engine == null or engine.state.is_ended() or engine.state.current_player_index != 0:
		return
	selected_attacker_index = -1
	selected_hand_index = index
	var card: Dictionary = engine.state.players[0].hand[index]
	var check: Dictionary = engine.validator.can_play_card(0, index, {})
	if check.get("ok", false):
		var res: Dictionary = engine.play_card(0, index, {})
		if res.get("ok", false):
			_log("Juegas %s" % str(card.get("name", card.get("id", "carta"))))
			selected_hand_index = -1
		else:
			status_text = "No se pudo jugar: %s" % str(res.get("reason", ""))
	elif str(check.get("reason", "")) == "target_required":
		status_text = "Selecciona objetivo para %s" % str(card.get("name", "carta"))
		var auto := _auto_target_for_selected_card(card)
		if not auto.is_empty():
			var res2: Dictionary = engine.play_card(0, index, auto)
			if res2.get("ok", false):
				_log("Juegas %s" % str(card.get("name", "carta")))
				selected_hand_index = -1
			else:
				status_text = "Objetivo inválido: %s" % str(res2.get("reason", ""))
	else:
		status_text = "No puedes jugar esa carta: %s" % str(check.get("reason", ""))
	_update_ui()
	_maybe_run_ai()


func _auto_target_for_selected_card(card: Dictionary) -> Dictionary:
	var needs_enemy_unit := false
	var needs_friendly_unit := false
	for eff in card.get("effects", []):
		var ts := str((eff as Dictionary).get("target", ""))
		if ts == "friendly_commander":
			return {"type":"commander","player_index":0}
		if ts == "enemy_commander":
			return {"type":"commander","player_index":1}
		if ts == "enemy_unit":
			needs_enemy_unit = true
		if ts == "friendly_unit":
			needs_friendly_unit = true
	if needs_enemy_unit or needs_friendly_unit:
		return {}
	return {}


func _on_player_unit_pressed(index: int) -> void:
	if engine == null or engine.state.is_ended() or engine.state.current_player_index != 0:
		return
	if selected_hand_index >= 0:
		var card: Dictionary = engine.state.players[0].hand[selected_hand_index]
		var target := {"type":"unit","player_index":0,"board_index":index}
		var res: Dictionary = engine.play_card(0, selected_hand_index, target)
		if res.get("ok", false):
			_log("Juegas %s sobre unidad aliada" % str(card.get("name", "carta")))
			selected_hand_index = -1
			_update_ui()
			_maybe_run_ai()
			return
	var unit: Dictionary = engine.state.players[0].board[index]
	if bool(unit.get("can_attack", false)) and int(unit.get("attacks_this_turn", 0)) < 1:
		selected_attacker_index = index
		selected_hand_index = -1
		status_text = "Unidad lista para atacar. Elige objetivo."
	else:
		status_text = "Esa unidad no puede atacar ahora."
	_update_ui()


func _on_enemy_unit_pressed(index: int) -> void:
	if engine == null or engine.state.is_ended() or engine.state.current_player_index != 0:
		return
	if selected_hand_index >= 0:
		var card: Dictionary = engine.state.players[0].hand[selected_hand_index]
		var target := {"type":"unit","player_index":1,"board_index":index}
		var res: Dictionary = engine.play_card(0, selected_hand_index, target)
		if res.get("ok", false):
			_log("Juegas %s sobre unidad enemiga" % str(card.get("name", "carta")))
			selected_hand_index = -1
			_update_ui()
			_maybe_run_ai()
			return
	if selected_attacker_index < 0:
		status_text = "Selecciona primero una unidad atacante."
		_update_ui()
		return
	var res2: Dictionary = engine.attack(0, selected_attacker_index, {"type":"unit","player_index":1,"board_index":index})
	if res2.get("ok", false):
		_log("Ataque a unidad enemiga.")
		selected_attacker_index = -1
	else:
		status_text = "Ataque inválido: %s" % str(res2.get("reason", ""))
	_update_ui()
	_maybe_run_ai()


func _on_enemy_commander_pressed() -> void:
	if engine == null or engine.state.is_ended() or engine.state.current_player_index != 0:
		return
	if selected_hand_index >= 0:
		var card: Dictionary = engine.state.players[0].hand[selected_hand_index]
		var target := {"type":"commander","player_index":1}
		var res: Dictionary = engine.play_card(0, selected_hand_index, target)
		if res.get("ok", false):
			_log("Juegas %s sobre comandante enemigo" % str(card.get("name", "carta")))
			selected_hand_index = -1
			_update_ui()
			_maybe_run_ai()
			return
	if selected_attacker_index < 0:
		status_text = "Selecciona primero una unidad atacante."
		_update_ui()
		return
	var res2: Dictionary = engine.attack(0, selected_attacker_index, {"type":"commander","player_index":1})
	if res2.get("ok", false):
		_log("Ataque al comandante enemigo.")
		selected_attacker_index = -1
	else:
		status_text = "Ataque inválido: %s" % str(res2.get("reason", ""))
	_update_ui()
	_maybe_run_ai()


func _on_end_turn() -> void:
	if engine == null or engine.state.is_ended() or engine.state.current_player_index != 0:
		return
	var res: Dictionary = engine.end_turn(0)
	if res.get("ok", false):
		_log("Terminas tu turno.")
		selected_attacker_index = -1
		selected_hand_index = -1
		_update_ui()
		_maybe_run_ai()
	else:
		status_text = "No se pudo terminar turno: %s" % str(res.get("reason", ""))


func _on_difficulty_selected(index: int) -> void:
	match index:
		0:
			ai_difficulty = "easy"
		1:
			ai_difficulty = "normal"
		2:
			ai_difficulty = "hard"
	status_text = "Dificultad IA: %s" % ai_difficulty
	_update_ui()


func _maybe_run_ai() -> void:
	if engine == null or not ai_enabled or engine.state.is_ended():
		return
	if engine.state.current_player_index != 1:
		return
	var safety := 0
	while engine != null and not engine.state.is_ended() and engine.state.current_player_index == 1 and safety < 50:
		safety += 1
		var action: Dictionary = ai.choose_action(engine, 1, ai_difficulty)
		if action.is_empty() or str(action.get("type", "")) == "end_turn":
			engine.end_turn(1)
			_log("IA termina turno.")
			break
		var t := str(action.get("type", ""))
		if t == "play_card":
			var idx := int(action.get("hand_index", -1))
			var target: Dictionary = action.get("target", {})
			var card_name := "carta"
			if idx >= 0 and idx < engine.state.players[1].hand.size():
				card_name = str(engine.state.players[1].hand[idx].get("name", "carta"))
			var r: Dictionary = engine.play_card(1, idx, target)
			if r.get("ok", false):
				_log("IA juega %s." % card_name)
			else:
				engine.end_turn(1)
				_log("IA termina turno.")
				break
		elif t == "attack":
			var r2: Dictionary = engine.attack(1, int(action.get("attacker_board_index", -1)), action.get("target", {}))
			if r2.get("ok", false):
				_log("IA ataca.")
			else:
				engine.end_turn(1)
				_log("IA termina turno.")
				break
		else:
			engine.end_turn(1)
			break
	_update_ui()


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
		status_text = ("Victoria!" if result == "win" else "Derrota.") + " +%d CG. Balance: %d CG" % [gained, bal]
	else:
		_log("Recompensa no aplicada: %s" % str(reward_res.get("reason","")))


func _on_back() -> void:
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
