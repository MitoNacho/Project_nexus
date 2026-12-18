class_name DeckSystem
extends RefCounted

const SaveSystemScript = preload("res://scripts/systems/save_system.gd")

const MAX_DECK_SIZE := 30
const MAX_COPIES := 2
const MAX_LEGENDARY_COPIES := 1
const DEV_TEST_DECK_TAG := "dev_test_deck_v1"

var decks: Array = [] # each: {id,name,faction,cards:[card_id,...]}
var selected_deck_id: String = ""


func load_state() -> void:
	var res: Dictionary = SaveSystemScript.load_json("decks", {"decks": [], "selected_deck_id": ""})
	var data: Dictionary = res.get("data", {})
	decks = (data.get("decks", []) as Array).duplicate(true)
	selected_deck_id = str(data.get("selected_deck_id", ""))


func save_state() -> Dictionary:
	return SaveSystemScript.save_json("decks", {"decks": decks, "selected_deck_id": selected_deck_id})


func list_decks() -> Array:
	return decks.duplicate(true)


func get_deck(deck_id: String) -> Dictionary:
	for d in decks:
		var dd: Dictionary = d
		if str(dd.get("id", "")) == deck_id:
			return dd.duplicate(true)
	return {}


func create_deck(name: String, faction: String, card_ids: Array = []) -> Dictionary:
	var id := "deck_%d_%d" % [Time.get_unix_time_from_system(), randi() % 100000]
	var deck := {"id": id, "name": name, "faction": faction, "cards": card_ids.duplicate()}
	decks.append(deck)
	if selected_deck_id == "":
		selected_deck_id = id
	return deck.duplicate(true)


func update_deck(deck_id: String, name: String, faction: String, card_ids: Array) -> bool:
	for i in range(decks.size()):
		var d: Dictionary = decks[i]
		if str(d.get("id", "")) == deck_id:
			d["name"] = name
			d["faction"] = faction
			d["cards"] = card_ids.duplicate()
			decks[i] = d
			return true
	return false


func delete_deck(deck_id: String) -> bool:
	for i in range(decks.size()):
		var d: Dictionary = decks[i]
		if str(d.get("id", "")) == deck_id:
			decks.remove_at(i)
			if selected_deck_id == deck_id:
				selected_deck_id = str((decks[0] as Dictionary).get("id", "")) if decks.size() > 0 else ""
			return true
	return false


func select_deck(deck_id: String) -> bool:
	for d in decks:
		if str((d as Dictionary).get("id", "")) == deck_id:
			selected_deck_id = deck_id
			return true
	return false


func get_selected_deck() -> Dictionary:
	return get_deck(selected_deck_id)


func validate_deck(deck: Dictionary, card_db, collection, ignore_collection: bool = false) -> Dictionary:
	var errors: Array = []
	var card_ids = deck.get("cards", [])
	var faction := str(deck.get("faction", ""))
	if typeof(card_ids) != TYPE_ARRAY:
		return {"ok": false, "errors": ["cards_not_array"]}
	var arr: Array = card_ids
	if arr.size() != MAX_DECK_SIZE:
		errors.append("deck_size_must_be_%d" % MAX_DECK_SIZE)
	var dev_test_deck := str(deck.get("dev_tag", "")) == DEV_TEST_DECK_TAG
	var counts: Dictionary = {}
	for raw in arr:
		var id := str(raw)
		counts[id] = int(counts.get(id, 0)) + 1
		if not card_db.has_card(id):
			errors.append("unknown_card:%s" % id)
			continue
		var card: Dictionary = card_db.get_card(id)
		var card_faction := str(card.get("faction", ""))
		if card_faction != "NEUTRAL" and faction != "" and card_faction != faction:
			errors.append("faction_mismatch:%s" % id)
		var rarity := str(card.get("rarity", ""))
		var max_copies := MAX_COPIES if dev_test_deck else (MAX_LEGENDARY_COPIES if rarity == "legendary" else MAX_COPIES)
		if int(counts[id]) > max_copies:
			errors.append("too_many_copies:%s" % id)
		if collection != null and not ignore_collection and not dev_test_deck:
			if collection.get_count(id) < int(counts[id]):
				errors.append("not_owned_enough:%s" % id)
	return {"ok": errors.is_empty(), "errors": errors}


func build_runtime_deck(deck: Dictionary, card_db) -> Array:
	var out: Array = []
	for raw in deck.get("cards", []):
		var card: Dictionary = card_db.get_card(str(raw))
		if not card.is_empty():
			out.append(card)
	return out
