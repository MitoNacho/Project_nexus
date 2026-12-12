class_name SaveSystem
extends RefCounted

## Local JSON save/load with atomic write and backup.

const SAVE_DIR := "user://save"
const VERSION := 1


static func ensure_save_dir() -> void:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)


static func path_for(name: String) -> String:
	return SAVE_DIR + "/" + name + ".json"


static func save_json(name: String, data: Dictionary) -> Dictionary:
	ensure_save_dir()
	var path := path_for(name)
	var tmp_path := path + ".tmp"
	var bak_path := path + ".bak"
	var payload := {
		"version": VERSION,
		"saved_at": Time.get_datetime_string_from_system(),
		"data": data,
	}
	var json_text := JSON.stringify(payload, "	")
	var file := FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		return {"ok": false, "reason": "cannot_open_tmp"}
	file.store_string(json_text)
	file.flush()
	file.close()
	# verify tmp before replacing primary
	var verify_text := FileAccess.get_file_as_string(tmp_path)
	var parsed = JSON.parse_string(verify_text)
	if typeof(parsed) != TYPE_DICTIONARY:
		if FileAccess.file_exists(tmp_path):
			DirAccess.remove_absolute(tmp_path)
		return {"ok": false, "reason": "tmp_verify_failed"}
	# backup existing
	if FileAccess.file_exists(path):
		var old := FileAccess.get_file_as_string(path)
		var bak := FileAccess.open(bak_path, FileAccess.WRITE)
		if bak != null:
			bak.store_string(old)
			bak.flush()
			bak.close()
	# replace
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	var err := DirAccess.rename_absolute(tmp_path, path)
	if err != OK:
		# fallback: try direct write
		var f2 := FileAccess.open(path, FileAccess.WRITE)
		if f2 == null:
			return {"ok": false, "reason": "rename_failed"}
		f2.store_string(json_text)
		f2.flush()
		f2.close()
	return {"ok": true, "path": path}


static func load_json(name: String, default_data: Dictionary = {}) -> Dictionary:
	var path := path_for(name)
	if not FileAccess.file_exists(path):
		return {"ok": true, "data": default_data.duplicate(true), "source": "default"}
	var text := FileAccess.get_file_as_string(path)
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		# try backup
		var bak_path := path + ".bak"
		if FileAccess.file_exists(bak_path):
			var bak_text := FileAccess.get_file_as_string(bak_path)
			var parsed_bak = JSON.parse_string(bak_text)
			if typeof(parsed_bak) == TYPE_DICTIONARY:
				var data_bak = (parsed_bak as Dictionary).get("data", default_data.duplicate(true))
				if typeof(data_bak) != TYPE_DICTIONARY:
					data_bak = default_data.duplicate(true)
				return {"ok": true, "data": (data_bak as Dictionary).duplicate(true), "source": "backup", "warning": "primary_corrupt"}
		return {"ok": true, "data": default_data.duplicate(true), "source": "default", "warning": "corrupt"}
	var payload: Dictionary = parsed
	var data = payload.get("data", default_data.duplicate(true))
	if typeof(data) != TYPE_DICTIONARY:
		data = default_data.duplicate(true)
	# version handling (simple for level 1)
	var ver = int(payload.get("version", 1))
	if ver > VERSION:
		return {"ok": true, "data": default_data.duplicate(true), "source": "default", "warning": "future_version"}
	return {"ok": true, "data": (data as Dictionary).duplicate(true), "source": "file", "version": ver}


static func delete_save(name: String) -> void:
	var path := path_for(name)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	var bak := path + ".bak"
	if FileAccess.file_exists(bak):
		DirAccess.remove_absolute(bak)
