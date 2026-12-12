class_name CombatEngine
extends RefCounted

## Core combat engine. Validates and applies actions. No UI dependencies.

var state
var validator
var board
var deck
var effects


func _init(game_state = null) -> void:
	state = game_state if game_state != null else GameState.new()
	board = BoardManager.new(state)
	deck = DeckManager.new(state)
	validator = ActionValidator.new(state)
	effects = EffectResolver.new(state, board)


func setup_game(player0_deck: Array, player1_deck: Array, seed_value: int = 1, starting_player: int = 0) -> Dictionary:
	if state.phase == "main":
		return _err("game_already_started")
	state.set_seed(seed_value)
	state.current_player_index = starting_player
	state.turn_number = 1
	state.phase = "main"
	state.winner_index = -1
	state.event_log.clear()

	for i in range(2):
		var p = state.players[i]
		p.reset_for_game()
		p.hp = int(state.config.get("starting_hp", GameState.STARTING_HP))
		p.max_hp = p.hp
		p.deck.clear()
		var source_deck: Array = player0_deck if i == 0 else player1_deck
		for card in source_deck:
			p.deck.append((card as Dictionary).duplicate(true))
		p.deck_card_ids.clear()
		for c: Dictionary in p.deck:
			p.deck_card_ids.append(str(c.get("id", "")))
		if bool(state.config.get("shuffle_decks", true)):
			deck.shuffle_deck(i)
		deck.draw_starting_hand(i)

	# Give player 1 initial state ready; start turn for current player.
	_begin_turn(state.current_player_index, true)
	state.log_event("game_started", {"starting_player": starting_player, "seed": seed_value})
	return _ok({"starting_player": starting_player})


func play_card(player_index: int, hand_index: int, target: Dictionary = {}) -> Dictionary:
	var v: Dictionary = validator.can_play_card(player_index, hand_index, target)
	if not v.get("ok", false):
		return v
	var p = state.players[player_index]
	var card: Dictionary = p.hand[hand_index]
	var cost: int = int(card.get("cost", 0))
	p.spend_energy(cost)
	p.hand.remove_at(hand_index)

	var result_events: Array = []
	var card_type: String = str(card.get("type", ""))
	if card_type == "unit":
		var sr: Dictionary = board.summon_unit(player_index, card)
		if not sr.get("ok", false):
			# Rollback basic state (should not happen after validation).
			p.hand.insert(hand_index, card)
			p.energy += cost
			return _err(str(sr.get("reason", "summon_failed")))
		var summoned: Dictionary = sr.get("unit", {})
		# Resolve on-play effects on units (if any).
		var evs: Array = effects.resolve_effects(player_index, card, target)
		for e: Dictionary in evs:
			result_events.append(e)
		board.remove_dead()
		_check_win()
		state.log_event("card_played", {"player_index": player_index, "card_id": card.get("id", ""), "card_type": card_type})
		return _ok({"events": result_events, "unit": summoned})
	elif card_type == "technology":
		var evs2: Array = effects.resolve_effects(player_index, card, target)
		for e: Dictionary in evs2:
			result_events.append(e)
		p.graveyard.append(card)
		board.remove_dead()
		_check_win()
		state.log_event("card_played", {"player_index": player_index, "card_id": card.get("id", ""), "card_type": card_type})
		return _ok({"events": result_events})

	return _err("unknown_card_type")


func attack(player_index: int, attacker_board_index: int, target: Dictionary) -> Dictionary:
	var v: Dictionary = validator.can_attack(player_index, attacker_board_index, target)
	if not v.get("ok", false):
		return v
	var p = state.players[player_index]
	var attacker: Dictionary = p.board[attacker_board_index]
	var atk_value: int = int(attacker.get("attack", 0))
	var ttype: String = str(target.get("type", ""))

	var result: Dictionary = {"events": []}
	if ttype == "commander":
		var target_player: int = int(target.get("player_index", 1 - player_index))
		effects.apply_damage_to_commander(target_player, atk_value)
		result["events"].append({"type": "attack_commander", "attacker_instance": attacker.get("instance_id", -1), "target_player": target_player, "damage": atk_value})
	elif ttype == "unit":
		var target_player: int = int(target.get("player_index", 1 - player_index))
		var target_index: int = int(target.get("board_index", -1))
		var defender: Dictionary = board.get_unit(target_player, target_index)
		if defender.is_empty():
			return _err("invalid_target")
		var defender_atk: int = int(defender.get("attack", 0))
		# Simultaneous damage.
		_apply_damage_to_unit(attacker, defender_atk)
		_apply_damage_to_unit(defender, atk_value)
		state.log_event("attack_unit", {
			"attacker_player": player_index,
			"attacker_instance": attacker.get("instance_id", -1),
			"target_player": target_player,
			"target_instance": defender.get("instance_id", -1),
			"damage_to_target": atk_value,
			"damage_to_attacker": defender_atk,
		})
		result["events"].append({"type": "attack_unit", "damage_to_target": atk_value, "damage_to_attacker": defender_atk})
	else:
		return _err("invalid_target_type")

	attacker["attacks_this_turn"] = int(attacker.get("attacks_this_turn", 0)) + 1
	attacker["can_attack"] = false

	board.remove_dead()
	_check_win()
	return _ok(result)


func end_turn(player_index: int) -> Dictionary:
	var v: Dictionary = validator.can_end_turn(player_index)
	if not v.get("ok", false):
		return v
	state.log_event("turn_ended", {"player_index": player_index})
	state.current_player_index = 1 - state.current_player_index
	if state.current_player_index == 0:
		state.turn_number += 1
	_begin_turn(state.current_player_index, false)
	_check_win()
	return _ok({"current_player": state.current_player_index, "turn_number": state.turn_number})


func _begin_turn(player_index: int, is_first_turn: bool) -> void:
	if state.is_ended():
		return
	var p = state.players[player_index]
	p.add_energy_cap(1, int(state.config.get("max_energy", GameState.MAX_ENERGY)))
	p.refill_energy()
	board.reset_attacks_for_turn(player_index)
	if not is_first_turn:
		deck.draw_card(player_index)
	else:
		# First player draws no extra card beyond starting hand (common CCG rule) to reduce advantage.
		# Starting hand already drawn in setup.
		pass
	state.phase = "main"
	state.log_event("turn_started", {"player_index": player_index, "turn": state.turn_number, "max_energy": p.max_energy, "energy": p.energy})


func _apply_damage_to_unit(unit: Dictionary, amount: int) -> void:
	var remaining: int = maxi(0, amount)
	var shield: int = int(unit.get("shield", 0))
	if shield > 0:
		var absorbed: int = mini(shield, remaining)
		unit["shield"] = shield - absorbed
		remaining -= absorbed
	if remaining > 0:
		unit["health"] = int(unit.get("health", 0)) - remaining


func _check_win() -> void:
	if state.is_ended():
		return
	var p0 = state.players[0]
	var p1 = state.players[1]
	var p0_dead: bool = p0.hp <= 0
	var p1_dead: bool = p1.hp <= 0
	if p0_dead and p1_dead:
		# Active player wins ties by default? Simpler: if both dead, other player (defender) wins is harsh;
		# define: current player wins if opponent is dead, else loses. If both, opponent of source of damage wins.
		# With sequential evaluation we mark the non-current as winner when unclear. 
		# Practical rule: if both dead, active player loses (self-inflicted/fatigue scenario).
		state.winner_index = 1 - state.current_player_index
		state.phase = "ended"
		state.log_event("game_ended", {"winner": state.winner_index, "reason": "both_dead"})
	elif p1_dead:
		state.winner_index = 0
		state.phase = "ended"
		state.log_event("game_ended", {"winner": 0, "reason": "commander_dead"})
	elif p0_dead:
		state.winner_index = 1
		state.phase = "ended"
		state.log_event("game_ended", {"winner": 1, "reason": "commander_dead"})


func get_legal_actions(player_index: int) -> Array:
	var actions: Array = []
	if player_index != state.current_player_index or state.is_ended() or state.phase != "main":
		return actions
	# Play cards
	var p = state.players[player_index]
	for i in range(p.hand.size()):
		var card: Dictionary = p.hand[i]
		var v: Dictionary = validator.can_play_card(player_index, i, {})
		if v.get("ok", false):
			actions.append({"type": "play_card", "hand_index": i, "card_id": card.get("id", "")})
		else:
			# might need target; still list as playable-with-target for AI that can supply targets
			if str(v.get("reason", "")) == "target_required":
				actions.append({"type": "play_card", "hand_index": i, "card_id": card.get("id", ""), "requires_target": true})
	# Attacks
	for i in range(p.board.size()):
		var unit: Dictionary = p.board[i]
		if not bool(unit.get("can_attack", false)) or int(unit.get("attacks_this_turn", 0)) >= 1:
			continue
		# can attack commander
		actions.append({"type": "attack", "attacker_board_index": i, "target": {"type": "commander", "player_index": 1 - player_index}})
		for j in range(state.players[1 - player_index].board.size()):
			actions.append({"type": "attack", "attacker_board_index": i, "target": {"type": "unit", "player_index": 1 - player_index, "board_index": j}})
	actions.append({"type": "end_turn"})
	return actions


func _ok(data: Dictionary = {}) -> Dictionary:
	var r := {"ok": true}
	for k: String in data.keys():
		r[k] = data[k]
	return r


func _err(reason: String) -> Dictionary:
	return {"ok": false, "reason": reason}
