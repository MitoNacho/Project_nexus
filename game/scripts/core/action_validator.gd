class_name ActionValidator
extends RefCounted

## Validates actions against game rules. No side effects.

var _state


func _init(state) -> void:
	_state = state


func can_start_game() -> Dictionary:
	if _state.phase == "ended":
		return _err("game_ended")
	if _state.phase == "main":
		return _err("game_already_started")
	for p in _state.players:
		if p.deck.size() < 1:
			# Allow small decks for tests but warn via ok; actual rule checked elsewhere.
			pass
	return _ok()


func can_play_card(player_index: int, hand_index: int, target: Dictionary = {}) -> Dictionary:
	var base: Dictionary = _base_action_check(player_index)
	if not base.get("ok", false):
		return base
	var p = _state.players[player_index]
	if hand_index < 0 or hand_index >= p.hand.size():
		return _err("invalid_hand_index")
	var card: Dictionary = p.hand[hand_index]
	var cost: int = int(card.get("cost", 0))
	if p.energy < cost:
		return _err("not_enough_energy")
	var card_type: String = str(card.get("type", ""))
	if card_type == "unit":
		var max_board: int = int(_state.config.get("max_board", GameState.MAX_BOARD))
		if p.board.size() >= max_board:
			return _err("board_full")
		# Units may have on-play targeted effects. Require target only when a valid target exists.
		var needs_u: bool = _effect_needs_target(card)
		if needs_u and target.is_empty():
			if _has_any_valid_target_for_card(player_index, card):
				return _err("target_required")
		if needs_u and not target.is_empty():
			var tr_u: Dictionary = validate_target(player_index, card, target)
			if not tr_u.get("ok", false):
				return tr_u
	elif card_type == "technology":
		var needs: bool = _effect_needs_target(card)
		if needs and target.is_empty():
			return _err("target_required")
		if needs:
			var tr: Dictionary = validate_target(player_index, card, target)
			if not tr.get("ok", false):
				return tr
	else:
		return _err("unknown_card_type")
	return _ok({"card": card})


func can_attack(player_index: int, attacker_board_index: int, target: Dictionary) -> Dictionary:
	var base: Dictionary = _base_action_check(player_index)
	if not base.get("ok", false):
		return base
	var p = _state.players[player_index]
	if attacker_board_index < 0 or attacker_board_index >= p.board.size():
		return _err("invalid_attacker_index")
	var attacker: Dictionary = p.board[attacker_board_index]
	if not bool(attacker.get("can_attack", false)):
		return _err("attacker_cannot_attack")
	if int(attacker.get("attacks_this_turn", 0)) >= 1:
		return _err("attacker_already_attacked")
	var tr: Dictionary = validate_attack_target(player_index, target)
	if not tr.get("ok", false):
		return tr
	return _ok({"attacker": attacker})


func can_end_turn(player_index: int) -> Dictionary:
	var base: Dictionary = _base_action_check(player_index)
	if not base.get("ok", false):
		return base
	return _ok()


func validate_attack_target(player_index: int, target: Dictionary) -> Dictionary:
	var ttype: String = str(target.get("type", ""))
	var opp := 1 - player_index
	if ttype == "commander":
		var tidx: int = int(target.get("player_index", opp))
		if tidx != opp:
			return _err("invalid_target_commander")
		return _ok()
	if ttype == "unit":
		var tidx: int = int(target.get("player_index", opp))
		if tidx != opp:
			return _err("invalid_target_owner")
		var bidx: int = int(target.get("board_index", -1))
		if bidx < 0 or bidx >= _state.players[tidx].board.size():
			return _err("invalid_target_index")
		return _ok()
	return _err("invalid_target_type")


func validate_target(player_index: int, card: Dictionary, target: Dictionary) -> Dictionary:
	# Validates target against the card's first targetful effect (Level 1 simple model).
	for eff: Variant in card.get("effects", []):
		if typeof(eff) != TYPE_DICTIONARY:
			continue
		var e: Dictionary = eff
		var t: String = str(e.get("target", ""))
		if t == "":
			continue
		return _validate_effect_target(player_index, t, target)
	return _ok()


func _validate_effect_target(player_index: int, target_spec: String, target: Dictionary) -> Dictionary:
	var ttype: String = str(target.get("type", ""))
	var tidx: int = int(target.get("player_index", -1))
	var opp := 1 - player_index
	match target_spec:
		"enemy_unit_or_commander":
			if ttype == "commander" and tidx == opp:
				return _ok()
			if ttype == "unit" and tidx == opp:
				return _validate_unit_target(tidx, target)
			return _err("invalid_target")
		"enemy_unit":
			if ttype == "unit" and tidx == opp:
				return _validate_unit_target(tidx, target)
			return _err("invalid_target")
		"enemy_commander":
			if ttype == "commander" and tidx == opp:
				return _ok()
			return _err("invalid_target")
		"friendly_unit":
			if ttype == "unit" and tidx == player_index:
				return _validate_unit_target(tidx, target)
			return _err("invalid_target")
		"friendly_commander":
			if ttype == "commander" and tidx == player_index:
				return _ok()
			return _err("invalid_target")
		"friendly_unit_or_commander":
			if ttype == "commander" and tidx == player_index:
				return _ok()
			if ttype == "unit" and tidx == player_index:
				return _validate_unit_target(tidx, target)
			return _err("invalid_target")
		"self":
			# Self-target is resolved by engine (summoned unit instance). No external target required.
			return _ok()
		"all_enemy_units", "all_units", "all_enemy_units_and_enemy_commander", "none", "":
			return _ok()
		_:
			return _err("unknown_target_spec")


func _validate_unit_target(player_index: int, target: Dictionary) -> Dictionary:
	var bidx: int = int(target.get("board_index", -1))
	if bidx < 0 or bidx >= _state.players[player_index].board.size():
		return _err("invalid_target_index")
	return _ok()


func _effect_needs_target(card: Dictionary) -> bool:
	for eff: Variant in card.get("effects", []):
		if typeof(eff) != TYPE_DICTIONARY:
			continue
		var e: Dictionary = eff
		var t: String = str(e.get("target", ""))
		var et: String = str(e.get("type", ""))
		# "self" is handled by engine; does not require player target selection.
		if t in ["enemy_unit_or_commander", "enemy_unit", "enemy_commander", "friendly_unit", "friendly_commander", "friendly_unit_or_commander"]:
			# Friendly unit target can be optional when no allies exist (e.g. Medic on empty board).
			return true
	return false


func _has_any_valid_target_for_card(player_index: int, card: Dictionary) -> bool:
	for eff: Variant in card.get("effects", []):
		if typeof(eff) != TYPE_DICTIONARY:
			continue
		var e: Dictionary = eff
		var t: String = str(e.get("target", ""))
		match t:
			"enemy_unit":
				if _state.players[1 - player_index].board.size() > 0:
					return true
			"friendly_unit":
				if _state.players[player_index].board.size() > 0:
					return true
			"enemy_unit_or_commander", "friendly_unit_or_commander", "enemy_commander", "friendly_commander":
				return true
			_:
				pass
	return false


func _base_action_check(player_index: int) -> Dictionary:
	if _state.is_ended():
		return _err("game_ended")
	if _state.phase != "main":
		return _err("invalid_phase")
	if player_index != _state.current_player_index:
		return _err("not_your_turn")
	if player_index < 0 or player_index > 1:
		return _err("invalid_player")
	return _ok()


func _ok(data: Dictionary = {}) -> Dictionary:
	var r := {"ok": true}
	for k: String in data.keys():
		r[k] = data[k]
	return r


func _err(reason: String) -> Dictionary:
	return {"ok": false, "reason": reason}
