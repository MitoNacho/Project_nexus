extends Control

## Main menu - Phase 0 skeleton.
## Navigation to other screens will be wired in later phases.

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
	_show_placeholder("Combate (próximamente - Fase 3)")


func _on_collection_pressed() -> void:
	_show_placeholder("Colección / Mazos (próximamente - Fase 6)")


func _on_packs_pressed() -> void:
	_show_placeholder("Sobres (próximamente - Fase 7)")


func _on_quit_pressed() -> void:
	get_tree().quit()


func _show_placeholder(msg: String) -> void:
	# Lightweight placeholder feedback without extra scenes.
	var dlg = AcceptDialog.new()
	dlg.dialog_text = msg
	dlg.title = "Project Nexus"
	add_child(dlg)
	dlg.popup_centered()
	dlg.confirmed.connect(dlg.queue_free)
	dlg.canceled.connect(dlg.queue_free)
