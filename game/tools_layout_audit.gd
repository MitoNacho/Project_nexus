extends SceneTree

## Layout audit for the Phase 13 screens.
##
## Instantiates each screen at the project's logical (stretch) resolution and
## reports:
##   * visible interactive controls smaller than the 48 px touch target
##   * visible controls escaping the logical viewport
##   * screens with no visible interactive controls
##
## The project uses canvas_items stretch with base 720x1280 and "expand" aspect:
## the logical height is always 1280, the logical width grows on wider windows.
## Auditing the *logical* sizes therefore covers phone (720x1280), a desktop
## window (874x1280 = 720x1055 window) and a wide desktop window (1080x1280).
##
## ScrollContainer descendants are exempt from the overflow check because their
## content is intentionally clipped and scrollable. Explicit screen checks cover
## the two regressions fixed in Phase 15.1: the collection grid scroll collapse
## in portrait and the combat layout overflow with populated boards.
##
## Usage:
##   Godot --headless --path game -s res://tools_layout_audit.gd
##   Godot --headless --path game -s res://tools_layout_audit.gd -- 720x1280 1080x1280

const UIThemeScript = preload("res://scripts/ui/ui_theme.gd")
const TARGET := 48.0
const LANDSCAPE_TARGET := 48.0
const DEFAULT_SIZES := [
	"720x1280", "874x1280", "1080x1280",
	"1280x720", "1920x1080", "2340x1080", "2400x1080",
	# Expanded logical viewports produced by canvas_items/expand for the
	# physical landscape sizes above (base logical height stays 1280).
	"2276x1280", "2844x1280",
]

var _issues := 0
var _size_issues := 0


func _init() -> void:
	await create_timer(0.3).timeout
	var sizes: Array = OS.get_cmdline_user_args()
	if sizes.is_empty():
		sizes = DEFAULT_SIZES
	for size_any in sizes:
		var parts := str(size_any).split("x")
		if parts.size() != 2:
			continue
		root.size = Vector2i(int(parts[0]), int(parts[1]))
		_size_issues = 0
		await create_timer(0.1).timeout
		await _audit("main_menu", "res://scenes/main_menu.tscn")
		await _audit("meta_collection", "res://scenes/meta.tscn", "collection")
		await _audit("meta_decks", "res://scenes/meta.tscn", "decks")
		await _audit("meta_packs", "res://scenes/meta.tscn", "packs")
		await _audit("meta_missions", "res://scenes/meta.tscn", "missions")
		await _audit("combat", "res://scenes/combat.tscn")
		_issues += _size_issues
		print("=== SIZE %s: %d issue(s) ===" % [str(root.size), _size_issues])
	print("=== LAYOUT AUDIT: %d issue(s) total ===" % _issues)
	quit(0 if _issues == 0 else 1)


func _audit(name: String, path: String, tab: String = "") -> void:
	if tab != "":
		UIThemeScript.pending_meta_tab = tab
	var ps: PackedScene = load(path)
	if ps == null:
		print("[FAIL] %s scene loads" % name)
		_size_issues += 1
		return
	var n: Control = ps.instantiate()
	root.add_child(n)
	await create_timer(0.7).timeout
	# canvas_items + expand changes the logical canvas; Controls are laid out in
	# the viewport rect, not in the physical root.size set above.
	var vp: Vector2 = n.get_viewport_rect().size
	var target := LANDSCAPE_TARGET if vp.x > vp.y else TARGET
	if name == "combat":
		await _populate_combat(n)
		_audit_combat_layout(n, vp)
	if name == "meta_collection":
		_audit_collection_layout(n, vp)
	var interactive := 0
	for cls in ["Button", "LineEdit", "OptionButton", "ItemList", "ProgressBar"]:
		for node in n.find_children("*", cls, true, false):
			var c := node as Control
			if c == null or not c.is_visible_in_tree():
				continue
			var r := c.get_global_rect()
			if r.size.x <= 0.0 or r.size.y <= 0.0:
				continue
			interactive += 1
			if cls != "ProgressBar" and (r.size.x < target - 0.5 or r.size.y < target - 0.5):
				print("[SMALL] %s: %s %s %.0fx%.0f" % [name, cls, c.name, r.size.x, r.size.y])
				_size_issues += 1
			if not _inside_scroll(c) and (r.position.x < -1.0 or r.position.y < -1.0
					or r.end.x > vp.x + 1.0 or r.end.y > vp.y + 1.0):
				print("[OVERFLOW] %s: %s %s rect=%s viewport=%s" % [name, cls, c.name, str(r), str(vp)])
				_size_issues += 1
	if interactive == 0:
		print("[FAIL] %s has no visible interactive controls" % name)
		_size_issues += 1
	else:
		print("[OK] %s: %d interactive control(s)" % [name, interactive])
	n.queue_free()
	await create_timer(0.1).timeout


func _inside_scroll(node: Node) -> bool:
	var p := node.get_parent()
	while p != null:
		if p is ScrollContainer:
			return true
		p = p.get_parent()
	return false


func _populate_combat(n: Control) -> void:
	if n.engine == null or n.db == null:
		return
	var unit_card: Dictionary = {}
	for card_any in n.db.get_all_cards():
		if str((card_any as Dictionary).get("type", "")) == "unit":
			unit_card = card_any
			break
	if unit_card.is_empty():
		return
	n.engine.board.summon_unit(0, unit_card)
	n.engine.board.summon_unit(1, unit_card)
	n._update_ui()
	await create_timer(0.4).timeout


func _audit_combat_layout(n: Control, vp: Vector2) -> void:
	# The hand panel holds the log/settings actions since Phase 15.1, so the
	# root column must end inside the logical viewport even with two boards full.
	var root_rect: Rect2 = n.root_box.get_global_rect()
	if root_rect.end.y > vp.y + 1.0:
		print("[OVERFLOW] combat (populated): root_box bottom=%.0f viewport=%s"
			% [root_rect.end.y, str(vp)])
		_size_issues += 1
	if n.hand_scroll.size.y < 100.0 or n.hand_scroll.size.x < 300.0:
		print("[COLLAPSE] combat: hand scroll size=%s" % str(n.hand_scroll.size))
		_size_issues += 1
	# Units must sit on the visible deploy pads (same 5-slot centers), not drift
	# left as a packed HBox while the pads remain centered.
	for side in ["player", "enemy"]:
		var board_box: Control = n.get(side + "_board_box")
		var field: Control = n.get("_" + side + "_deploy_field")
		var views: Array = n.get("_" + side + "_views")
		var zone: Control = n.get(side + "_board_zone")
		if board_box == null or field == null or views.is_empty():
			continue
		var slot_w := board_box.get_global_rect().size.x / float(5)
		var expected_center_x := field.get_global_rect().position.x + slot_w * 0.5
		var actual_center_x: float = (views[0] as Control).get_global_rect().get_center().x
		if absf(actual_center_x - expected_center_x) > slot_w * 0.35:
			print("[ALIGN] combat (%s): unit center x=%.0f expected x=%.0f slot=%.0f"
				% [side, actual_center_x, expected_center_x, slot_w])
			_size_issues += 1
		if zone == null:
			continue
		var zone_rect: Rect2 = zone.get_global_rect()
		for view_any in views:
			var view := view_any as Control
			var rect: Rect2 = view.get_global_rect()
			if rect.position.y < zone_rect.position.y - 1.0 or rect.end.y > zone_rect.end.y + 1.0:
				print("[CLIP] combat (%s): unit rect=%s zone=%s" % [side, str(rect), str(zone_rect)])
				_size_issues += 1
			if rect.size.y < 86.0:
				print("[SHORT] combat (%s): unit height=%.0f" % [side, rect.size.y])
				_size_issues += 1
			for child in view.find_children("*", "Label", true, false):
				var label := child as Control
				if label == null or not label.is_visible_in_tree():
					continue
				var lr := label.get_global_rect()
				if lr.position.y < rect.position.y - 1.0 or lr.end.y > rect.end.y + 1.0:
					print("[CLIP] combat (%s): unit label %s rect=%s" % [side, label.name, str(lr)])
					_size_issues += 1


func _audit_collection_layout(n: Control, vp: Vector2) -> void:
	var grid_scroll := n.collection_grid.get_parent().get_parent() as ScrollContainer
	if grid_scroll == null or grid_scroll.size.y < 100.0:
		var shown := "missing" if grid_scroll == null else str(grid_scroll.size)
		print("[COLLAPSE] meta_collection: grid scroll=%s viewport=%s" % [shown, str(vp)])
		_size_issues += 1
