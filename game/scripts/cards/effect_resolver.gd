class_name EffectResolver
extends RefCounted

## Resolves card effects against GameState. Pure logic.

var _state
var _board


func _init(state, board) -> void:
	_state = state
	_board = board


func resolve_effects(player_index: int, card: Dictionary, target: Dictionary = {}) -> Array:
	var events: Array = []
	for eff: Variant in card.get("effects", []):
		if typeof(eff) != TYPE_DICTIONARY:
			continue
		var e: Dictionary = eff
		var ev: Array = _resolve_one(player_index, e, target)
		for item: Dictionary in ev:
			events.append(item)
	return events


func _resolve_one(player_index: int, effect: Dictionary, target: Dictionary) -> Array:
	var t: String = str(effect.get("type", ""))
	match t:
		"damage":
			return _apply_damage(player_index, effect, target)
		"aoe_damage":
			return _apply_aoe_damage(player_index, effect)
		"heal":
			return _apply_heal(player_index, effect, target)
		"draw":
			return _apply_draw(player_index, effect)
		"shield":
			return _apply_shield(player_index, effect, target)
		"buff":
			return _apply_buff(player_index, effect, target)
		_:
			return [{"type": "effect_ignored", "reason": "unknown_effect", "effect_type": t}]


func _apply_damage(player_index: int, effect: Dictionary, target: Dictionary) -> Array:
	var amount: int = maxi(0, int(effect.get("amount", 0)))
	var target_spec: String = str(effect.get("target", "enemy_unit_or_commander"))
	var actual_target := target
	if actual_target.is_empty():
		# No default for targeted damage
		return [{"type": "effect_failed", "reason": "missing_target"}]
	var ttype: String = str(actual_target.get("type", ""))
	if ttype == "commander":
		var pidx: int = int(actual_target.get("player_index", -1))
		if pidx < 0 or pidx > 1:
			return [{"type": "effect_failed", "reason": "invalid_target"}]
		_state.players[pidx].hp -= amount
		_state.log_event("damage_commander", {"target_player": pidx, "amount": amount, "hp": _state.players[pidx].hp})
		return [{"type": "damage_commander", "target_player": pidx, "amount": amount}]
	if ttype == "unit":
		var pidx: int = int(actual_target.get("player_index", -1))
		var bidx: int = int(actual_target.get("board_index", -1))
		var unit: Dictionary = _board.get_unit(pidx, bidx)
		if unit.is_empty():
			return [{"type": "effect_failed", "reason": "invalid_target"}]
		_apply_damage_to_unit(unit, amount)
		_state.log_event("damage_unit", {"target_player": pidx, "board_index": bidx, "amount": amount, "health": unit.get("health", 0)})
		return [{"type": "damage_unit", "target_player": pidx, "board_index": bidx, "amount": amount}]
	return [{"type": "effect_failed", "reason": "invalid_target_type"}]


func _apply_aoe_damage(player_index: int, effect: Dictionary) -> Array:
	var amount: int = maxi(0, int(effect.get("amount", 0)))
	var target_spec: String = str(effect.get("target", "all_enemy_units"))
	var events: Array = []
	var targets: Array = []
	if target_spec == "all_enemy_units":
		targets = [1 - player_index]
	elif target_spec == "all_units":
		targets = [0, 1]
	else:
		targets = [1 - player_index]
	for pidx: int in targets:
		for i in range(_state.players[pidx].board.size()):
			var unit: Dictionary = _state.players[pidx].board[i]
			_apply_damage_to_unit(unit, amount)
			events.append({"type": "damage_unit", "target_player": pidx, "board_index": i, "amount": amount})
	_state.log_event("aoe_damage", {"amount": amount, "target": target_spec})
	return events


func _apply_heal(player_index: int, effect: Dictionary, target: Dictionary) -> Array:
	var amount: int = maxi(0, int(effect.get("amount", 0)))
	var target_spec: String = str(effect.get("target", "friendly_commander"))
	var actual := target
	if actual.is_empty():
		# default based on spec
		if target_spec == "friendly_commander":
			actual = {"type": "commander", "player_index": player_index}
		elif target_spec == "enemy_commander":
			actual = {"type": "commander", "player_index": 1 - player_index}
		else:
			return [{"type": "effect_failed", "reason": "missing_target"}]
	var ttype: String = str(actual.get("type", ""))
	if ttype == "commander":
		var pidx: int = int(actual.get("player_index", player_index))
		var p = _state.players[pidx]
		var before: int = p.hp
		p.hp = mini(p.max_hp, p.hp + amount)
		var healed: int = p.hp - before
		_state.log_event("heal_commander", {"target_player": pidx, "amount": healed})
		return [{"type": "heal_commander", "target_player": pidx, "amount": healed}]
	if ttype == "unit":
		var pidx: int = int(actual.get("player_index", player_index))
		var bidx: int = int(actual.get("board_index", -1))
		var unit: Dictionary = _board.get_unit(pidx, bidx)
		if unit.is_empty():
			return [{"type": "effect_failed", "reason": "invalid_target"}]
		var before: int = int(unit.get("health", 0))
		var max_h: int = int(unit.get("max_health", before))
		unit["health"] = mini(max_h, before + amount)
		var healed: int = int(unit["health"]) - before
		_state.log_event("heal_unit", {"target_player": pidx, "board_index": bidx, "amount": healed})
		return [{"type": "heal_unit", "target_player": pidx, "board_index": bidx, "amount": healed}]
	return [{"type": "effect_failed", "reason": "invalid_target_type"}]


func _apply_draw(player_index: int, effect: Dictionary) -> Array:
	var amount: int = maxi(0, int(effect.get("amount", 0)))
	var events: Array = []
	var deck = DeckManager.new(_state)
	for i in range(amount):
		var r: Dictionary = deck.draw_card(player_index)
		events.append({"type": "draw", "result": r})
	return events


func _apply_shield(player_index: int, effect: Dictionary, target: Dictionary) -> Array:
	var amount: int = maxi(0, int(effect.get("amount", 0)))
	var target_spec: String = str(effect.get("target", "friendly_unit"))
	var actual := target
	if actual.is_empty():
		if target_spec == "friendly_commander":
			actual = {"type": "commander", "player_index": player_index}
		else:
			return [{"type": "effect_failed", "reason": "missing_target"}]
	var ttype: String = str(actual.get("type", ""))
	if ttype == "unit":
		var pidx: int = int(actual.get("player_index", player_index))
		var bidx: int = int(actual.get("board_index", -1))
		var unit: Dictionary = _board.get_unit(pidx, bidx)
		if unit.is_empty():
			return [{"type": "effect_failed", "reason": "invalid_target"}]
		unit["shield"] = int(unit.get("shield", 0)) + amount
		_state.log_event("shield_unit", {"target_player": pidx, "board_index": bidx, "amount": amount})
		return [{"type": "shield_unit", "target_player": pidx, "board_index": bidx, "amount": amount}]
	if ttype == "commander":
		var pidx: int = int(actual.get("player_index", player_index))
		var p = _state.players[pidx]
		p.shield += amount
		_state.log_event("shield_commander", {"target_player": pidx, "amount": amount, "shield": p.shield})
		return [{"type": "shield_commander", "target_player": pidx, "amount": amount}]
	return [{"type": "effect_failed", "reason": "invalid_target_type"}]


func _apply_buff(player_index: int, effect: Dictionary, target: Dictionary) -> Array:
	var atk_bonus: int = int(effect.get("attack", 0))
	var hp_bonus: int = int(effect.get("health", 0))
	if target.is_empty():
		return [{"type": "effect_failed", "reason": "missing_target"}]
	var pidx: int = int(target.get("player_index", player_index))
	var bidx: int = int(target.get("board_index", -1))
	var unit: Dictionary = _board.get_unit(pidx, bidx)
	if unit.is_empty():
		return [{"type": "effect_failed", "reason": "invalid_target"}]
	unit["attack"] = int(unit.get("attack", 0)) + atk_bonus
	unit["health"] = int(unit.get("health", 0)) + hp_bonus
	unit["max_health"] = int(unit.get("max_health", 0)) + hp_bonus
	_state.log_event("buff_unit", {"target_player": pidx, "board_index": bidx, "attack": atk_bonus, "health": hp_bonus})
	return [{"type": "buff_unit", "target_player": pidx, "board_index": bidx, "attack": atk_bonus, "health": hp_bonus}]


func apply_damage_to_commander(player_index: int, amount: int) -> int:
	var p = _state.players[player_index]
	var remaining: int = maxi(0, amount)
	var shield: int = p.shield
	if shield > 0:
		var absorbed: int = mini(shield, remaining)
		p.shield = shield - absorbed
		remaining -= absorbed
		_state.log_event("shield_absorbed", {"player_index": player_index, "absorbed": absorbed, "shield_left": p.shield})
	if remaining > 0:
		p.hp -= remaining
		_state.log_event("damage_commander", {"target_player": player_index, "amount": remaining, "hp": p.hp})
	return remaining


func _apply_damage_to_unit(unit: Dictionary, amount: int) -> void:
	var remaining: int = maxi(0, amount)
	var shield: int = int(unit.get("shield", 0))
	if shield > 0:
		var absorbed: int = mini(shield, remaining)
		unit["shield"] = shield - absorbed
		remaining -= absorbed
	if remaining > 0:
		unit["health"] = int(unit.get("health", 0)) - remaining
