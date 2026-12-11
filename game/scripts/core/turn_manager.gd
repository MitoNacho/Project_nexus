class_name TurnManager
extends RefCounted

## Thin helper around CombatEngine turn flow (kept explicit for architecture clarity).

static func start_turn(engine, player_index: int) -> void:
	# Turn start is handled internally by CombatEngine._begin_turn.
	# This helper exists for explicit phase orchestration in tests/UI.
	engine.board.reset_attacks_for_turn(player_index)
