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
## content is intentionally clipped and scrollable.
##
## Usage:
##   Godot --headless --path game -s res://tools_layout_audit.gd
##   Godot --headless --path game -s res://tools_layout_audit.gd -- 720x1280 1080x1280

const UIThemeScript = preload("res://scripts/ui/ui_theme.gd")
const TARGET := 48.0
const DEFAULT_SIZES := ["720x1280", "874x1280", "1080x1280"]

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
	var vp := root.size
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
			if cls != "ProgressBar" and (r.size.x < TARGET - 0.5 or r.size.y < TARGET - 0.5):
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
