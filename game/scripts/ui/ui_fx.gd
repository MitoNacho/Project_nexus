class_name UIFx
extends RefCounted

## Reusable, short-lived visual effects.
##
## Effects are purely decorative: they never mutate combat state and never wait
## on engine calls. `reduced_motion` (Settings screen) disables translations and
## particles while keeping colour feedback.

static var reduced_motion: bool = false
static var visual_fx_enabled: bool = true

static var _dot_texture: Texture2D


static func _effects_enabled() -> bool:
	return visual_fx_enabled


static func _dot() -> Texture2D:
	if _dot_texture != null:
		return _dot_texture
	var size := 24
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := (size - 1) * 0.5
	for y in range(size):
		for x in range(size):
			var d := Vector2(x - c, y - c).length() / c
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a
			img.set_pixel(x, y, Color(1, 1, 1, a))
	_dot_texture = ImageTexture.create_from_image(img)
	return _dot_texture


static func shake(node: CanvasItem, strength: float = 0.02, duration: float = 0.3) -> void:
	if not _effects_enabled() or reduced_motion or node == null or not is_instance_valid(node):
		return
	var base: float = node.rotation
	var t := node.create_tween()
	t.tween_property(node, "rotation", base + strength, duration * 0.18)
	t.tween_property(node, "rotation", base - strength * 0.7, duration * 0.22)
	t.tween_property(node, "rotation", base + strength * 0.35, duration * 0.22)
	t.tween_property(node, "rotation", base, duration * 0.3)


static func hit_jolt(node: Control, strength: float = 0.04) -> void:
	if not _effects_enabled() or reduced_motion or node == null:
		return
	var base := node.scale
	var t := node.create_tween()
	t.tween_property(node, "scale", base * 1.06, 0.05)
	t.tween_property(node, "scale", base, 0.14)


static func pulse(node: Control, scale: float = 1.05, duration: float = 0.22) -> void:
	if not _effects_enabled() or reduced_motion or node == null:
		return
	var base := node.scale
	var t := node.create_tween()
	t.tween_property(node, "scale", base * scale, duration * 0.45).set_trans(Tween.TRANS_SINE)
	t.tween_property(node, "scale", base, duration * 0.55).set_trans(Tween.TRANS_SINE)


static func flash(control: Control, color: Color, duration: float = 0.28) -> void:
	if not _effects_enabled() or control == null or not is_instance_valid(control):
		return
	var overlay := ColorRect.new()
	overlay.color = color
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	control.add_child(overlay)
	var t := control.create_tween()
	t.tween_property(overlay, "modulate:a", 0.0, duration)
	t.tween_callback(overlay.queue_free)


static func float_text(layer: Control, global_pos: Vector2, text: String, color: Color,
		size: int = 30, rise: float = 74.0, duration: float = 0.85) -> void:
	if not _effects_enabled() or layer == null:
		return
	var l := UITheme.make_label(text, size, color, true)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 6)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.z_index = 40
	layer.add_child(l)
	l.reset_size()
	var local := global_pos - layer.global_position
	l.position = local - Vector2(l.size.x * 0.5, l.size.y * 0.5)
	if reduced_motion:
		var ft := layer.create_tween()
		ft.tween_property(l, "modulate:a", 0.0, duration)
		ft.tween_callback(l.queue_free)
		return
	l.scale = Vector2(0.6, 0.6)
	l.pivot_offset = l.size * 0.5
	var t := layer.create_tween()
	t.set_parallel(true)
	t.tween_property(l, "position:y", l.position.y - rise, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(l, "modulate:a", 0.0, duration).set_ease(Tween.EASE_IN)
	t.tween_property(l, "scale", Vector2(1.15, 1.15), duration * 0.35).set_trans(Tween.TRANS_BACK)
	t.chain().tween_property(l, "scale", Vector2(1.0, 1.0), duration * 0.25)
	t.chain().tween_callback(l.queue_free)


static func ring(layer: Control, global_pos: Vector2, color: Color, radius: float = 70.0,
		duration: float = 0.5) -> void:
	if not _effects_enabled() or layer == null or reduced_motion:
		return
	var ring_node := Panel.new()
	var sb := UITheme.panel_style(Color(0, 0, 0, 0), color, 999, 3)
	ring_node.add_theme_stylebox_override("panel", sb)
	ring_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring_node.z_index = 30
	layer.add_child(ring_node)
	var start := 26.0
	ring_node.size = Vector2(start, start)
	ring_node.position = global_pos - layer.global_position - Vector2(start * 0.5, start * 0.5)
	ring_node.pivot_offset = Vector2(start * 0.5, start * 0.5)
	var t := layer.create_tween()
	t.set_parallel(true)
	t.tween_property(ring_node, "size", Vector2(radius * 2, radius * 2), duration).set_trans(Tween.TRANS_QUAD)
	t.tween_property(ring_node, "position",
		global_pos - layer.global_position - Vector2(radius, radius), duration).set_trans(Tween.TRANS_QUAD)
	t.tween_property(ring_node, "modulate:a", 0.0, duration)
	t.chain().tween_callback(ring_node.queue_free)


static func burst(layer: Control, global_pos: Vector2, color: Color, count: int = 18,
		speed: float = 180.0) -> void:
	if not _effects_enabled() or layer == null or reduced_motion:
		return
	var p := CPUParticles2D.new()
	p.position = global_pos - layer.global_position
	p.one_shot = true
	p.emitting = true
	p.amount = count
	p.lifetime = 0.65
	p.explosiveness = 0.95
	p.direction = Vector2.UP
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.35
	p.initial_velocity_max = speed
	p.gravity = Vector2(0, 220)
	p.damping_min = 30.0
	p.damping_max = 80.0
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.1
	p.texture = _dot()
	p.color = color
	p.z_index = 35
	p.local_coords = false
	layer.add_child(p)
	# Signal-based cleanup: a SceneTree timer lambda would keep a captured
	# reference and error if the screen is freed before the particles expire.
	p.finished.connect(p.queue_free)


static func screen_flash(root: CanvasItem, color: Color, alpha: float = 0.35,
		duration: float = 0.35) -> void:
	if not _effects_enabled() or root == null or reduced_motion:
		return
	var rect := ColorRect.new()
	rect.color = UITheme.with_alpha(color, alpha)
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.z_index = 60
	root.add_child(rect)
	var t := root.create_tween()
	t.tween_property(rect, "modulate:a", 0.0, duration)
	t.tween_callback(rect.queue_free)


static func banner(root: Control, text: String, color: Color, subtitle: String = "") -> void:
	if not _effects_enabled() or root == null:
		return
	var layer := Control.new()
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.z_index = 50
	root.add_child(layer)
	var band := Panel.new()
	var sb := UITheme.panel_style(UITheme.with_alpha(Color("05080f"), 0.82), color, 0, 0)
	band.add_theme_stylebox_override("panel", sb)
	band.anchor_left = 0.0
	band.anchor_right = 1.0
	band.anchor_top = 0.5
	band.anchor_bottom = 0.5
	band.offset_top = -52
	band.offset_bottom = 52
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(band)
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.add_child(vb)
	var l := UITheme.make_label(text, 38, color, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(l)
	if subtitle != "":
		var s := UITheme.make_label(subtitle, 18, UITheme.COLOR_TEXT_DIM)
		s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(s)
	var line := ColorRect.new()
	line.color = UITheme.with_alpha(color, 0.75)
	line.custom_minimum_size = Vector2(0, 2)
	vb.add_child(line)
	layer.modulate.a = 0.0
	if reduced_motion:
		var rt := layer.create_tween()
		rt.tween_property(layer, "modulate:a", 1.0, 0.15)
		rt.tween_interval(0.8)
		rt.tween_property(layer, "modulate:a", 0.0, 0.2)
		rt.tween_callback(layer.queue_free)
		return
	layer.position.y = -30
	var t := layer.create_tween()
	t.set_parallel(true)
	t.tween_property(layer, "modulate:a", 1.0, 0.18)
	t.tween_property(layer, "position:y", 0.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.chain().tween_interval(0.75)
	t.chain().tween_property(layer, "modulate:a", 0.0, 0.25)
	t.chain().tween_callback(layer.queue_free)


static func fade_in(node: CanvasItem, duration: float = 0.28) -> void:
	if not _effects_enabled() or reduced_motion or node == null:
		return
	node.modulate.a = 0.0
	var t := node.create_tween()
	t.tween_property(node, "modulate:a", 1.0, duration)


static func fade_to_scene(tree: SceneTree, scene_path: String, color: Color = Color("05080f")) -> void:
	if tree == null:
		return
	if not _effects_enabled() or reduced_motion:
		tree.change_scene_to_file(scene_path)
		return
	var layer := CanvasLayer.new()
	layer.layer = 128
	var rect := ColorRect.new()
	rect.color = UITheme.with_alpha(color, 0.0)
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(rect)
	tree.root.add_child(layer)
	var t := tree.create_tween()
	t.tween_property(rect, "color:a", 1.0, 0.22)
	await t.finished
	var err := tree.change_scene_to_file(scene_path)
	if err == OK:
		# SceneTree replaces current_scene at the end of the frame. Keep the
		# transition cover up until the new screen is ready, then reveal it.
		await tree.process_frame
	else:
		push_error("Unable to change scene to %s (error %d)" % [scene_path, err])
	var fade_out := tree.create_tween()
	fade_out.tween_property(rect, "color:a", 0.0, 0.2)
	fade_out.tween_callback(layer.queue_free)


static func count_up(label: Label, from_value: int, to_value: int, duration: float = 0.5,
		prefix: String = "", suffix: String = "") -> void:
	if label == null:
		return
	label.text = "%s%d%s" % [prefix, to_value, suffix]
	if not _effects_enabled() or reduced_motion or from_value == to_value:
		return
	var steps := 14
	for i in range(1, steps + 1):
		if not is_instance_valid(label) or not label.is_inside_tree():
			return
		var v := int(round(lerpf(float(from_value), float(to_value), float(i) / steps)))
		label.text = "%s%d%s" % [prefix, v, suffix]
		await label.get_tree().create_timer(duration / steps).timeout
	label.text = "%s%d%s" % [prefix, to_value, suffix]
