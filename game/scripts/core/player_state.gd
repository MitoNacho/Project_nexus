class_name PlayerState
extends RefCounted

## Runtime state for one player/commander.

var player_index: int = 0
var name: String = ""
var faction: String = ""
var hp: int = 30
var max_hp: int = 30
var energy: int = 0
var max_energy: int = 0
var shield: int = 0
var deck: Array = [] # card dicts (runtime copies)
var hand: Array = []
var board: Array = [] # unit instances
var graveyard: Array = []
var fatigue_damage: int = 0
var deck_card_ids: Array = [] # original deck list for reference


func reset_for_game() -> void:
	hp = max_hp
	energy = 0
	max_energy = 0
	shield = 0
	hand.clear()
	board.clear()
	graveyard.clear()
	fatigue_damage = 0


func can_pay(cost: int) -> bool:
	return energy >= cost


func spend_energy(amount: int) -> void:
	energy = max(0, energy - amount)


func add_energy_cap(amount: int = 1, cap: int = 10) -> void:
	max_energy = min(cap, max_energy + amount)


func refill_energy() -> void:
	energy = max_energy


func is_alive() -> bool:
	return hp > 0


func board_has_space(max_slots: int = 5) -> bool:
	return board.size() < max_slots
