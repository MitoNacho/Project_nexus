class_name AIController
extends RefCounted

## Simple AI controller. Uses CombatEngine/ActionValidator only.

func choose_action(engine, player_index: int, difficulty: String = "normal") -> Dictionary:
	var state = engine.state
	if state.is_ended() or state.current_player_index != player_index:
		return {"type": "end_turn"}
	# Resolve pending engine choices deterministically (look_top_deck/fusion) so AI never blocks.
	if not state.pending_choice.is_empty():
		var pc: Dictionary = state.pending_choice
		if int(pc.get("player_index", -1)) == player_index:
			var t := str(pc.get("type", ""))
			if t == "look_top_deck":
				return {"type": "resolve_choice", "option": "keep_top"}
			if t == "optional_fusion":
				var cands: Array = pc.get("candidates", [])
				if cands.is_empty():
					return {"type": "resolve_choice", "skip": true}
				return {"type": "resolve_choice", "target_instance_id": int(cands[0])}
	var actions: Array = engine.get_legal_actions(player_index)
	if actions.is_empty():
		return {"type": "end_turn"}

	# Prefer playing cards first.
	var play_actions: Array = []
	var attack_actions: Array = []
	for a in actions:
		var d: Dictionary = a
		match str(d.get("type", "")):
			"play_card":
				play_actions.append(d)
			"attack":
				attack_actions.append(d)

	# Difficulty behaviors
	if difficulty == "easy":
		return _choose_easy(engine, player_index, play_actions, attack_actions)
	elif difficulty == "hard":
		return _choose_hard(engine, player_index, play_actions, attack_actions)
	return _choose_normal(engine, player_index, play_actions, attack_actions)


func _choose_easy(engine, player_index: int, plays: Array, attacks: Array) -> Dictionary:
	# Play first affordable card, attack face randomly-ish deterministically.
	if plays.size() > 0:
		var a: Dictionary = plays[0]
		return _attach_target_if_needed(engine, player_index, a)
	# 50% chance to skip attack (deterministic by rng)
	if attacks.size() > 0:
		var roll: int = engine.state.rng.randi_range(0, 99)
		if roll < 30:
			return {"type": "end_turn"}
		# prefer commander
		for at in attacks:
			var ad: Dictionary = at
			if str((ad.get("target", {}) as Dictionary).get("type", "")) == "commander":
				return ad
		return attacks[0]
	return {"type": "end_turn"}


func _choose_normal(engine, player_index: int, plays: Array, attacks: Array) -> Dictionary:
	# Play highest cost affordable card first (simple tempo)
	if plays.size() > 0:
		var best: Dictionary = plays[0]
		var best_cost := -1
		for a in plays:
			var d: Dictionary = a
			var idx := int(d.get("hand_index", -1))
			var cost := 0
			if idx >= 0 and idx < engine.state.players[player_index].hand.size():
				cost = int((engine.state.players[player_index].hand[idx] as Dictionary).get("cost", 0))
			if cost > best_cost:
				best_cost = cost
				best = d
		return _attach_target_if_needed(engine, player_index, best)
	# Attack: kill enemy units if possible, else face
	if attacks.size() > 0:
		var kill: Dictionary = {}
		var face: Dictionary = {}
		for a in attacks:
			var d: Dictionary = a
			var target: Dictionary = d.get("target", {})
			if str(target.get("type", "")) == "commander":
				face = d
			elif str(target.get("type", "")) == "unit":
				var atk_idx := int(d.get("attacker_board_index", -1))
				var def_idx := int(target.get("board_index", -1))
				var attacker: Dictionary = engine.state.players[player_index].board[atk_idx]
				var defender: Dictionary = engine.state.players[1 - player_index].board[def_idx]
				var atk := int(attacker.get("attack", 0))
				var def_hp := int(defender.get("health", 0))
				var def_atk := int(defender.get("attack", 0))
				var atk_hp := int(attacker.get("health", 0))
				if atk >= def_hp and (def_atk < atk_hp or atk > def_atk):
					kill = d
					break
		if not kill.is_empty():
			return kill
		if not face.is_empty():
			return face
		return attacks[0]
	return {"type": "end_turn"}


func _choose_hard(engine, player_index: int, plays: Array, attacks: Array) -> Dictionary:
	# Play: prefer buffs/heals when useful, then highest cost.
	if plays.size() > 0:
		var best: Dictionary = {}
		var best_score := -9999
		for a in plays:
			var d: Dictionary = a
			var idx := int(d.get("hand_index", -1))
			if idx < 0 or idx >= engine.state.players[player_index].hand.size():
				continue
			var card: Dictionary = engine.state.players[player_index].hand[idx]
			var score := int(card.get("cost", 0)) * 10
			var ctype := str(card.get("type", ""))
			if ctype == "unit":
				score += int(card.get("attack", 0)) + int(card.get("health", 0))
			for eff in card.get("effects", []):
				var et := str((eff as Dictionary).get("type", ""))
				if et == "draw":
					score += 8
				elif et == "aoe_damage":
					var enemies: int = engine.state.players[1 - player_index].board.size()
					score += enemies * 3
				elif et == "heal":
					var hp: int = engine.state.players[player_index].hp
					if hp < 20:
						score += 6
				elif et == "damage":
					score += 4
				elif et == "buff":
					if engine.state.players[player_index].board.size() > 0:
						score += 5
				elif et == "shield":
					score += 3
			if score > best_score:
				best_score = score
				best = d
		if best.is_empty():
			best = plays[0]
		return _attach_target_if_needed(engine, player_index, best)

	# Attacks: lethal face first
	var face: Dictionary = {}
	var best_attack: Dictionary = {}
	var best_attack_score := -9999
	for a in attacks:
		var d: Dictionary = a
		var target: Dictionary = d.get("target", {})
		var atk_idx := int(d.get("attacker_board_index", -1))
		if atk_idx < 0 or atk_idx >= engine.state.players[player_index].board.size():
			continue
		var attacker: Dictionary = engine.state.players[player_index].board[atk_idx]
		var atk := int(attacker.get("attack", 0))
		if str(target.get("type", "")) == "commander":
			face = d
			var enemy_hp: int = engine.state.players[1 - player_index].hp
			if atk >= enemy_hp:
				return d
			continue
		# unit target
		var def_idx := int(target.get("board_index", -1))
		if def_idx < 0 or def_idx >= engine.state.players[1 - player_index].board.size():
			continue
		var defender: Dictionary = engine.state.players[1 - player_index].board[def_idx]
		var def_hp := int(defender.get("health", 0))
		var def_atk := int(defender.get("attack", 0))
		var atk_hp := int(attacker.get("health", 0))
		var score := 0
		if atk >= def_hp:
			score += 5
			if def_atk < atk_hp:
				score += 3
			elif def_atk >= atk_hp:
				score -= 1
		else:
			score -= 2
		# prefer attacking big threats
		score += int(defender.get("attack", 0))
		if score > best_attack_score:
			best_attack_score = score
			best_attack = d
	# if no good trade, go face when safe
	if best_attack_score >= 3 and not best_attack.is_empty():
		return best_attack
	if not face.is_empty():
		return face
	if not best_attack.is_empty():
		return best_attack
	return {"type": "end_turn"}


func _attach_target_if_needed(engine, player_index: int, action: Dictionary) -> Dictionary:
	var result := action.duplicate(true)
	if str(result.get("type", "")) != "play_card":
		return result
	if result.has("target"):
		return result
	if not bool(result.get("requires_target", false)):
		# maybe still needs target? check card
		pass
	var idx := int(result.get("hand_index", -1))
	if idx < 0 or idx >= engine.state.players[player_index].hand.size():
		return result
	var card: Dictionary = engine.state.players[player_index].hand[idx]
	var target := _pick_target(engine, player_index, card)
	if not target.is_empty():
		result["target"] = target
	return result


func _pick_target(engine, player_index: int, card: Dictionary) -> Dictionary:
	for eff in card.get("effects", []):
		var ts := str((eff as Dictionary).get("target", ""))
		match ts:
			"enemy_commander":
				return {"type":"commander","player_index":1-player_index}
			"friendly_commander":
				return {"type":"commander","player_index":player_index}
			"enemy_unit_or_commander":
				var enemies: Array = engine.state.players[1-player_index].board
				if enemies.size() > 0:
					# pick highest attack enemy
					var best_i := 0
					var best_a := -1
					for i in range(enemies.size()):
						var a := int((enemies[i] as Dictionary).get("attack", 0))
						if a > best_a:
							best_a = a
							best_i = i
					return {"type":"unit","player_index":1-player_index,"board_index":best_i}
				return {"type":"commander","player_index":1-player_index}
			"enemy_unit":
				var enemies2: Array = engine.state.players[1-player_index].board
				if enemies2.size() > 0:
					return {"type":"unit","player_index":1-player_index,"board_index":0}
				return {}
			"friendly_unit":
				var allies: Array = engine.state.players[player_index].board
				if allies.size() > 0:
					# buff strongest/healthiest
					var best_i2 := 0
					var best_s := -1
					for i in range(allies.size()):
						var s := int((allies[i] as Dictionary).get("attack", 0)) + int((allies[i] as Dictionary).get("health", 0))
						if s > best_s:
							best_s = s
							best_i2 = i
					return {"type":"unit","player_index":player_index,"board_index":best_i2}
				return {}
			"friendly_unit_or_commander":
				var allies2: Array = engine.state.players[player_index].board
				if allies2.size() > 0:
					return {"type":"unit","player_index":player_index,"board_index":0}
				return {"type":"commander","player_index":player_index}
	return {}
