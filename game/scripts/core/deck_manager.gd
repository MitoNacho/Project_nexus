class_name DeckManager
extends RefCounted

## Deck/hand operations. Pure logic, no UI.

var _state


func _init(state) -> void:
	_state = state


func shuffle_deck(player_index: int) -> void:
	var deck: Array = _state.players[player_index].deck
	# Fisher-Yates using state RNG for determinism.
	for i in range(deck.size() - 1, 0, -1):
		var j: int = _state.rng.randi_range(0, i)
		var tmp: Dictionary = deck[i]
		deck[i] = deck[j]
		deck[j] = tmp


func draw_card(player_index: int) -> Dictionary:
	var p = _state.players[player_index]
	if p.deck.is_empty():
		_apply_fatigue(p)
		return {"ok": false, "reason": "fatigue"}

	var card: Dictionary = p.deck.pop_back()
	var max_hand: int = int(_state.config.get("max_hand", GameState.MAX_HAND))
	if p.hand.size() >= max_hand:
		p.graveyard.append(card)
		_state.log_event("card_burned", {"player_index": player_index, "card_id": card.get("id", "")})
		return {"ok": true, "burned": true, "card": card}

	p.hand.append(card)
	_state.log_event("card_drawn", {"player_index": player_index, "card_id": card.get("id", "")})
	return {"ok": true, "burned": false, "card": card}


func draw_starting_hand(player_index: int) -> void:
	var count: int = int(_state.config.get("starting_hand_size", GameState.STARTING_HAND_SIZE))
	for i in range(count):
		draw_card(player_index)


func _apply_fatigue(p) -> void:
	p.fatigue_damage += 1
	var dmg: int = p.fatigue_damage
	p.hp -= dmg
	_state.log_event("fatigue", {"player_index": p.player_index, "damage": dmg, "hp": p.hp})
