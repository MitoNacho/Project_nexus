class_name SettingsSystem
extends RefCounted

## Local player settings. Small, validated and safe to read before any UI exists.

const SAVE_NAME := "settings"
const DEFAULTS := {
	"visual_fx": true,
	"reduced_motion": false,
	"master_volume": 0.8,
	"dev_unlock_all_cards": false,
}

var data: Dictionary = DEFAULTS.duplicate(true)


func load_state() -> void:
	var res: Dictionary = SaveSystem.load_json(SAVE_NAME, DEFAULTS)
	var raw = res.get("data", {})
	var src: Dictionary = raw if typeof(raw) == TYPE_DICTIONARY else {}
	data = DEFAULTS.duplicate(true)
	for key in DEFAULTS.keys():
		if not src.has(key):
			continue
		var default_value = DEFAULTS[key]
		if typeof(default_value) == TYPE_BOOL:
			data[key] = bool(src[key])
		elif typeof(default_value) == TYPE_FLOAT:
			data[key] = clampf(float(src[key]), 0.0, 1.0)
	apply()


func apply() -> void:
	UIFx.reduced_motion = bool(data.get("reduced_motion", false))
	UIFx.visual_fx_enabled = bool(data.get("visual_fx", true))
	var volume := clampf(float(data.get("master_volume", 0.8)), 0.0, 1.0)
	var bus := AudioServer.get_bus_index("Master")
	if bus >= 0:
		AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(0.0001, volume)))
		AudioServer.set_bus_mute(bus, volume <= 0.001)


func save_state() -> void:
	apply()
	SaveSystem.save_json(SAVE_NAME, data)


func visual_fx_enabled() -> bool:
	return bool(data.get("visual_fx", true))


func reduced_motion() -> bool:
	return bool(data.get("reduced_motion", false))


func dev_unlock_all_cards() -> bool:
	return bool(data.get("dev_unlock_all_cards", false))


func set_dev_unlock_all_cards(enabled: bool) -> void:
	set_value("dev_unlock_all_cards", enabled)


func set_value(key: String, value) -> void:
	if not DEFAULTS.has(key):
		return
	data[key] = value
	save_state()


static func load_and_apply() -> SettingsSystem:
	var s := SettingsSystem.new()
	s.load_state()
	return s
