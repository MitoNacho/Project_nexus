extends SceneTree

const CardDatabaseScript = preload("res://scripts/cards/card_database.gd")
const CombatEngineScript = preload("res://scripts/core/combat_engine.gd")
const AIControllerScript = preload("res://scripts/ai/ai_controller.gd")

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var cfg_path := ""
	for i in range(args.size()):
		if args[i] == "--cfg" and i + 1 < args.size():
			cfg_path = args[i + 1]
	if cfg_path == "":
		printerr("Missing --cfg")
		quit(2)
		return
	var text := FileAccess.get_file_as_string(cfg_path)
	var cfg = JSON.parse_string(text)
	if typeof(cfg) != TYPE_DICTIONARY:
		printerr("Bad cfg")
		quit(2)
		return
	var db = CardDatabaseScript.new()
	var lr: Dictionary = db.load_from_file(str(cfg.get("cards_path", "res://data/cards/core_set.json")))
	if not lr.get("ok", false):
		printerr("db load failed")
		quit(2)
		return
	var results: Array = []
	var n := int(cfg.get("games", 10))
	var seed0 := int(cfg.get("seed", 1))
	var p0f := str(cfg.get("p0_faction", "UNE"))
	var p1f := str(cfg.get("p1_faction", "XENOS"))
	var d0 := str(cfg.get("difficulty0", "normal"))
	var d1 := str(cfg.get("difficulty1", "normal"))
	var max_actions := int(cfg.get("max_actions", 2000))
	for i in range(n):
		results.append(_run_one(db, seed0 + i, p0f, p1f, d0, d1, max_actions))
	var out_path := str(cfg.get("out", "user://sim_equiv.json"))
	var out := {"ok": true, "config": cfg, "results": results}
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	print("WROTE:" + out_path)
	quit(0)

func _build_deck(db, faction: String, seed: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var pool: Array = db.cards_by_faction(faction)
	var neutral: Array = db.cards_by_faction("NEUTRAL")
	for c in neutral:
		pool.append(c)
	# deterministic sort then shuffle
	pool.sort_custom(func(a, b):
		var ca := int((a as Dictionary).get("cost", 0))
		var cb := int((b as Dictionary).get("cost", 0))
		if ca != cb: return ca < cb
		return str((a as Dictionary).get("id", "")) < str((b as Dictionary).get("id", ""))
	)
	# Fisher-Yates
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = pool[i]
		pool[i] = pool[j]
		pool[j] = tmp
	var deck: Array = []
	var attempts := 0
	var i := 0
	while deck.size() < 30 and pool.size() > 0 and attempts < 5000:
		var card: Dictionary = (pool[i % pool.size()] as Dictionary).duplicate(true)
		var copies := 0
		for d in deck:
			if str((d as Dictionary).get("id", "")) == str(card.get("id", "")):
				copies += 1
		var max_copies := 1 if str(card.get("rarity", "")) == "legendary" else 2
		if copies < max_copies:
			deck.append(card)
		i += 1
		attempts += 1
	if deck.size() != 30:
		for c in pool:
			while deck.size() < 30:
				var copies2 := 0
				for d in deck:
					if str((d as Dictionary).get("id", "")) == str((c as Dictionary).get("id", "")):
						copies2 += 1
				if copies2 >= 3:
					break
				deck.append((c as Dictionary).duplicate(true))
			if deck.size() >= 30:
				break
	return deck

func _run_one(db, seed: int, p0f: String, p1f: String, d0: String, d1: String, max_actions: int) -> Dictionary:
	var engine = CombatEngineScript.new()
	var ai = AIControllerScript.new()
	var d0deck := _build_deck(db, p0f, seed * 101 + 1)
	var d1deck := _build_deck(db, p1f, seed * 101 + 2)
	var sr: Dictionary = engine.setup_game(d0deck, d1deck, seed, 0)
	if not sr.get("ok", false):
		return {"ok": false, "reason": sr.get("reason", ""), "seed": seed}
	var actions := 0
	while not engine.state.is_ended() and actions < max_actions:
		var p := int(engine.state.current_player_index)
		var diff := d0 if p == 0 else d1
		var action: Dictionary = ai.choose_action(engine, p, diff)
		var atype := str(action.get("type", "end_turn"))
		var res: Dictionary
		if atype == "play_card":
			res = engine.play_card(p, int(action.get("hand_index", -1)), action.get("target", {}))
		elif atype == "attack":
			res = engine.attack(p, int(action.get("attacker_board_index", -1)), action.get("target", {}))
		else:
			res = engine.end_turn(p)
		actions += 1
		if not res.get("ok", false):
			var res2: Dictionary = engine.end_turn(p)
			actions += 1
			if not res2.get("ok", false):
				engine.state.phase = "ended"
				engine.state.winner_index = 1 - p
				break
	if not engine.state.is_ended():
		var hp0 := int(engine.state.players[0].hp)
		var hp1 := int(engine.state.players[1].hp)
		if hp0 == hp1:
			engine.state.winner_index = -1
		elif hp0 > hp1:
			engine.state.winner_index = 0
		else:
			engine.state.winner_index = 1
		engine.state.phase = "ended"
	return {
		"ok": true,
		"seed": seed,
		"winner": int(engine.state.winner_index),
		"turns": int(engine.state.turn_number),
		"actions": actions,
		"hp0": int(engine.state.players[0].hp),
		"hp1": int(engine.state.players[1].hp),
		"p0_faction": p0f,
		"p1_faction": p1f,
		"d0": d0,
		"d1": d1,
	}
