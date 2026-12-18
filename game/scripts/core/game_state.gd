class_name GameState
extends RefCounted

## Explicit, serializable-friendly game state.

const MAX_ENERGY: int = 10
const MAX_BOARD: int = 5
const MAX_HAND: int = 10
const STARTING_HP: int = 30
const STARTING_HAND_SIZE: int = 3
const DECK_SIZE: int = 30

var players: Array = []
var current_player_index: int = 0
var turn_number: int = 1
var phase: String = "mulligan" # mulligan|main|ended
var winner_index: int = -1
var rng_seed: int = 0
var rng := RandomNumberGenerator.new()
var next_instance_id: int = 1
var event_log: Array = []
var pending_choice: Dictionary = {}
var pending_reveals: Array = []
var config: Dictionary = {
	"fatigue_incremental": true,
	"starting_hand_size": STARTING_HAND_SIZE,
	"max_hand": MAX_HAND,
	"max_board": MAX_BOARD,
	"max_energy": MAX_ENERGY,
	"starting_hp": STARTING_HP,
}


func _init() -> void:
	players = [PlayerState.new(), PlayerState.new()]
	players[0].player_index = 0
	players[0].name = "Player 1"
	players[1].player_index = 1
	players[1].name = "Player 2"


func current_player() :
	return players[current_player_index]


func opponent_player() :
	return players[1 - current_player_index]


func player(idx: int) :
	return players[idx]


func is_ended() -> bool:
	return phase == "ended"


func log_event(type: String, data: Dictionary = {}) -> void:
	var e: Dictionary = data.duplicate(true)
	e["type"] = type
	e["turn"] = turn_number
	e["player"] = current_player_index
	event_log.append(e)


func alloc_instance_id() -> int:
	var id := next_instance_id
	next_instance_id += 1
	return id


func set_seed(seed_value: int) -> void:
	rng_seed = seed_value
	rng.seed = seed_value
