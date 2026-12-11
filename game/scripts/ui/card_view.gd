extends PanelContainer

signal card_pressed(card_index: int)

var card_index: int = -1
var card_data: Dictionary = {}

@onready var cost_label: Label = $Margin/VBox/Top/Cost
@onready var type_label: Label = $Margin/VBox/Top/Type
@onready var name_label: Label = $Margin/VBox/Name
@onready var faction_label: Label = $Margin/VBox/Faction
@onready var art_rect: ColorRect = $Margin/VBox/Art
@onready var text_label: Label = $Margin/VBox/Text
@onready var atk_label: Label = $Margin/VBox/Bottom/Atk
@onready var hp_label: Label = $Margin/VBox/Bottom/HP


func _ready() -> void:
	gui_input.connect(_on_gui_input)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func set_card(data: Dictionary, index: int = -1) -> void:
	card_data = data.duplicate(true)
	card_index = index
	cost_label.text = str(data.get("cost", 0))
	type_label.text = str(data.get("type", "unit")).to_upper()
	name_label.text = str(data.get("name", "?"))
	faction_label.text = str(data.get("faction", ""))
	text_label.text = str(data.get("text", ""))
	var ctype := str(data.get("type", "unit"))
	if ctype == "unit":
		atk_label.text = "ATK %d" % int(data.get("attack", 0))
		hp_label.text = "HP %d" % int(data.get("health", 0))
	else:
		atk_label.text = "TECH"
		hp_label.text = ""
	art_rect.color = _faction_color(str(data.get("faction", "NEUTRAL")))


func set_playable(playable: bool) -> void:
	modulate = Color(1, 1, 1, 1) if playable else Color(0.6, 0.6, 0.6, 1)


func _faction_color(faction: String) -> Color:
	match faction:
		"UNE":
			return Color(0.25, 0.45, 0.75, 1)
		"XENOS":
			return Color(0.25, 0.6, 0.25, 1)
		"NEXUS":
			return Color(0.7, 0.35, 0.15, 1)
		_:
			return Color(0.4, 0.4, 0.45, 1)


func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			card_pressed.emit(card_index)
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			card_pressed.emit(card_index)
