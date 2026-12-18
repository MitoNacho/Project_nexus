class_name CollectionSystem
extends RefCounted

const SaveSystemScript = preload("res://scripts/systems/save_system.gd")

## Card collection: { card_id: count }

var owned: Dictionary = {}


func load_state() -> void:
	var res: Dictionary = SaveSystemScript.load_json("collection", {"owned": {}})
	var data: Dictionary = res.get("data", {})
	var o = data.get("owned", {})
	owned = (o as Dictionary).duplicate(true) if typeof(o) == TYPE_DICTIONARY else {}


func save_state() -> Dictionary:
	return SaveSystemScript.save_json("collection", {"owned": owned})


func get_count(card_id: String) -> int:
	return int(owned.get(card_id, 0))


func add_card(card_id: String, amount: int = 1) -> void:
	if amount <= 0:
		return
	owned[card_id] = get_count(card_id) + amount


func remove_card(card_id: String, amount: int = 1) -> bool:
	var current := get_count(card_id)
	if amount <= 0 or current < amount:
		return false
	var left := current - amount
	if left <= 0:
		owned.erase(card_id)
	else:
		owned[card_id] = left
	return true


func has_card(card_id: String) -> bool:
	return get_count(card_id) > 0


func total_cards() -> int:
	var total := 0
	for k in owned.keys():
		total += int(owned[k])
	return total


func is_card_available(card_id: String, dev_unlock_all_cards: bool = false) -> bool:
	return dev_unlock_all_cards or has_card(card_id)


func get_available_count(card_id: String, dev_unlock_all_cards: bool = false, unlocked_count: int = 2) -> int:
	var owned_count := get_count(card_id)
	if dev_unlock_all_cards:
		return maxi(owned_count, unlocked_count)
	return owned_count


func unique_cards() -> int:
	return owned.size()


func grant_starter_collection(card_ids: Array) -> void:
	for id in card_ids:
		var sid := str(id)
		if get_count(sid) < 2:
			add_card(sid, 2 - get_count(sid))


func list_owned_ids() -> Array:
	return owned.keys()
