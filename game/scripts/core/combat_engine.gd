class_name CombatEngine
extends RefCounted

## Core combat engine. Validates and applies actions. No UI dependencies.

var state
var validator
var board
var deck
var effects

var _trigger_depth: int = 0
const MAX_TRIGGER_DEPTH: int = 8


func _init(game_state = null) -> void:
	state = game_state if game_state != null else GameState.new()
	board = BoardManager.new(state)
	deck = DeckManager.new(state)
	validator = ActionValidator.new(state)
	effects = EffectResolver.new(state, board)
	effects.set_engine(self)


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
	if not state.pending_choice.is_empty():
		return _err("pending_choice")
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
		var summoned_iid: int = int(summoned.get("instance_id", -1))
		recompute_auras()
		# ON_PLAY: resolve card effect list (existing behavior) and then ability triggers.
		var ctx := {"source_instance_id": summoned_iid, "source_card_id": str(card.get("id", "")), "trigger": "ON_PLAY"}
		var evs: Array = effects.resolve_effects(player_index, card, target, ctx)
		for e: Dictionary in evs:
			result_events.append(e)
		_apply_on_play_abilities(player_index, summoned_iid, target)
		_cleanup_dead_and_process()
		_check_win()
		state.log_event("card_played", {"player_index": player_index, "card_id": card.get("id", ""), "card_type": card_type})
		return _ok({"events": result_events, "unit": summoned, "pending_choice": state.pending_choice.duplicate(true), "pending_reveals": state.pending_reveals.duplicate(true)})
	elif card_type == "technology":
		var ctx2 := {"source_card_id": str(card.get("id", "")), "trigger": "ON_PLAY"}
		var evs2: Array = effects.resolve_effects(player_index, card, target, ctx2)
		for e: Dictionary in evs2:
			result_events.append(e)
		p.graveyard.append(card)
		_cleanup_dead_and_process()
		_check_win()
		state.log_event("card_played", {"player_index": player_index, "card_id": card.get("id", ""), "card_type": card_type})
		return _ok({"events": result_events, "pending_choice": state.pending_choice.duplicate(true), "pending_reveals": state.pending_reveals.duplicate(true)})

	return _err("unknown_card_type")


func attack(player_index: int, attacker_board_index: int, target: Dictionary) -> Dictionary:
	if not state.pending_choice.is_empty():
		return _err("pending_choice")
	var v: Dictionary = validator.can_attack(player_index, attacker_board_index, target)
	if not v.get("ok", false):
		return v
	var p = state.players[player_index]
	var attacker: Dictionary = p.board[attacker_board_index]
	var attacker_iid: int = int(attacker.get("instance_id", -1))
	var atk_value: int = _unit_attack(attacker)
	var ttype: String = str(target.get("type", ""))

	var result: Dictionary = {"events": []}
	if ttype == "commander":
		var target_player: int = int(target.get("player_index", 1 - player_index))
		# Consume attack on validation success (before effects/triggers) so repeats are impossible.
		_mark_unit_attacked(player_index, attacker_iid)
		effects.apply_damage_to_commander(target_player, atk_value, {"source": "combat", "source_player": player_index, "source_instance_id": attacker_iid})
		result["events"].append({"type": "attack_commander", "attacker_instance": attacker_iid, "target_player": target_player, "damage": atk_value})
		var dead_after_face := _collect_dead_snapshot()
		_cleanup_dead_and_process(dead_after_face)
		_apply_post_combat_survival_triggers(player_index, attacker_iid, -1, -1, 0, false)
		_check_win()
		return _ok(result)
	elif ttype == "unit":
		var target_player: int = int(target.get("player_index", 1 - player_index))
		var target_index: int = int(target.get("board_index", -1))
		var defender: Dictionary = board.get_unit(target_player, target_index)
		if defender.is_empty():
			return _err("invalid_target")
		var defender_iid: int = int(defender.get("instance_id", -1))
		var defender_atk: int = _unit_attack(defender)
		# Simultaneous damage through unified pipeline.
		effects.apply_damage_to_unit(player_index, attacker_iid, defender_atk, {"source": "combat", "source_player": target_player, "source_instance_id": defender_iid})
		effects.apply_damage_to_unit(target_player, defender_iid, atk_value, {"source": "combat", "source_player": player_index, "source_instance_id": attacker_iid})
		state.log_event("attack_unit", {
			"attacker_player": player_index,
			"attacker_instance": attacker_iid,
			"target_player": target_player,
			"target_instance": defender_iid,
			"damage_to_target": atk_value,
			"damage_to_attacker": defender_atk,
		})
		result["events"].append({"type": "attack_unit", "damage_to_target": atk_value, "damage_to_attacker": defender_atk})

		# Consume attack on validation success (before post-combat triggers move/remove unit).
		_mark_unit_attacked(player_index, attacker_iid)

		var dead_before_cleanup := _collect_dead_snapshot()
		var attacker_dead := _snapshot_has_instance(dead_before_cleanup, player_index, attacker_iid)
		var defender_dead := _snapshot_has_instance(dead_before_cleanup, target_player, defender_iid)

		_cleanup_dead_and_process(dead_before_cleanup)

		# Post-combat survival triggers (Depredador/FrenesÃ­/Adaptation/Transporte)
		_apply_post_combat_survival_triggers(player_index, attacker_iid, target_player, defender_iid, atk_value, defender_dead)
		# Defender adaptation if defender survived (was defending in combat)
		if not defender_dead and board.get_unit_by_instance(target_player, defender_iid).is_empty() == false:
			_apply_adaptation_if_eligible(target_player, defender_iid)

		_check_win()
		return _ok(result)
	else:
		return _err("invalid_target_type")


func end_turn(player_index: int) -> Dictionary:
	if not state.pending_choice.is_empty():
		return _err("pending_choice")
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


func _mark_unit_attacked(player_index: int, instance_id: int) -> void:
	var unit: Dictionary = board.get_unit_by_instance(player_index, instance_id)
	if unit.is_empty():
		return
	unit["attacks_this_turn"] = int(unit.get("attacks_this_turn", 0)) + 1
	unit["can_attack"] = false
	unit["attacked_this_turn"] = true


func _begin_turn(player_index: int, is_first_turn: bool) -> void:
	if state.is_ended():
		return
	var p = state.players[player_index]
	p.add_energy_cap(1, int(state.config.get("max_energy", GameState.MAX_ENERGY)))
	p.refill_energy()
	board.reset_attacks_for_turn(player_index)
	# Reset per-turn flags/counters.
	for unit: Dictionary in p.board:
		unit["fortress_reduction_used_turn"] = -1
		unit["attacked_this_turn"] = false
	recompute_auras()
	if not is_first_turn:
		deck.draw_card(player_index)
	else:
		# First player draws no extra card beyond starting hand (common CCG rule) to reduce advantage.
		# Starting hand already drawn in setup.
		pass
	state.phase = "main"
	state.log_event("turn_started", {"player_index": player_index, "turn": state.turn_number, "max_energy": p.max_energy, "energy": p.energy})
	_apply_turn_start_triggers(player_index)
	_cleanup_dead_and_process()
	_check_win()


func _apply_damage_to_unit(unit: Dictionary, amount: int) -> void:
	# Legacy shim; prefer effects.apply_damage_to_unit with context.
	var remaining: int = maxi(0, amount)
	var shield: int = int(unit.get("shield", 0))
	if shield > 0:
		var absorbed: int = mini(shield, remaining)
		unit["shield"] = shield - absorbed
		remaining -= absorbed
	if remaining > 0:
		unit["health"] = int(unit.get("health", 0)) - remaining


func _unit_attack(unit: Dictionary) -> int:
	# Effective attack = base + perm + temp + aura. Recompute auras keeps unit.attack in sync, but be safe.
	var base := int(unit.get("base_attack", unit.get("attack", 0)))
	var perm := int(unit.get("perm_attack_bonus", 0))
	var temp := int(unit.get("temp_attack_bonus", 0))
	var aura := int(unit.get("aura_attack_bonus", 0))
	return maxi(0, base + perm + temp + aura)


func recompute_auras() -> void:
	# Dynamic auras: reset aura bonus then apply from sources currently on board.
	for pidx in range(state.players.size()):
		for unit: Dictionary in state.players[pidx].board:
			unit["aura_attack_bonus"] = 0
	# Apply sources
	for pidx in range(state.players.size()):
		for source: Dictionary in state.players[pidx].board:
			var src_id := str(source.get("card_id", source.get("id", "")))
			var src_faction := str(source.get("faction", ""))
			var src_iid := int(source.get("instance_id", -1))
			# Leadership: UNE Tactical Officer gives +1 ATQ to other UNE allies.
			if src_id == "une_tactical_officer":
				for unit: Dictionary in state.players[pidx].board:
					if int(unit.get("instance_id", -1)) == src_iid:
						continue
					if str(unit.get("faction", "")) == "UNE":
						unit["aura_attack_bonus"] = int(unit.get("aura_attack_bonus", 0)) + 1
			# Swarm Alpha: +1 ATQ to other XENOS allies.
			if src_id == "xenos_swarm_alpha":
				for unit: Dictionary in state.players[pidx].board:
					if int(unit.get("instance_id", -1)) == src_iid:
						continue
					if str(unit.get("faction", "")) == "XENOS":
						unit["aura_attack_bonus"] = int(unit.get("aura_attack_bonus", 0)) + 1
			# Instinct: each Swarm Hatchling gets +1 ATK per other ally swarm hatchling.
			if src_id == "xenos_swarm_hatchling":
				var others: int = board.count_allies_by_card_id(pidx, "xenos_swarm_hatchling", src_iid)
				if others > 0:
					source["aura_attack_bonus"] = int(source.get("aura_attack_bonus", 0)) + others
	# Finalize effective attack
	for pidx in range(state.players.size()):
		for unit: Dictionary in state.players[pidx].board:
			var base := int(unit.get("base_attack", unit.get("attack", 0)))
			var perm := int(unit.get("perm_attack_bonus", 0))
			var temp := int(unit.get("temp_attack_bonus", 0))
			var aura := int(unit.get("aura_attack_bonus", 0))
			unit["attack"] = maxi(0, base + perm + temp + aura)


func _collect_dead_snapshot() -> Array:
	return board.collect_dead()


func _snapshot_has_instance(snapshot: Array, player_index: int, instance_id: int) -> bool:
	for item in snapshot:
		var d: Dictionary = item
		if int(d.get("player_index", -1)) != player_index:
			continue
		var u: Dictionary = d.get("unit", {})
		if int(u.get("instance_id", -1)) == instance_id:
			return true
	return false


func _cleanup_dead_and_process(prefetched: Array = []) -> void:
	# Remove dead units and fire ON_DEATH triggers in a controlled loop.
	var guard := 0
	while guard < 20:
		guard += 1
		var dead: Array = prefetched if guard == 1 and not prefetched.is_empty() else board.collect_dead()
		if dead.is_empty():
			break
		prefetched = []
		# Snapshot board occupancy before removals: a unit that died on a full
		# board must not create room for its own death token.
		var board_was_full: Dictionary = {}
		for item in dead:
			var dead_entry: Dictionary = item
			var owner: int = int(dead_entry.get("player_index", -1))
			if not board_was_full.has(owner):
				board_was_full[owner] = not board.can_summon(owner)
		# Remove first, then fire triggers (snapshot has data).
		for item in dead:
			var d: Dictionary = item
			var pidx := int(d.get("player_index", -1))
			var unit: Dictionary = d.get("unit", {})
			var iid := int(unit.get("instance_id", -1))
			if board.get_unit_by_instance(pidx, iid).is_empty():
				continue
			board.remove_unit_instance(pidx, iid, true)
		# Triggers after removal.
		for item in dead:
			var d: Dictionary = item
			var pidx := int(d.get("player_index", -1))
			var unit: Dictionary = d.get("unit", {})
			_handle_on_death(pidx, unit, bool(board_was_full.get(pidx, false)))
		recompute_auras()
		# Loop again in case triggers caused deaths (should be rare/controlled).


func _handle_on_death(player_index: int, dead_unit: Dictionary, board_was_full: bool = false) -> void:
	var abilities: Array = dead_unit.get("abilities", [])
	# ON_DEATH is data-driven only. The original card declares it in its JSON
	# definition; tokens have their own definition with no abilities, so the
	# same effect can never run twice or reproduce a token indefinitely.
	for ab in abilities:
		if typeof(ab) != TYPE_DICTIONARY:
			continue
		var a: Dictionary = ab
		if str(a.get("trigger", "")) != "ON_DEATH":
			continue
		var t := str(a.get("type", ""))
		if t == "summon_token":
			# Larva reproduction only applies when the board had room at death.
			# Other ON_DEATH effects are unaffected.
			if board_was_full and str(a.get("token_id", "")) == "xenos_parasitic_larva_token":
				continue
			_try_summon_token_safe(player_index, str(a.get("token_id", "")), int(a.get("amount", 1)))


func _try_summon_token_safe(player_index: int, token_id: String, amount: int) -> void:
	for i in range(maxi(0, amount)):
		if not board.can_summon(player_index):
			return
		var token_def: Dictionary = effects._token_def(token_id)
		if token_def.is_empty():
			return
		var sr: Dictionary = board.summon_token(player_index, token_def)
		if not sr.get("ok", false):
			return
		var unit: Dictionary = sr.get("unit", {})
		_on_unit_entered(player_index, int(unit.get("instance_id", -1)), true)
		# Avoid recursion loops by not processing ON_DEATH of summoned tokens except their own data; no further loop here.


func _on_unit_entered(player_index: int, instance_id: int, is_token: bool = false) -> void:
	recompute_auras()
	# ON_PLAY/enter triggers are handled when card is played (not for tokens except explicit design).
	# Tokens enter without on-play card resolution.


func _apply_on_play_abilities(player_index: int, instance_id: int, selected_target: Dictionary = {}) -> void:
	var unit: Dictionary = board.get_unit_by_instance(player_index, instance_id)
	if unit.is_empty():
		return
	var card_id := str(unit.get("card_id", unit.get("id", "")))
	# JSON effects are resolved in play_card(). Keep hook for engine-only cards.
	match card_id:
		"une_infiltration_commando", "une_armored_guardian", "xenos_swarm_hatchling", "xenos_swarm_alpha", "nexus_intelligence_core", "nexus_autonomous_sentinel":
			pass
		_:
			pass
	recompute_auras()


func _execute_ability(player_index: int, source_instance_id: int, ability: Dictionary, selected_target: Dictionary) -> void:
	var t := str(ability.get("type", ""))
	var ctx := {"source_instance_id": source_instance_id}
	match t:
		"damage", "aoe_damage", "heal", "draw", "shield", "buff", "summon_token", "look_top_deck", "reveal_random_enemy_hand", "temp_buff", "optional_fusion":
			effects._resolve_one(player_index, ability, selected_target, ctx)
		_:
			pass


func _apply_global_faction_buff(player_index: int, faction: String, atk_bonus: int, hp_bonus: int, include_self: bool) -> void:
	# Applies to units present at resolution time (including source by default for the two approved cards).
	for unit: Dictionary in state.players[player_index].board:
		if str(unit.get("faction", "")) != faction:
			continue
		if atk_bonus != 0:
			unit["perm_attack_bonus"] = int(unit.get("perm_attack_bonus", 0)) + atk_bonus
		if hp_bonus != 0:
			unit["max_health"] = int(unit.get("max_health", 0)) + hp_bonus
			unit["health"] = int(unit.get("health", 0)) + hp_bonus
			if int(unit.get("health", 0)) > int(unit.get("max_health", 0)):
				unit["health"] = int(unit.get("max_health", 0))
	recompute_auras()


func _apply_turn_start_triggers(player_index: int) -> void:
	# Iterate over snapshot of IDs to avoid mutation issues.
	var ids: Array = []
	for unit: Dictionary in state.players[player_index].board:
		ids.append(int(unit.get("instance_id", -1)))
	for iid: int in ids:
		var unit: Dictionary = board.get_unit_by_instance(player_index, iid)
		if unit.is_empty():
			continue
		var card_id := str(unit.get("card_id", unit.get("id", "")))
		if card_id == "xenos_armored_beast":
			# Recover 1 if damaged.
			var hp := int(unit.get("health", 0))
			var max_hp := int(unit.get("max_health", hp))
			if hp < max_hp:
				unit["health"] = mini(max_hp, hp + 1)
				state.log_event("heal_unit", {"target_player": player_index, "instance_id": iid, "amount": 1, "reason": "regeneration"})
		if card_id == "nexus_intelligence_core":
			if board.count_allies_by_faction(player_index, "NEXUS", iid) > 0:
				unit["perm_attack_bonus"] = int(unit.get("perm_attack_bonus", 0)) + 1
				recompute_auras()
				state.log_event("buff_unit", {"target_player": player_index, "instance_id": iid, "attack": 1, "health": 0, "reason": "processing"})
	recompute_auras()


func _apply_post_combat_survival_triggers(attacker_player: int, attacker_iid: int, defender_player: int, defender_iid: int, damage_to_defender: int, defender_died: bool) -> void:
	var attacker: Dictionary = board.get_unit_by_instance(attacker_player, attacker_iid)
	if attacker.is_empty():
		return
	var attacker_id := str(attacker.get("card_id", attacker.get("id", "")))
	# Adaptation: participated and survived (attacking).
	_apply_adaptation_if_eligible(attacker_player, attacker_iid)
	# Depredador / FrenesÃ­ require killing an enemy unit in combat.
	if defender_player >= 0 and defender_died:
		if attacker_id == "xenos_hunter" or attacker_id == "xenos_ravager": # support old name if needed
			# Heal 2 (Depredador for Cazador Xenos)
			if attacker_id == "xenos_hunter":
				var before := int(attacker.get("health", 0))
				var max_hp := int(attacker.get("max_health", before))
				attacker["health"] = mini(max_hp, before + 2)
				state.log_event("heal_unit", {"target_player": attacker_player, "instance_id": attacker_iid, "amount": mini(2, max_hp - before), "reason": "predator"})
		if attacker_id == "xenos_devastator":
			attacker["perm_attack_bonus"] = int(attacker.get("perm_attack_bonus", 0)) + 1
			recompute_auras()
			state.log_event("buff_unit", {"target_player": attacker_player, "instance_id": attacker_iid, "attack": 1, "health": 0, "reason": "frenzy"})
	# Transporte (Comando de InfiltraciÃ³n) - exact approved behavior.
	if attacker_id == "une_infiltration_commando":
		_apply_transport(attacker_player, attacker_iid)
	recompute_auras()


func _apply_adaptation_if_eligible(player_index: int, instance_id: int) -> void:
	var unit: Dictionary = board.get_unit_by_instance(player_index, instance_id)
	if unit.is_empty():
		return
	if str(unit.get("card_id", unit.get("id", ""))) != "nexus_autonomous_sentinel":
		return
	if bool(unit.get("adaptation_used", false)):
		return
	# Must have participated in combat and survived. Callers ensure this.
	unit["adaptation_used"] = true
	unit["perm_attack_bonus"] = int(unit.get("perm_attack_bonus", 0)) + 1
	recompute_auras()
	state.log_event("buff_unit", {"target_player": player_index, "instance_id": instance_id, "attack": 1, "health": 0, "reason": "adaptation"})


func _apply_transport(player_index: int, instance_id: int) -> void:
	var unit: Dictionary = board.get_unit_by_instance(player_index, instance_id)
	if unit.is_empty():
		return
	# Survived combat: return to owner's deck, shuffle, summon random unit from hand for free.
	var removed: Dictionary = board.remove_unit_instance(player_index, instance_id, false)
	if removed.is_empty():
		return
	var card := _unit_to_card_dict(removed.get("unit", {}))
	deck.add_to_bottom(player_index, card)
	deck.shuffle_deck(player_index)
	state.log_event("transport_returned", {"player_index": player_index, "instance_id": instance_id})
	# Summon random unit from hand if any and board has space.
	var hand: Array = state.players[player_index].hand
	var unit_indices: Array = []
	for i in range(hand.size()):
		if str((hand[i] as Dictionary).get("type", "")) == "unit":
			unit_indices.append(i)
	if unit_indices.is_empty():
		return
	if not board.can_summon(player_index):
		return
	var pick_pos: int = state.rng.randi_range(0, unit_indices.size() - 1)
	var hand_index: int = int(unit_indices[pick_pos])
	var summoned_card: Dictionary = state.players[player_index].hand[hand_index]
	state.players[player_index].hand.remove_at(hand_index)
	var sr: Dictionary = board.summon_unit(player_index, summoned_card)
	if not sr.get("ok", false):
		# rollback card to hand if summon fails unexpectedly
		state.players[player_index].hand.append(summoned_card)
		return
	var summoned: Dictionary = sr.get("unit", {})
	# Summoned unit cannot attack this turn (summon_unit already sets can_attack false).
	# Treat as entering play: resolve card JSON effects (ON_PLAY) using engine context.
	recompute_auras()
	var summoned_iid := int(summoned.get("instance_id", -1))
	var evs: Array = effects.resolve_effects(player_index, summoned_card, {}, {"source_instance_id": summoned_iid, "source_card_id": str(summoned_card.get("id", "")), "trigger": "ON_PLAY"})
	_apply_on_play_abilities(player_index, summoned_iid, {})
	_cleanup_dead_and_process()
	state.log_event("transport_summoned", {"player_index": player_index, "card_id": str(summoned.get("card_id", "")), "events": evs.size()})


func _unit_to_card_dict(unit: Dictionary) -> Dictionary:
	return {
		"id": str(unit.get("card_id", unit.get("id", ""))),
		"name": str(unit.get("name", "")),
		"faction": str(unit.get("faction", "")),
		"type": "unit",
		"rarity": str(unit.get("rarity", "common")),
		"cost": int(unit.get("cost", 0)),
		"attack": int(unit.get("base_attack", unit.get("attack", 0))),
		"health": int(unit.get("max_health", unit.get("health", 1))),
		"effects": (unit.get("effects", []) as Array).duplicate(true),
		"keywords": (unit.get("keywords", []) as Array).duplicate(true),
		"abilities": (unit.get("abilities", []) as Array).duplicate(true),
		"text": str(unit.get("text", "")),
	}


func perform_fusion(player_index: int, source_instance_id: int, target_instance_id: int, grant_extra_attack: bool = false) -> Dictionary:
	var src: Dictionary = board.get_unit_by_instance(player_index, source_instance_id)
	var tgt: Dictionary = board.get_unit_by_instance(player_index, target_instance_id)
	if src.is_empty() or tgt.is_empty():
		return {"type": "fusion_failed", "reason": "invalid_target"}
	if source_instance_id == target_instance_id:
		return {"type": "fusion_failed", "reason": "same_unit"}
	# Re-validate the candidate at resolution time: it may have left the board
	# or no longer satisfy EVOLUCIONAR since the choice was created.
	if not effects.unit_has_evolve(tgt):
		return {"type": "fusion_failed", "reason": "invalid_target"}
	# Absorb stats (approved formulas)
	var src_atk := _unit_attack(src)
	var tgt_atk := _unit_attack(tgt)
	var src_hp := int(src.get("health", 0))
	var src_max := int(src.get("max_health", src_hp))
	var tgt_hp := int(tgt.get("health", 0))
	var tgt_max := int(tgt.get("max_health", tgt_hp))
	var new_max: int = src_max + tgt_max
	var new_hp: int = mini(new_max, src_hp + tgt_hp)
	var new_atk: int = src_atk + tgt_atk + (2 if grant_extra_attack else 0)
	# Apply to source as permanent base-ish stats while keeping temp/aura separation simple.
	src["base_attack"] = new_atk
	src["perm_attack_bonus"] = 0
	src["temp_attack_bonus"] = 0
	src["aura_attack_bonus"] = 0
	src["attack"] = new_atk
	src["max_health"] = new_max
	src["health"] = new_hp
	# Remove absorbed without ON_DEATH.
	board.remove_unit_instance(player_index, target_instance_id, false)
	recompute_auras()
	state.log_event("fusion_completed", {"player_index": player_index, "source_instance_id": source_instance_id, "absorbed_instance_id": target_instance_id})
	return {"type": "fusion_completed", "source_instance_id": source_instance_id, "absorbed_instance_id": target_instance_id}


func resolve_pending_choice(choice: Dictionary) -> Dictionary:
	var t := str(state.pending_choice.get("type", ""))
	if t == "":
		return _err("no_pending_choice")
	if t == "look_top_deck":
		var pidx := int(state.pending_choice.get("player_index", -1))
		var opt := str(choice.get("option", "keep_top"))
		if opt == "move_bottom":
			deck.move_top_to_bottom(pidx)
		state.pending_choice = {}
		return _ok({"resolved": "look_top_deck", "option": opt})
	if t == "optional_fusion":
		var pidx := int(state.pending_choice.get("player_index", -1))
		var src := int(state.pending_choice.get("source_instance_id", -1))
		var grant_extra := bool(state.pending_choice.get("grant_extra_attack", false))
		var target_iid := int(choice.get("target_instance_id", -1))
		var candidates: Array = state.pending_choice.get("candidates", [])
		if bool(choice.get("skip", false)) or target_iid <= 0:
			state.pending_choice = {}
			return _ok({"resolved": "optional_fusion", "skipped": true})
		if not candidates.has(target_iid):
			return _err("invalid_choice")
		var res := perform_fusion(pidx, src, target_iid, grant_extra)
		state.pending_choice = {}
		if str(res.get("type", "")) == "fusion_failed":
			return _err(str(res.get("reason", "invalid_choice")))
		_cleanup_dead_and_process()
		_check_win()
		return _ok({"resolved": "optional_fusion", "result": res})
	return _err("unknown_choice")


func consume_pending_reveals_for_player(player_index: int) -> Array:
	var out: Array = []
	var keep: Array = []
	for r in state.pending_reveals:
		if typeof(r) == TYPE_DICTIONARY and int((r as Dictionary).get("player_index", -1)) == player_index:
			out.append((r as Dictionary).duplicate(true))
		else:
			keep.append(r)
	state.pending_reveals = keep
	return out


func resolve_pending_choice_for_ai() -> Dictionary:
	var t := str(state.pending_choice.get("type", ""))
	if t == "":
		return {"ok": true, "skipped": true}
	if t == "look_top_deck":
		# Deterministic/simple: keep on top.
		return resolve_pending_choice({"option": "keep_top"})
	if t == "optional_fusion":
		var candidates: Array = state.pending_choice.get("candidates", [])
		if candidates.is_empty():
			return resolve_pending_choice({"skip": true})
		# Deterministic: fuse first valid candidate.
		return resolve_pending_choice({"target_instance_id": int(candidates[0])})
	return _err("unknown_choice")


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
	if not state.pending_choice.is_empty():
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
