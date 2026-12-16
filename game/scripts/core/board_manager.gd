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

	var unit := {
		"instance_id": _state.alloc_instance_id(),
		"id": str(card.get("id", "")),
		"card_id": str(card.get("id", "")),
		"name": str(card.get("name", "")),
		"faction": str(card.get("faction", "")),
		"type": str(card.get("type", "unit")),
		"rarity": str(card.get("rarity", "common")),
		"cost": int(card.get("cost", 0)),
		"attack": int(card.get("attack", 0)),
		"health": int(card.get("health", 0)),
		"max_health": int(card.get("health", 0)),
		"can_attack": false, # summoning sickness
		"attacks_this_turn": 0,
		"shield": 0,
		"effects": card.get("effects", []).duplicate(true),
		"text": str(card.get("text", "")),
	}
	var art_path := str(card.get("art_path", "")).strip_edges()
	if art_path != "":
		unit["art_path"] = art_path
	p.board.append(unit)
	_state.log_event("unit_summoned", {"player_index": player_index, "card_id": unit["card_id"], "instance_id": unit["instance_id"]})
	return {"ok": true, "unit": unit}


func remove_dead() -> Array:
	var removed: Array = []
	for i in range(_state.players.size()):
		var p = _state.players[i]
		var alive: Array = []
		for unit: Dictionary in p.board:
			if int(unit.get("health", 0)) <= 0:
				p.graveyard.append(unit)
				removed.append({"player_index": i, "unit": unit})
				_state.log_event("unit_died", {"player_index": i, "card_id": unit.get("card_id", ""), "instance_id": unit.get("instance_id", -1)})
			else:
				alive.append(unit)
		p.board = alive
	return removed


func get_unit(player_index: int, board_index: int) -> Dictionary:
	var board: Array = _state.players[player_index].board
	if board_index < 0 or board_index >= board.size():
		return {}
	return board[board_index]


func reset_attacks_for_turn(player_index: int) -> void:
	for unit: Dictionary in _state.players[player_index].board:
		unit["can_attack"] = true
		unit["attacks_this_turn"] = 0
