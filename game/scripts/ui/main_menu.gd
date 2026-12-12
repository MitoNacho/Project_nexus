extends Control

## Main menu.

@onready var play_button: Button = $VBox/PlayButton
@onready var collection_button: Button = $VBox/CollectionButton
@onready var packs_button: Button = $VBox/PacksButton
@onready var quit_button: Button = $VBox/QuitButton


func _ready() -> void:
	play_button.pressed.connect(_on_play_pressed)
	collection_button.pressed.connect(_on_collection_pressed)
	packs_button.pressed.connect(_on_packs_pressed)
	quit_button.pressed.connect(_on_quit_pressed)


func _on_play_pressed() -> void:
	var err := get_tree().change_scene_to_file("res://scenes/combat.tscn")
	if err != OK:
		_show_placeholder("No se pudo abrir combate (error %d)" % err)


func _on_collection_pressed() -> void:
	var err := get_tree().change_scene_to_file("res://scenes/meta.tscn")
	if err != OK:
		_show_placeholder("No se pudo abrir coleccion (%d)" % err)


func _on_packs_pressed() -> void:
	var err := get_tree().change_scene_to_file("res://scenes/meta.tscn")
	if err != OK:
		_show_placeholder("No se pudo abrir sobres (%d)" % err)


func _on_quit_pressed() -> void:
	get_tree().quit()


func _show_placeholder(msg: String) -> void:
	var dlg := AcceptDialog.new()
	dlg.dialog_text = msg
	dlg.title = "Project Nexus"
	add_child(dlg)
	dlg.popup_centered()
	dlg.confirmed.connect(dlg.queue_free)
	dlg.canceled.connect(dlg.queue_free)
