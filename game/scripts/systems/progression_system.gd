class_name ProgressionSystem
extends RefCounted

const SaveSystemScript = preload("res://scripts/systems/save_system.gd")

var profile: Dictionary = {}
var missions: Dictionary = {}
var stats: Dictionary = {}


func default_profile() -> Dictionary:
	return {
		"player_name": "Commander",
		"level": 1,
		"xp": 0,
		"xp_to_next": 100,
		"total_matches": 0,
		"wins": 0,
		"losses": 0,
	}


func default_missions() -> Dictionary:
	return {
		"daily": {
			"id": "daily_win_1",
			"description": "Gana 1 partida",
			"target": 1,
			"progress": 0,
			"reward": 150,
			"claimed": false,
		},
		"weekly": {
			"id": "weekly_play_5",
			"description": "Juega 5 partidas",
			"target": 5,
			"progress": 0,
			"reward": 500,
			"claimed": false,
		}
	}


func load_state() -> void:
	var res: Dictionary = SaveSystemScript.load_json("progression", {
		"profile": default_profile(),
		"missions": default_missions(),
		"stats": {"cards_played": 0, "damage_dealt": 0},
	})
	var data: Dictionary = res.get("data", {})
	profile = (data.get("profile", default_profile()) as Dictionary).duplicate(true)
	missions = (data.get("missions", default_missions()) as Dictionary).duplicate(true)
	stats = (data.get("stats", {"cards_played": 0, "damage_dealt": 0}) as Dictionary).duplicate(true)


func save_state() -> Dictionary:
	return SaveSystemScript.save_json("progression", {"profile": profile, "missions": missions, "stats": stats})


func add_xp(amount: int) -> Array:
	var events: Array = []
	profile["xp"] = int(profile.get("xp", 0)) + max(0, amount)
	while int(profile.get("xp", 0)) >= int(profile.get("xp_to_next", 100)):
		profile["xp"] = int(profile["xp"]) - int(profile.get("xp_to_next", 100))
		profile["level"] = int(profile.get("level", 1)) + 1
		profile["xp_to_next"] = 100 + (int(profile["level"]) - 1) * 25
		events.append({"type":"level_up","level": profile["level"]})
	return events


func record_match(result: String) -> void:
	profile["total_matches"] = int(profile.get("total_matches", 0)) + 1
	if result == "win":
		profile["wins"] = int(profile.get("wins", 0)) + 1
		_add_mission_progress("daily", 1)
	else:
		profile["losses"] = int(profile.get("losses", 0)) + 1
	_add_mission_progress("weekly", 1)
	add_xp(50 if result == "win" else 20)


func _add_mission_progress(key: String, amount: int) -> void:
	if not missions.has(key):
		return
	var m: Dictionary = missions[key]
	if bool(m.get("claimed", false)):
		return
	m["progress"] = min(int(m.get("target", 1)), int(m.get("progress", 0)) + amount)
	missions[key] = m


func claim_mission(key: String) -> Dictionary:
	if not missions.has(key):
		return {"ok": false, "reason": "missing_mission"}
	var m: Dictionary = missions[key]
	if bool(m.get("claimed", false)):
		return {"ok": false, "reason": "already_claimed"}
	if int(m.get("progress", 0)) < int(m.get("target", 1)):
		return {"ok": false, "reason": "not_completed"}
	m["claimed"] = true
	missions[key] = m
	return {"ok": true, "reward": int(m.get("reward", 0))}


func get_profile() -> Dictionary:
	return profile.duplicate(true)


func get_missions() -> Dictionary:
	return missions.duplicate(true)
