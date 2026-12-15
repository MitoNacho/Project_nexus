extends Control

const CARD_SCENE := preload("res://scenes/components/card_view.tscn")
const CARD_DATA_PATH := "res://data/cards/card_template_showcase.json"

var showcase_cards: Array[Control] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_showcase()


func _build_showcase() -> void:
	var background := ColorRect.new()
	background.color = Color("07101b")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 48)
	margin.add_theme_constant_override("margin_right", 48)
	margin.add_theme_constant_override("margin_top", 26)
	margin.add_theme_constant_override("margin_bottom", 26)
	add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	margin.add_child(column)
	var title := UITheme.make_label("PLANTILLA MAESTRA · NEXUS", 28, UITheme.COLOR_CYAN, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var subtitle := UITheme.make_label("UNIDAD COMÚN  ·  UNIDAD ÉPICA  ·  TECNOLOGÍA LEGENDARIA", 15, UITheme.COLOR_TEXT_DIM)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(subtitle)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 34)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(row)
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(CARD_DATA_PATH))
	if not parsed is Array:
		push_error("Card template showcase data could not be loaded")
		return
	for card_data in parsed:
		var card: Control = CARD_SCENE.instantiate()
		card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		row.add_child(card)
		card.set_ui_scale(1.65)
		card.custom_minimum_size = Vector2(176, 272) * 1.65
		card.set_card(card_data)
		showcase_cards.append(card)
