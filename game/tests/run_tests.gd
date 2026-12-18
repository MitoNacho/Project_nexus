extends SceneTree

## Headless test runner for Project Nexus.
## Usage: Godot --headless --path game -s res://tests/run_tests.gd

const CardDataScript = preload("res://scripts/cards/card_data.gd")
const PlayerStateScript = preload("res://scripts/core/player_state.gd")
const GameStateScript = preload("res://scripts/core/game_state.gd")
const DeckManagerScript = preload("res://scripts/core/deck_manager.gd")
const BoardManagerScript = preload("res://scripts/core/board_manager.gd")
const ActionValidatorScript = preload("res://scripts/core/action_validator.gd")
const EffectResolverScript = preload("res://scripts/cards/effect_resolver.gd")
const CombatEngineScript = preload("res://scripts/core/combat_engine.gd")
const CardDatabaseScript = preload("res://scripts/cards/card_database.gd")
const SaveSystemScript = preload("res://scripts/systems/save_system.gd")
const CollectionSystemScript = preload("res://scripts/systems/collection_system.gd")
const DeckSystemScript = preload("res://scripts/systems/deck_system.gd")
const EconomySystemScript = preload("res://scripts/systems/economy_system.gd")
const ProgressionSystemScript = preload("res://scripts/systems/progression_system.gd")
const SettingsSystemScript = preload("res://scripts/systems/settings_system.gd")
const UIFxScript = preload("res://scripts/ui/ui_fx.gd")
const UnitViewScript = preload("res://scripts/ui/unit_view.gd")
const UIOverlayScript = preload("res://scripts/ui/ui_overlay.gd")
const DeployFieldScript = preload("res://scripts/ui/deploy_field.gd")
const BoardBackdropScript = preload("res://scripts/ui/board_backdrop.gd")
const SfxScript = preload("res://scripts/audio/sfx.gd")

var _passed: int = 0
var _failed: int = 0
var _errors: Array[String] = []


func _init() -> void:
	print("=== PROJECT NEXUS TEST RUNNER ===")
	_run_suite("smoke", _test_smoke)
	_run_suite("project_config", _test_project_config)
	_run_suite("core_sanity", _test_core_sanity)
	_run_suite("phase1_setup", _test_phase1_setup)
	_run_suite("phase1_play_card", _test_phase1_play_card)
	_run_suite("phase1_combat", _test_phase1_combat)
	_run_suite("attack_cycle_regression", _test_attack_cycle_regression)
	_run_suite("phase1_victory_fatigue", _test_phase1_victory_and_fatigue)
	_run_suite("phase1_effects", _test_phase1_effects)
	_run_suite("phase1_full_game_simulation", _test_phase1_full_game_simulation)
	_run_suite("phase2_cards", _test_phase2_cards)
	await _run_suite_async("phase3_ui_smoke", _test_phase3_ui_smoke)
	_run_suite("phase5_ai", _test_phase5_ai)
	_run_suite("phase6_collection_deck", _test_phase6_collection_deck)
	_run_suite("phase7_economy_packs", _test_phase7_economy_packs)
	_run_suite("phase9_sim_equivalence_fixture", _test_phase9_sim_equivalence_fixture)
	_run_suite("phase10_persistence_audit", _test_phase10_persistence_audit)
	await _run_suite_async("phase13_ui_presentation", _test_phase13_ui_presentation)
	await _run_suite_async("phase13_visual_depth", _test_phase13_visual_depth)
	await _run_suite_async("phase13_pack_reveal", _test_phase13_pack_reveal)
	await _run_suite_async("phase13_scene_transitions", _test_phase13_scene_transitions)
	await _run_suite_async("phase15_portrait_layout", _test_phase15_portrait_layout)
	await _run_suite_async("phase15_2_landscape", _test_phase15_2_landscape)
	await _run_suite_async("battlefield_art_consistency", _test_battlefield_art_consistency)
	_run_suite("new_card_corrections", _test_new_card_corrections)
	await _run_suite_async("new_card_ui_corrections", _test_new_card_ui_corrections)

	print("")
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	if _failed > 0:
		print("FAILURES:")
		for e in _errors:
			print(" - " + e)
		quit(1)
	else:
		print("ALL TESTS PASSED")
		quit(0)


func _run_suite(name: String, fn: Callable) -> void:
	print("-- suite: %s" % name)
	fn.call()


func _run_suite_async(name: String, fn: Callable) -> void:
	print("-- suite: %s" % name)
	await fn.call()


func _assert(condition: bool, message: String) -> void:
	if condition:
		_passed += 1
		print("  [PASS] %s" % message)
	else:
		_failed += 1
		_errors.append(message)
		print("  [FAIL] %s" % message)


func _assert_eq(actual: Variant, expected: Variant, message: String) -> void:
	var ok: bool = (actual == expected)
	if ok:
		_passed += 1
		print("  [PASS] %s" % message)
	else:
		_failed += 1
		var msg := "%s (expected=%s actual=%s)" % [message, str(expected), str(actual)]
		_errors.append(msg)
		print("  [FAIL] %s" % msg)


func _assert_true(condition: bool, message: String) -> void:
	_assert(condition, message)


# ---------- helpers ----------

func _make_unit(id: String, cost: int, atk: int, hp: int, faction: String = "UNE", effects: Array = [], rarity: String = "common") -> Dictionary:
	return {
		"id": id,
		"name": id,
		"faction": faction,
		"type": "unit",
		"rarity": rarity,
		"cost": cost,
		"attack": atk,
		"health": hp,
		"effects": effects.duplicate(true),
		"text": "",
	}


func _make_tech(id: String, cost: int, effects: Array, faction: String = "UNE", rarity: String = "common") -> Dictionary:
	return {
		"id": id,
		"name": id,
		"faction": faction,
		"type": "technology",
		"rarity": rarity,
		"cost": cost,
		"attack": 0,
		"health": 0,
		"effects": effects.duplicate(true),
		"text": "",
	}


func _make_deck(card: Dictionary, n: int = 30) -> Array[Dictionary]:
	var deck: Array[Dictionary] = []
	for i in range(n):
		var c := card.duplicate(true)
		c["uid"] = "%s_%d" % [str(card.get("id", "card")), i]
		deck.append(c)
	return deck


func _make_mixed_deck() -> Array[Dictionary]:
	var deck: Array[Dictionary] = []
	for i in range(10):
		deck.append(_make_unit("u1_%d" % i, 1, 1, 2))
	for i in range(10):
		deck.append(_make_unit("u2_%d" % i, 2, 2, 3))
	for i in range(10):
		deck.append(_make_unit("u3_%d" % i, 3, 3, 3))
	return deck


func _new_engine() -> Object:
	return CombatEngineScript.new()


func _card_from_db(db, card_id: String) -> Dictionary:
	for card_any in db.get_all_cards():
		var card: Dictionary = card_any
		if str(card.get("id", "")) == card_id:
			return card.duplicate(true)
	return {}


func _collect_card_views(node: Node, out: Array) -> void:
	if node.has_method("get_card_data"):
		out.append(node)
	for child in node.get_children():
		_collect_card_views(child, out)


func _find_button_with_text(node: Node, wanted: String) -> Button:
	if node is Button and (node as Button).text == wanted:
		return node
	for child in node.get_children():
		var found := _find_button_with_text(child, wanted)
		if found != null:
			return found
	return null


# ---------- smoke / baseline ----------

func _test_smoke() -> void:
	_assert(true, "test runner executes")
	_assert(Engine.is_editor_hint() == false, "running outside editor")
	_assert(ProjectSettings.get_setting("application/config/name") == "Project Nexus", "project name is set")
	_assert(FileAccess.file_exists("res://scenes/main_menu.tscn"), "main menu scene exists")
	_assert(FileAccess.file_exists("res://scripts/ui/main_menu.gd"), "main menu script exists")
	_assert(DirAccess.dir_exists_absolute("res://scripts/core"), "core dir exists")
	_assert(DirAccess.dir_exists_absolute("res://scripts/cards"), "cards dir exists")
	_assert(DirAccess.dir_exists_absolute("res://data/cards"), "data/cards dir exists")


func _test_project_config() -> void:
	var cf := ConfigFile.new()
	var err := cf.load("res://project.godot")
	_assert_eq(err, OK, "project.godot parses as ConfigFile")
	_assert_eq(int(cf.get_value("", "config_version", 0)), 5, "project.godot declares config_version 5 in the global section")
	var features: PackedStringArray = cf.get_value("application", "config/features", PackedStringArray())
	_assert_true(features.has("4.3"), "project.godot declares the Godot 4.3 feature")
	_assert_eq(int(cf.get_value("display", "window/handheld/orientation", 1)), 0,
		"handheld orientation is locked to landscape")
	var exports := ConfigFile.new()
	_assert_eq(exports.load("res://export_presets.cfg"), OK, "export_presets.cfg parses as ConfigFile")
	var android_options := ""
	for section in exports.get_sections():
		if str(exports.get_value(section, "platform", "")) == "Android":
			android_options = section + ".options"
			break
	_assert_true(android_options != "", "an Android export preset exists")
	if android_options != "":
		_assert_eq(int(exports.get_value(android_options, "screen/orientation", 1)), 0,
			"Android export preset is locked to landscape")


func _test_core_sanity() -> void:
	var autoloads := []
	for key in ProjectSettings.get_property_list():
		var n: String = key.get("name", "")
		if n.begins_with("autoload/"):
			autoloads.append(n)
	_assert_eq(autoloads.size(), 0, "no autoloads configured (explicit instantiation)")
	_assert_eq(int(ProjectSettings.get_setting("display/window/size/viewport_width")), 720, "viewport width 720")
	_assert_eq(int(ProjectSettings.get_setting("display/window/size/viewport_height")), 1280, "viewport height 1280")


func _test_battlefield_art_consistency() -> void:
	var scene := load("res://scenes/components/card_view.tscn") as PackedScene
	_assert_true(scene != null, "card view scene loads for art comparison")
	if scene != null:
		var hand_view: Control = scene.instantiate()
		get_root().add_child(hand_view)
		await create_timer(0.01).timeout
		var state := GameStateScript.new()
		var board := BoardManagerScript.new(state)
		var card := _make_unit("une_soldier", 1, 2, 1, "UNE", [], "rare")
		card["name"] = "Soldado U.N.E."
		var unit: Dictionary = board.summon_unit(0, card).get("unit", {})
		hand_view.call("set_card", card, -1)
		var battlefield_view = UnitViewScript.new()
		get_root().add_child(battlefield_view)
		await create_timer(0.01).timeout
		battlefield_view.call("set_unit", unit, 0, true)
		var hand_texture: Texture2D = hand_view.get("_art_rect").texture
		var field_texture: Texture2D = battlefield_view.get("_art").texture
		_assert_true(hand_texture != null and field_texture != null,
			"hand and battlefield card faces load an art texture")
		_assert_eq(field_texture.resource_path, hand_texture.resource_path,
			"battlefield card face renders the exact hand card art")
		var inspect_root := Control.new()
		get_root().add_child(inspect_root)
		var inspect_overlay := UIOverlay.open_card(inspect_root, unit, 1.55, -1)
		await create_timer(0.01).timeout
		var inspect_cards := inspect_overlay.find_children("*", "TextureRect", true, false)
		var inspect_texture: Texture2D = null
		for node in inspect_cards:
			var tex: Texture2D = (node as TextureRect).texture
			if tex != null and tex.resource_path == hand_texture.resource_path:
				inspect_texture = tex
				break
		_assert_true(inspect_texture != null,
			"card inspection opened from the battlefield renders the same art")
		inspect_overlay.queue_free()
		inspect_root.queue_free()
		battlefield_view.queue_free()
		hand_view.queue_free()
		await create_timer(0.01).timeout

	var state := GameStateScript.new()
	var board := BoardManagerScript.new(state)
	var card := _make_unit("une_soldier", 1, 2, 1, "UNE", [], "rare")
	card["name"] = "Soldado U.N.E."
	var result: Dictionary = board.summon_unit(0, card)
	_assert_true(result.get("ok", false), "unit summons for art consistency check")
	var unit: Dictionary = result.get("unit", {})
	for field in ["id", "faction", "type", "rarity", "name", "text"]:
		_assert_eq(str(unit.get(field, "")), str(card.get(field, "")),
			"summoned unit preserves %s for the battlefield card face" % field)
	_assert_eq(str(unit.get("card_id", "")), str(card.get("id", "")),
		"summoned unit preserves card_id for the battlefield card face")
	var expected_path := "res://assets/cards/art_une_soldier.png"
	_assert_true(ResourceLoader.exists(expected_path), "specific art asset exists for regression card")
	_assert_eq(UITheme.art_path_for_card(card), expected_path, "hand card resolves its own art")
	_assert_eq(UITheme.art_path_for_card(unit), expected_path, "battlefield unit resolves the same art")

	var custom_card := card.duplicate(true)
	custom_card["art_path"] = "res://assets/ui/icon_card.png"
	var custom_unit: Dictionary = board.summon_unit(1, custom_card).get("unit", {})
	_assert_eq(str(custom_unit.get("art_path", "")), str(custom_card["art_path"]),
		"summoned unit preserves an explicit art_path override")
	_assert_eq(UITheme.art_path_for_card(custom_unit), str(custom_card["art_path"]),
		"battlefield unit uses the explicit art_path override")

	var legacy_unit := unit.duplicate(true)
	legacy_unit.erase("id")
	_assert_eq(UITheme.art_path_for_card(legacy_unit), expected_path,
		"legacy units with only card_id still resolve their card art")


# ---------- Phase 1 ----------

func _test_phase1_setup() -> void:
	var engine: Object = _new_engine()
	var d0 := _make_mixed_deck()
	var d1 := _make_mixed_deck()
	var r: Dictionary = engine.setup_game(d0, d1, 12345, 0)
	_assert_true(r.get("ok", false), "setup_game succeeds")
	_assert_eq(engine.state.phase, "main", "phase is main after setup")
	_assert_eq(engine.state.current_player_index, 0, "starting player is 0")
	_assert_eq(engine.state.players[0].hp, 30, "player 0 starts with 30 HP")
	_assert_eq(engine.state.players[1].hp, 30, "player 1 starts with 30 HP")
	_assert_eq(engine.state.players[0].hand.size(), 3, "player 0 draws starting hand 3")
	_assert_eq(engine.state.players[1].hand.size(), 3, "player 1 draws starting hand 3")
	_assert_eq(engine.state.players[0].deck.size(), 27, "player 0 deck reduced by 3")
	_assert_eq(engine.state.players[1].deck.size(), 27, "player 1 deck reduced by 3")
	_assert_eq(engine.state.players[0].max_energy, 1, "player 0 gains 1 max energy on first turn")
	_assert_eq(engine.state.players[0].energy, 1, "player 0 energy refilled")
	_assert_eq(engine.state.players[1].max_energy, 0, "player 1 has no energy before turn")

	# Determinism: same seed => same hand order
	var engine2: Object = _new_engine()
	engine2.setup_game(_make_mixed_deck(), _make_mixed_deck(), 12345, 0)
	var ids_a: Array = engine.state.players[0].hand.map(func(c: Dictionary): return c.get("uid", ""))
	var ids_b: Array = engine2.state.players[0].hand.map(func(c: Dictionary): return c.get("uid", ""))
	_assert_eq(str(ids_a), str(ids_b), "same seed gives same starting hand")


func _test_phase1_play_card() -> void:
	var engine: Object = _new_engine()
	# Decks where p0 will draw low-cost units.
	var d0 := _make_deck(_make_unit("cheap", 1, 2, 1), 30)
	var d1 := _make_deck(_make_unit("cheap2", 1, 1, 1), 30)
	engine.setup_game(d0, d1, 99, 0)
	var p0: Object = engine.state.players[0]
	_assert_eq(p0.energy, 1, "p0 has 1 energy")

	# Play valid card
	var play: Dictionary = engine.play_card(0, 0)
	_assert_true(play.get("ok", false), "playing valid 1-cost unit succeeds")
	_assert_eq(p0.board.size(), 1, "unit is on board")
	_assert_eq(p0.hand.size(), 2, "card removed from hand")
	_assert_eq(p0.energy, 0, "energy spent")
	_assert_eq(bool(p0.board[0].get("can_attack", true)), false, "summoning sickness applied")

	# Cannot play without energy
	var no_energy: Dictionary = engine.play_card(0, 0)
	_assert_eq(no_energy.get("ok", true), false, "cannot play without energy")
	_assert_eq(str(no_energy.get("reason", "")), "not_enough_energy", "reason is not_enough_energy")

	# Wrong turn
	var wrong_turn: Dictionary = engine.play_card(1, 0)
	_assert_eq(wrong_turn.get("ok", true), false, "cannot play on opponent turn")
	_assert_eq(str(wrong_turn.get("reason", "")), "not_your_turn", "reason is not_your_turn")

	# End turn, p1 gets energy and draws
	var endr: Dictionary = engine.end_turn(0)
	_assert_true(endr.get("ok", false), "end_turn succeeds")
	_assert_eq(engine.state.current_player_index, 1, "turn passes to player 1")
	_assert_eq(engine.state.players[1].max_energy, 1, "p1 max energy 1")
	_assert_eq(engine.state.players[1].energy, 1, "p1 energy refilled")
	_assert_eq(engine.state.players[1].hand.size(), 4, "p1 drew a card (3 starting + 1)")

	# Board limit
	var engine2: Object = _new_engine()
	engine2.setup_game(_make_deck(_make_unit("cheap", 0, 1, 1), 30), _make_deck(_make_unit("x", 0, 1, 1), 30), 1, 0)
	# give enough energy
	engine2.state.players[0].energy = 10
	engine2.state.players[0].max_energy = 10
	# fill hand with 0-cost units
	engine2.state.players[0].hand.clear()
	for i in range(6):
		engine2.state.players[0].hand.append(_make_unit("filler_%d" % i, 0, 1, 1))
	for i in range(5):
		var pr: Dictionary = engine2.play_card(0, 0)
		_assert_true(pr.get("ok", false), "can play unit %d" % (i + 1))
	_assert_eq(engine2.state.players[0].board.size(), 5, "board has 5 units")
	var sixth: Dictionary = engine2.play_card(0, 0)
	_assert_eq(sixth.get("ok", true), false, "6th unit rejected")
	_assert_eq(str(sixth.get("reason", "")), "board_full", "reason board_full")


func _test_phase1_combat() -> void:
	var engine: Object = _new_engine()
	var d0 := _make_deck(_make_unit("atk", 1, 3, 2), 30)
	var d1 := _make_deck(_make_unit("def", 1, 1, 4), 30)
	engine.setup_game(d0, d1, 7, 0)

	# Play attacker
	engine.play_card(0, 0)
	# Can't attack same turn (summoning sickness)
	var early: Dictionary = engine.attack(0, 0, {"type": "commander", "player_index": 1})
	_assert_eq(early.get("ok", true), false, "cannot attack with summoning sickness")
	_assert_eq(str(early.get("reason", "")), "attacker_cannot_attack", "reason attacker_cannot_attack")

	# End turn, opponent plays, end turn, now can attack
	engine.end_turn(0)
	engine.play_card(1, 0) # p1 plays defender
	engine.end_turn(1)
	_assert_eq(bool(engine.state.players[0].board[0].get("can_attack", false)), true, "unit can attack after turn passes")

	# Attack enemy unit (3 atk into 4 hp defender that deals 1 back)
	var atk: Dictionary = engine.attack(0, 0, {"type": "unit", "player_index": 1, "board_index": 0})
	_assert_true(atk.get("ok", false), "attack succeeds")
	_assert_eq(int(engine.state.players[1].board[0].get("health", -1)), 1, "defender took 3 damage (4-3=1)")
	_assert_eq(int(engine.state.players[0].board[0].get("health", -1)), 1, "attacker took 1 damage (2-1=1)")
	_assert_eq(bool(engine.state.players[0].board[0].get("can_attack", true)), false, "attacker cannot attack again")

	# Cannot attack twice
	var twice: Dictionary = engine.attack(0, 0, {"type": "unit", "player_index": 1, "board_index": 0})
	_assert_eq(twice.get("ok", true), false, "cannot attack twice")

	# Kill unit and verify removal
	engine.end_turn(0)
	engine.end_turn(1) # back to p0, refresh attack
	var kill: Dictionary = engine.attack(0, 0, {"type": "unit", "player_index": 1, "board_index": 0})
	_assert_true(kill.get("ok", false), "killing attack succeeds")
	_assert_eq(engine.state.players[1].board.size(), 0, "defender removed from board")
	_assert_eq(engine.state.players[1].graveyard.size() >= 1, true, "defender in graveyard")

	# Attack commander with a fresh attacker (previous attacker died in lethal trade)
	engine.state.players[0].hand.clear()
	engine.state.players[0].hand.append(_make_unit("face", 0, 3, 2))
	engine.state.players[0].energy = 1
	var play_face: Dictionary = engine.play_card(0, 0)
	_assert_true(play_face.get("ok", false), "play face attacker")
	engine.end_turn(0)
	engine.end_turn(1)
	var hp_before: int = engine.state.players[1].hp
	var face: Dictionary = engine.attack(0, 0, {"type": "commander", "player_index": 1})
	_assert_true(face.get("ok", false), "can attack commander")
	_assert_eq(engine.state.players[1].hp, hp_before - 3, "commander took attack damage")


func _test_phase1_victory_and_fatigue() -> void:
	# Victory by commander damage
	var engine: Object = _new_engine()
	engine.setup_game(_make_deck(_make_unit("big", 0, 10, 10), 30), _make_deck(_make_unit("x", 0, 1, 1), 30), 1, 0)
	engine.state.players[0].energy = 10
	engine.state.players[0].hand.clear()
	engine.state.players[0].hand.append(_make_unit("big", 0, 10, 10))
	engine.play_card(0, 0)
	engine.end_turn(0); engine.end_turn(1)
	engine.attack(0, 0, {"type": "commander", "player_index": 1})
	engine.end_turn(0); engine.end_turn(1)
	engine.attack(0, 0, {"type": "commander", "player_index": 1})
	engine.end_turn(0); engine.end_turn(1)
	var fin: Dictionary = engine.attack(0, 0, {"type": "commander", "player_index": 1})
	_assert_true(fin.get("ok", false), "final attack resolves")
	_assert_eq(engine.state.is_ended(), true, "game ended")
	_assert_eq(engine.state.winner_index, 0, "player 0 wins")

	# Actions rejected after game end
	var after: Dictionary = engine.end_turn(0)
	_assert_eq(after.get("ok", true), false, "cannot act after game end")

	# Fatigue
	var engine2: Object = _new_engine()
	engine2.setup_game(_make_deck(_make_unit("x", 1, 1, 1), 5), _make_deck(_make_unit("x", 1, 1, 1), 5), 2, 0)
	# empty deck
	engine2.state.players[0].deck.clear()
	engine2.state.players[0].hand.clear()
	var hp_before: int = engine2.state.players[0].hp
	# End turn so p1 plays, then back to p0 triggers draw + fatigue
	engine2.end_turn(0) # p1 turn starts, draws
	engine2.end_turn(1) # p0 turn starts, draws from empty deck => fatigue 1
	_assert_eq(engine2.state.players[0].hp, hp_before - 1, "fatigue deals 1 damage")
	# next fatigue
	engine2.end_turn(0)
	engine2.end_turn(1)
	_assert_eq(engine2.state.players[0].hp, hp_before - 1 - 2, "fatigue increments to 2")

	# Fatigue can kill
	var engine3: Object = _new_engine()
	engine3.setup_game(_make_deck(_make_unit("x", 1, 1, 1), 5), _make_deck(_make_unit("x", 1, 1, 1), 5), 3, 0)
	engine3.state.players[0].deck.clear()
	engine3.state.players[0].hp = 1
	engine3.state.players[0].fatigue_damage = 0
	engine3.end_turn(0)
	engine3.end_turn(1) # draws from empty -> fatigue 1 -> hp 0
	_assert_eq(engine3.state.is_ended(), true, "fatigue kills player")
	_assert_eq(engine3.state.winner_index, 1, "opponent wins on fatigue death")

func _test_phase1_effects() -> void:
	# Damage spell to commander
	var engine: Object = _new_engine()
	var bolt := _make_tech("bolt", 1, [{"type": "damage", "amount": 3, "target": "enemy_commander"}])
	engine.setup_game(_make_deck(bolt, 30), _make_deck(_make_unit("x", 1, 1, 1), 30), 10, 0)
	engine.state.players[0].energy = 5
	var r: Dictionary = engine.play_card(0, 0, {"type": "commander", "player_index": 1})
	_assert_true(r.get("ok", false), "damage spell can be played")
	_assert_eq(engine.state.players[1].hp, 27, "damage spell dealt 3 to commander")

	# AOE damage
	var engine2: Object = _new_engine()
	var aoe := _make_tech("nova", 2, [{"type": "aoe_damage", "amount": 2, "target": "all_enemy_units"}])
	engine2.setup_game(_make_deck(aoe, 30), _make_deck(_make_unit("m", 1, 1, 3), 30), 11, 0)
	# put two enemy units on board manually
	engine2.state.players[1].board.append({"instance_id": 100, "card_id": "m1", "name": "m1", "attack": 1, "health": 3, "max_health": 3, "can_attack": false, "attacks_this_turn": 0, "shield": 0})
	engine2.state.players[1].board.append({"instance_id": 101, "card_id": "m2", "name": "m2", "attack": 1, "health": 2, "max_health": 2, "can_attack": false, "attacks_this_turn": 0, "shield": 0})
	engine2.state.players[0].energy = 5
	engine2.state.players[0].hand.clear()
	engine2.state.players[0].hand.append(aoe.duplicate(true))
	var r2: Dictionary = engine2.play_card(0, 0)
	_assert_true(r2.get("ok", false), "aoe spell resolves")
	# one should be at 1 hp, other dead (2 hp - 2 = 0)
	_assert_eq(engine2.state.players[1].board.size(), 1, "one enemy unit survived aoe")
	_assert_eq(int(engine2.state.players[1].board[0].get("health", -1)), 1, "survivor has 1 hp")

	# Heal
	var engine3: Object = _new_engine()
	var heal := _make_tech("heal", 1, [{"type": "heal", "amount": 5, "target": "friendly_commander"}])
	engine3.setup_game(_make_deck(heal, 30), _make_deck(_make_unit("x", 1, 1, 1), 30), 12, 0)
	engine3.state.players[0].hp = 20
	engine3.state.players[0].energy = 5
	engine3.state.players[0].hand.clear()
	engine3.state.players[0].hand.append(heal.duplicate(true))
	var r3: Dictionary = engine3.play_card(0, 0, {"type": "commander", "player_index": 0})
	_assert_true(r3.get("ok", false), "heal resolves")
	_assert_eq(engine3.state.players[0].hp, 25, "heal restored 5 hp")
	# heal cap
	engine3.state.players[0].hand.append(heal.duplicate(true))
	engine3.state.players[0].energy = 5
	engine3.play_card(0, 0, {"type": "commander", "player_index": 0})
	_assert_eq(engine3.state.players[0].hp, 30, "heal capped at max hp")

	# Draw
	var engine4: Object = _new_engine()
	var draw := _make_tech("draw2", 1, [{"type": "draw", "amount": 2}])
	engine4.setup_game(_make_deck(_make_unit("x", 1, 1, 1), 30), _make_deck(_make_unit("x", 1, 1, 1), 30), 13, 0)
	var hand_before: int = engine4.state.players[0].hand.size()
	engine4.state.players[0].energy = 5
	engine4.state.players[0].hand.clear()
	engine4.state.players[0].hand.append(draw.duplicate(true))
	var r4: Dictionary = engine4.play_card(0, 0)
	_assert_true(r4.get("ok", false), "draw spell resolves")
	_assert_eq(engine4.state.players[0].hand.size(), 2, "drew 2 cards (hand was cleared then drew 2)")

	# Shield
	var engine5: Object = _new_engine()
	var shield_spell := _make_tech("shield", 1, [{"type": "shield", "amount": 3, "target": "friendly_commander"}])
	engine5.setup_game(_make_deck(shield_spell, 30), _make_deck(_make_unit("x", 1, 1, 1), 30), 14, 0)
	engine5.state.players[0].energy = 5
	engine5.state.players[0].hand.clear()
	engine5.state.players[0].hand.append(shield_spell.duplicate(true))
	var r5: Dictionary = engine5.play_card(0, 0, {"type": "commander", "player_index": 0})
	_assert_true(r5.get("ok", false), "shield spell resolves")
	_assert_eq(engine5.state.players[0].shield, 3, "commander gained shield 3")
	engine5.effects.apply_damage_to_commander(0, 2)
	_assert_eq(engine5.state.players[0].shield, 1, "shield absorbed 2")
	_assert_eq(engine5.state.players[0].hp, 30, "hp intact after partial shield")
	engine5.effects.apply_damage_to_commander(0, 5)
	_assert_eq(engine5.state.players[0].shield, 0, "shield depleted")
	_assert_eq(engine5.state.players[0].hp, 26, "remaining damage went to hp")

	# Buff
	var engine6: Object = _new_engine()
	var buff := _make_tech("buff", 1, [{"type": "buff", "attack": 2, "health": 2, "target": "friendly_unit"}])
	engine6.setup_game(_make_deck(_make_unit("soldier", 1, 1, 1), 30), _make_deck(_make_unit("x", 1, 1, 1), 30), 15, 0)
	engine6.state.players[0].energy = 10
	engine6.play_card(0, 0) # summon 1/1
	engine6.state.players[0].hand.clear()
	engine6.state.players[0].hand.append(buff.duplicate(true))
	var r6: Dictionary = engine6.play_card(0, 0, {"type": "unit", "player_index": 0, "board_index": 0})
	_assert_true(r6.get("ok", false), "buff resolves")
	_assert_eq(int(engine6.state.players[0].board[0].get("attack", 0)), 3, "buff increased attack")
	_assert_eq(int(engine6.state.players[0].board[0].get("health", 0)), 3, "buff increased health")

func _test_phase1_full_game_simulation() -> void:
	var engine: Object = _new_engine()
	var d0 := _make_mixed_deck()
	var d1 := _make_mixed_deck()
	var r: Dictionary = engine.setup_game(d0, d1, 777, 0)
	_assert_true(r.get("ok", false), "full sim setup ok")
	var guard := 0
	while not engine.state.is_ended() and guard < 400:
		guard += 1
		var pidx: int = engine.state.current_player_index
		# play any affordable cards
		var played := true
		while played:
			played = false
			var p = engine.state.players[pidx]
			for i in range(p.hand.size()):
				var card: Dictionary = p.hand[i]
				var check: Dictionary = engine.validator.can_play_card(pidx, i, {})
				if check.get("ok", false):
					var pr: Dictionary = engine.play_card(pidx, i, {})
					if pr.get("ok", false):
						played = true
						break
				elif str(check.get("reason", "")) == "target_required":
					# provide a simple valid target
					var tgt := {}
					for eff in card.get("effects", []):
						var ts: String = str((eff as Dictionary).get("target", ""))
						if ts == "enemy_commander":
							tgt = {"type":"commander","player_index":1-pidx}
						elif ts == "friendly_commander":
							tgt = {"type":"commander","player_index":pidx}
						elif ts == "enemy_unit_or_commander":
							tgt = {"type":"commander","player_index":1-pidx}
						elif ts == "enemy_unit":
							if engine.state.players[1-pidx].board.size() > 0:
								tgt = {"type":"unit","player_index":1-pidx,"board_index":0}
						elif ts == "friendly_unit":
							if engine.state.players[pidx].board.size() > 0:
								tgt = {"type":"unit","player_index":pidx,"board_index":0}
						elif ts == "friendly_unit_or_commander":
							tgt = {"type":"commander","player_index":pidx}
					if not tgt.is_empty():
						var pr2: Dictionary = engine.play_card(pidx, i, tgt)
						if pr2.get("ok", false):
							played = true
							break
			if engine.state.is_ended():
				break
		# attack face with all ready units
		if not engine.state.is_ended():
			var p2 = engine.state.players[pidx]
			for i in range(p2.board.size()):
				var unit: Dictionary = p2.board[i]
				if bool(unit.get("can_attack", false)) and int(unit.get("attacks_this_turn", 0)) < 1:
					engine.attack(pidx, i, {"type":"commander","player_index":1-pidx})
					if engine.state.is_ended():
						break
		if engine.state.is_ended():
			break
		engine.end_turn(pidx)
	_assert_true(engine.state.is_ended(), "full sim ends with a winner")
	_assert_true(engine.state.winner_index in [0,1], "full sim has valid winner")
	_assert_true(guard < 400, "full sim did not infinite loop")

func _test_phase2_cards() -> void:
	var db_script = load("res://scripts/cards/card_database.gd")
	var db = db_script.new()
	var res: Dictionary = db.load_from_file("res://data/cards/core_set.json")
	_assert_true(res.get("ok", false), "core_set.json loads")
	_assert_true(int(res.get("count", 0)) >= 77, "catalog has at least 77 cards after Phase 16 integration")
	_assert_true(db.errors().is_empty(), "catalog has no validation errors")
	_assert_true(db.has_card("une_soldier"), "contains une_soldier")
	_assert_true(db.has_card("xenos_queen"), "contains xenos_queen")
	_assert_true(db.has_card("nexus_prime_core"), "contains nexus_prime_core")
	_assert_true(db.has_card("neutral_war_machine"), "contains neutral_war_machine")

	# Faction counts
	_assert_true(db.cards_by_faction("UNE").size() >= 23, "UNE has at least 23 cards after expansion")
	_assert_true(db.cards_by_faction("XENOS").size() >= 22, "XENOS has at least 22 cards after expansion")
	_assert_true(db.cards_by_faction("NEXUS").size() >= 23, "NEXUS has at least 23 cards after expansion")
	_assert_eq(db.cards_by_faction("NEUTRAL").size(), 8, "NEUTRAL has 8 cards")

	# Types
	_assert_true(db.cards_by_type("unit").size() >= 20, "has at least 20 units")
	_assert_true(db.cards_by_type("technology").size() >= 10, "has at least 10 technologies")

	# All 6 effects present
	var found := {}
	for c in db.all_cards():
		for eff in (c as Dictionary).get("effects", []):
			found[str((eff as Dictionary).get("type", ""))] = true
	for t in ["damage", "aoe_damage", "heal", "draw", "shield", "buff"]:
		_assert_true(found.has(t), "catalog includes effect %s" % t)

	# No duplicate IDs
	var ids := {}
	var dup := false
	for c in db.all_cards():
		var id := str((c as Dictionary).get("id", ""))
		if ids.has(id):
			dup = true
		ids[id] = true
	_assert_true(not dup, "no duplicate card IDs")

	# Validate each card has required fields and sane values
	var all_ok := true
	for c in db.all_cards():
		var d: Dictionary = c
		if str(d.get("id", "")) == "" or str(d.get("name", "")) == "":
			all_ok = false
		if int(d.get("cost", -1)) < 0 or int(d.get("cost", 99)) > 10:
			all_ok = false
		if str(d.get("type", "")) == "unit":
			if int(d.get("health", 0)) < 1:
				all_ok = false
	_assert_true(all_ok, "all cards have sane basic fields")

	# Invalid card rejection
	var db2 = db_script.new()
	var bad := "[{\"id\":\"\",\"name\":\"X\",\"faction\":\"BAD\",\"type\":\"unit\",\"rarity\":\"common\",\"cost\":1,\"attack\":1,\"health\":1,\"effects\":[]}]"
	var bad_res: Dictionary = db2.load_from_text(bad)
	_assert_eq(bad_res.get("ok", true), false, "invalid card is rejected")
	_assert_true(db2.count() == 0, "invalid card not loaded")

	# Duplicate ID rejection
	var db3 = db_script.new()
	var dup_json := "[{\"id\":\"a\",\"name\":\"A\",\"faction\":\"UNE\",\"type\":\"unit\",\"rarity\":\"common\",\"cost\":1,\"attack\":1,\"health\":1,\"effects\":[]},{\"id\":\"a\",\"name\":\"A2\",\"faction\":\"UNE\",\"type\":\"unit\",\"rarity\":\"common\",\"cost\":1,\"attack\":1,\"health\":1,\"effects\":[]}]"
	var dup_res: Dictionary = db3.load_from_text(dup_json)
	_assert_eq(db3.count(), 1, "duplicate ID second entry rejected")
	_assert_true((dup_res.get("errors", []) as Array).size() > 0, "duplicate produces error")

	# Unknown effect rejection
	var db4 = db_script.new()
	var bad_eff := "[{\"id\":\"b\",\"name\":\"B\",\"faction\":\"UNE\",\"type\":\"technology\",\"rarity\":\"common\",\"cost\":1,\"effects\":[{\"type\":\"mind_control\"}]}]"
	db4.load_from_text(bad_eff)
	_assert_eq(db4.count(), 0, "unknown effect rejected")

	# Catalog cards can be used in combat engine
	var engine: Object = _new_engine()
	var deck0: Array = []
	var deck1: Array = []
	var une_cards: Array = db.cards_by_faction("UNE")
	var xenos_cards: Array = db.cards_by_faction("XENOS")
	# build 30-card decks from catalog
	for i in range(30):
		deck0.append((une_cards[i % une_cards.size()] as Dictionary).duplicate(true))
		deck1.append((xenos_cards[i % xenos_cards.size()] as Dictionary).duplicate(true))
	var setup: Dictionary = engine.setup_game(deck0, deck1, 2026, 0)
	_assert_true(setup.get("ok", false), "game starts with catalog decks")
	# play a few turns
	for turn in range(10):
		if engine.state.is_ended():
			break
		var pidx: int = engine.state.current_player_index
		_play_simple_turn(engine, pidx)
		if engine.state.is_ended():
			break
		engine.end_turn(pidx)
	_assert_true(engine.state.turn_number >= 2, "catalog game progressed multiple turns")
	_assert_true(not engine.state.is_ended() or engine.state.winner_index in [0,1], "catalog game state valid")


func _play_simple_turn(engine: Object, pidx: int) -> void:
	# Baseline player resolves pending decisions like the real UI/AI does,
	# otherwise a look-top/fusion choice would block every subsequent action.
	if not engine.state.pending_choice.is_empty():
		engine.resolve_pending_choice_for_ai()
	var played := true
	while played:
		played = false
		var p = engine.state.players[pidx]
		for i in range(p.hand.size()):
			var card: Dictionary = p.hand[i]
			var check: Dictionary = engine.validator.can_play_card(pidx, i, {})
			if check.get("ok", false):
				var pr: Dictionary = engine.play_card(pidx, i, {})
				if pr.get("ok", false):
					played = true
					break
			elif str(check.get("reason", "")) == "target_required":
				var tgt := _pick_target_for_card(engine, pidx, card)
				if not tgt.is_empty():
					var pr2: Dictionary = engine.play_card(pidx, i, tgt)
					if pr2.get("ok", false):
						played = true
						break
		if engine.state.is_ended():
			return
	var p2 = engine.state.players[pidx]
	for i in range(p2.board.size()):
		if engine.state.is_ended():
			return
		var unit: Dictionary = p2.board[i]
		if bool(unit.get("can_attack", false)) and int(unit.get("attacks_this_turn", 0)) < 1:
			engine.attack(pidx, i, {"type":"commander","player_index":1-pidx})


func _pick_target_for_card(engine: Object, pidx: int, card: Dictionary) -> Dictionary:
	for eff in card.get("effects", []):
		var ts: String = str((eff as Dictionary).get("target", ""))
		match ts:
			"enemy_commander":
				return {"type":"commander","player_index":1-pidx}
			"friendly_commander":
				return {"type":"commander","player_index":pidx}
			"enemy_unit_or_commander":
				if engine.state.players[1-pidx].board.size() > 0:
					return {"type":"unit","player_index":1-pidx,"board_index":0}
				return {"type":"commander","player_index":1-pidx}
			"enemy_unit":
				if engine.state.players[1-pidx].board.size() > 0:
					return {"type":"unit","player_index":1-pidx,"board_index":0}
			"friendly_unit":
				if engine.state.players[pidx].board.size() > 0:
					return {"type":"unit","player_index":pidx,"board_index":0}
			"friendly_unit_or_commander":
				if engine.state.players[pidx].board.size() > 0:
					return {"type":"unit","player_index":pidx,"board_index":0}
				return {"type":"commander","player_index":pidx}
	return {}

func _test_phase3_ui_smoke() -> void:
	# Headless load/instantiate checks for UI scenes
	var menu = load("res://scenes/main_menu.tscn")
	_assert_true(menu != null, "main menu scene loads")
	var combat = load("res://scenes/combat.tscn")
	_assert_true(combat != null, "combat scene loads")
	var card_view = load("res://scenes/components/card_view.tscn")
	_assert_true(card_view != null, "card view scene loads")
	if combat != null:
		var c = combat.instantiate()
		_assert_true(c != null, "combat scene instantiates")
		# allow ready to run
		# In headless script runner we can add to root? SceneTree root exists.
		get_root().add_child(c)
		await create_timer(0.05).timeout
		_assert_true(c.engine != null, "combat ui initialized engine")
		_assert_true(c.db != null, "combat ui initialized db")
		_assert_eq(c.engine.state.players[0].hand.size(), 3, "combat ui game started with hand")
		c.queue_free()
		await create_timer(0.01).timeout

func _test_phase5_ai() -> void:
	var db_script = load("res://scripts/cards/card_database.gd")
	var db = db_script.new()
	db.load_from_file("res://data/cards/core_set.json")
	var une_cards: Array = db.cards_by_faction("UNE")
	var xenos_cards: Array = db.cards_by_faction("XENOS")
	var neutral: Array = db.cards_by_faction("NEUTRAL")
	for c in neutral:
		une_cards.append(c)
		xenos_cards.append(c)
	var deck0: Array = []
	var deck1: Array = []
	for i in range(30):
		deck0.append((une_cards[i % une_cards.size()] as Dictionary).duplicate(true))
		deck1.append((xenos_cards[i % xenos_cards.size()] as Dictionary).duplicate(true))

	var ai_script = load("res://scripts/ai/ai_controller.gd")
	var ai = ai_script.new()

	for difficulty in ["easy", "normal", "hard"]:
		var engine: Object = _new_engine()
		var sr: Dictionary = engine.setup_game(deck0, deck1, 5000 + difficulty.length(), 0)
		_assert_true(sr.get("ok", false), "AI setup ok (%s)" % difficulty)
		var guard := 0
		while not engine.state.is_ended() and guard < 600:
			guard += 1
			var pidx: int = engine.state.current_player_index
			if pidx == 0:
				# simple baseline for player 0
				_play_simple_turn(engine, 0)
				if engine.state.is_ended():
					break
				engine.end_turn(0)
			else:
				var safety := 0
				while not engine.state.is_ended() and engine.state.current_player_index == 1 and safety < 60:
					safety += 1
					var action: Dictionary = ai.choose_action(engine, 1, difficulty)
					if action.is_empty() or str(action.get("type", "")) == "end_turn":
						var er: Dictionary = engine.end_turn(1)
						_assert_true(er.get("ok", false), "AI end_turn ok (%s)" % difficulty)
						break
					var t := str(action.get("type", ""))
					if t == "play_card":
						var pr: Dictionary = engine.play_card(1, int(action.get("hand_index", -1)), action.get("target", {}))
						_assert_true(pr.get("ok", false), "AI play_card legal (%s)" % difficulty)
					elif t == "attack":
						var ar: Dictionary = engine.attack(1, int(action.get("attacker_board_index", -1)), action.get("target", {}))
						_assert_true(ar.get("ok", false), "AI attack legal (%s)" % difficulty)
					else:
						engine.end_turn(1)
						break
		_assert_true(engine.state.is_ended(), "AI game ends (%s)" % difficulty)
		_assert_true(engine.state.winner_index in [0, 1], "AI game has winner (%s)" % difficulty)

func _test_phase6_collection_deck() -> void:
	var SaveSystem = load("res://scripts/systems/save_system.gd")
	# clean test saves
	SaveSystem.delete_save("collection_test")
	SaveSystem.delete_save("decks_test")

	var db_script = load("res://scripts/cards/card_database.gd")
	var db = db_script.new()
	db.load_from_file("res://data/cards/core_set.json")

	var CollectionSystem = load("res://scripts/systems/collection_system.gd")
	var col = CollectionSystem.new()
	# use real save path names by adjusting; easier test directly
	col.owned = {}
	col.grant_starter_collection(["une_soldier", "xenos_larva", "nexus_drone"])
	_assert_eq(col.get_count("une_soldier"), 2, "starter grants 2 copies")
	col.add_card("une_soldier", 1)
	_assert_eq(col.get_count("une_soldier"), 3, "add_card increases count")
	_assert_true(col.has_card("xenos_larva"), "has_card true")
	_assert_true(col.remove_card("xenos_larva", 1), "remove_card works")
	_assert_eq(col.get_count("xenos_larva"), 1, "remove_card decreases")

	var DeckSystem = load("res://scripts/systems/deck_system.gd")
	var ds = DeckSystem.new()
	ds.decks = []
	ds.selected_deck_id = ""
	var deck: Dictionary = ds.create_deck("UNE Test", "UNE", [])
	_assert_true(str(deck.get("id", "")) != "", "deck created with id")

	# build valid deck from owned + catalog (allow by setting owned counts high for test)
	for c in db.all_cards():
		col.add_card(str((c as Dictionary).get("id", "")), 2)
	var une_cards: Array = db.cards_by_faction("UNE")
	var neutral: Array = db.cards_by_faction("NEUTRAL")
	var card_ids: Array = []
	var idx := 0
	var pool: Array = []
	for c in une_cards: pool.append(c)
	for c in neutral: pool.append(c)
	while card_ids.size() < 30:
		var card: Dictionary = pool[idx % pool.size()]
		var id := str(card.get("id", ""))
		var copies := 0
		for x in card_ids:
			if str(x) == id: copies += 1
		var max_copies := 1 if str(card.get("rarity", "")) == "legendary" else 2
		if copies < max_copies:
			card_ids.append(id)
		idx += 1
		if idx > 300: break
	deck["cards"] = card_ids
	var v: Dictionary = ds.validate_deck(deck, db, col)
	_assert_true(v.get("ok", false), "valid deck passes validation")
	_assert_eq((deck["cards"] as Array).size(), 30, "deck has 30 cards")

	# invalid size
	var bad: Dictionary = deck.duplicate(true)
	bad["cards"] = (deck["cards"] as Array).slice(0, 10)
	var v2: Dictionary = ds.validate_deck(bad, db, col)
	_assert_eq(v2.get("ok", true), false, "deck wrong size rejected")

	# too many copies
	var bad2: Dictionary = deck.duplicate(true)
	var arr: Array = (deck["cards"] as Array).duplicate()
	# force 3 copies of a non-legendary
	var target := str(arr[0])
	arr[1] = target
	arr[2] = target
	bad2["cards"] = arr
	var v3: Dictionary = ds.validate_deck(bad2, db, col)
	_assert_eq(v3.get("ok", true), false, "too many copies rejected")

	# faction mismatch
	var bad3: Dictionary = deck.duplicate(true)
	var arr3: Array = (deck["cards"] as Array).duplicate()
	arr3[0] = "xenos_larva"
	bad3["cards"] = arr3
	var v4: Dictionary = ds.validate_deck(bad3, db, col)
	_assert_eq(v4.get("ok", true), false, "faction mismatch rejected")

	# not owned
	var col2 = CollectionSystem.new()
	col2.owned = {}
	var v5: Dictionary = ds.validate_deck(deck, db, col2)
	_assert_eq(v5.get("ok", true), false, "unowned cards rejected")

	# save/load collection
	var save_name := "collection"
	SaveSystem.delete_save(save_name)
	col.owned = {"une_soldier": 2}
	var sr: Dictionary = SaveSystem.save_json(save_name, {"owned": col.owned})
	_assert_true(sr.get("ok", false), "collection save ok")
	var lr: Dictionary = SaveSystem.load_json(save_name, {"owned": {}})
	_assert_eq(int(((lr.get("data", {}) as Dictionary).get("owned", {}) as Dictionary).get("une_soldier", 0)), 2, "collection load ok")



func _test_phase9_sim_equivalence_fixture() -> void:
	print("  -- Phase 9 - Sim equivalence fixture (scripted cross-engine cases)")
	var path := "res://tests/fixtures/sim_equivalence.json"
	_assert_true(FileAccess.file_exists(path), "fixture exists")
	if not FileAccess.file_exists(path):
		return
	var txt := FileAccess.get_file_as_string(path)
	var parsed = JSON.parse_string(txt)
	_assert_true(typeof(parsed) == TYPE_DICTIONARY, "fixture parses")
	var cases = (parsed as Dictionary).get("cases", [])
	_assert_true((cases as Array).size() >= 1, "fixture has cases")
	var db = CardDatabaseScript.new()
	var lr: Dictionary = db.load_from_file("res://data/cards/core_set.json")
	_assert_true(bool(lr.get("ok", false)), "db loads for fixture")
	for c in cases:
		var case: Dictionary = c
		_replay_sim_case(db, case)

func _replay_sim_case(db, case: Dictionary) -> void:
	var engine = CombatEngineScript.new()
	engine.state.config["shuffle_decks"] = bool(case.get("shuffle_decks", false))
	var d0 := _deck_from_ids(db, case.get("deck0_ids", []))
	var d1 := _deck_from_ids(db, case.get("deck1_ids", []))
	var sr: Dictionary = engine.setup_game(d0, d1, int(case.get("seed", 0)), 0)
	_assert_true(bool(sr.get("ok", false)), "fixture setup ok: %s" % str(case.get("name", "")))
	var actions: Array = case.get("actions", [])
	for action_v in actions:
		if engine.state.is_ended():
			break
		var action: Dictionary = action_v
		var p := int(engine.state.current_player_index)
		var atype := str(action.get("type", "end_turn"))
		var res: Dictionary
		if atype == "play_card":
			res = engine.play_card(p, int(action.get("hand_index", -1)), action.get("target", {}))
		elif atype == "attack":
			res = engine.attack(p, int(action.get("attacker_board_index", -1)), action.get("target", {}))
		else:
			res = engine.end_turn(p)
		if not bool(res.get("ok", false)) and atype != "end_turn":
			engine.end_turn(p)
	var exp: Dictionary = case.get("expected", {})
	_assert_eq(int(engine.state.winner_index), int(exp.get("winner", -99)), "fixture winner %s" % str(case.get("name", "")))
	_assert_eq(int(engine.state.turn_number), int(exp.get("turns", -99)), "fixture turns %s" % str(case.get("name", "")))
	_assert_eq(int(engine.state.players[0].hp), int(exp.get("hp0", -999)), "fixture hp0 %s" % str(case.get("name", "")))
	_assert_eq(int(engine.state.players[1].hp), int(exp.get("hp1", -999)), "fixture hp1 %s" % str(case.get("name", "")))
	_assert_eq(bool(engine.state.is_ended()), bool(exp.get("ended", false)), "fixture ended %s" % str(case.get("name", "")))

func _deck_from_ids(db, ids: Array) -> Array:
	var deck: Array = []
	for idv in ids:
		var c: Dictionary = db.get_card(str(idv))
		if c.is_empty():
			push_error("Missing card id " + str(idv))
		deck.append(c)
	return deck
func _test_phase10_persistence_audit() -> void:
	print("  -- Phase 10 - Persistence audit")
	# Save/load profile/collection/decks/economy/progression
	_assert_true(SaveSystemScript.save_json("audit_profile", {"name":"Cmd","level":2}).get("ok", false), "save profile ok")
	var pr: Dictionary = SaveSystemScript.load_json("audit_profile", {})
	_assert_eq(str((pr.get("data", {}) as Dictionary).get("name", "")), "Cmd", "profile name roundtrip")
	_assert_eq(int((pr.get("data", {}) as Dictionary).get("level", 0)), 2, "profile level roundtrip")

	var col = CollectionSystemScript.new()
	col.add_card("une_soldier", 2)
	col.save_state()
	var col2 = CollectionSystemScript.new(); col2.load_state()
	_assert_eq(col2.get_count("une_soldier"), 2, "collection roundtrip")

	var dk = DeckSystemScript.new()
	var d: Dictionary = dk.create_deck("Audit", "UNE", ["une_soldier","une_soldier"])
	dk.select_deck(str(d.get("id","")))
	dk.save_state()
	var dk2 = DeckSystemScript.new(); dk2.load_state()
	_assert_eq(dk2.list_decks().size(), 1, "decks roundtrip count")
	_assert_eq(str(dk2.get_selected_deck().get("name","")), "Audit", "selected deck roundtrip")

	var eco = EconomySystemScript.new()
	eco.load_config("res://data/economy_config.json")
	eco.load_state()
	eco.add_credits(123, "audit")
	eco.save_state()
	var eco2 = EconomySystemScript.new(); eco2.load_config("res://data/economy_config.json"); eco2.load_state()
	_assert_true(eco2.get_balance() >= 123, "economy balance persisted")

	var prog = ProgressionSystemScript.new(); prog.load_state(); prog.record_match("win"); prog.save_state()
	var prog2 = ProgressionSystemScript.new(); prog2.load_state()
	_assert_true(int(prog2.get_profile().get("wins",0)) >= 1, "progression wins persisted")

	# corrupt primary -> backup recovery
	_assert_true(SaveSystemScript.save_json("audit_corrupt", {"v":1}).get("ok", false), "save for corruption test")
	_assert_true(SaveSystemScript.save_json("audit_corrupt", {"v":2}).get("ok", false), "save again creates backup")
	# corrupt primary
	var p := SaveSystemScript.path_for("audit_corrupt")
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_string("{broken")
	f.close()
	var loaded: Dictionary = SaveSystemScript.load_json("audit_corrupt", {"v":0})
	_assert_true(str(loaded.get("warning","")) == "primary_corrupt" or str(loaded.get("source","")) == "backup" or int((loaded.get("data",{}) as Dictionary).get("v",0)) in [1,2], "corrupt primary recovers from backup/default")

	# incomplete file (empty) -> default/backup
	var p2 := SaveSystemScript.path_for("audit_empty")
	var f2 := FileAccess.open(p2, FileAccess.WRITE)
	f2.store_string("")
	f2.close()
	var loaded2: Dictionary = SaveSystemScript.load_json("audit_empty", {"ok_default":true})
	_assert_true(bool((loaded2.get("data",{}) as Dictionary).get("ok_default", false)) or str(loaded2.get("source","")) in ["backup","default"], "empty file falls back safely")

	# interrupted save: tmp left behind should not break load of valid primary
	_assert_true(SaveSystemScript.save_json("audit_tmp", {"stable":true}).get("ok", false), "save stable")
	var tmp := SaveSystemScript.path_for("audit_tmp") + ".tmp"
	var ft := FileAccess.open(tmp, FileAccess.WRITE)
	ft.store_string("{incomplete")
	ft.close()
	var loaded3: Dictionary = SaveSystemScript.load_json("audit_tmp", {"stable":false})
	_assert_true(bool((loaded3.get("data",{}) as Dictionary).get("stable", false)), "tmp junk does not break primary")

	# duplicate reward prevention across restart
	var eco3 = EconomySystemScript.new(); eco3.load_config("res://data/economy_config.json"); eco3.load_state()
	var before: int = int(eco3.get_balance())
	var r1: Dictionary = eco3.reward_match("win", "same_match")
	eco3.save_state()
	var after1: int = int(eco3.get_balance())
	var eco4 = EconomySystemScript.new(); eco4.load_config("res://data/economy_config.json"); eco4.load_state()
	var r2: Dictionary = eco4.reward_match("win", "same_match")
	var after2: int = int(eco4.get_balance())
	_assert_true(bool(r1.get("ok", false)), "first reward ok")
	_assert_true(not bool(r2.get("ok", false)), "duplicate reward blocked after restart")
	_assert_eq(after1, after2, "balance unchanged on duplicate")

func _test_phase7_economy_packs() -> void:
	var SaveSystem = load("res://scripts/systems/save_system.gd")
	SaveSystem.delete_save("economy")
	var Economy = load("res://scripts/systems/economy_system.gd")
	var eco = Economy.new()
	var cfg_res: Dictionary = eco.load_config("res://data/economy_config.json")
	_assert_true(cfg_res.get("ok", false), "economy config loads")
	eco.balance = 0
	eco.transactions = []
	var add_res: Dictionary = eco.add_credits(100, "test")
	_assert_true(add_res.get("ok", false), "add credits ok")
	_assert_eq(eco.get_balance(), 100, "balance increased")
	var spend_fail: Dictionary = eco.spend_credits(200, "test")
	_assert_eq(spend_fail.get("ok", true), false, "cannot overspend")
	_assert_eq(eco.get_balance(), 100, "balance unchanged on failed spend")
	var spend_ok: Dictionary = eco.spend_credits(40, "test")
	_assert_true(spend_ok.get("ok", false), "spend ok")
	_assert_eq(eco.get_balance(), 60, "balance reduced")

	# match reward no duplicate
	eco.balance = 0
	eco.transactions = []
	var r1: Dictionary = eco.reward_match("win", "m1")
	_assert_true(r1.get("ok", false), "win reward granted")
	_assert_eq(eco.get_balance(), 100, "win gives 100")
	var rdup: Dictionary = eco.reward_match("win", "m1")
	_assert_eq(rdup.get("ok", true), false, "duplicate match reward rejected")
	_assert_eq(eco.get_balance(), 100, "balance unchanged on duplicate reward")
	var rloss: Dictionary = eco.reward_match("loss", "m2")
	_assert_true(rloss.get("ok", false), "loss reward granted")
	_assert_eq(eco.get_balance(), 135, "loss gives 35")

	# packs
	var db_script = load("res://scripts/cards/card_database.gd")
	var db = db_script.new()
	db.load_from_file("res://data/cards/core_set.json")
	var PackSystem = load("res://scripts/systems/pack_system.gd")
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var pack: Dictionary = PackSystem.open_pack(db, eco.config, rng)
	_assert_true(pack.get("ok", false), "pack opens")
	var cards: Array = pack.get("cards", [])
	_assert_eq(cards.size(), 5, "pack has 5 cards")
	var has_rare_plus := false
	for c in cards:
		var rarity := str((c as Dictionary).get("rarity", ""))
		if rarity in ["rare", "epic", "legendary"]:
			has_rare_plus = true
		_assert_true(db.has_card(str((c as Dictionary).get("id", ""))), "pack card exists in db")
	_assert_true(has_rare_plus, "pack guarantees rare+ (seeded)")

	# buy pack flow
	eco.balance = 500
	var price: int = eco.pack_price()
	_assert_eq(price, 500, "pack price 500")
	var can_buy: bool = eco.can_afford(price)
	_assert_true(can_buy, "can afford pack")
	var spend_pack: Dictionary = eco.spend_credits(price, "buy_pack")
	_assert_true(spend_pack.get("ok", false), "pack purchase debited")
	_assert_eq(eco.get_balance(), 0, "balance 0 after buying pack")

	# save/load
	var s: Dictionary = eco.save_state()
	_assert_true(s.get("ok", false), "economy save ok")
	var eco2 = Economy.new()
	eco2.load_config("res://data/economy_config.json")
	eco2.load_state()
	_assert_eq(eco2.get_balance(), 0, "economy load restores balance")


func _test_phase13_ui_presentation() -> void:
	# Scripts must parse and register without the editor.
	var scripts := {
		"ui_theme": "res://scripts/ui/ui_theme.gd",
		"ui_fx": "res://scripts/ui/ui_fx.gd",
		"ui_overlay": "res://scripts/ui/ui_overlay.gd",
		"card_view": "res://scripts/ui/card_view.gd",
		"unit_view": "res://scripts/ui/unit_view.gd",
		"combat_ui": "res://scripts/ui/combat_ui.gd",
		"meta_ui": "res://scripts/ui/meta_ui.gd",
		"main_menu": "res://scripts/ui/main_menu.gd",
	}
	for key in scripts.keys():
		var script = load(str(scripts[key]))
		_assert_true(script != null, "phase13 script loads: %s" % key)

	# Presentation assets shipped with the build.
	var assets: Array = [
		"res://assets/fonts/Rajdhani-Regular.ttf",
		"res://assets/fonts/Rajdhani-SemiBold.ttf",
		"res://assets/fonts/Rajdhani-Bold.ttf",
		"res://assets/backgrounds/menu_bg.png",
		"res://assets/backgrounds/board_bg.png",
		"res://assets/ui/logo.png",
		"res://assets/ui/commander_une.png",
		"res://assets/ui/commander_xenos.png",
		"res://assets/ui/commander_nexus.png",
		"res://assets/ui/icon_credit.png",
		"res://assets/ui/icon_attack.png",
		"res://assets/ui/icon_shield.png",
		"res://assets/ui/rarity_common.png",
		"res://assets/ui/rarity_rare.png",
		"res://assets/ui/rarity_epic.png",
		"res://assets/ui/rarity_legendary.png",
		"res://assets/ui/pack_basic.png",
		"res://assets/ui/banner_victory.png",
		"res://assets/ui/banner_defeat.png",
	]
	for path_any in assets:
		var path: String = str(path_any)
		_assert_true(ResourceLoader.exists(path), "phase13 asset exists: %s" % path.get_file())
	_assert_true(FileAccess.file_exists("res://assets/fonts/OFL.txt"),
		"font license shipped (OFL.txt)")

	# Every catalog card has art, and the reusable card component renders data.
	var db = CardDatabaseScript.new()
	db.load_from_file("res://data/cards/core_set.json")
	var missing_art: Array = []
	var by_rarity: Dictionary = {}
	for card_any in db.get_all_cards():
		var card: Dictionary = card_any
		var art := UITheme.art_path_for_card(card)
		if not ResourceLoader.exists(art):
			missing_art.append(str(card.get("id", "")))
		var rarity: String = str(card.get("rarity", "common"))
		if not by_rarity.has(rarity):
			by_rarity[rarity] = card
	_assert_eq(missing_art.size(), 0, "all catalog cards have art")
	var unit_view = UnitViewScript.new()
	get_root().add_child(unit_view)
	await create_timer(0.01).timeout
	unit_view.set_unit(db.get_all_cards()[0], 0, true)
	var unit_shade: ColorRect = unit_view.get("_shade")
	_assert_true(unit_view.size.x >= 160.0 and unit_view.size.y >= 180.0,
		"battlefield units use the enlarged readable presentation")
	_assert_true(unit_view.get("_atk_label").is_visible_in_tree()
		and unit_view.get("_hp_label").is_visible_in_tree()
		and unit_view.get("_atk_label").get_theme_font_size("font_size") >= 24,
		"deployed unit attack and health stats stay visible at readable size")
	_assert_true(unit_shade != null and unit_shade.color.a <= 0.1,
		"battlefield artwork is not darkened by a heavy overlay")
	unit_view.queue_free()
	await create_timer(0.01).timeout

	var cv_scene = load("res://scenes/components/card_view.tscn")
	_assert_true(cv_scene != null, "card view scene loads")
	for rarity_any in ["common", "rare", "epic", "legendary"]:
		var rarity: String = str(rarity_any)
		_assert_true(by_rarity.has(rarity), "catalog contains rarity: %s" % rarity)
		if not by_rarity.has(rarity):
			continue
		var card: Dictionary = by_rarity[rarity]
		var view = cv_scene.instantiate()
		get_root().add_child(view)
		await create_timer(0.01).timeout
		view.set_ui_scale(0.6)
		view.set_card(card, 0)
		view.set_owned(2)
		view.set_playable(true)
		view.set_selected(false)
		var name_label: Label = view.get("_name_label")
		var art_rect: TextureRect = view.get("_art_rect")
		_assert_true(name_label != null
			and name_label.text.replace("\n", " ") == str(card.get("name", "")),
			"card view shows name (%s)" % rarity)
		_assert_true(art_rect != null and art_rect.texture != null,
			"card view shows art (%s)" % rarity)
		_assert_true(view.size.x >= 90.0 and view.size.y >= 120.0,
			"card view readable size (%s)" % rarity)
		var frame: StyleBoxFlat = view.get("_base_style")
		_assert_true(frame != null and frame.corner_radius_top_left <= 8,
			"card frame uses a sharp angular silhouette (%s)" % rarity)
		_assert_eq(frame.border_color, UITheme.rarity_color(rarity),
			"card frame outer border keeps the rarity colour (%s)" % rarity)
		var chamfer: PackedVector2Array = view.call("_chamfered_points", Rect2(0, 0, 100, 100), 12.0)
		_assert_true(chamfer.size() == 9 and chamfer[0] == chamfer[chamfer.size() - 1]
			and chamfer[0] != Vector2.ZERO,
			"card frame inner chamfer is a closed cut outline (%s)" % rarity)
		view.queue_free()
		await create_timer(0.01).timeout

	# Master card-template showcase is isolated from the playable card catalogue.
	var showcase_cards = JSON.parse_string(FileAccess.get_file_as_string(
		"res://data/cards/card_template_showcase.json"))
	_assert_true(showcase_cards is Array and showcase_cards.size() == 3,
		"master card template has three isolated showcase examples")
	if showcase_cards is Array and showcase_cards.size() == 3:
		var showcase_types := {"unit": 0, "technology": 0}
		for showcase_data in showcase_cards:
			var showcase_card: Dictionary = showcase_data
			var showcase_art := UITheme.art_path_for_card(showcase_card)
			_assert_true(ResourceLoader.exists(showcase_art),
				"showcase illustration resolves for %s" % showcase_card.get("id", ""))
			showcase_types[str(showcase_card.get("type", ""))] = int(showcase_types.get(
				str(showcase_card.get("type", "")), 0)) + 1
			var showcase_view: Control = cv_scene.instantiate()
			get_root().add_child(showcase_view)
			await create_timer(0.01).timeout
			showcase_view.set_card(showcase_card)
			var is_unit := str(showcase_card.get("type", "")) == "unit"
			_assert_eq(showcase_view.get("_atk_chip").visible, is_unit,
				"showcase statistics match card type: %s" % showcase_card.get("id", ""))
			_assert_true(showcase_view.get("_ability_header").text != "CAPACIDAD",
				"showcase ability hierarchy is populated: %s" % showcase_card.get("id", ""))
			showcase_view.queue_free()
			await create_timer(0.01).timeout
		_assert_eq(int(showcase_types.get("unit", 0)), 2, "showcase has two unit variants")
		_assert_eq(int(showcase_types.get("technology", 0)), 1, "showcase has a technology variant")

	if showcase_cards is Array and showcase_cards.size() == 3:
		var compact_view: Control = cv_scene.instantiate()
		var expanded_view: Control = cv_scene.instantiate()
		get_root().add_child(compact_view)
		get_root().add_child(expanded_view)
		await create_timer(0.02).timeout
		compact_view.set_ui_scale(1.37)
		expanded_view.set_ui_scale(1.37)
		compact_view.set_card(showcase_cards[0])
		var long_copy: Dictionary = (showcase_cards[1] as Dictionary).duplicate(true)
		long_copy["name"] = "Suprema Comandante de la Flota Estelar"
		expanded_view.set_card(long_copy)
		var compact_art: float = compact_view.get("_art_panel").custom_minimum_size.y
		var expanded_art: float = expanded_view.get("_art_panel").custom_minimum_size.y
		var compact_pair: float = compact_art + compact_view.get("_ability_panel").custom_minimum_size.y
		var expanded_pair: float = expanded_art + expanded_view.get("_ability_panel").custom_minimum_size.y
		_assert_eq(compact_view.custom_minimum_size, Vector2(176, 272) * 1.37,
			"card dimensions stay fixed at every description length")
		_assert_true(is_equal_approx(compact_pair, expanded_pair),
			"card art and description share a fixed total height (%.2f vs %.2f)" % [compact_pair, expanded_pair])
		_assert_true(expanded_art < compact_art,
			"long descriptions grow their panel and give height back from the art")
		var long_title_label: Label = expanded_view.get("_name_label")
		_assert_true(long_title_label.max_lines_visible == 2
			and long_title_label.text.replace("\n", " ") == long_copy.name
			and long_title_label.get_line_count() <= 2
			and long_title_label.size.y >= long_title_label.get_theme_font_size("font_size") * 2,
			"long card titles fit within the two-line header without clipping")
		compact_view.queue_free()
		expanded_view.queue_free()
		await create_timer(0.01).timeout

	# Longest catalogue rules used to clip when Label's fixed four-line cap was
	# combined with an optimistic width estimate. Audit all live card copy using
	# the actual rendered width of the reusable CardView.
	var copy_audit_view: Control = cv_scene.instantiate()
	get_root().add_child(copy_audit_view)
	await create_timer(0.02).timeout
	copy_audit_view.set_ui_scale(1.0)
	copy_audit_view.size = Vector2(176.0, 272.0)
	var copy_label: Label = copy_audit_view.get("_ability_label")
	var description_ink: Control = copy_audit_view.get("_description_overlay")
	for catalog_card_any in db.get_all_cards():
		var catalog_card: Dictionary = catalog_card_any
		copy_audit_view.set_card(catalog_card)
		await process_frame
		_assert_true(copy_label != null and not copy_label.clip_text
			and copy_label.max_lines_visible == 0,
			"card rules do not use a fixed clipping limit (%s)" % catalog_card.get("id", ""))
		if copy_label != null:
			_assert_true(copy_label.get_line_count() <= int(copy_audit_view.get("_ability_lines")),
				"card rules panel reserves measured lines (%s)" % catalog_card.get("id", ""))
		_assert_true(description_ink != null and description_ink.get("copy") == copy_label.text
			and description_ink.clip_contents and description_ink.size.x > 0.0,
			"card renderer draws the complete rules copy inside its panel (%s)" % catalog_card.get("id", ""))
	copy_audit_view.queue_free()
	await create_timer(0.01).timeout

	# Every button variant resolves a complete stylebox palette.
	var btn := Button.new()
	get_root().add_child(btn)
	for variant_any in ["primary", "secondary", "danger", "gold", "ghost", "tab"]:
		var variant: String = str(variant_any)
		UITheme.style_button(btn, variant)
		var has_styles := true
		for state in ["normal", "hover", "pressed", "disabled", "focus"]:
			if btn.get_theme_stylebox(state) == null:
				has_styles = false
		_assert_true(has_styles, "button variant complete: %s" % variant)
	btn.queue_free()
	await create_timer(0.01).timeout

	# Angular NEXUS badges skew their plate while keeping the border contract.
	var angular: StyleBoxFlat = UITheme.angular_style(Color.BLACK, UITheme.COLOR_CYAN, 4, 2, 0.12)
	_assert_true(angular.skew.x > 0.0 and angular.border_width_left == 2,
		"angular badge style is skewed and bordered")

	# Global visual-effects setting suppresses decorative nodes across screens.
	var fx_layer := Control.new()
	get_root().add_child(fx_layer)
	var settings = SettingsSystemScript.new()
	settings.data["visual_fx"] = false
	settings.apply()
	UIFxScript.float_text(fx_layer, Vector2(30, 30), "-1", Color.RED)
	UIFxScript.ring(fx_layer, Vector2(30, 30), Color.CYAN)
	UIFxScript.burst(fx_layer, Vector2(30, 30), Color.CYAN)
	_assert_eq(fx_layer.get_child_count(), 0, "disabled visual effects create no decorative nodes")
	settings.data["visual_fx"] = true
	settings.apply()
	_assert_true(UIFxScript.visual_fx_enabled, "settings re-enable visual effects")
	fx_layer.queue_free()
	await create_timer(0.01).timeout


func _count_audio_players(node: Node) -> int:
	var total := 0
	if node is AudioStreamPlayer or node is AudioStreamPlayer2D or node is AudioStreamPlayer3D:
		total += 1
	for child in node.get_children():
		total += _count_audio_players(child)
	return total


func _test_phase13_visual_depth() -> void:
	# New decorative layers must parse and register without the editor.
	var scripts := {
		"board_backdrop": "res://scripts/ui/board_backdrop.gd",
		"deploy_field": "res://scripts/ui/deploy_field.gd",
		"sfx": "res://scripts/audio/sfx.gd",
	}
	for key in scripts.keys():
		_assert_true(load(str(scripts[key])) != null, "phase13 visual script loads: %s" % key)

	# Missing audio assets stay silent no-ops: no invented files, no nodes.
	var host := Node.new()
	get_root().add_child(host)
	await create_timer(0.01).timeout
	SfxScript.play(host, "attack")
	SfxScript.play(host, "victory")
	_assert_eq(host.get_child_count(), 0, "missing SFX cues add no audio nodes")
	_assert_true(not SfxScript.has_cue("attack"),
		"no invented audio asset is reported as present")
	host.queue_free()
	await create_timer(0.01).timeout

	# Deploy field and backdrop configure factions and obey the motion switch.
	var field := DeployFieldScript.new()
	get_root().add_child(field)
	field.configure("XENOS", false)
	_assert_eq(str(field.faction), "XENOS", "deploy field adopts the enemy faction")
	field.set_slot_states(3, 1, [2])
	_assert_eq(field.occupied_count, 3, "deployment deck tracks occupied platforms")
	_assert_eq(field.selected_slot, 1, "selected unit illuminates its own platform")
	_assert_true(field.target_slots.has(2), "valid attack target illuminates its platform")
	_assert_eq(DeployFieldScript.PAD_COUNT, 5, "combat field retains exactly five platforms")
	field.set_motion_enabled(false)
	_assert_true(not field.is_processing(),
		"deploy field stops ambient motion when disabled")
	field.queue_free()

	var backdrop := BoardBackdropScript.new()
	get_root().add_child(backdrop)
	backdrop.configure("UNE", "XENOS")
	_assert_eq(str(backdrop.enemy_faction), "XENOS", "board backdrop adopts the enemy faction")
	backdrop.set_motion_enabled(false)
	_assert_true(not backdrop.is_processing(),
		"board backdrop stops ambient motion when disabled")
	backdrop.queue_free()
	await create_timer(0.01).timeout

	# The combat screen wires the layers and derives faction from the deck body
	# instead of a possibly-neutral first card.
	var ps: PackedScene = load("res://scenes/combat.tscn")
	_assert_true(ps != null, "combat scene loads for visual depth checks")
	if ps == null:
		return
	var n: Control = ps.instantiate()
	get_root().add_child(n)
	await create_timer(0.3).timeout
	_assert_true(n.get("_board_backdrop") != null, "combat builds the depth backdrop")
	_assert_true(n.get("_player_deploy_field") != null and n.get("_enemy_deploy_field") != null,
		"combat builds both deployment fields")
	var neutral_first := [{"faction": "NEUTRAL"}, {"faction": "XENOS"}, {"faction": "XENOS"}]
	_assert_eq(str(n.call("_deck_faction", neutral_first, "NEUTRAL")), "XENOS",
		"dominant faction ignores leading neutral cards")
	_assert_eq(str(n.call("_deck_faction", [], "UNE")), "UNE",
		"empty deck uses the requested fallback faction")

	# Commander feedback helpers are decorative and must not error.
	var fx_layer: Control = n.get("fx_layer")
	_assert_true(fx_layer != null, "combat exposes an FX layer")
	if fx_layer != null:
		var before := fx_layer.get_child_count()
		n.call("_commander_hit_fx", 1, 5)
		n.call("_commander_heal_fx", 0, 4)
		n.call("_commander_shield_fx", 1, 3)
		_assert_true(fx_layer.get_child_count() > before,
			"commander damage/heal/shield produce decorative feedback")

	# Event cues are optional and must tolerate malformed events silently.
	var audio_before := _count_audio_players(n)
	n.call("_play_event_cues", [
		{"type": "damage_unit"}, {"type": "heal_commander"},
		{"type": "shield_absorbed"}, {"type": "draw"},
		{"type": "buff_unit"}, {"type": "unknown"}, "bogus", 7,
	])
	_assert_eq(_count_audio_players(n), audio_before,
		"event cues create no audio nodes without assets")

	# Every documented cue resolves silently while no audio asset exists, so
	# the hook contract is complete without shipping invented sound files.
	for cue in ["draw", "summon", "technology", "attack", "impact", "destroy",
			"heal", "shield", "end_turn", "turn", "victory", "defeat", "select"]:
		_assert_true(not SfxScript.has_cue(str(cue)),
			"documented cue stays silent without assets: %s" % str(cue))

	# Deployment travel: a real card view is spawned in the FX layer at the
	# supplied source, ignores input, and cleans itself up.
	if fx_layer != null:
		var ghost_before := fx_layer.get_child_count()
		var ghost = n.call("_spawn_summon_ghost",
			{"name": "Fantasma", "type": "unit", "faction": "UNE"},
			Vector2(140.0, 900.0), Vector2(360.0, 420.0), 0.2)
		_assert_true(ghost != null and ghost.get_parent() == fx_layer,
			"deployment travel spawns a card ghost in the FX layer")
		_assert_eq(fx_layer.get_child_count(), ghost_before + 1,
			"deployment ghost is the only new FX child")
		if ghost != null:
			_assert_eq(int(ghost.mouse_filter), int(Control.MOUSE_FILTER_IGNORE),
				"deployment ghost never blocks input")
			var ghost_data: Dictionary = ghost.get("card_data")
			_assert_eq(str(ghost_data.get("name", "")), "Fantasma",
				"deployment ghost carries the played card")
			var source_center: Vector2 = ghost.position + ghost.size * 0.5
			var expected: Vector2 = Vector2(140.0, 900.0) - fx_layer.global_position
			_assert_true(source_center.distance_to(expected) < 2.0,
				"deployment ghost starts at the source card position")
			ghost.queue_free()
		await create_timer(0.3).timeout
		_assert_true(ghost == null or not is_instance_valid(ghost),
			"deployment ghost leaves no FX node behind")

	# Unknown instance ids are tolerated (defensive; no view to animate).
	n.call("_animate_summon", 99999999, Vector2(10.0, 10.0))
	_assert_true(true, "summon animation tolerates unknown instances")

	# Full deployment path: playing a unit launches the travelling card before
	# the unit settles. This mutates only the test fixture's hand/energy; the
	# engine still validates and resolves the play.
	var unit_card: Dictionary = {}
	for candidate in n.db.get_all_cards():
		var cdata: Dictionary = candidate
		if str(cdata.get("type", "")) == "unit" \
				and int(cdata.get("cost", 99)) <= 10 \
				and not bool(n.call("_card_needs_target", cdata)):
			unit_card = cdata.duplicate(true)
			break
	_assert_true(not unit_card.is_empty(), "deployment fixture finds a targetless unit")
	if not unit_card.is_empty():
		var p0 = n.engine.state.players[0]
		p0.max_energy = 30
		p0.energy = 30
		p0.hand.insert(0, unit_card)
		n.call("_update_ui")
		await create_timer(0.05).timeout
		var board_before: int = p0.board.size()
		var play_run = n.call("_play_card_async", 0, {})
		var launched := false
		for child in fx_layer.get_children():
			if child is Control and (child as Control).get("card_data") is Dictionary:
				launched = true
				break
		_assert_true(launched, "playing a unit launches the deployment card")
		await play_run
		_assert_eq(p0.board.size(), board_before + 1,
			"deployment travel leaves the resolved unit on the board")
		_assert_true(not bool(n.get("_busy")),
			"deployment travel releases the action lock when it ends")

	n.queue_free()
	await create_timer(0.02).timeout


func _test_phase13_scene_transitions() -> void:
	UIFxScript.visual_fx_enabled = true
	UIFxScript.reduced_motion = false
	UITheme.pending_meta_tab = "collection"
	var menu_scene: PackedScene = load("res://scenes/main_menu.tscn")
	var menu: Control = menu_scene.instantiate()
	get_root().add_child(menu)
	current_scene = menu
	await create_timer(0.1).timeout
	menu._on_collection()
	await create_timer(0.6).timeout
	_assert_eq(current_scene.scene_file_path, "res://scenes/meta.tscn",
		"menu navigation loads the collection scene")
	_assert_true(not _has_scene_transition_cover(), "transition cover is removed after entering collection")
	var meta = current_scene
	meta._on_back()
	await create_timer(0.6).timeout
	_assert_eq(current_scene.scene_file_path, "res://scenes/main_menu.tscn",
		"metagame back navigation returns to the menu")
	_assert_true(not _has_scene_transition_cover(), "transition cover is removed after returning to menu")


func _test_phase13_pack_reveal() -> void:
	get_root().size = Vector2i(720, 1280)
	UITheme.pending_meta_tab = "packs"
	var meta_scene: PackedScene = load("res://scenes/meta.tscn")
	var meta: Control = meta_scene.instantiate()
	get_root().add_child(meta)
	await create_timer(0.1).timeout
	_assert_true(meta.collection_layout.vertical and meta.collection_grid.columns >= 2,
		"portrait collection centers a multi-column grid above its preview")
	var cards: Array = meta.db.get_all_cards()
	var sample: Array = []
	for i in range(mini(5, cards.size())):
		sample.append(cards[i])
	meta._show_pack_reveal(sample)
	await create_timer(0.05).timeout
	_assert_true(meta._pack_reveal_layer != null and is_instance_valid(meta._pack_reveal_layer),
		"pack opens a dedicated card reveal")
	_assert_true(meta._pack_reveal_card_view.size.x >= 260.0 and meta._pack_reveal_card_view.size.y >= 360.0,
		"pack reveal displays one complete, enlarged card")
	meta._update_pack_reveal(sample.size() - 1)
	_assert_eq(meta._pack_reveal_index, sample.size() - 1, "pack reveal navigates to the last card")
	_assert_true(meta._pack_reveal_prev.disabled == false and meta._pack_reveal_next.disabled,
		"pack reveal disables navigation at the final card")
	meta._close_pack_reveal()
	await create_timer(0.02).timeout
	_assert_true(meta._pack_reveal_layer == null, "pack reveal closes to the card summary")
	meta.queue_free()


func _test_phase15_portrait_layout() -> void:
	# Phase 15.1 regression: the enlarged cards must stay usable at the native
	# 720x1280 logical viewport (Android portrait and the default desktop window).
	get_root().size = Vector2i(720, 1280)
	await create_timer(0.1).timeout

	# Collection: grid scroll must keep real height; the preview must not steal it.
	UITheme.pending_meta_tab = "collection"
	var meta_scene: PackedScene = load("res://scenes/meta.tscn")
	var meta: Control = meta_scene.instantiate()
	get_root().add_child(meta)
	await create_timer(0.5).timeout
	var grid_scroll: ScrollContainer = meta.collection_grid.get_parent().get_parent()
	_assert_true(meta.collection_layout.vertical, "portrait collection uses the stacked layout")
	_assert_true(meta.collection_grid.columns >= 2, "portrait collection keeps a multi-column grid")
	_assert_true(grid_scroll.size.y >= 200.0,
		"portrait collection grid keeps a usable scroll height (%.0f px)" % grid_scroll.size.y)
	_assert_true(meta.preview_card_view.size.x >= 150.0,
		"portrait collection preview keeps a readable card")
	meta.queue_free()
	await create_timer(0.1).timeout

	# Deck editing uses larger type and stacks its framed columns on mobile.
	UITheme.pending_meta_tab = "decks"
	var decks_meta: Control = meta_scene.instantiate()
	get_root().add_child(decks_meta)
	await create_timer(0.3).timeout
	_assert_true(decks_meta._deck_panel_layout.vertical,
		"portrait deck editor stacks its three visual columns")
	_assert_eq(decks_meta._deck_column_frames.size(), 3,
		"deck editor sections use framed panels")
	_assert_true(decks_meta.deck_list.get_theme_font_size("font_size") >= 23
		and decks_meta.deck_cards_list.get_theme_font_size("font_size") >= 22,
		"deck and card lists use larger readable type")
	_assert_true(decks_meta.deck_catalog_box.get_child_count() == 0
		or decks_meta.deck_catalog_box.get_child(0).custom_minimum_size.y >= 58.0,
		"catalog choices use larger touch rows")
	get_root().size = Vector2i(1080, 1280)
	await create_timer(0.1).timeout
	_assert_true(not decks_meta._deck_panel_layout.vertical,
		"desktop deck editor restores its three-column layout")
	decks_meta.queue_free()
	get_root().size = Vector2i(720, 1280)
	await create_timer(0.1).timeout

	# Combat: both populated boards must fit inside the logical viewport.
	var combat_scene: PackedScene = load("res://scenes/combat.tscn")
	var combat: Control = combat_scene.instantiate()
	get_root().add_child(combat)
	await create_timer(0.5).timeout
	var unit_card: Dictionary = {}
	for card_any in combat.db.get_all_cards():
		if str((card_any as Dictionary).get("type", "")) == "unit":
			unit_card = card_any
			break
	_assert_true(not unit_card.is_empty(), "combat layout fixture finds a unit card")
	if not unit_card.is_empty():
		combat.engine.board.summon_unit(0, unit_card)
		combat.engine.board.summon_unit(1, unit_card)
		combat._update_ui()
	await create_timer(0.3).timeout
	var root_rect: Rect2 = combat.root_box.get_global_rect()
	_assert_true(root_rect.end.y <= 1280.5,
		"combat fits 720x1280 with both boards populated (bottom %.0f px)" % root_rect.end.y)
	_assert_true(combat.log_btn.get_global_rect().end.y <= 1280.0
		and combat.settings_btn.get_global_rect().end.y <= 1280.0,
		"combat log and settings stay reachable in portrait")
	_assert_true(combat.hand_scroll.size.y >= 100.0,
		"combat hand keeps a usable height (%.0f px)" % combat.hand_scroll.size.y)
	_assert_true(combat.hand_scroll.size.x >= 300.0,
		"combat hand keeps a usable width (%.0f px)" % combat.hand_scroll.size.x)
	var portrait_hand_rect: Rect2 = combat._hand_panel.get_global_rect()
	var portrait_cards_fit := true
	for card_view in combat._hand_views:
		var card_rect: Rect2 = (card_view as Control).get_global_rect()
		portrait_cards_fit = portrait_cards_fit and card_rect.position.y >= portrait_hand_rect.position.y \
			and card_rect.end.y <= portrait_hand_rect.end.y + 1.0
	_assert_true(portrait_cards_fit, "portrait hand cards stay fully inside the hand panel")
	get_root().size = Vector2i(1600, 900)
	await create_timer(0.15).timeout
	var desktop_combat_rect: Rect2 = combat.root_box.get_global_rect()
	_assert_true(combat._wide_layout, "combat switches to its landscape composition on desktop")
	_assert_true(desktop_combat_rect.size.x >= 1500.0,
		"desktop combat uses the full expanded viewport width")
	_assert_true(combat.hand_scroll.size.y >= 200.0 and combat._hand_card_scale >= 0.78,
		"desktop hand keeps full readable card faces")
	var desktop_hand_rect: Rect2 = combat._hand_panel.get_global_rect()
	var desktop_cards_fit := true
	for card_view in combat._hand_views:
		var card_rect: Rect2 = (card_view as Control).get_global_rect()
		desktop_cards_fit = desktop_cards_fit and card_rect.position.y >= desktop_hand_rect.position.y \
			and card_rect.end.y <= desktop_hand_rect.end.y + 1.0
	_assert_true(desktop_cards_fit, "desktop hand cards stay fully inside the hand panel")
	get_root().size = Vector2i(720, 1280)
	await create_timer(0.1).timeout

	# End-turn availability and restart confirmation.
	_assert_true(not combat.end_turn_btn.disabled,
		"end turn button is enabled on the player's turn")
	combat._busy = true
	combat._update_ui()
	_assert_true(not combat.end_turn_btn.disabled,
		"end turn button stays enabled while the UI resolves an action")
	combat._busy = false
	combat._update_ui()
	combat._confirm_restart_match()
	await create_timer(0.1).timeout
	_assert_true(combat._restart_confirm_layer != null
		and is_instance_valid(combat._restart_confirm_layer),
		"restart asks for confirmation before discarding the match")
	combat._clear_restart_confirm()
	await create_timer(0.05).timeout
	_assert_true(combat._restart_confirm_layer == null,
		"restart confirmation can be cancelled")
	var old_engine_id: int = combat.engine.get_instance_id()
	combat._confirm_restart_match()
	await create_timer(0.1).timeout
	combat._do_restart_match()
	await create_timer(0.6).timeout
	_assert_true(combat._restart_confirm_layer == null,
		"restart confirmation closes after confirming")
	_assert_true(combat.engine != null
		and combat.engine.get_instance_id() != old_engine_id,
		"confirmed restart starts a fresh match")
	_assert_true(not combat.end_turn_btn.disabled,
		"end turn button stays enabled in the restarted match")
	combat.queue_free()
	await create_timer(0.1).timeout


func _test_phase15_2_landscape() -> void:
	# Phase 15.2: Android is landscape-only, and the same desktop composition
	# must remain readable/touchable at the requested wide resolutions. Sizes
	# are driven directly so the check is independent of the host window.
	var combat_scene: PackedScene = load("res://scenes/combat.tscn")
	var db_check := CardDatabaseScript.new()
	db_check.load_from_file("res://data/cards/core_set.json")
	var unit_card: Dictionary = {}
	for card_any in db_check.get_all_cards():
		var card: Dictionary = card_any
		if str(card.get("type", "")) == "unit" and str(card.get("name", "")).length() > str(unit_card.get("name", "")).length():
			unit_card = card
	_assert_true(not unit_card.is_empty(), "landscape fixture finds a unit card with a long name")

	for size_text in ["1280x720", "1920x1080", "2340x1080", "2400x1080"]:
		var parts: PackedStringArray = str(size_text).split("x")
		var vp := Vector2i(int(parts[0]), int(parts[1]))
		get_root().size = vp
		await create_timer(0.12).timeout

		var combat: Control = combat_scene.instantiate()
		get_root().add_child(combat)
		await create_timer(0.45).timeout
		if not unit_card.is_empty():
			for slot in range(3):
				combat.engine.board.summon_unit(0, unit_card)
				combat.engine.board.summon_unit(1, unit_card)
			combat._update_ui()
		await create_timer(0.25).timeout

		_assert_true(combat._wide_layout, "combat uses the landscape composition at %s" % size_text)
		# canvas_items + expand keeps the logical height at 1280 and widens
		# the canvas; that logical rect is what every Control is laid out in.
		var logical_vp: Vector2 = combat.get_viewport_rect().size
		var root_rect: Rect2 = combat.root_box.get_global_rect()
		_assert_true(root_rect.end.y <= logical_vp.y + 1.0,
			"combat column fits %s (bottom %.0f / logical %.0f)" % [size_text, root_rect.end.y, logical_vp.y])

		for side in ["player", "enemy"]:
			var zone: Control = combat.get(side + "_board_zone")
			var views: Array = combat.get("_" + side + "_views")
			var zone_rect: Rect2 = zone.get_global_rect()
			_assert_true(not views.is_empty(), "%s board has deployed units at %s" % [side, size_text])
			for view_any in views:
				var view := view_any as Control
				var view_rect: Rect2 = view.get_global_rect()
				_assert_true(view_rect.position.y >= zone_rect.position.y - 1.0
					and view_rect.end.y <= zone_rect.end.y + 1.0,
					"%s unit stays inside its board zone at %s" % [side, size_text])
				_assert_true(view_rect.size.y >= 86.0,
					"%s unit keeps a readable card face at %s (%.0f px)" % [side, size_text, view_rect.size.y])
				var content_ok := true
				for child in view.find_children("*", "Label", true, false):
					var c := child as Control
					if c == null or not c.is_visible_in_tree():
						continue
					var r := c.get_global_rect()
					content_ok = content_ok and r.position.y >= view_rect.position.y - 1.0 \
						and r.end.y <= view_rect.end.y + 1.0
				_assert_true(content_ok,
					"%s unit name/stat/status text is not clipped at %s" % [side, size_text])

		var hand_rect: Rect2 = combat._hand_panel.get_global_rect()
		var cards_fit: bool = not combat._hand_views.is_empty()
		for card_view in combat._hand_views:
			var card_rect: Rect2 = (card_view as Control).get_global_rect()
			cards_fit = cards_fit and card_rect.position.y >= hand_rect.position.y - 1.0 \
				and card_rect.end.y <= hand_rect.end.y + 1.0
		_assert_true(cards_fit, "landscape hand cards stay inside the hand panel at %s" % size_text)
		_assert_true(combat.hand_scroll.size.y >= 180.0,
			"landscape hand keeps a usable scroll height at %s" % size_text)
		for button in [combat.end_turn_btn, combat.restart_btn, combat.log_btn, combat.settings_btn]:
			var b_rect: Rect2 = button.get_global_rect()
			_assert_true(b_rect.end.x <= logical_vp.x + 1.0 and b_rect.end.y <= logical_vp.y + 1.0
				and b_rect.size.x >= 48.0 and b_rect.size.y >= 48.0,
				"landscape combat control %s stays onscreen and touchable at %s" % [button.text, size_text])
		combat.queue_free()
		await create_timer(0.12).timeout

		await _assert_landscape_screen("main_menu", "res://scenes/main_menu.tscn", "", vp)
		await _assert_landscape_screen("collection", "res://scenes/meta.tscn", "collection", vp)
		await _assert_landscape_screen("decks", "res://scenes/meta.tscn", "decks", vp)
		await _assert_landscape_screen("packs", "res://scenes/meta.tscn", "packs", vp)
		await _assert_landscape_screen("missions", "res://scenes/meta.tscn", "missions", vp)

	get_root().size = Vector2i(720, 1280)
	await create_timer(0.12).timeout


func _assert_landscape_screen(name: String, path: String, tab: String, vp: Vector2i) -> void:
	if tab != "":
		UITheme.pending_meta_tab = tab
	var scene: PackedScene = load(path)
	var node: Control = scene.instantiate()
	get_root().add_child(node)
	await create_timer(0.35).timeout
	var logical: Vector2 = node.get_viewport_rect().size
	var overflow := 0
	var interactive := 0
	for cls in ["Button", "LineEdit", "OptionButton", "ItemList", "ProgressBar"]:
		for child in node.find_children("*", cls, true, false):
			var c := child as Control
			if c == null or not c.is_visible_in_tree():
				continue
			var r := c.get_global_rect()
			if r.size.x <= 0.0 or r.size.y <= 0.0:
				continue
			interactive += 1
			var in_scroll := false
			var p := c.get_parent()
			while p != null:
				if p is ScrollContainer:
					in_scroll = true
					break
				p = p.get_parent()
			if not in_scroll and (r.position.x < -1.0 or r.position.y < -1.0
					or r.end.x > logical.x + 1.0 or r.end.y > logical.y + 1.0):
				overflow += 1
	_assert_true(interactive > 0, "%s has visible controls in landscape" % name)
	_assert_eq(overflow, 0, "%s keeps every control inside %sx%s" % [name, str(vp.x), str(vp.y)])
	node.queue_free()
	await create_timer(0.08).timeout


func _has_scene_transition_cover() -> bool:
	for child in get_root().get_children():
		if child is CanvasLayer and (child as CanvasLayer).layer == 128:
			return true
	return false
func _test_attack_cycle_regression() -> void:
	print("  -- Attack cycle regression")
	var attack_fx := [{"type": "damage", "amount": 1, "target": "enemy_commander"}]

	# Freshly summoned unit cannot attack (summoning sickness).
	var e1: Object = _new_engine()
	e1.setup_game(_make_deck(_make_unit("s", 1, 2, 2), 30), _make_deck(_make_unit("x", 1, 1, 5), 30), 7001, 0)
	e1.state.players[0].energy = 5
	e1.state.players[0].hand.clear()
	e1.state.players[0].hand.append(_make_unit("s", 1, 2, 2))
	var play_r: Dictionary = e1.play_card(0, 0)
	_assert_true(play_r.get("ok", false), "summon for attack-cycle test")
	var sick: Dictionary = e1.attack(0, 0, {"type": "commander", "player_index": 1})
	_assert_eq(sick.get("ok", true), false, "freshly summoned unit cannot attack")
	_assert_eq(str(sick.get("reason", "")), "attacker_cannot_attack", "summoning sickness reason")
	_assert_eq(int(e1.state.players[0].board[0].get("attacks_this_turn", -1)), 0, "invalid summon-sick attack does not consume state")
	_assert_eq(int(e1.state.players[1].hp), 30, "invalid summon-sick attack deals no damage")

	# Unit that has not attacked can attack if conditions are met.
	e1.end_turn(0)
	e1.end_turn(1)
	_assert_eq(bool(e1.state.players[0].board[0].get("can_attack", false)), true, "own turn start restores attack availability")
	var hp_before_face: int = e1.state.players[1].hp
	var face: Dictionary = e1.attack(0, 0, {"type": "commander", "player_index": 1})
	_assert_true(face.get("ok", false), "ready unit can attack commander")
	_assert_eq(int(e1.state.players[1].hp), hp_before_face - 2, "commander attack deals damage once")

	# Cannot attack commander twice same turn.
	var face2: Dictionary = e1.attack(0, 0, {"type": "commander", "player_index": 1})
	_assert_eq(face2.get("ok", true), false, "second commander attack rejected")
	_assert_eq(str(face2.get("reason", "")), "attacker_cannot_attack", "second commander attack rejected by attack state")
	_assert_eq(int(e1.state.players[1].hp), hp_before_face - 2, "second commander attack deals no extra damage")
	_assert_eq(int(e1.state.players[0].board[0].get("attacks_this_turn", 0)), 1, "attacker marked as having attacked once")
	_assert_eq(bool(e1.state.players[0].board[0].get("can_attack", true)), false, "attacker can_attack false after attack")

	# Unit after attacking another unit cannot attack again.
	var e2: Object = _new_engine()
	e2.setup_game(_make_deck(_make_unit("a", 1, 2, 4), 30), _make_deck(_make_unit("b", 1, 1, 5), 30), 7002, 0)
	e2.state.players[0].board.append({"instance_id": 9001, "card_id": "a", "name": "A", "attack": 2, "base_attack": 2, "health": 4, "max_health": 4, "base_max_health": 4, "can_attack": true, "attacks_this_turn": 0, "attacked_this_turn": false, "shield": 0, "effects": [], "keywords": [], "abilities": [], "triggers": []})
	e2.state.players[1].board.append({"instance_id": 9002, "card_id": "b", "name": "B", "attack": 1, "base_attack": 1, "health": 5, "max_health": 5, "base_max_health": 5, "can_attack": false, "attacks_this_turn": 0, "attacked_this_turn": false, "shield": 0, "effects": [], "keywords": [], "abilities": [], "triggers": []})
	var uatk: Dictionary = e2.attack(0, 0, {"type": "unit", "player_index": 1, "board_index": 0})
	_assert_true(uatk.get("ok", false), "unit can attack enemy unit")
	_assert_eq(int(e2.state.players[1].board[0].get("health", -1)), 3, "enemy unit took damage")
	_assert_eq(int(e2.state.players[0].board[0].get("health", -1)), 3, "attacker took counter damage")
	var uatk2: Dictionary = e2.attack(0, 0, {"type": "unit", "player_index": 1, "board_index": 0})
	_assert_eq(uatk2.get("ok", true), false, "second unit attack rejected same turn")
	_assert_eq(int(e2.state.players[1].board[0].get("health", -1)), 3, "rejected second attack applies no extra target damage")
	_assert_eq(int(e2.state.players[0].board[0].get("health", -1)), 3, "rejected second attack applies no extra counter damage")
	_assert_eq(bool(e2.state.players[0].board[0].get("can_attack", true)), false, "attacker cannot attack after unit combat")

	# Invalid attack does not consume attack state or apply damage.
	var e3: Object = _new_engine()
	e3.setup_game(_make_deck(_make_unit("a", 1, 2, 4), 30), _make_deck(_make_unit("b", 1, 1, 5), 30), 7003, 0)
	e3.state.players[0].board.append({"instance_id": 9010, "card_id": "a", "name": "A", "attack": 2, "base_attack": 2, "health": 4, "max_health": 4, "base_max_health": 4, "can_attack": true, "attacks_this_turn": 0, "attacked_this_turn": false, "shield": 0, "effects": [], "keywords": [], "abilities": [], "triggers": []})
	var bad: Dictionary = e3.attack(0, 0, {"type": "commander", "player_index": 0})
	_assert_eq(bad.get("ok", true), false, "invalid target attack rejected")
	_assert_eq(int(e3.state.players[0].board[0].get("attacks_this_turn", -1)), 0, "invalid attack does not consume attacks_this_turn")
	_assert_eq(bool(e3.state.players[0].board[0].get("can_attack", false)), true, "invalid attack keeps can_attack true")
	_assert_eq(int(e3.state.players[1].hp), 30, "invalid attack deals no commander damage")
	var good: Dictionary = e3.attack(0, 0, {"type": "commander", "player_index": 1})
	_assert_true(good.get("ok", false), "unit can still attack after invalid attempt")
	_assert_eq(int(e3.state.players[1].hp), 28, "valid attack works after invalid attempt")

	# Turn boundary: own units reset on own turn start only; enemy turn does not reset them.
	var e4: Object = _new_engine()
	e4.setup_game(_make_deck(_make_unit("a", 1, 2, 4), 30), _make_deck(_make_unit("b", 1, 1, 5), 30), 7004, 0)
	e4.state.players[0].board.append({"instance_id": 9020, "card_id": "a", "name": "A", "attack": 2, "base_attack": 2, "health": 4, "max_health": 4, "base_max_health": 4, "can_attack": true, "attacks_this_turn": 0, "attacked_this_turn": false, "shield": 0, "effects": [], "keywords": [], "abilities": [], "triggers": []})
	e4.state.players[1].board.append({"instance_id": 9021, "card_id": "b", "name": "B", "attack": 1, "base_attack": 1, "health": 5, "max_health": 5, "base_max_health": 5, "can_attack": false, "attacks_this_turn": 0, "attacked_this_turn": false, "shield": 0, "effects": [], "keywords": [], "abilities": [], "triggers": []})
	_assert_true(e4.attack(0, 0, {"type": "commander", "player_index": 1}).get("ok", false), "p0 attacks before passing turn")
	e4.end_turn(0) # p1 turn starts
	_assert_eq(bool(e4.state.players[0].board[0].get("can_attack", true)), false, "enemy turn start does not reset player's spent attacker")
	_assert_eq(int(e4.state.players[0].board[0].get("attacks_this_turn", 0)), 1, "enemy turn start does not clear player's attack counter")
	_assert_eq(bool(e4.state.players[1].board[0].get("can_attack", false)), true, "active player's units reset on own turn start")
	e4.end_turn(1) # p0 turn starts
	_assert_eq(bool(e4.state.players[0].board[0].get("can_attack", false)), true, "player unit attack availability resets on own next turn")
	_assert_eq(int(e4.state.players[0].board[0].get("attacks_this_turn", -1)), 0, "player unit attacks_this_turn reset on own next turn")

	# Unit dies after attacking: no inconsistent state / no extra action possible.
	var e5: Object = _new_engine()
	e5.setup_game(_make_deck(_make_unit("a", 1, 2, 1), 30), _make_deck(_make_unit("b", 1, 3, 5), 30), 7005, 0)
	e5.state.players[0].board.append({"instance_id": 9030, "card_id": "a", "name": "A", "attack": 2, "base_attack": 2, "health": 1, "max_health": 1, "base_max_health": 1, "can_attack": true, "attacks_this_turn": 0, "attacked_this_turn": false, "shield": 0, "effects": [], "keywords": [], "abilities": [], "triggers": []})
	e5.state.players[1].board.append({"instance_id": 9031, "card_id": "b", "name": "B", "attack": 3, "base_attack": 3, "health": 5, "max_health": 5, "base_max_health": 5, "can_attack": false, "attacks_this_turn": 0, "attacked_this_turn": false, "shield": 0, "effects": [], "keywords": [], "abilities": [], "triggers": []})
	var lethal_trade: Dictionary = e5.attack(0, 0, {"type": "unit", "player_index": 1, "board_index": 0})
	_assert_true(lethal_trade.get("ok", false), "attack resolves even if attacker dies")
	_assert_eq(e5.state.players[0].board.size(), 0, "dead attacker removed cleanly")
	var after_dead: Dictionary = e5.attack(0, 0, {"type": "commander", "player_index": 1})
	_assert_eq(after_dead.get("ok", true), false, "cannot attack again after attacker died")
	_assert_eq(int(e5.state.players[1].hp), 30, "dead attacker cannot deal commander damage")

	# Multiple units keep independent attack state.
	var e6: Object = _new_engine()
	e6.setup_game(_make_deck(_make_unit("a", 1, 1, 3), 30), _make_deck(_make_unit("b", 1, 1, 5), 30), 7006, 0)
	e6.state.players[0].board.append({"instance_id": 9040, "card_id": "a1", "name": "A1", "attack": 1, "base_attack": 1, "health": 3, "max_health": 3, "base_max_health": 3, "can_attack": true, "attacks_this_turn": 0, "attacked_this_turn": false, "shield": 0, "effects": [], "keywords": [], "abilities": [], "triggers": []})
	e6.state.players[0].board.append({"instance_id": 9041, "card_id": "a2", "name": "A2", "attack": 2, "base_attack": 2, "health": 3, "max_health": 3, "base_max_health": 3, "can_attack": true, "attacks_this_turn": 0, "attacked_this_turn": false, "shield": 0, "effects": [], "keywords": [], "abilities": [], "triggers": []})
	_assert_true(e6.attack(0, 0, {"type": "commander", "player_index": 1}).get("ok", false), "first unit attacks")
	_assert_eq(e6.attack(0, 0, {"type": "commander", "player_index": 1}).get("ok", true), false, "first unit cannot attack again")
	_assert_eq(bool(e6.state.players[0].board[1].get("can_attack", false)), true, "second unit still can attack")
	_assert_true(e6.attack(0, 1, {"type": "commander", "player_index": 1}).get("ok", false), "second unit attacks independently")
	_assert_eq(int(e6.state.players[1].hp), 27, "each unit dealt its own damage once")
	_assert_eq(e6.attack(0, 1, {"type": "commander", "player_index": 1}).get("ok", true), false, "second unit also locked after attacking")

	# New instance after leaving field gets fresh attack state.
	var e7: Object = _new_engine()
	e7.setup_game(_make_deck(_make_unit("a", 1, 1, 1), 30), _make_deck(_make_unit("b", 1, 1, 5), 30), 7007, 0)
	e7.state.players[0].board.append({"instance_id": 9050, "card_id": "a", "name": "A", "attack": 1, "base_attack": 1, "health": 1, "max_health": 1, "base_max_health": 1, "can_attack": true, "attacks_this_turn": 1, "attacked_this_turn": true, "shield": 0, "effects": [], "keywords": [], "abilities": [], "triggers": []})
	e7.board.remove_unit(0, 0)
	var summon_r: Dictionary = e7.board.summon_unit(0, _make_unit("a_new", 1, 1, 1))
	_assert_true(summon_r.get("ok", false), "new unit summoned after removal")
	var new_unit: Dictionary = summon_r.get("unit", {})
	_assert_eq(int(new_unit.get("attacks_this_turn", -1)), 0, "new instance starts with zero attacks")
	_assert_eq(bool(new_unit.get("can_attack", true)), false, "new instance starts with summoning sickness")
	_assert_eq(bool(new_unit.get("attacked_this_turn", true)), false, "new instance attacked_this_turn false")


# ---------------------------------------------------------------------------
# Manual-test corrections for the ten new cards (engine side)
# ---------------------------------------------------------------------------

func _test_new_card_corrections() -> void:
	var db = CardDatabaseScript.new()
	db.load_from_file("res://data/cards/core_set.json")
	var larva := _card_from_db(db, "xenos_parasitic_larva")
	var rifleman := _card_from_db(db, "une_assault_rifleman")
	var war_machine := _card_from_db(db, "une_war_machine")
	var hatchling := _card_from_db(db, "xenos_swarm_hatchling")
	var scout_drone := _card_from_db(db, "nexus_scout_drone")
	var combat_drone := _card_from_db(db, "nexus_combat_drone")
	_assert_true(not larva.is_empty() and not rifleman.is_empty() and not war_machine.is_empty() \
		and not hatchling.is_empty() and not scout_drone.is_empty() and not combat_drone.is_empty(), \
		"new card corrections: catalog definitions load")

	# 1. Larva Parasitaria: single normal token, no reproduction from the token.
	var e1: Object = _new_engine()
	e1.setup_game(_make_deck(larva, 30), _make_deck(_make_unit("enemy", 1, 1, 1), 30), 9101, 0)
	var p1 = e1.state.players[0]
	p1.energy = 10
	p1.hand.clear()
	p1.hand.append(larva.duplicate(true))
	var play1: Dictionary = e1.play_card(0, 0, {})
	_assert_true(play1.get("ok", false), "larva: original card can be played")
	_assert_eq(p1.board.size(), 1, "larva: original summoned")
	var original_iid: int = int(p1.board[0].get("instance_id", -1))
	var original_abilities: Array = p1.board[0].get("abilities", [])
	_assert_true(original_abilities.size() == 1 and str((original_abilities[0] as Dictionary).get("trigger", "")) == "ON_DEATH", \
		"larva: original keeps its ON_DEATH ability")

	e1.effects.apply_damage_to_unit(0, original_iid, 10, {})
	e1.call("_cleanup_dead_and_process")
	_assert_eq(p1.board.size(), 1, "larva: original death creates exactly one token")
	var token: Dictionary = p1.board[0]
	var token_iid: int = int(token.get("instance_id", -1))
	_assert_true(token_iid != original_iid, "larva: token has a different instance id")
	_assert_true(bool(token.get("is_token", false)), "larva: summoned unit is a token")
	_assert_eq(str(token.get("card_id", "")), "xenos_parasitic_larva_token", "larva: token has independent identity")
	_assert_eq(int(token.get("attack", 0)), 1, "larva: token is 1/1 (attack)")
	_assert_eq(int(token.get("health", 0)), 1, "larva: token is 1/1 (health)")
	_assert_true((token.get("abilities", []) as Array).is_empty(), "larva: token has no ON_DEATH ability")
	_assert_true((token.get("effects", []) as Array).is_empty(), "larva: token has no card effects")

	e1.effects.apply_damage_to_unit(0, token_iid, 10, {})
	e1.call("_cleanup_dead_and_process")
	_assert_eq(p1.board.size(), 0, "larva: token death removes it permanently without spawning another")

	var tdef: Dictionary = e1.effects._token_def("xenos_parasitic_larva_token")
	_assert_eq(str(tdef.get("id", "")), "xenos_parasitic_larva_token", "larva: token definition id is distinct")
	_assert_true((tdef.get("abilities", []) as Array).is_empty(), "larva: token definition has no ON_DEATH")

	var e1b: Object = _new_engine()
	e1b.setup_game(_make_deck(larva, 30), _make_deck(_make_unit("enemy", 1, 1, 1), 30), 9102, 0)
	for i in range(4):
		e1b.board.summon_unit(0, _make_unit("dummy_%d" % i, 1, 1, 10))
	var sr_larva: Dictionary = e1b.board.summon_unit(0, larva)
	var full_iid: int = int((sr_larva.get("unit", {}) as Dictionary).get("instance_id", -1))
	e1b.effects.apply_damage_to_unit(0, full_iid, 10, {})
	e1b.call("_cleanup_dead_and_process")
	_assert_eq(e1b.state.players[0].board.size(), 4, "larva: full board spawns no token")

	# 2. Fusilero de Asalto: playable with and without another UNE ally.
	var e2: Object = _new_engine()
	e2.setup_game(_make_deck(rifleman, 30), _make_deck(_make_unit("enemy", 1, 1, 1), 30), 9201, 0)
	e2.state.players[0].energy = 10
	e2.state.players[0].hand.clear()
	e2.state.players[0].hand.append(rifleman.duplicate(true))
	_assert_true(e2.validator.can_play_card(0, 0, {}).get("ok", false), \
		"rifleman: validator accepts play without manual target")
	var r2: Dictionary = e2.play_card(0, 0, {})
	_assert_true(r2.get("ok", false), "rifleman: playable with no UNE allies")
	_assert_eq(int(e2.state.players[0].board[0].get("attack", 0)), 3, "rifleman: base attack kept when condition false")
	_assert_eq(int(e2.state.players[0].board[0].get("temp_attack_bonus", 0)), 0, "rifleman: no bonus applied")
	e2.end_turn(0)
	e2.end_turn(1)
	_assert_eq(int(e2.state.players[0].board[0].get("attack", 0)), 3, "rifleman: unchanged on next turn")

	var e2b: Object = _new_engine()
	e2b.setup_game(_make_deck(rifleman, 30), _make_deck(_make_unit("enemy", 1, 1, 1), 30), 9202, 0)
	e2b.board.summon_unit(0, _make_unit("une_ally", 1, 1, 1, "UNE"))
	e2b.state.players[0].energy = 10
	e2b.state.players[0].hand.clear()
	e2b.state.players[0].hand.append(rifleman.duplicate(true))
	_assert_true(e2b.play_card(0, 0, {}).get("ok", false), "rifleman: playable with a UNE ally")
	_assert_eq(int(e2b.state.players[0].board[1].get("attack", 0)), 4, "rifleman: gains +1 ATQ with another UNE ally")
	_assert_eq(int(e2b.state.players[0].board[1].get("temp_attack_bonus", 0)), 1, "rifleman: bonus is temporary")
	e2b.end_turn(0)
	e2b.end_turn(1)
	_assert_eq(int(e2b.state.players[0].board[1].get("attack", 0)), 3, "rifleman: bonus expires at turn end")

	# 3. Maquina de Guerra: automatic AoE, no manual target, no double damage.
	var e3: Object = _new_engine()
	e3.setup_game(_make_deck(war_machine, 30), _make_deck(_make_unit("enemy", 1, 1, 1), 30), 9301, 0)
	for i in range(3):
		var foe: Dictionary = _make_unit("foe_%d" % i, 1, 1, 10, "XENOS")
		foe["name"] = "Foe %d" % i
		e3.board.summon_unit(1, foe)
	e3.state.players[0].energy = 10
	e3.state.players[0].hand.clear()
	e3.state.players[0].hand.append(war_machine.duplicate(true))
	_assert_true(e3.validator.can_play_card(0, 0, {}).get("ok", false), \
		"war machine: validator accepts play without manual target")
	var r3: Dictionary = e3.play_card(0, 0, {})
	_assert_true(r3.get("ok", false), "war machine: playable directly")
	for unit_any in e3.state.players[1].board:
		_assert_eq(int((unit_any as Dictionary).get("health", -1)), 7, "war machine: each enemy unit took exactly 3")
	_assert_eq(int(e3.state.players[1].hp), 27, "war machine: enemy commander took exactly 3")
	var unit_damage_events: int = 0
	var commander_damage_events: int = 0
	for ev_any in r3.get("events", []):
		var ev: Dictionary = ev_any
		if str(ev.get("type", "")) == "damage_unit":
			unit_damage_events += 1
		if str(ev.get("type", "")) == "damage_commander":
			commander_damage_events += 1
	_assert_eq(unit_damage_events, 3, "war machine: one damage event per enemy unit")
	_assert_eq(commander_damage_events, 1, "war machine: commander damaged once")

	# 5. Cria del Enjambre: dynamic aura, computed from current board.
	var e5: Object = _new_engine()
	e5.setup_game(_make_deck(hatchling, 30), _make_deck(_make_unit("enemy", 1, 1, 1), 30), 9501, 0)
	var h1: int = int((e5.board.summon_unit(0, hatchling).get("unit", {}) as Dictionary).get("instance_id", -1))
	e5.call("recompute_auras")
	_assert_eq(int(e5.board.get_unit_by_instance(0, h1).get("attack", 0)), 2, "hatchling: one has 2 ATQ")
	var h2: int = int((e5.board.summon_unit(0, hatchling).get("unit", {}) as Dictionary).get("instance_id", -1))
	e5.call("recompute_auras")
	_assert_eq(int(e5.board.get_unit_by_instance(0, h1).get("attack", 0)), 3, "hatchling: two -> 3 ATQ each")
	_assert_eq(int(e5.board.get_unit_by_instance(0, h2).get("attack", 0)), 3, "hatchling: second unit also 3 ATQ")
	var h3: int = int((e5.board.summon_unit(0, hatchling).get("unit", {}) as Dictionary).get("instance_id", -1))
	e5.call("recompute_auras")
	_assert_eq(int(e5.board.get_unit_by_instance(0, h1).get("attack", 0)), 4, "hatchling: three -> 4 ATQ each")
	_assert_eq(int(e5.board.get_unit_by_instance(0, h2).get("attack", 0)), 4, "hatchling: all units share dynamic aura")
	for i in range(3):
		e5.call("recompute_auras")
	_assert_eq(int(e5.board.get_unit_by_instance(0, h1).get("attack", 0)), 4, "hatchling: repeated recompute does not accumulate")
	e5.effects.apply_damage_to_unit(0, h3, 10, {})
	e5.call("_cleanup_dead_and_process")
	_assert_eq(int(e5.board.get_unit_by_instance(0, h1).get("attack", 0)), 3, "hatchling: aura shrinks when one dies")
	e5.effects.apply_damage_to_unit(0, h2, 10, {})
	e5.call("_cleanup_dead_and_process")
	_assert_eq(int(e5.board.get_unit_by_instance(0, h1).get("attack", 0)), 2, "hatchling: survivor returns to 2 ATQ")

	# 6. Drone Explorador: private reveal with the expected type, no public leak.
	var e6: Object = _new_engine()
	e6.setup_game(_make_deck(scout_drone, 30), _make_deck(_make_unit("enemy", 1, 1, 1), 30), 9601, 0)
	var enemy_hand: Array = []
	for card_id in ["secret_a", "secret_b"]:
		var secret: Dictionary = _make_unit(card_id, 1, 1, 1, "NEXUS")
		secret["name"] = card_id
		enemy_hand.append(secret)
	e6.state.players[1].hand.clear()
	for card_any in enemy_hand:
		e6.state.players[1].hand.append((card_any as Dictionary).duplicate(true))
	e6.state.players[0].energy = 10
	e6.state.players[0].hand.clear()
	e6.state.players[0].hand.append(scout_drone.duplicate(true))
	_assert_true(e6.play_card(0, 0, {}).get("ok", false), "scout drone: playable directly")
	_assert_eq(e6.state.pending_reveals.size(), 1, "scout drone: one private reveal queued")
	var reveal: Dictionary = e6.state.pending_reveals[0]
	_assert_eq(str(reveal.get("type", "")), "reveal_random_enemy_hand", "scout drone: reveal has UI-expected type")
	_assert_true(str((reveal.get("card", {}) as Dictionary).get("id", "")) in ["secret_a", "secret_b"], \
		"scout drone: revealed card comes from enemy hand")
	_assert_eq(e6.state.players[1].hand.size(), 2, "scout drone: enemy hand is unchanged")
	var leaked: bool = false
	for ev_any in e6.state.event_log:
		if (ev_any as Dictionary).has("card"):
			leaked = true
	_assert_true(not leaked, "scout drone: no card identity in the public log")
	_assert_eq(e6.consume_pending_reveals_for_player(0).size(), 1, "scout drone: owner consumes the reveal")
	_assert_eq(e6.consume_pending_reveals_for_player(0).size(), 0, "scout drone: reveal consumed once")
	_assert_eq(e6.consume_pending_reveals_for_player(1).size(), 0, "scout drone: opponent cannot consume it")

	# 7. Drone de Combate: self buff without manual target.
	var e7: Object = _new_engine()
	e7.setup_game(_make_deck(combat_drone, 30), _make_deck(_make_unit("enemy", 1, 1, 1), 30), 9701, 0)
	var other: Dictionary = _make_unit("other_nexus", 1, 1, 1, "NEXUS")
	e7.board.summon_unit(0, other)
	e7.state.players[0].energy = 10
	e7.state.players[0].hand.clear()
	e7.state.players[0].hand.append(combat_drone.duplicate(true))
	_assert_true(e7.validator.can_play_card(0, 0, {}).get("ok", false), \
		"combat drone: validator accepts play without manual target")
	_assert_true(e7.play_card(0, 0, {}).get("ok", false), "combat drone: playable directly")
	var buffed: Dictionary = {}
	for unit_any in e7.state.players[0].board:
		var u: Dictionary = unit_any
		if str(u.get("card_id", "")) == "nexus_combat_drone":
			buffed = u
	_assert_eq(int(buffed.get("attack", 0)), 5, "combat drone: gains +2 ATQ on itself")
	_assert_eq(int(e7.state.players[0].board[0].get("attack", 0)), 1, "combat drone: other unit unaffected")


# ---------------------------------------------------------------------------
# Manual-test corrections for the ten new cards (UI side)
# ---------------------------------------------------------------------------

func _test_new_card_ui_corrections() -> void:
	var scene = load("res://scenes/combat.tscn")
	var ui = scene.instantiate()
	get_root().add_child(ui)
	await create_timer(0.05).timeout

	var panel: Control = ui.get("_choice_panel")
	_assert_true(panel != null, "choice panel is created during UI construction")
	_assert_true(panel != null and panel.get_parent() == ui.get("banner_layer"), \
		"choice panel is attached to the UI tree")
	_assert_true(panel != null and not panel.visible, "choice panel hidden while no decision is pending")

	var db = CardDatabaseScript.new()
	db.load_from_file("res://data/cards/core_set.json")
	var rifleman := _card_from_db(db, "une_assault_rifleman")
	var war_machine := _card_from_db(db, "une_war_machine")
	var combat_drone := _card_from_db(db, "nexus_combat_drone")
	var targeted := _card_from_db(db, "nexus_systems_engineer")
	_assert_true(not ui.call("_card_needs_target", rifleman), "rifleman: UI does not request manual target")
	_assert_true(not ui.call("_card_needs_target", war_machine), "war machine: UI does not request manual target")
	_assert_true(not ui.call("_card_needs_target", combat_drone), "combat drone: UI does not request manual target")
	_assert_true(bool(ui.call("_card_needs_target", targeted)), "targeted unit still requests manual target")

	# 4. Vanguard Scout: panel shows the stored card and both choices resolve.
	var top_card: Dictionary = {
		"id": "probe_card", "name": "Carta Superior", "type": "unit",
		"faction": "UNE", "cost": 1, "attack": 1, "health": 1,
	}
	ui.engine.state.players[0].deck.clear()
	ui.engine.state.players[0].deck.append(top_card.duplicate(true))
	ui.engine.state.players[0].deck.append(_make_unit("bottom_card", 1, 1, 1))
	ui.engine.state.pending_choice = {
		"type": "look_top_deck", "player_index": 0,
		"card": top_card.duplicate(true), "options": ["keep_top", "move_bottom"],
	}
	ui.call("_sync_pending_choice_ui")
	_assert_true(panel.visible, "scout: decision panel becomes visible")
	var scout_views: Array = []
	_collect_card_views(ui.get("_choice_card_holder"), scout_views)
	_assert_eq(scout_views.size(), 1, "scout: enlarged CardView is shown")
	if scout_views.size() > 0:
		var shown: Dictionary = (scout_views[0] as Node).call("get_card_data")
		_assert_eq(str(shown.get("id", "")), "probe_card", \
			"scout: CardView uses the card stored in pending_choice")
		_assert_true(float((scout_views[0] as Node).get("_scale")) > 1.5, \
			"scout: CardView is enlarged")
		var scout_face: Node = scout_views[0] as Node
		_assert_true((scout_face.get("_art_rect") as TextureRect).texture != null, \
			"scout: enlarged card renders its illustration")
		_assert_eq((scout_face.get("_name_label") as Label).text, "Carta Superior", \
			"scout: enlarged card renders the name")
		_assert_eq((scout_face.get("_cost_label") as Label).text, "1", \
			"scout: enlarged card renders the cost")
		_assert_eq((scout_face.get("_atk_label") as Label).text, "1", \
			"scout: enlarged card renders attack")
		_assert_eq((scout_face.get("_hp_label") as Label).text, "1", \
			"scout: enlarged card renders health")
		_assert_true(not (scout_face.get("_ability_label") as Label).text.is_empty(), \
			"scout: enlarged card renders rules text")
	_assert_true(not str(ui.get("_choice_body").text).contains("Carta Superior"), \
		"scout: card identity is rendered graphically, not in the body label")
	var box: HBoxContainer = ui.get("_choice_buttons_box")
	_assert_eq(box.get_child_count(), 2, "scout: two options are presented")
	_assert_eq(str((box.get_child(0) as Button).text), "MANTENER ARRIBA", "scout: keep-top option")
	_assert_eq(str((box.get_child(1) as Button).text), "MOVER AL FONDO", "scout: move-bottom option")
	box.get_child(0).pressed.emit()
	_assert_true(ui.engine.state.pending_choice.is_empty(), "scout: keep-top clears pending choice")
	_assert_eq((ui.get("_choice_card_holder") as Node).get_child_count(), 0, \
		"scout: enlarged CardView is cleared after the decision")
	_assert_eq(str(ui.engine.state.players[0].deck[0].get("id", "")), "probe_card", \
		"scout: keep-top leaves the card on top")

	ui.engine.state.pending_choice = {
		"type": "look_top_deck", "player_index": 0,
		"card": top_card.duplicate(true), "options": ["keep_top", "move_bottom"],
	}
	ui.call("_sync_pending_choice_ui")
	box.get_child(1).pressed.emit()
	_assert_true(ui.engine.state.pending_choice.is_empty(), "scout: move-bottom clears pending choice")
	_assert_eq(str(ui.engine.state.players[0].deck[0].get("id", "")), "bottom_card", \
		"scout: move-bottom puts the card at the bottom")
	_assert_eq(str(ui.engine.state.players[0].deck.back().get("id", "")), "probe_card", \
		"scout: moved card is last in deck")

	# 8. Unidad Sintetica: fusion candidates and cancel are always resolvable.
	var synthetic := _card_from_db(db, "nexus_synthetic_unit")
	var prime := _card_from_db(db, "nexus_prime")
	var evolve_ally: Dictionary = _make_unit("evolve_ally", 1, 2, 4, "NEXUS")
	evolve_ally["keywords"] = ["EVOLVE"]
	evolve_ally["abilities"] = [{"trigger": "ON_DEATH", "type": "summon_token", \
		"token_id": "xenos_parasitic_larva_token", "amount": 1}]
	ui.engine.state.players[0].board.clear()
	var src_r: Dictionary = ui.engine.board.summon_unit(0, synthetic)
	var ally_r: Dictionary = ui.engine.board.summon_unit(0, evolve_ally)
	var src_iid: int = int((src_r.get("unit", {}) as Dictionary).get("instance_id", -1))
	var ally_iid: int = int((ally_r.get("unit", {}) as Dictionary).get("instance_id", -1))
	ui.engine.call("recompute_auras")
	ui.engine.state.pending_choice = {
		"type": "optional_fusion", "player_index": 0,
		"source_instance_id": src_iid, "candidates": [ally_iid],
		"grant_extra_attack": false,
	}
	ui.call("_sync_pending_choice_ui")
	_assert_true(panel.visible, "fusion: decision panel becomes visible")
	_assert_eq((ui.get("_choice_card_holder") as Node).get_child_count(), 0, \
		"fusion: no enlarged card is shown for a unit choice")
	_assert_eq(box.get_child_count(), 2, "fusion: one candidate plus cancel")
	_assert_eq(str((box.get_child(1) as Button).text), "NO FUSIONAR", "fusion: cancel option is shown")
	box.get_child(1).pressed.emit()
	_assert_true(ui.engine.state.pending_choice.is_empty(), "fusion: cancel clears pending choice")
	_assert_eq(ui.engine.state.players[0].board.size(), 2, "fusion: cancel leaves both units in play")

	var ally2_r: Dictionary = ui.engine.board.summon_unit(0, prime)
	var ally2_iid: int = int((ally2_r.get("unit", {}) as Dictionary).get("instance_id", -1))
	ui.engine.state.pending_choice = {
		"type": "optional_fusion", "player_index": 0,
		"source_instance_id": src_iid, "candidates": [ally_iid, ally2_iid],
		"grant_extra_attack": false,
	}
	ui.call("_sync_pending_choice_ui")
	_assert_eq(box.get_child_count(), 3, "fusion: two candidates plus cancel")
	box.get_child(0).pressed.emit()
	_assert_true(ui.engine.state.pending_choice.is_empty(), "fusion: choosing a candidate clears pending choice")
	_assert_true(ui.engine.board.get_unit_by_instance(0, ally_iid).is_empty(), \
		"fusion: the button targets the first listed candidate")
	_assert_true(not ui.engine.board.get_unit_by_instance(0, ally2_iid).is_empty(), \
		"fusion: the other candidate remains on board")
	var tokens_after_fusion: int = 0
	for unit_any in ui.engine.state.players[0].board:
		if bool((unit_any as Dictionary).get("is_token", false)):
			tokens_after_fusion += 1
	_assert_eq(tokens_after_fusion, 0, "fusion: absorbed unit does not trigger ON_DEATH")
	var fused: Dictionary = ui.engine.board.get_unit_by_instance(0, src_iid)
	_assert_eq(int(fused.get("attack", 0)), 4, "fusion: ATQ = main + absorbed")
	_assert_eq(int(fused.get("max_health", 0)), 7, "fusion: max VIDA = main + absorbed")
	_assert_eq(int(fused.get("health", 0)), 7, "fusion: current VIDA is capped by new max")

	# 5 (presentation): unit view mirrors the effective aura attack.
	var hatchling := _card_from_db(db, "xenos_swarm_hatchling")
	ui.engine.state.players[0].board.clear()
	ui.engine.board.summon_unit(0, hatchling)
	ui.engine.board.summon_unit(0, hatchling)
	ui.engine.call("recompute_auras")
	ui.call("_update_ui")
	await create_timer(0.02).timeout
	var views: Array = ui.get("_player_views")
	_assert_eq(int((views[0].get("_atk_label") as Label).text), 3, \
		"hatchling: unit view shows effective attack 3 with two hatchlings")

	# 6 (presentation): private reveal is shown only after the privacy gate.
	ui.engine.state.pending_reveals.clear()
	ui.engine.state.pending_reveals.append({
		"type": "reveal_random_enemy_hand", "player_index": 0,
		"card": {"id": "secret", "name": "Carta Secreta"},
	})
	var banners_before: int = ui.get("banner_layer").get_child_count()
	ui.call("_consume_private_reveals_for_player")
	_assert_eq(ui.engine.state.pending_reveals.size(), 0, "scout: private reveal consumed once by UI")
	_assert_eq(ui.get("banner_layer").get_child_count(), banners_before + 1, \
		"scout: privacy overlay is shown to the owner")
	var blocker: Node = ui.get("banner_layer").get_child(ui.get("banner_layer").get_child_count() - 1)
	var hidden_views: Array = []
	_collect_card_views(blocker, hidden_views)
	_assert_eq(hidden_views.size(), 0, "scout: revealed card stays hidden until privacy is confirmed")
	var show_btn := _find_button_with_text(blocker, "MOSTRAR INFORMACIÓN")
	_assert_true(show_btn != null, "scout: privacy confirmation button is present")
	if show_btn != null:
		show_btn.pressed.emit()
		await create_timer(0.02).timeout
		var shown_views: Array = []
		_collect_card_views(blocker, shown_views)
		_assert_eq(shown_views.size(), 1, "scout: enlarged CardView is shown after confirmation")
		if shown_views.size() > 0:
			var revealed: Dictionary = (shown_views[0] as Node).call("get_card_data")
			_assert_eq(str(revealed.get("id", "")), "secret", "scout: revealed card comes from the private payload")
			_assert_true(float((shown_views[0] as Node).get("_scale")) > 1.5, "scout: revealed card is enlarged")
			var reveal_face: Node = shown_views[0] as Node
			_assert_true((reveal_face.get("_art_rect") as TextureRect).texture != null, \
				"scout: revealed card renders its illustration")
			_assert_eq((reveal_face.get("_name_label") as Label).text, "Carta Secreta", \
				"scout: revealed card renders the private card name")
		var hide_btn := _find_button_with_text(blocker, "OCULTAR")
		_assert_true(hide_btn != null, "scout: close button is present")
		if hide_btn != null:
			hide_btn.pressed.emit()
			await create_timer(0.02).timeout
			_assert_eq(ui.get("banner_layer").get_child_count(), banners_before, \
				"scout: overlay closes and the match continues")

	ui.queue_free()
	await create_timer(0.02).timeout
