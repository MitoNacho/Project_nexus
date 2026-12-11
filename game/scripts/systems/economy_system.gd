class_name EconomySystem
extends RefCounted

const SaveSystemScript = preload("res://scripts/systems/save_system.gd")

var config: Dictionary = {}
var balance: int = 0
var transactions: Array = []


func load_config(path: String = "res://data/economy_config.json") -> Dictionary:
	if not FileAccess.file_exists(path):
		config = default_config()
		return {"ok": false, "reason": "missing_config", "config": config}
	var text := FileAccess.get_file_as_string(path)
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		config = default_config()
		return {"ok": false, "reason": "invalid_config"}
	config = (parsed as Dictionary).duplicate(true)
	return {"ok": true}


static func default_config() -> Dictionary:
	return {
		"currency_name": "Galactic Credits",
		"currency_code": "CG",
		"rewards": {"win": 100, "loss": 35, "daily_mission": 150, "weekly_mission": 500},
		"pack_basic": {
			"name": "Sobre Básico",
			"price": 500,
			"cards_per_pack": 5,
			"min_rare_or_better": 1,
			"rarity_weights": {"common": 70, "rare": 22, "epic": 7, "legendary": 1}
		}
	}


func load_state() -> void:
	var res: Dictionary = SaveSystemScript.load_json("economy", {"balance": 0, "transactions": []})
	var data: Dictionary = res.get("data", {})
	balance = int(data.get("balance", 0))
	transactions = (data.get("transactions", []) as Array).duplicate(true)
	if balance < 0:
		balance = 0


func save_state() -> Dictionary:
	return SaveSystemScript.save_json("economy", {
		"balance": balance,
		"transactions": transactions,
	})


func get_balance() -> int:
	return balance


func can_afford(amount: int) -> bool:
	return amount >= 0 and balance >= amount


func add_credits(amount: int, reason: String, meta: Dictionary = {}) -> Dictionary:
	if amount < 0:
		return {"ok": false, "reason": "negative_amount"}
	balance += amount
	var tx := {"type": "credit", "amount": amount, "reason": reason, "balance_after": balance}
	for k in meta.keys():
		tx[k] = meta[k]
	transactions.append(tx)
	return {"ok": true, "balance": balance}


func spend_credits(amount: int, reason: String, meta: Dictionary = {}) -> Dictionary:
	if amount < 0:
		return {"ok": false, "reason": "negative_amount"}
	if balance < amount:
		return {"ok": false, "reason": "insufficient_funds", "balance": balance}
	balance -= amount
	var tx := {"type": "debit", "amount": amount, "reason": reason, "balance_after": balance}
	for k in meta.keys():
		tx[k] = meta[k]
	transactions.append(tx)
	return {"ok": true, "balance": balance}


func reward_match(result: String, match_id: String = "") -> Dictionary:
	# prevent duplicate reward for same match_id
	if match_id != "":
		for tx in transactions:
			var d: Dictionary = tx
			if str(d.get("reason", "")) == "match_reward" and str(d.get("match_id", "")) == match_id:
				return {"ok": false, "reason": "duplicate_reward"}
	var rewards: Dictionary = config.get("rewards", default_config()["rewards"])
	var amount := int(rewards.get("win", 100)) if result == "win" else int(rewards.get("loss", 35))
	return add_credits(amount, "match_reward", {"match_id": match_id, "result": result})


func pack_price() -> int:
	return int((config.get("pack_basic", default_config()["pack_basic"]) as Dictionary).get("price", 500))
