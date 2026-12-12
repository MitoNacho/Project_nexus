class_name PackSystem
extends RefCounted

const SaveSystemScript = preload("res://scripts/systems/save_system.gd")


static func open_pack(card_db, config: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var pack_cfg: Dictionary = config.get("pack_basic", {})
	var cards_per_pack: int = int(pack_cfg.get("cards_per_pack", 5))
	var min_rare: int = int(pack_cfg.get("min_rare_or_better", 1))
	var weights: Dictionary = pack_cfg.get("rarity_weights", {"common":70,"rare":22,"epic":7,"legendary":1})

	var results: Array = []
	for i in range(cards_per_pack):
		var rarity := _roll_rarity(weights, rng)
		var card := _pick_card_of_rarity(card_db, rarity, rng)
		if card.is_empty():
			# fallback any card
			var all_cards: Array = card_db.get_all_cards()
			if all_cards.is_empty():
				return {"ok": false, "reason": "no_cards"}
			card = (all_cards[rng.randi_range(0, all_cards.size() - 1)] as Dictionary).duplicate(true)
		results.append(card)

	# guarantee at least min_rare rare+ 
	if min_rare > 0 and not _has_rare_or_better(results):
		var idx := results.size() - 1
		var guaranteed_rarity := "rare"
		var roll := rng.randi_range(1, 100)
		# small chance to upgrade guarantee
		if roll <= 10:
			guaranteed_rarity = "epic"
		if roll <= 2:
			guaranteed_rarity = "legendary"
		var guaranteed := _pick_card_of_rarity(card_db, guaranteed_rarity, rng)
		if guaranteed.is_empty():
			guaranteed = _pick_card_of_rarity(card_db, "rare", rng)
		if not guaranteed.is_empty():
			results[idx] = guaranteed

	return {"ok": true, "cards": results}


static func _roll_rarity(weights: Dictionary, rng: RandomNumberGenerator) -> String:
	var total := 0
	for k in weights.keys():
		total += int(weights[k])
	if total <= 0:
		return "common"
	var roll := rng.randi_range(1, total)
	var acc := 0
	for rarity in ["common", "rare", "epic", "legendary"]:
		acc += int(weights.get(rarity, 0))
		if roll <= acc:
			return rarity
	return "common"


static func _pick_card_of_rarity(card_db, rarity: String, rng: RandomNumberGenerator) -> Dictionary:
	var pool: Array = []
	for c in card_db.get_all_cards():
		var d: Dictionary = c
		if str(d.get("rarity", "")) == rarity:
			pool.append(d)
	if pool.is_empty():
		return {}
	return (pool[rng.randi_range(0, pool.size() - 1)] as Dictionary).duplicate(true)


static func _has_rare_or_better(cards: Array) -> bool:
	for c in cards:
		var r := str((c as Dictionary).get("rarity", ""))
		if r in ["rare", "epic", "legendary"]:
			return true
	return false
