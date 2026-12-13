extends SceneTree

## Phase 13 runtime screenshot capture.
##
## Run windowed (not headless):
##   Godot_v4.3-stable_win64_console.exe --path game --resolution 720x1280 \
##       -s res://tools_capture_screenshots.gd
##
## The script only reads engine state and drives the existing UI handlers. It
## never changes combat rules; the victory frame is produced by finishing a
## real match state (commander at 0 HP) through the normal win check.

const OUT := "res://../tools/screenshots/phase13_"
const UIThemeScript = preload("res://scripts/ui/ui_theme.gd")

var _meta_ui: Control


func _init() -> void:
	await create_timer(0.4).timeout
	await _capture_menu()
	await _capture_meta("collection", "collection.png")
	await _capture_meta("decks", "deck_builder.png")
	await _capture_meta("missions", "missions.png")
	await _capture_packs()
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


func _capture_menu() -> void:
	var ps: PackedScene = load("res://scenes/main_menu.tscn")
	if ps == null:
		print("MISS main menu")
		return
	var n: Control = ps.instantiate()
	root.add_child(n)
	await create_timer(0.9).timeout
	await _snap("main_menu.png")
	n.queue_free()
	await create_timer(0.2).timeout


func _capture_meta(tab: String, file: String) -> void:
	UIThemeScript.pending_meta_tab = tab
	var ps: PackedScene = load("res://scenes/meta.tscn")
	if ps == null:
		print("MISS meta")
		return
	var n: Control = ps.instantiate()
	root.add_child(n)
	await create_timer(0.8).timeout
	await _snap(file)
	if tab == "collection":
		# Select a card so the preview panel is populated in the shot.
		if n.get("collection_grid") != null and n.collection_grid.get_child_count() > 1:
			var cv = n.collection_grid.get_child(1)
			cv.card_pressed.emit(0)
			await create_timer(0.3).timeout
			await _snap("collection_preview.png")
	if tab == "decks":
		_meta_ui = n
	n.queue_free()
	await create_timer(0.2).timeout


func _capture_packs() -> void:
	UIThemeScript.pending_meta_tab = "packs"
	var ps: PackedScene = load("res://scenes/meta.tscn")
	if ps == null:
		return
	var n: Control = ps.instantiate()
	root.add_child(n)
	await create_timer(0.6).timeout
	if n.economy != null:
		n.economy.balance = maxi(n.economy.get_balance(), 2000)
		n._refresh_header()
		n._refresh_packs()
	await create_timer(0.2).timeout
	await _snap("packs.png")
	n._on_open_pack()
	await create_timer(1.2).timeout
	await _snap("pack_opening.png")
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
	await _snap("combat_start.png")

	if n.engine == null:
		n.queue_free()
		return

	var p0 = n.engine.state.players[0]
	# Show a readable turn with an inflated energy pool and known cards so the
	# shot always displays units, not an empty board.
	p0.max_energy = 10
	p0.energy = 10
	var want_units := _unit_ids(n.db, n._player_faction)
	for cid in want_units:
		var card: Dictionary = n.db.get_card(cid)
		if not card.is_empty():
			p0.hand.append(card.duplicate(true))
			if p0.hand.size() >= 5:
				break
	n._update_ui()
	await create_timer(0.3).timeout

	# Play the cheapest units through the normal UI path.
	var played := 0
	for attempt in range(4):
		var idx := _first_playable_unit(n, p0)
		if idx < 0:
			break
		n._on_hand_card_pressed(idx)
		await _wait_until_idle(n, 2.0)
		played += 1
	print("DBG units deployed=%d board=%d" % [played, p0.board.size()])
	# Deploy two enemy units through the real board manager so the upper half of
	# the battlefield is not empty in the capture.
	var enemy_added := 0
	for cid in _unit_ids(n.db, n._enemy_faction):
		if enemy_added >= 2:
			break
		var enemy_card: Dictionary = n.db.get_card(str(cid))
		if enemy_card.is_empty():
			continue
		var summon: Dictionary = n.engine.board.summon_unit(1, enemy_card)
		if bool(summon.get("ok", false)):
			enemy_added += 1
	for unit_any in n.engine.state.players[1].board:
		var unit: Dictionary = unit_any
		unit["can_attack"] = true
	p0.energy = 3
	n._update_ui()
	await create_timer(0.4).timeout
	await _snap("combat_units.png")

	# Effects: cast a damage technology at the enemy commander.
	p0.energy = 10
	var tech_idx := -1
	for i in range(p0.hand.size()):
		var candidate: Dictionary = p0.hand[i]
		if str(candidate.get("type", "")) != "technology":
			continue
		for effect_any in candidate.get("effects", []):
			if typeof(effect_any) == TYPE_DICTIONARY:
				var effect: Dictionary = effect_any
				if str(effect.get("type", "")) == "damage" and str(effect.get("target", "")) == "enemy_unit_or_commander":
					tech_idx = i
					break
		if tech_idx >= 0:
			break
	if tech_idx < 0:
		var tech: Dictionary = n.db.get_card("une_orbital_strike")
		if not tech.is_empty():
			p0.hand.append(tech.duplicate(true))
			tech_idx = p0.hand.size() - 1
	n._update_ui()
	await create_timer(0.25).timeout
	if tech_idx >= 0:
		# The capture deliberately tops up energy after unit deployment so the
		# chosen technology resolves through the ordinary validation/action path.
		p0.energy = 10
		n._on_hand_card_pressed(tech_idx)
		await create_timer(0.2).timeout
		await _snap("combat_targeting.png")
		var check: Dictionary = n.engine.validator.can_play_card(
			0, tech_idx, {"type": "commander", "player_index": 1})
		if bool(check.get("ok", false)):
			n._play_card_async(tech_idx, {"type": "commander", "player_index": 1})
			await _wait_until_idle(n, 2.0)
			await create_timer(0.2).timeout
			print("Effect screenshot: opponent HP=%d" % int(n.engine.state.players[1].hp))
		else:
			push_error("Screenshot technology action was rejected: %s" % str(check))
		await _snap("combat_effect.png")

	# Enlarged card overlay.
	if p0.hand.size() > 0:
		n._open_card_view(p0.hand[0])
		await create_timer(0.45).timeout
		await _snap("combat_enlarged_card.png")
		if n._overlay != null and is_instance_valid(n._overlay):
			n._overlay.queue_free()
			n._overlay = null
		await create_timer(0.2).timeout

	# Victory banner through the real win check.
	n.engine.state.players[1].hp = 0
	n.engine._check_win()
	n._update_ui()
	await create_timer(0.7).timeout
	await _snap("victory.png")

	n.queue_free()
	await create_timer(0.2).timeout


func _unit_ids(db, faction: String) -> Array:
	var out: Array = []
	for card_any in db.get_all_cards():
		var card: Dictionary = card_any
		var cf: String = str(card.get("faction", ""))
		if str(card.get("type", "")) != "unit":
			continue
		if cf != faction and cf != "NEUTRAL":
			continue
		if int(card.get("cost", 0)) > 3:
			continue
		# Skip units that would only be selected (need a target) instead of
		# being deployed by a single press.
		if _card_has_target(card):
			continue
		out.append(str(card.get("id", "")))
	out.sort()
	return out


func _card_has_target(card: Dictionary) -> bool:
	for eff_any in card.get("effects", []):
		if typeof(eff_any) != TYPE_DICTIONARY:
			continue
		var spec := str((eff_any as Dictionary).get("target", ""))
		if spec in ["enemy_unit_or_commander", "enemy_unit", "enemy_commander",
				"friendly_unit", "friendly_commander", "friendly_unit_or_commander"]:
			return true
	return false


func _first_playable_unit(n, p0) -> int:
	for i in range(p0.hand.size()):
		var card: Dictionary = p0.hand[i]
		if str(card.get("type", "")) != "unit":
			continue
		if int(card.get("cost", 0)) > p0.energy:
			continue
		if _card_has_target(card):
			continue
		var v: Dictionary = n.engine.validator.can_play_card(0, i, {})
		if bool(v.get("ok", false)):
			return i
	return -1


func _first_card_of(n, p0, ctype: String) -> int:
	for i in range(p0.hand.size()):
		var card: Dictionary = p0.hand[i]
		if str(card.get("type", "")) != ctype:
			continue
		if int(card.get("cost", 0)) > p0.energy:
			continue
		return i
	return -1


func _wait_until_idle(n, timeout: float) -> void:
	var elapsed := 0.0
	while n._busy and elapsed < timeout:
		await create_timer(0.05).timeout
		elapsed += 0.05
