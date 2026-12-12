extends SceneTree

## Phase 13 UI flow check (windowed or headless with fallback).
##
## Drives the meta deck builder through the same handlers the player uses:
## create -> autocomplete -> save -> select -> delete. The temporary deck is
## removed again so the local profile is left as it was found.
##
## Usage: Godot --headless --path game -s res://tools_ui_flow_check.gd

const UIThemeScript = preload("res://scripts/ui/ui_theme.gd")

var _passed := 0
var _failed := 0


func _check(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
		print("[PASS] ", label)
	else:
		_failed += 1
		print("[FAIL] ", label)


func _init() -> void:
	UIThemeScript.pending_meta_tab = "decks"
	var scene: PackedScene = load("res://scenes/meta.tscn")
	if scene == null:
		print("[FAIL] meta scene loads")
		quit(1)
		return
	var n: Control = scene.instantiate()
	root.add_child(n)
	await create_timer(0.6).timeout

	_check(n.decks != null, "meta loads deck system")
	_check(n.collection != null, "meta loads collection system")
	_check(n.db != null, "meta loads card database")
	_check(n.economy != null and n.progression != null, "meta loads economy and progression")

	# Tab switching.
	for tab in ["collection", "decks", "packs", "missions"]:
		n._show_tab(tab)
		await create_timer(0.05).timeout
		_check(n.active_tab == tab, "tab shows: %s" % tab)

	# Collection preview uses real data.
	var first_card: Dictionary = n.db.get_all_cards()[0]
	n._show_preview(first_card)
	await create_timer(0.05).timeout
	_check(n.selected_preview.get("id", "") == first_card.get("id", ""), "collection preview selects card")

	# Deck builder full cycle.
	n._show_tab("decks")
	var before: int = n.decks.list_decks().size()
	n._on_new_deck()
	await create_timer(0.1).timeout
	var deck_id: String = n._current_deck_id()
	_check(deck_id != "", "new deck created and selected in list")
	_check(n.decks.list_decks().size() == before + 1, "deck count increased")

	n._on_autocomplete_deck()
	await create_timer(0.1).timeout
	var deck: Dictionary = n.decks.get_deck(deck_id)
	_check((deck.get("cards", []) as Array).size() == 30, "autocomplete builds 30 cards")

	n._on_save_deck()
	await create_timer(0.1).timeout
	n._on_select_deck()
	await create_timer(0.1).timeout
	_check(n.decks.selected_deck_id == deck_id, "saved deck can be selected")

	n._show_tab("collection")
	var cv = n.collection_grid.get_child(0)
	n._on_collection_card_pressed(0, cv.get_card_data())
	await create_timer(0.1).timeout
	_check(not n.selected_preview.is_empty(), "collection card press previews data")

	n._open_card_overlay(n.selected_preview)
	await create_timer(0.25).timeout
	_check(n._overlay != null and is_instance_valid(n._overlay), "enlarged card overlay opens")
	if n._overlay != null and is_instance_valid(n._overlay):
		n._overlay.queue_free()
		n._overlay = null
	await create_timer(0.1).timeout

	# Remove the temporary deck; keep a valid starter selected for combat.
	n._show_tab("decks")
	n.decks.delete_deck(deck_id)
	n.decks.save_state()
	await create_timer(0.05).timeout
	_check(n.decks.get_deck(deck_id).is_empty(), "temporary deck deleted")
	var selected: Dictionary = n.decks.get_selected_deck()
	if selected.is_empty() or (selected.get("cards", []) as Array).size() != 30:
		for deck_any in n.decks.list_decks():
			var d: Dictionary = deck_any
			if (d.get("cards", []) as Array).size() == 30:
				n.decks.select_deck(str(d.get("id", "")))
				n.decks.save_state()
				break
	selected = n.decks.get_selected_deck()
	_check((selected.get("cards", []) as Array).size() == 30, "a valid deck remains selected")

	print("=== UI FLOW: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
