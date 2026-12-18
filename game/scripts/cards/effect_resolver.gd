class_name EffectResolver
extends RefCounted

## Resolves card effects against GameState. Pure logic.

var _state
var _board
var _engine: Variant = null


func _init(state, board) -> void:
	_state = state
	_board = board


func set_engine(engine: Variant) -> void:
	_engine = engine


func resolve_effects(player_index: int, card: Dictionary, target: Dictionary = {}, context: Dictionary = {}) -> Array:
	var events: Array = []
	for eff: Variant in card.get("effects", []):
		if typeof(eff) != TYPE_DICTIONARY:
			continue
		var e: Dictionary = eff
		var ev: Array = _resolve_one(player_index, e, target, context)
		for item: Dictionary in ev:
			events.append(item)
	return events


func _resolve_one(player_index: int, effect: Dictionary, target: Dictionary, context: Dictionary = {}) -> Array:
	var t: String = str(effect.get("type", ""))
	match t:
		"damage":
			return _apply_damage(player_index, effect, target, context)
		"aoe_damage":
			return _apply_aoe_damage(player_index, effect, context)
		"heal":
			return _apply_heal(player_index, effect, target, context)
		"draw":
			return _apply_draw(player_index, effect)
		"shield":
			return _apply_shield(player_index, effect, target, context)
		"buff":
			return _apply_buff(player_index, effect, target, context)
		"summon_token":
			return _apply_summon_token(player_index, effect, context)
		"look_top_deck":
			return _apply_look_top_deck(player_index, effect, context)
		"reveal_random_enemy_hand":
			return _apply_reveal_random_enemy_hand(player_index, effect, context)
		"temp_buff":
			return _apply_temp_buff(player_index, effect, target, context)
		"optional_fusion":
			return _apply_optional_fusion(player_index, effect, target, context)
		"buff_all_faction":
			return _apply_buff_all_faction(player_index, effect, context)
		_:
			return [{"type": "effect_ignored", "reason": "unknown_effect", "effect_type": t}]


func _apply_damage(player_index: int, effect: Dictionary, target: Dictionary, context: Dictionary = {}) -> Array:
	var amount: int = maxi(0, int(effect.get("amount", 0)))
	var actual_target := target
	var target_spec: String = str(effect.get("target", "enemy_unit_or_commander"))
	if actual_target.is_empty() and target_spec == "self":
		actual_target = _resolve_self_target(player_index, context)
	if actual_target.is_empty():
		# No default for targeted damage
		return [{"type": "effect_failed", "reason": "missing_target"}]
	var ttype: String = str(actual_target.get("type", ""))
	if ttype == "commander":
		var pidx: int = int(actual_target.get("player_index", -1))
		if pidx < 0 or pidx > 1:
			return [{"type": "effect_failed", "reason": "invalid_target"}]
		apply_damage_to_commander(pidx, amount, {"source_player": player_index, "source": "effect"})
		return [{"type": "damage_commander", "target_player": pidx, "amount": amount}]
	if ttype == "unit":
		var pidx: int = int(actual_target.get("player_index", -1))
		var bidx: int = int(actual_target.get("board_index", -1))
		var iid: int = int(actual_target.get("instance_id", -1))
		if iid > 0:
			bidx = _board.find_unit_index_by_instance(pidx, iid)
		var unit: Dictionary = _board.get_unit(pidx, bidx)
		if unit.is_empty():
			return [{"type": "effect_failed", "reason": "invalid_target"}]
		apply_damage_to_unit(pidx, int(unit.get("instance_id", -1)), amount, {"source_player": player_index, "source": "effect"})
		return [{"type": "damage_unit", "target_player": pidx, "board_index": bidx, "amount": amount, "instance_id": int(unit.get("instance_id", -1))}]
	return [{"type": "effect_failed", "reason": "invalid_target_type"}]


func _apply_aoe_damage(player_index: int, effect: Dictionary, context: Dictionary = {}) -> Array:
	var amount: int = maxi(0, int(effect.get("amount", 0)))
	var target_spec: String = str(effect.get("target", "all_enemy_units"))
	var events: Array = []
	var targets: Array = []
	if target_spec == "all_enemy_units":
		targets = [1 - player_index]
	elif target_spec == "all_units":
		targets = [0, 1]
	elif target_spec == "all_enemy_units_and_enemy_commander":
		targets = [1 - player_index]
	else:
		targets = [1 - player_index]
	for pidx: int in targets:
		# Snapshot instance IDs because damage resolution may trigger removals later.
		var ids: Array = []
		for unit: Dictionary in _state.players[pidx].board:
			ids.append(int(unit.get("instance_id", -1)))
		for iid: int in ids:
			if iid <= 0:
				continue
			apply_damage_to_unit(pidx, iid, amount, {"source_player": player_index, "source": "aoe"})
			events.append({"type": "damage_unit", "target_player": pidx, "instance_id": iid, "amount": amount})
	if target_spec == "all_enemy_units_and_enemy_commander":
		var enemy := 1 - player_index
		apply_damage_to_commander(enemy, amount, {"source_player": player_index, "source": "aoe"})
		events.append({"type": "damage_commander", "target_player": enemy, "amount": amount})
	_state.log_event("aoe_damage", {"amount": amount, "target": target_spec})
	return events


func _apply_heal(player_index: int, effect: Dictionary, target: Dictionary, context: Dictionary = {}) -> Array:
	var amount: int = maxi(0, int(effect.get("amount", 0)))
	var target_spec: String = str(effect.get("target", "friendly_commander"))
	var actual := target
	if actual.is_empty() and target_spec == "self":
		actual = _resolve_self_target(player_index, context)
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
		var iid: int = int(actual.get("instance_id", -1))
		if iid > 0:
			bidx = _board.find_unit_index_by_instance(pidx, iid)
		var unit: Dictionary = _board.get_unit(pidx, bidx)
		if unit.is_empty():
			return [{"type": "effect_failed", "reason": "invalid_target"}]
		var before: int = int(unit.get("health", 0))
		var max_h: int = int(unit.get("max_health", before))
		unit["health"] = mini(max_h, before + amount)
		var healed: int = int(unit["health"]) - before
		_state.log_event("heal_unit", {"target_player": pidx, "board_index": bidx, "amount": healed})
		return [{"type": "heal_unit", "target_player": pidx, "board_index": bidx, "amount": healed, "instance_id": int(unit.get("instance_id", -1))}]
	return [{"type": "effect_failed", "reason": "invalid_target_type"}]


func _apply_draw(player_index: int, effect: Dictionary) -> Array:
	var amount: int = maxi(0, int(effect.get("amount", 0)))
	var events: Array = []
	var deck = DeckManager.new(_state)
	for i in range(amount):
		var r: Dictionary = deck.draw_card(player_index)
		events.append({"type": "draw", "result": r})
	return events


func _apply_shield(player_index: int, effect: Dictionary, target: Dictionary, context: Dictionary = {}) -> Array:
	var amount: int = maxi(0, int(effect.get("amount", 0)))
	var target_spec: String = str(effect.get("target", "friendly_unit"))
	var actual := target
	if actual.is_empty() and target_spec == "self":
		actual = _resolve_self_target(player_index, context)
	if actual.is_empty():
		if target_spec == "friendly_commander":
			actual = {"type": "commander", "player_index": player_index}
		else:
			return [{"type": "effect_failed", "reason": "missing_target"}]
	var ttype: String = str(actual.get("type", ""))
	if ttype == "unit":
		var pidx: int = int(actual.get("player_index", player_index))
		var bidx: int = int(actual.get("board_index", -1))
		var iid: int = int(actual.get("instance_id", -1))
		if iid > 0:
			bidx = _board.find_unit_index_by_instance(pidx, iid)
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


func _apply_buff(player_index: int, effect: Dictionary, target: Dictionary, context: Dictionary = {}) -> Array:
	var atk_bonus: int = int(effect.get("attack", 0))
	var hp_bonus: int = int(effect.get("health", 0))
	var target_spec: String = str(effect.get("target", "friendly_unit"))
	var actual := target
	if actual.is_empty() and target_spec == "self":
		actual = _resolve_self_target(player_index, context)
	if actual.is_empty():
		return [{"type": "effect_failed", "reason": "missing_target"}]
	var pidx: int = int(actual.get("player_index", player_index))
	var bidx: int = int(actual.get("board_index", -1))
	var iid: int = int(actual.get("instance_id", -1))
	if iid > 0:
		bidx = _board.find_unit_index_by_instance(pidx, iid)
	var unit: Dictionary = _board.get_unit(pidx, bidx)
	if unit.is_empty():
		return [{"type": "effect_failed", "reason": "invalid_target"}]
	# Permanent stat changes (approved): hp bonus increases max and current.
	unit["perm_attack_bonus"] = int(unit.get("perm_attack_bonus", 0)) + atk_bonus
	unit["attack"] = int(unit.get("base_attack", unit.get("attack", 0))) + int(unit.get("perm_attack_bonus", 0)) + int(unit.get("temp_attack_bonus", 0))
	if hp_bonus != 0:
		unit["max_health"] = int(unit.get("max_health", 0)) + hp_bonus
		unit["health"] = int(unit.get("health", 0)) + hp_bonus
		if int(unit.get("health", 0)) > int(unit.get("max_health", 0)):
			unit["health"] = int(unit.get("max_health", 0))
	if _engine != null and _engine.has_method("recompute_auras"):
		_engine.recompute_auras()
	_state.log_event("buff_unit", {"target_player": pidx, "board_index": bidx, "attack": atk_bonus, "health": hp_bonus})
	return [{"type": "buff_unit", "target_player": pidx, "board_index": bidx, "attack": atk_bonus, "health": hp_bonus}]


func apply_damage_to_commander(player_index: int, amount: int, context: Dictionary = {}) -> int:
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


func apply_damage_to_unit(player_index: int, instance_id: int, amount: int, context: Dictionary = {}) -> int:
	var idx: int = _board.find_unit_index_by_instance(player_index, instance_id)
	if idx < 0:
		return 0
	var unit: Dictionary = _state.players[player_index].board[idx]
	var remaining: int = maxi(0, amount)
	# Fortaleza: reduce first damage instance each owner turn, before shield and HP.
	if _unit_has_fortress(unit) and int(unit.get("fortress_reduction_used_turn", -1)) != _state.turn_number:
		remaining = maxi(0, remaining - 1)
		unit["fortress_reduction_used_turn"] = _state.turn_number
		_state.log_event("fortress_reduced", {"player_index": player_index, "instance_id": instance_id, "turn": _state.turn_number})
	var shield: int = int(unit.get("shield", 0))
	if shield > 0:
		var absorbed: int = mini(shield, remaining)
		unit["shield"] = shield - absorbed
		remaining -= absorbed
		_state.log_event("shield_absorbed_unit", {"player_index": player_index, "instance_id": instance_id, "absorbed": absorbed, "shield_left": unit["shield"]})
	if remaining > 0:
		unit["health"] = int(unit.get("health", 0)) - remaining
		_state.log_event("damage_unit", {"target_player": player_index, "board_index": idx, "instance_id": instance_id, "amount": remaining, "health": unit.get("health", 0)})
	return remaining


func _apply_damage_to_unit(unit: Dictionary, amount: int) -> void:
	# Legacy fallback (should be avoided). No fortress/owner context.
	var remaining: int = maxi(0, amount)
	var shield: int = int(unit.get("shield", 0))
	if shield > 0:
		var absorbed: int = mini(shield, remaining)
		unit["shield"] = shield - absorbed
		remaining -= absorbed
	if remaining > 0:
		unit["health"] = int(unit.get("health", 0)) - remaining


func _unit_has_fortress(unit: Dictionary) -> bool:
	# Supported by keyword or by card id for safety.
	for k in unit.get("keywords", []):
		if str(k).to_upper() == "FORTRESS":
			return true
	return str(unit.get("card_id", unit.get("id", ""))) == "une_armored_guardian" or str(unit.get("name", "")) == "Guardián Blindado" or str(unit.get("name", "")) == "Guardian Blindado"


func _resolve_self_target(player_index: int, context: Dictionary) -> Dictionary:
	var iid: int = int(context.get("source_instance_id", -1))
	if iid > 0:
		var idx: int = _board.find_unit_index_by_instance(player_index, iid)
		if idx >= 0:
			return {"type": "unit", "player_index": player_index, "board_index": idx, "instance_id": iid}
	return {}


func _apply_summon_token(player_index: int, effect: Dictionary, context: Dictionary = {}) -> Array:
	var token_id := str(effect.get("token_id", ""))
	var count: int = maxi(0, int(effect.get("amount", 1)))
	var events: Array = []
	for i in range(count):
		if not _board.can_summon(player_index):
			break
		var token_def: Dictionary = _token_def(token_id)
		if token_def.is_empty():
			events.append({"type": "effect_failed", "reason": "unknown_token"})
			break
		var sr: Dictionary = _board.summon_token(player_index, token_def)
		if not sr.get("ok", false):
			break
		var unit: Dictionary = sr.get("unit", {})
		events.append({"type": "summon_token", "token_id": token_id, "instance_id": int(unit.get("instance_id", -1))})
		if _engine != null and _engine.has_method("_on_unit_entered"):
			_engine._on_unit_entered(player_index, int(unit.get("instance_id", -1)), true)
	return events


func _apply_look_top_deck(player_index: int, effect: Dictionary, context: Dictionary = {}) -> Array:
	var dm = DeckManager.new(_state)
	var top: Dictionary = dm.peek_top(player_index)
	if top.is_empty():
		return [{"type": "look_top_deck", "ok": false, "reason": "empty_deck"}]
	# Store a pending private choice for local/AI resolution.
	_state.pending_choice = {
		"type": "look_top_deck",
		"player_index": player_index,
		"card": top.duplicate(true),
		"options": ["keep_top", "move_bottom"],
	}
	if _engine != null and _engine.has_method("resolve_pending_choice_for_ai"):
		# Engine/UI decides when to auto-resolve; no-op here.
		pass
	_state.log_event("look_top_deck_pending", {"player_index": player_index})
	return [{"type": "look_top_deck_pending", "player_index": player_index}]


func _apply_reveal_random_enemy_hand(player_index: int, effect: Dictionary, context: Dictionary = {}) -> Array:
	var enemy := 1 - player_index
	var hand: Array = _state.players[enemy].hand
	if hand.is_empty():
		_state.log_event("scan_empty", {"player_index": player_index})
		return [{"type": "scan_empty"}]
	var idx: int = _state.rng.randi_range(0, hand.size() - 1)
	var card: Dictionary = hand[idx]
	# Private reveal: do NOT put card identity in public event log.
	var reveal := {"type": "reveal_random_enemy_hand", "player_index": player_index, "card": card.duplicate(true), "source_instance_id": int(context.get("source_instance_id", -1))}
	_state.pending_reveals.append(reveal)
	_state.log_event("scan_revealed_private", {"player_index": player_index})
	return [{"type": "scan_revealed_private", "player_index": player_index}]


func _apply_temp_buff(player_index: int, effect: Dictionary, target: Dictionary, context: Dictionary = {}) -> Array:
	var atk_bonus: int = int(effect.get("attack", 0))
	var condition := str(effect.get("condition", ""))
	if condition == "other_ally_une":
		var src_iid := int(context.get("source_instance_id", -1))
		if not _board.has_other_ally_of_faction(player_index, "UNE", src_iid):
			return [{"type": "temp_buff_skipped", "reason": "condition_not_met"}]
	var target_spec: String = str(effect.get("target", "self"))
	var actual := target
	if actual.is_empty() and target_spec == "self":
		actual = _resolve_self_target(player_index, context)
	if actual.is_empty():
		return [{"type": "effect_failed", "reason": "missing_target"}]
	var pidx: int = int(actual.get("player_index", player_index))
	var bidx: int = int(actual.get("board_index", -1))
	var iid: int = int(actual.get("instance_id", -1))
	if iid > 0:
		bidx = _board.find_unit_index_by_instance(pidx, iid)
	var unit: Dictionary = _board.get_unit(pidx, bidx)
	if unit.is_empty():
		return [{"type": "effect_failed", "reason": "invalid_target"}]
	unit["temp_attack_bonus"] = int(unit.get("temp_attack_bonus", 0)) + atk_bonus
	unit["attack"] = int(unit.get("base_attack", unit.get("attack", 0))) + int(unit.get("perm_attack_bonus", 0)) + int(unit.get("temp_attack_bonus", 0))
	if _engine != null and _engine.has_method("recompute_auras"):
		_engine.recompute_auras()
	_state.log_event("temp_buff_unit", {"target_player": pidx, "instance_id": int(unit.get("instance_id", -1)), "attack": atk_bonus})
	return [{"type": "temp_buff_unit", "target_player": pidx, "instance_id": int(unit.get("instance_id", -1)), "attack": atk_bonus}]


func _apply_buff_all_faction(player_index: int, effect: Dictionary, context: Dictionary = {}) -> Array:
	var faction := str(effect.get("faction", ""))
	var atk_bonus: int = int(effect.get("attack", 0))
	var hp_bonus: int = int(effect.get("health", 0))
	var include_self := bool(effect.get("include_self", true))
	var src_iid := int(context.get("source_instance_id", -1))
	for unit: Dictionary in _state.players[player_index].board:
		if str(unit.get("faction", "")) != faction:
			continue
		if not include_self and int(unit.get("instance_id", -1)) == src_iid:
			continue
		if atk_bonus != 0:
			unit["perm_attack_bonus"] = int(unit.get("perm_attack_bonus", 0)) + atk_bonus
		if hp_bonus != 0:
			unit["max_health"] = int(unit.get("max_health", 0)) + hp_bonus
			unit["health"] = int(unit.get("health", 0)) + hp_bonus
			if int(unit.get("health", 0)) > int(unit.get("max_health", 0)):
				unit["health"] = int(unit.get("max_health", 0))
	if _engine != null and _engine.has_method("recompute_auras"):
		_engine.recompute_auras()
	_state.log_event("buff_all_faction", {"player_index": player_index, "faction": faction, "attack": atk_bonus, "health": hp_bonus})
	return [{"type": "buff_all_faction", "faction": faction, "attack": atk_bonus, "health": hp_bonus}]


func _apply_optional_fusion(player_index: int, effect: Dictionary, target: Dictionary, context: Dictionary = {}) -> Array:
	var source_iid: int = int(context.get("source_instance_id", -1))
	if source_iid <= 0:
		return [{"type": "effect_failed", "reason": "missing_source"}]
	var candidates: Array = []
	for unit: Dictionary in _state.players[player_index].board:
		var iid := int(unit.get("instance_id", -1))
		if iid == source_iid:
			continue
		if unit_has_evolve(unit):
			candidates.append(iid)
	if candidates.is_empty():
		return [{"type": "fusion_skipped", "reason": "no_valid_target"}]
	# If target supplied and valid, perform. Else create pending choice.
	var target_iid := int(target.get("instance_id", -1))
	if target_iid > 0 and candidates.has(target_iid):
		if _engine != null and _engine.has_method("perform_fusion"):
			return [_engine.perform_fusion(player_index, source_iid, target_iid, bool(effect.get("grant_extra_attack", false)))]
	_state.pending_choice = {
		"type": "optional_fusion",
		"player_index": player_index,
		"source_instance_id": source_iid,
		"candidates": candidates.duplicate(),
		"grant_extra_attack": bool(effect.get("grant_extra_attack", false)),
	}
	_state.log_event("fusion_choice_pending", {"player_index": player_index, "source_instance_id": source_iid})
	return [{"type": "fusion_choice_pending", "player_index": player_index, "source_instance_id": source_iid}]


func unit_has_evolve(unit: Dictionary) -> bool:
	for k in unit.get("keywords", []):
		if str(k).to_upper() == "EVOLVE" or str(k).to_upper() == "EVOLUCIONAR":
			return true
	var cid := str(unit.get("card_id", unit.get("id", "")))
	return cid in ["nexus_synthetic_unit", "nexus_prime"]


func _token_def(token_id: String) -> Dictionary:
	match token_id:
		"nexus_combat_drone_token":
			return {
				"id": "nexus_combat_drone_token",
				"name": "Drone de Combate",
				"faction": "NEXUS",
				"type": "unit",
				"rarity": "common",
				"cost": 0,
				"attack": 2,
				"health": 1,
				"effects": [],
				"keywords": ["TOKEN"],
				"text": "Token.",
				"is_token": true,
			}
		"xenos_parasitic_larva_token":
			# Independent token identity: no card effects and no ON_DEATH ability.
			# Only the original card in core_set.json may spawn this token.
			return {
				"id": "xenos_parasitic_larva_token",
				"name": "Larva Parasitaria",
				"faction": "XENOS",
				"type": "unit",
				"rarity": "common",
				"cost": 0,
				"attack": 1,
				"health": 1,
				"effects": [],
				"keywords": ["TOKEN"],
				"abilities": [],
				"text": "Token.",
				"is_token": true,
			}
		_:
			return {}
