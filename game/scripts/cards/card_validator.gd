class_name CardValidator
extends RefCounted

const VALID_FACTIONS := ["UNE", "XENOS", "NEXUS", "NEUTRAL"]
const VALID_TYPES := ["unit", "technology"]
const VALID_RARITIES := ["common", "rare", "epic", "legendary"]
const VALID_EFFECT_TYPES := [
	"damage", "aoe_damage", "heal", "draw", "shield", "buff",
	"summon_token", "look_top_deck", "reveal_random_enemy_hand", "temp_buff", "optional_fusion", "buff_all_faction"
]
const VALID_TARGETS := [
	"enemy_unit_or_commander", "enemy_unit", "enemy_commander",
	"friendly_unit", "friendly_commander", "friendly_unit_or_commander",
	"all_enemy_units", "all_units", "all_enemy_units_and_enemy_commander", "self", "none", ""
]


static func validate(card: Dictionary) -> Dictionary:
	var errors: Array = []
	var id := str(card.get("id", "")).strip_edges()
	if id == "":
		errors.append("missing_id")
	var name := str(card.get("name", "")).strip_edges()
	if name == "":
		errors.append("missing_name")
	var faction := str(card.get("faction", ""))
	if not VALID_FACTIONS.has(faction):
		errors.append("invalid_faction")
	var type := str(card.get("type", ""))
	if not VALID_TYPES.has(type):
		errors.append("invalid_type")
	var rarity := str(card.get("rarity", ""))
	if not VALID_RARITIES.has(rarity):
		errors.append("invalid_rarity")

	var cost = card.get("cost", null)
	if typeof(cost) != TYPE_INT and typeof(cost) != TYPE_FLOAT:
		errors.append("invalid_cost")
	else:
		var ci := int(cost)
		if ci < 0 or ci > 10:
			errors.append("cost_out_of_range")

	if type == "unit":
		if not card.has("attack") or not card.has("health"):
			errors.append("unit_missing_stats")
		else:
			var atk = card.get("attack", -1)
			var hp = card.get("health", -1)
			if (typeof(atk) != TYPE_INT and typeof(atk) != TYPE_FLOAT) or int(atk) < 0:
				errors.append("invalid_attack")
			if (typeof(hp) != TYPE_INT and typeof(hp) != TYPE_FLOAT) or int(hp) < 1:
				errors.append("invalid_health")
	elif type == "technology":
		# tech should not rely on attack/health
		pass

	var effects = card.get("effects", [])
	if typeof(effects) != TYPE_ARRAY:
		errors.append("invalid_effects")
	else:
		for eff in effects:
			if typeof(eff) != TYPE_DICTIONARY:
				errors.append("invalid_effect_entry")
				continue
			var et := str((eff as Dictionary).get("type", ""))
			if not VALID_EFFECT_TYPES.has(et):
				errors.append("unknown_effect_type:%s" % et)
			var target := str((eff as Dictionary).get("target", ""))
			if target != "" and not VALID_TARGETS.has(target):
				errors.append("invalid_target:%s" % target)
			# basic param checks
			if et in ["damage", "aoe_damage", "heal", "shield", "draw"]:
				var amount = (eff as Dictionary).get("amount", null)
				if amount != null and (typeof(amount) != TYPE_INT and typeof(amount) != TYPE_FLOAT):
					errors.append("invalid_amount")
				elif amount != null and int(amount) < 0:
					errors.append("negative_amount")
			if et == "buff":
				if not (eff as Dictionary).has("attack") and not (eff as Dictionary).has("health"):
					errors.append("buff_missing_stats")

	# no unexpected required field missing beyond basics
	return {"ok": errors.is_empty(), "errors": errors, "id": id}
