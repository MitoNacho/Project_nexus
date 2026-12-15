extends SceneTree

const OUTPUT_DIR := "res://../tools/screenshots/"


func _init() -> void:
	root.size = Vector2i(1280, 800)
	var showcase: Control = load("res://scenes/tools/card_template_showcase.tscn").instantiate()
	root.add_child(showcase)
	await create_timer(0.8).timeout
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image == null:
		push_error("Unable to capture card template showcase")
		quit(1)
		return
	image.save_png(OUTPUT_DIR + "card_template_showcase.png")
	# This showcase is deliberately captured at 1280×800. Fixed normalized
	# regions avoid platform-specific logical viewport scaling in get_global_rect.
	var crops := [
		Rect2(0.25, 0.31, 0.18, 0.41),
		Rect2(0.41, 0.31, 0.18, 0.41),
		Rect2(0.57, 0.30, 0.18, 0.43),
	]
	for i in range(mini(showcase.showcase_cards.size(), crops.size())):
		var relative: Rect2 = crops[i]
		var region := Rect2i(Vector2i(relative.position * Vector2(image.get_size())),
			Vector2i(relative.size * Vector2(image.get_size()))).intersection(
			Rect2i(Vector2i.ZERO, image.get_size()))
		if region.size.x > 1 and region.size.y > 1:
			image.get_region(region).save_png(OUTPUT_DIR + "card_template_%d.png" % i)
	print("CARD_TEMPLATE_CAPTURE_DONE")
	quit()
