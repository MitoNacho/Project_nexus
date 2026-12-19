class_name UIOverlay
extends RefCounted

## Shared overlays: enlarged card inspection and the settings panel.

const CardViewScene = preload("res://scenes/components/card_view.tscn")


static func open_card(root: Control, card: Dictionary, scale_hint: float = 1.45,
		owned: int = -1) -> Control:
	var layer := _scrim(root)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(center)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UITheme.panel_style(
		Color(0.03, 0.06, 0.11, 0.97), UITheme.with_alpha(UITheme.rarity_color(
			str(card.get("rarity", "common"))), 0.85), 18, 2, 18))
	panel.custom_minimum_size = Vector2(600, 0)
	center.add_child(panel)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	panel.add_child(margin)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	margin.add_child(row)

	var card_view = CardViewScene.instantiate()
	card_view.set_ui_scale(scale_hint)
	row.add_child(card_view)
	card_view.set_card(card, -1)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 8)
	row.add_child(info)

	var faction := str(card.get("faction", "NEUTRAL")).to_upper()
	var rarity := str(card.get("rarity", "common")).to_lower()
	info.add_child(UITheme.make_label("FICHA DE COMBATE", 13, UITheme.COLOR_CYAN, true))
	var name_l := UITheme.make_label(str(card.get("name", "Carta")), 30, UITheme.COLOR_TEXT, true)
	name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(name_l)
	var meta_l := UITheme.make_label("%s  ·  %s  ·  %s" % [
		UITheme.faction_name(faction),
		UITheme.type_name(str(card.get("type", "unit"))),
		UITheme.rarity_name(rarity),
	], 17, UITheme.rarity_color(rarity), true)
	info.add_child(meta_l)
	info.add_child(UITheme.make_separator(UITheme.with_alpha(UITheme.COLOR_CYAN, 0.35), 1))

	var stat_row := HBoxContainer.new()
	stat_row.add_theme_constant_override("separation", 8)
	info.add_child(stat_row)
	stat_row.add_child(UITheme.make_stat_chip(UITheme.icon_path("energy"),
		str(int(card.get("cost", 0))), UITheme.COLOR_CYAN, 18))
	if str(card.get("type", "unit")) == "unit":
		stat_row.add_child(UITheme.make_stat_chip(UITheme.icon_path("attack"),
			str(int(card.get("attack", 0))), UITheme.COLOR_RED, 18))
		stat_row.add_child(UITheme.make_stat_chip(UITheme.icon_path("health"),
			str(int(card.get("health", 0))), UITheme.COLOR_GREEN, 18))
	if owned >= 0:
		stat_row.add_child(UITheme.make_stat_chip(UITheme.icon_path("card"),
			"×%d" % owned, UITheme.COLOR_GOLD, 18))

	var text := str(card.get("text", "")).strip_edges()
	if text == "":
		text = "Sin efecto adicional."
	var body := UITheme.make_rich_label(text, 18, Color(0.88, 0.93, 1.0, 0.95))
	body.custom_minimum_size = Vector2(0, 110)
	info.add_child(body)
	info.add_child(UITheme.make_vspacer())

	var close_btn := Button.new()
	close_btn.text = "CERRAR"
	close_btn.custom_minimum_size = Vector2(0, 54)
	UITheme.style_button(close_btn, "secondary")
	close_btn.pressed.connect(layer.queue_free)
	info.add_child(close_btn)

	var accent := ColorRect.new()
	accent.color = UITheme.with_alpha(UITheme.rarity_color(rarity), 0.6)
	accent.custom_minimum_size = Vector2(0, 3)
	info.add_child(accent)

	_animate_in(layer, panel)
	return layer


static func open_settings(root: Control, settings, on_changed: Callable = Callable()) -> Control:
	var layer := _scrim(root)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(center)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UITheme.panel_style(
		Color(0.04, 0.07, 0.13, 0.98), UITheme.COLOR_CYAN, 18, 2, 20))
	panel.custom_minimum_size = Vector2(560, 0)
	center.add_child(panel)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	margin.add_child(vbox)

	vbox.add_child(UITheme.make_label("AJUSTES", 30, UITheme.COLOR_TEXT, true))
	vbox.add_child(UITheme.make_label("Presentación y accesibilidad", 16, UITheme.COLOR_TEXT_DIM))
	vbox.add_child(UITheme.make_separator(UITheme.with_alpha(UITheme.COLOR_CYAN, 0.35), 1))

	var fx_check := CheckButton.new()
	fx_check.text = "Efectos visuales"
	fx_check.button_pressed = bool(settings.data.get("visual_fx", true))
	fx_check.add_theme_font_override("font", UITheme.font_semi())
	fx_check.add_theme_font_size_override("font_size", UITheme.scale_font_size(19))
	fx_check.add_theme_color_override("font_color", UITheme.COLOR_TEXT)
	fx_check.toggled.connect(func(v: bool):
		settings.set_value("visual_fx", v)
		_on_changed_call(on_changed))
	vbox.add_child(fx_check)

	var motion_check := CheckButton.new()
	motion_check.text = "Movimiento reducido"
	motion_check.button_pressed = bool(settings.data.get("reduced_motion", false))
	motion_check.add_theme_font_override("font", UITheme.font_semi())
	motion_check.add_theme_font_size_override("font_size", UITheme.scale_font_size(19))
	motion_check.add_theme_color_override("font_color", UITheme.COLOR_TEXT)
	motion_check.toggled.connect(func(v: bool):
		settings.set_value("reduced_motion", v)
		_on_changed_call(on_changed))
	vbox.add_child(motion_check)

	var volume_row := VBoxContainer.new()
	volume_row.add_theme_constant_override("separation", 4)
	vbox.add_child(volume_row)
	var volume_label := UITheme.make_label("Volumen general: %d%%" % int(round(
		float(settings.data.get("master_volume", 0.8)) * 100.0)), 18, UITheme.COLOR_TEXT)
	volume_row.add_child(volume_label)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = float(settings.data.get("master_volume", 0.8))
	slider.custom_minimum_size = Vector2(0, 40)
	slider.value_changed.connect(func(v: float):
		settings.set_value("master_volume", v)
		volume_label.text = "Volumen general: %d%%" % int(round(v * 100.0)))
	volume_row.add_child(slider)

	vbox.add_child(UITheme.make_label(
		"Los efectos nunca alteran el resultado del combate.", 14, UITheme.COLOR_TEXT_FAINT))

	var close_btn := Button.new()
	close_btn.text = "VOLVER"
	close_btn.custom_minimum_size = Vector2(0, 56)
	UITheme.style_button(close_btn, "primary")
	close_btn.pressed.connect(layer.queue_free)
	vbox.add_child(close_btn)

	_animate_in(layer, panel)
	return layer


static func _on_changed_call(cb: Callable) -> void:
	if cb.is_valid():
		cb.call()


static func _scrim(root: Control) -> Control:
	var layer := Control.new()
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.z_index = 90
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(layer)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.01, 0.02, 0.05, 0.84)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	var close_state := {"pointer": -1}
	dim.gui_input.connect(func(ev):
		var pointer_id := 0
		var pressed := false
		if ev is InputEventMouseButton:
			var mb := ev as InputEventMouseButton
			pressed = mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
		elif ev is InputEventScreenTouch:
			var st := ev as InputEventScreenTouch
			pointer_id = st.index + 1
			pressed = st.pressed
		else:
			return
		if ev is InputEventMouseButton and int(close_state["pointer"]) >= 0:
			return
		if pressed:
			close_state["pointer"] = pointer_id
			layer.queue_free()
		elif int(close_state["pointer"]) == pointer_id:
			close_state["pointer"] = -1)
	layer.add_child(dim)
	return layer


static func _animate_in(layer: Control, panel: Control) -> void:
	layer.modulate.a = 0.0
	panel.pivot_offset = panel.size * 0.5
	panel.scale = Vector2(0.94, 0.94)
	if UIFx.reduced_motion:
		layer.modulate.a = 1.0
		panel.scale = Vector2.ONE
		return
	var t := layer.create_tween()
	t.set_parallel(true)
	t.tween_property(layer, "modulate:a", 1.0, 0.16)
	t.tween_property(panel, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
