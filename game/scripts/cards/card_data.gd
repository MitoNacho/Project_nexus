class_name CardData
extends RefCounted

## Data-driven card definition. No per-card scripts.

enum CardType { UNIT, TECHNOLOGY }
enum Rarity { COMMON, RARE, EPIC, LEGENDARY }

const FACTIONS := ["UNE", "XENOS", "NEXUS", "NEUTRAL"]
const TYPES := ["unit", "technology"]
const RARITIES := ["common", "rare", "epic", "legendary"]

var id: String = ""
var card_name: String = ""
var faction: String = ""
var type: String = "unit"
var rarity: String = "common"
var cost: int = 0
var attack: int = 0
var health: int = 0
var effects: Array = []
var text: String = ""


static func from_dict(d: Dictionary) :
	var c = CardData.new()
	c.id = str(d.get("id", ""))
	c.card_name = str(d.get("name", ""))
	c.faction = str(d.get("faction", ""))
	c.type = str(d.get("type", ""))
	c.rarity = str(d.get("rarity", ""))
	c.cost = int(d.get("cost", -1))
	c.attack = int(d.get("attack", 0))
	c.health = int(d.get("health", 0))
	c.effects = d.get("effects", []).duplicate(true)
	c.text = str(d.get("text", ""))
	return c


func to_dict() -> Dictionary:
	return {
		"id": id,
		"name": card_name,
		"faction": faction,
		"type": type,
		"rarity": rarity,
		"cost": cost,
		"attack": attack,
		"health": health,
		"effects": effects.duplicate(true),
		"text": text,
	}


func is_unit() -> bool:
	return type == "unit"


func is_technology() -> bool:
	return type == "technology"


func max_copies() -> int:
	return 1 if rarity == "legendary" else 2
