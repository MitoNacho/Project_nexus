class_name BoardManager
extends RefCounted

## Battlefield / unit instance management.

var _state


func _init(state) -> void:
	_state = state


func can_summon(player_index: int) -> bool:
	var max_board: int = int(_state.config.get("max_board", GameState.MAX_BOARD))
	return _state.players[player_index].board.size() < max_board


func summon_unit(player_index: int, card: Dictionary) -> Dictionary:
	var p = _state.players[player_index]
	if not can_summon(player_index):
		return {"ok": false, "reason": "board_full"}

	var unit := _build_unit_from_card(card)
	p.board.append(unit)
	_state.log_event("unit_summoned", {"player_index": player_index, "card_id": unit["card_id"], "instance_id": unit["instance_id"]})
	return {"ok": true, "unit": unit, "board_index": p.board.size() - 1}


func summon_token(player_index: int, token_def: Dictionary) -> Dictionary:
	# Tokens are runtime units, not drawn from deck/hand.
	var p = _state.players[player_index]
	if not can_summon(player_index):
		return {"ok": false, "reason": "board_full"}
	var unit := _build_unit_from_card(token_def)
	unit["is_token"] = true
	# Tokens should never carry deck-card ownership semantics beyond runtime instance.
	p.board.append(unit)
	_state.log_event("unit_summoned", {"player_index": player_index, "card_id": unit["card_id"], "instance_id": unit["instance_id"], "token": true})
	return {"ok": true, "unit": unit, "board_index": p.board.size() - 1}


func _build_unit_from_card(card: Dictionary) -> Dictionary:
	var unit := {
		"instance_id": _state.alloc_instance_id(),
		"id": str(card.get("id", "")),
		"card_id": str(card.get("id", str(card.get("card_id", "")))),
		"name": str(card.get("name", "")),
		"faction": str(card.get("faction", "")),
		"type": str(card.get("type", "unit")),
		"rarity": str(card.get("rarity", "common")),
		"cost": int(card.get("cost", 0)),
		"attack": int(card.get("attack", 0)),
		"base_attack": int(card.get("attack", 0)),
		"health": int(card.get("health", 0)),
		"max_health": int(card.get("health", 0)),
		"base_max_health": int(card.get("health", 0)),
		"can_attack": false, # summoning sickness
		"attacks_this_turn": 0,
		"shield": 0,
		"effects": card.get("effects", []).duplicate(true),
		"keywords": card.get("keywords", []).duplicate(true),
		"abilities": card.get("abilities", []).duplicate(true),
		"triggers": card.get("triggers", []).duplicate(true),
		"text": str(card.get("text", "")),
		"temp_attack_bonus": 0,
		"perm_attack_bonus": 0,
		"fortress_reduction_used_turn": -1,
		"adaptation_used": false,
		"is_token": bool(card.get("is_token", false)),
	}
	var art_path := str(card.get("art_path", "")).strip_edges()
	if art_path != "":
		unit["art_path"] = art_path
	return unit


func remove_dead() -> Array:
	# Legacy helper: removes dead and logs. Engine should prefer collect/remove flow for triggers.
	var removed: Array = collect_dead()
	for entry in removed:
		_remove_unit_instance(int(entry.get("player_index", -1)), int((entry.get("unit", {}) as Dictionary).get("instance_id", -1)), true)
	return removed


func collect_dead() -> Array:
	var removed: Array = []
	for i in range(_state.players.size()):
		for unit: Dictionary in _state.players[i].board:
			if int(unit.get("health", 0)) <= 0:
				removed.append({"player_index": i, "unit": unit.duplicate(true)})
	return removed


func remove_unit_instance(player_index: int, instance_id: int, to_graveyard: bool = true) -> Dictionary:
	return _remove_unit_instance(player_index, instance_id, to_graveyard)


func _remove_unit_instance(player_index: int, instance_id: int, to_graveyard: bool) -> Dictionary:
	if player_index < 0 or player_index > 1:
		return {}
	var p = _state.players[player_index]
	for i in range(p.board.size()):
		var unit: Dictionary = p.board[i]
		if int(unit.get("instance_id", -1)) != instance_id:
			continue
		p.board.remove_at(i)
		if to_graveyard:
			p.graveyard.append(unit)
			_state.log_event("unit_died", {"player_index": player_index, "card_id": unit.get("card_id", ""), "instance_id": unit.get("instance_id", -1)})
		else:
			_state.log_event("unit_removed", {"player_index": player_index, "card_id": unit.get("card_id", ""), "instance_id": unit.get("instance_id", -1)})
		return {"player_index": player_index, "unit": unit, "board_index": i}
	return {}


func find_unit_index_by_instance(player_index: int, instance_id: int) -> int:
	if player_index < 0 or player_index > 1:
		return -1
	for i in range(_state.players[player_index].board.size()):
		if int((_state.players[player_index].board[i] as Dictionary).get("instance_id", -1)) == instance_id:
			return i
	return -1


func get_unit_by_instance(player_index: int, instance_id: int) -> Dictionary:
	var idx := find_unit_index_by_instance(player_index, instance_id)
	if idx < 0:
		return {}
	return _state.players[player_index].board[idx]


func get_unit(player_index: int, board_index: int) -> Dictionary:
	var board: Array = _state.players[player_index].board
	if board_index < 0 or board_index >= board.size():
		return {}
	return board[board_index]


func reset_attacks_for_turn(player_index: int) -> void:
	for unit: Dictionary in _state.players[player_index].board:
		unit["can_attack"] = true
		unit["attacks_this_turn"] = 0
		unit["temp_attack_bonus"] = 0
		unit["attacked_this_turn"] = false


func has_other_ally_of_faction(player_index: int, faction: String, exclude_instance_id: int) -> bool:
	for unit: Dictionary in _state.players[player_index].board:
		if int(unit.get("instance_id", -1)) == exclude_instance_id:
			continue
		if str(unit.get("faction", "")) == faction:
			return true
	return false


func count_allies_by_faction(player_index: int, faction: String, exclude_instance_id: int = -1) -> int:
	var n := 0
	for unit: Dictionary in _state.players[player_index].board:
		var iid := int(unit.get("instance_id", -1))
		if exclude_instance_id != -1 and iid == exclude_instance_id:
			continue
		if str(unit.get("faction", "")) == faction:
			n += 1
	return n


func count_allies_by_card_id(player_index: int, card_id: String, exclude_instance_id: int = -1) -> int:
	var n := 0
	for unit: Dictionary in _state.players[player_index].board:
		var iid := int(unit.get("instance_id", -1))
		if exclude_instance_id != -1 and iid == exclude_instance_id:
			continue
		if str(unit.get("card_id", unit.get("id", ""))) == card_id:
			n += 1
	return n

