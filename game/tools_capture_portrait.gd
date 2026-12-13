extends SceneTree

## Phase 15.1 portrait screenshot capture.
##
## The Phase 13 capture runs with the default window size, whose logical
## viewport is 874x1280 (horizontal layouts). This script forces the native
## 720x1280 logical viewport so the Android portrait layouts are captured and
## audited by verify_screenshots.py.
##
## Run windowed (not headless):
##   Godot_v4.3-stable_win64_console.exe --path game --resolution 720x1280 \
##       -s res://tools_capture_portrait.gd

const OUT := "res://../tools/screenshots/phase15_"
const UIThemeScript = preload("res://scripts/ui/ui_theme.gd")


func _init() -> void:
	await create_timer(0.4).timeout
	root.size = Vector2i(720, 1280)
	await create_timer(0.4).timeout
	await _capture_collection()
	await _capture_combat()
	print("CAPTURE_DONE")
	quit()


func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	if img == null:
		print("NO_IMAGE ", name)
		return
	var path := OUT + name
	var err := img.save_png(path)
	print("SAVED %s (%dx%d) err=%d" % [path, img.get_width(), img.get_height(), err])


func _capture_collection() -> void:
	UIThemeScript.pending_meta_tab = "collection"
	var ps: PackedScene = load("res://scenes/meta.tscn")
	if ps == null:
		print("MISS meta")
		return
	var n: Control = ps.instantiate()
	root.add_child(n)
	await create_timer(0.9).timeout
	await _snap("portrait_collection.png")
	if n.collection_grid.get_child_count() > 1:
		var cv = n.collection_grid.get_child(1)
		cv.card_pressed.emit(0)
		await create_timer(0.3).timeout
		await _snap("portrait_collection_preview.png")
	n.queue_free()
	await create_timer(0.2).timeout


func _capture_combat() -> void:
	var ps: PackedScene = load("res://scenes/combat.tscn")
	if ps == null:
		print("MISS combat")
		return
	var n: Control = ps.instantiate()
	root.add_child(n)
	await create_timer(1.0).timeout
	if n.engine == null:
		n.queue_free()
		return

	# Deploy through the board manager so the capture shows a populated
	# battlefield on both sides without bypassing unit creation rules.
	var unit_card: Dictionary = {}
	for card_any in n.db.get_all_cards():
		if str((card_any as Dictionary).get("type", "")) == "unit":
			unit_card = card_any
			break
	if not unit_card.is_empty():
		for i in range(3):
			n.engine.board.summon_unit(0, unit_card)
			n.engine.board.summon_unit(1, unit_card)
		n._update_ui()
	await create_timer(0.6).timeout
	await _snap("portrait_combat_units.png")

	n.queue_free()
	await create_timer(0.2).timeout
