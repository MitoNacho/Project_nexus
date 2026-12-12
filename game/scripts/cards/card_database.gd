class_name CardDatabase
extends RefCounted

## Loads and validates card definitions from JSON.

var _cards_by_id: Dictionary = {}
var _cards: Array = []
var _errors: Array = []
var _validator = preload("res://scripts/cards/card_validator.gd")


func load_from_file(path: String) -> Dictionary:
	_errors.clear()
	_cards.clear()
	_cards_by_id.clear()
	if not FileAccess.file_exists(path):
		_errors.append("file_not_found:%s" % path)
		return _result()
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		_errors.append("cannot_open:%s" % path)
		return _result()
	var text := file.get_as_text()
	file.close()
	return load_from_text(text, path)


func load_from_text(text: String, source: String = "<text>") -> Dictionary:
	_errors.clear()
	_cards.clear()
	_cards_by_id.clear()
	var parsed = JSON.parse_string(text)
	if parsed == null:
		_errors.append("invalid_json:%s" % source)
		return _result()
	if typeof(parsed) != TYPE_ARRAY:
		_errors.append("json_root_must_be_array:%s" % source)
		return _result()
	for i in range((parsed as Array).size()):
		var entry = (parsed as Array)[i]
		if typeof(entry) != TYPE_DICTIONARY:
			_errors.append("entry_not_object:%d" % i)
			continue
		var card: Dictionary = (entry as Dictionary).duplicate(true)
		var vr: Dictionary = _validator.validate(card)
		if not vr.get("ok", false):
			for e in vr.get("errors", []):
				_errors.append("%s:%s" % [str(card.get("id", "unknown")), str(e)])
			continue
		var id := str(card.get("id", ""))
		if _cards_by_id.has(id):
			_errors.append("duplicate_id:%s" % id)
			continue
		# normalize
		card["cost"] = int(card.get("cost", 0))
		if str(card.get("type", "")) == "unit":
			card["attack"] = int(card.get("attack", 0))
			card["health"] = int(card.get("health", 0))
		else:
			card["attack"] = 0
			card["health"] = 0
		card["effects"] = (card.get("effects", []) as Array).duplicate(true)
		_cards.append(card)
		_cards_by_id[id] = card
	return _result()


func get_card(id: String) -> Dictionary:
	return (_cards_by_id.get(id, {}) as Dictionary).duplicate(true)


func has_card(id: String) -> bool:
	return _cards_by_id.has(id)


func all_cards() -> Array:
	return _cards.duplicate(true)


func get_all_cards() -> Array:
	return _cards.duplicate(true)


func cards_by_faction(faction: String) -> Array:
	var out: Array = []
	for c in _cards:
		if str((c as Dictionary).get("faction", "")) == faction:
			out.append((c as Dictionary).duplicate(true))
	return out


func cards_by_type(card_type: String) -> Array:
	var out: Array = []
	for c in _cards:
		if str((c as Dictionary).get("type", "")) == card_type:
			out.append((c as Dictionary).duplicate(true))
	return out


func count() -> int:
	return _cards.size()


func errors() -> Array:
	return _errors.duplicate()


func is_valid() -> bool:
	return _errors.is_empty() and _cards.size() > 0


func _result() -> Dictionary:
	return {
		"ok": _errors.is_empty(),
		"count": _cards.size(),
		"errors": _errors.duplicate(),
	}
