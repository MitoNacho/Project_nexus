extends SceneTree

func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://../tools/screenshots")
	await _capture_scene("res://scenes/main_menu.tscn", "main_menu.png")
	await _capture_scene("res://scenes/meta.tscn", "meta.png")
	await _capture_combat()
	print("DONE")
	quit(0)

func _capture_scene(scene_path: String, out_name: String) -> void:
	var packed = load(scene_path)
	if packed == null:
		print("LOAD_FAIL:", scene_path)
		return
	var node = packed.instantiate()
	root.add_child(node)
	await create_timer(0.25).timeout
	var img = root.get_viewport().get_texture().get_image()
	var err = img.save_png("res://../tools/screenshots/" + out_name)
	print("CAPTURE:", scene_path, "err=", err, "size=", img.get_width(), "x", img.get_height())
	node.queue_free()
	await create_timer(0.1).timeout

func _capture_combat() -> void:
	var packed = load("res://scenes/combat.tscn")
	if packed == null:
		print("LOAD_FAIL combat")
		return
	var node = packed.instantiate()
	root.add_child(node)
	await create_timer(0.3).timeout
	var img = root.get_viewport().get_texture().get_image()
	img.save_png("res://../tools/screenshots/combat_start.png")
	# try play a card by clicking first hand button via method
	if node.has_method("_on_hand_card_pressed"):
		node._on_hand_card_pressed(0)
		await create_timer(0.2).timeout
		img = root.get_viewport().get_texture().get_image()
		img.save_png("res://../tools/screenshots/combat_card_selected.png")
		# try end turn
	if node.has_method("_on_end_turn"):
		node._on_end_turn()
		await create_timer(0.2).timeout
		img = root.get_viewport().get_texture().get_image()
		img.save_png("res://../tools/screenshots/combat_after_end_turn.png")
	print("CAPTURE: combat done")
	node.queue_free()
	await create_timer(0.1).timeout
