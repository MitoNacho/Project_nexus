class_name UITheme
extends RefCounted

## Central design system for PROJECT NEXUS.
##
## Presentation only: no gameplay rules live here. Every screen pulls colours,
## typography and reusable styleboxes from this file so the CCG keeps a single
## visual identity. Touch targets follow the 48 px minimum used by Android.

# --- Palette -------------------------------------------------------------
const COLOR_BG_DEEP := Color("05080f")
const COLOR_BG := Color("080e1c")
const COLOR_BG_LIFT := Color("0d1730")
const COLOR_PANEL := Color("101b31")
const COLOR_PANEL_HI := Color("17253f")
const COLOR_PANEL_SOFT := Color("0c1527")
const COLOR_METAL := Color("33415c")
const COLOR_STROKE := Color("2a3a58")

const COLOR_TEXT := Color("e9f2ff")
const COLOR_TEXT_DIM := Color("aec0dc")
const COLOR_TEXT_FAINT := Color("7e90ad")

const COLOR_CYAN := Color("35e0ff")
const COLOR_BLUE := Color("3d7bff")
const COLOR_VIOLET := Color("8a5cff")
const COLOR_RED := Color("ff4d5e")
const COLOR_GOLD := Color("ffd166")
const COLOR_GREEN := Color("47f5a0")

# Backwards-compatible aliases used by older scripts.
const COLOR_ACCENT := COLOR_CYAN
const COLOR_ACCENT_2 := COLOR_VIOLET
const COLOR_DANGER := COLOR_RED
const COLOR_OK := COLOR_GREEN

const FACTION_NAMES := {
	"UNE": "U.N.E.",
	"XENOS": "XENOS",
	"NEXUS": "NEXUS",
	"NEUTRAL": "NEUTRAL",
}

const FACTION_TAGLINES := {
	"UNE": "Flota de la Unión Terrestre",
	"XENOS": "Enjambre biológico",
	"NEXUS": "Inteligencia autónoma",
	"NEUTRAL": "Fuerzas independientes",
}

const FACTION_COLORS := {
	"UNE": Color("4a8fe6"),
	"XENOS": Color("78eb46"),
	"NEXUS": Color("3ce6f5"),
	"NEUTRAL": Color("cdd7e6"),
}

const FACTION_DARK := {
	"UNE": Color("0a1830"),
	"XENOS": Color("0d1f10"),
	"NEXUS": Color("061a24"),
	"NEUTRAL": Color("12161e"),
}

const FACTION_ACCENT := {
	"UNE": Color("ff6470"),
	"XENOS": Color("c05ceb"),
	"NEXUS": Color("3d7bff"),
	"NEUTRAL": Color("ffd166"),
}

const RARITY_COLORS := {
	"common": Color("a9b4c6"),
	"rare": Color("4a8dff"),
	"epic": Color("b05cff"),
	"legendary": Color("ffcf5c"),
}

const RARITY_NAMES := {
	"common": "Común",
	"rare": "Rara",
	"epic": "Épica",
	"legendary": "Legendaria",
}

const TYPE_NAMES := {
	"unit": "Unidad",
	"technology": "Tecnología",
}

const TOUCH_MIN := 48.0
const FONT_SCALE := 1.16

# --- Fonts ---------------------------------------------------------------
const FONT_REGULAR_PATH := "res://assets/fonts/Rajdhani-Regular.ttf"
const FONT_SEMI_PATH := "res://assets/fonts/Rajdhani-SemiBold.ttf"
const FONT_BOLD_PATH := "res://assets/fonts/Rajdhani-Bold.ttf"

static var _font_regular: Font
static var _font_semi: Font
static var _font_bold: Font
static var _theme: Theme
## Cross-scene navigation intent set by the main menu before changing scenes.
static var pending_meta_tab: String = ""
static var pending_meta_notice: String = ""


static func font_regular() -> Font:
	if _font_regular == null:
		_font_regular = _load_font(FONT_REGULAR_PATH)
	return _font_regular


static func font_semi() -> Font:
	if _font_semi == null:
		_font_semi = _load_font(FONT_SEMI_PATH)
	return _font_semi


static func font_bold() -> Font:
	if _font_bold == null:
		_font_bold = _load_font(FONT_BOLD_PATH)
	return _font_bold


static func _load_font(path: String) -> Font:
	if ResourceLoader.exists(path):
		var res = load(path)
		if res is Font:
			return res
	var fallback := SystemFont.new()
	fallback.font_names = PackedStringArray(["Noto Sans", "Segoe UI", "Arial"])
	return fallback


static func faction_color(faction: String) -> Color:
	return FACTION_COLORS.get(faction, COLOR_CYAN)


static func faction_dark(faction: String) -> Color:
	return FACTION_DARK.get(faction, COLOR_PANEL)


static func faction_accent(faction: String) -> Color:
	return FACTION_ACCENT.get(faction, COLOR_GOLD)


static func rarity_color(rarity: String) -> Color:
	return RARITY_COLORS.get(rarity, RARITY_COLORS["common"])


static func faction_name(faction: String) -> String:
	return FACTION_NAMES.get(faction, faction)


static func rarity_name(rarity: String) -> String:
	return RARITY_NAMES.get(rarity, str(rarity).capitalize())


static func type_name(ctype: String) -> String:
	return TYPE_NAMES.get(ctype, str(ctype).capitalize())


static func with_alpha(color: Color, alpha: float) -> Color:
	return Color(color.r, color.g, color.b, alpha)


static func scale_font_size(size: int) -> int:
	return maxi(10, roundi(float(size) * FONT_SCALE))


# --- Styleboxes ----------------------------------------------------------
static func panel_style(bg: Color, border: Color = COLOR_STROKE, radius: int = 14,
		border_width: int = 1, shadow: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(radius)
	if shadow > 0:
		sb.shadow_color = Color(0, 0, 0, 0.35)
		sb.shadow_size = shadow
		sb.shadow_offset = Vector2(0, 3)
	sb.anti_aliasing = true
	return sb


## Angular NEXUS variant: a flat plate skewed into a subtle parallelogram.
## Used by small badges and tags so they read as cut metal instead of pills.
static func angular_style(bg: Color, border: Color = COLOR_STROKE, radius: int = 4,
		border_width: int = 1, skew: float = 0.12) -> StyleBoxFlat:
	var sb := panel_style(bg, border, radius, border_width)
	sb.skew = Vector2(skew, 0.0)
	return sb


static func style_panel(panel: PanelContainer, color: Color = COLOR_PANEL,
		border: Color = COLOR_STROKE, radius: int = 14) -> void:
	panel.add_theme_stylebox_override("panel", panel_style(color, border, radius, 1, 6))


static func style_panel_soft(panel: PanelContainer, color: Color = COLOR_PANEL_SOFT,
		border: Color = COLOR_STROKE) -> void:
	panel.add_theme_stylebox_override("panel", panel_style(color, border, 12, 1, 0))


static func style_button(btn: Button, variant = "primary") -> void:
	# Older screens passed a bool (true = primary). Keep that contract working.
	if typeof(variant) == TYPE_BOOL:
		variant = "primary" if bool(variant) else "secondary"
	variant = str(variant)
	var palette := _button_palette(variant)
	var normal: StyleBoxFlat = palette["normal"]
	var hover: StyleBoxFlat = palette["hover"]
	var pressed: StyleBoxFlat = palette["pressed"]
	var disabled: StyleBoxFlat = palette["disabled"]
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_stylebox_override("focus", hover)
	btn.add_theme_font_override("font", font_semi())
	btn.add_theme_font_size_override("font_size", scale_font_size(19))
	btn.add_theme_color_override("font_color", COLOR_TEXT)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color.WHITE)
	btn.add_theme_color_override("font_focus_color", Color.WHITE)
	btn.add_theme_color_override("font_disabled_color", Color(0.62, 0.68, 0.78, 0.75))
	btn.add_theme_constant_override("outline_size", 0)


static func _button_palette(variant: String) -> Dictionary:
	var normal := StyleBoxFlat.new()
	var hover := StyleBoxFlat.new()
	var pressed := StyleBoxFlat.new()
	var disabled := StyleBoxFlat.new()
	for sb in [normal, hover, pressed, disabled]:
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(8)
		sb.content_margin_left = 18
		sb.content_margin_right = 18
		sb.content_margin_top = 12
		sb.content_margin_bottom = 12
		sb.anti_aliasing = true
	var base_bg := COLOR_PANEL_HI
	var border := COLOR_STROKE
	var text := COLOR_TEXT
	match variant:
		"primary":
			base_bg = Color("123a63")
			border = Color("47cfff")
		"secondary":
			base_bg = Color("141d30")
			border = Color("3a4f72")
		"danger":
			base_bg = Color("3a121a")
			border = Color("ff5d6c")
		"gold":
			base_bg = Color("3a2c12")
			border = COLOR_GOLD
		"ghost":
			base_bg = Color(0, 0, 0, 0)
			border = Color(0, 0, 0, 0)
		"tab":
			base_bg = Color("0d1627")
			border = Color("23324d")
	normal.bg_color = base_bg
	normal.border_color = border
	hover.bg_color = base_bg.lightened(0.14)
	hover.border_color = border.lightened(0.25)
	pressed.bg_color = base_bg.darkened(0.18)
	pressed.border_color = border.lightened(0.1)
	disabled.bg_color = Color("0d1420")
	disabled.border_color = Color("263349")
	return {"normal": normal, "hover": hover, "pressed": pressed, "disabled": disabled, "focus": hover}


static func style_tab(btn: Button, active: bool) -> void:
	style_button(btn, "tab" if not active else "primary")
	btn.add_theme_font_size_override("font_size", scale_font_size(18))
	if active:
		btn.add_theme_color_override("font_color", Color.WHITE)


static func style_line_edit(edit: LineEdit) -> void:
	var normal := panel_style(Color("0a1424"), COLOR_STROKE, 10, 1)
	normal.content_margin_left = 14
	normal.content_margin_right = 14
	normal.content_margin_top = 10
	normal.content_margin_bottom = 10
	var focus := panel_style(Color("0a1424"), COLOR_CYAN, 10, 1)
	focus.content_margin_left = 14
	focus.content_margin_right = 14
	focus.content_margin_top = 10
	focus.content_margin_bottom = 10
	edit.add_theme_stylebox_override("normal", normal)
	edit.add_theme_stylebox_override("focus", focus)
	edit.add_theme_font_override("font", font_semi())
	edit.add_theme_font_size_override("font_size", scale_font_size(18))
	edit.add_theme_color_override("font_color", COLOR_TEXT)
	edit.add_theme_color_override("font_placeholder_color", COLOR_TEXT_FAINT)
	edit.add_theme_color_override("caret_color", COLOR_CYAN)
	edit.custom_minimum_size.y = maxf(edit.custom_minimum_size.y, 46)


static func style_option(opt: OptionButton) -> void:
	style_button(opt, "secondary")
	opt.add_theme_font_size_override("font_size", scale_font_size(17))
	opt.custom_minimum_size.y = maxf(opt.custom_minimum_size.y, 46)


static func style_scroll(scroll: ScrollContainer) -> void:
	var bar := StyleBoxFlat.new()
	bar.bg_color = Color(0.2, 0.3, 0.45, 0.5)
	bar.set_corner_radius_all(4)
	bar.content_margin_left = 3
	bar.content_margin_right = 3
	scroll.add_theme_stylebox_override("scroll", StyleBoxEmpty.new())
	scroll.add_theme_stylebox_override("grabber", bar)
	scroll.add_theme_stylebox_override("grabber_highlight", bar)
	scroll.add_theme_stylebox_override("grabber_pressed", bar)


static func style_progress(bar: ProgressBar, fill: Color = COLOR_CYAN) -> void:
	var bg := panel_style(Color("0a1322"), COLOR_STROKE, 8, 1)
	var fg := panel_style(fill, fill, 8, 0)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)
	bar.show_percentage = false


# --- Widget factories ----------------------------------------------------
static func make_label(text: String, size: int = 18, color: Color = COLOR_TEXT,
		bold: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font_bold() if bold else font_semi())
	l.add_theme_font_size_override("font_size", scale_font_size(size))
	l.add_theme_color_override("font_color", color)
	return l


static func make_rich_label(text: String, size: int = 16, color: Color = COLOR_TEXT) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = false
	r.text = text
	r.fit_content = true
	r.scroll_active = false
	r.add_theme_font_override("normal_font", font_regular())
	r.add_theme_font_size_override("normal_font_size", scale_font_size(size))
	r.add_theme_color_override("default_color", color)
	return r


static func make_icon(path: String, px: int = 22) -> TextureRect:
	var tex := TextureRect.new()
	if ResourceLoader.exists(path):
		tex.texture = load(path)
	# Icons are authored larger than their UI size; mipmapped filtering keeps
	# thin strokes readable when they are minified into a badge.
	tex.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	tex.custom_minimum_size = Vector2(px, px)
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tex


static func make_stat_chip(icon_path: String, value: String, color: Color = COLOR_TEXT,
		font_size: int = 16) -> PanelContainer:
	var panel := PanelContainer.new()
	var sb := panel_style(Color(0.03, 0.06, 0.11, 0.78), with_alpha(color, 0.55), 9, 1)
	sb.content_margin_left = 8
	sb.content_margin_right = 10
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	panel.add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	panel.add_child(row)
	row.add_child(make_icon(icon_path, font_size + 2))
	var l := make_label(value, font_size, color, true)
	row.add_child(l)
	return panel


static func make_separator(color: Color = COLOR_STROKE, height: int = 1) -> Control:
	var sep := ColorRect.new()
	sep.color = color
	sep.custom_minimum_size = Vector2(0, height)
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return sep


static func make_hspacer() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func make_vspacer() -> Control:
	var c := Control.new()
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func make_margin(margin: int = 12) -> MarginContainer:
	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, margin)
	return m


# --- Asset mapping -------------------------------------------------------
static func art_path_for_card(card: Dictionary) -> String:
	# Showcase fixtures may supply an alternate illustration without touching
	# the production catalog's ID-derived art files.
	var override_path := str(card.get("art_path", "")).strip_edges()
	if override_path.begins_with("res://") and ResourceLoader.exists(override_path):
		return override_path
	var card_id := str(card.get("id", ""))
	if card_id == "":
		card_id = str(card.get("card_id", ""))
	if card_id != "":
		var specific := "res://assets/cards/art_%s.png" % card_id
		if ResourceLoader.exists(specific):
			return specific
	var faction := str(card.get("faction", "NEUTRAL")).to_lower()
	var ctype := str(card.get("type", "unit")).to_lower()
	if ctype != "unit" and ctype != "technology":
		ctype = "unit"
	var path := "res://assets/cards/art_%s_%s.png" % [faction, ctype]
	if ResourceLoader.exists(path):
		return path
	return "res://assets/cards/art_neutral_unit.png"


static func faction_sigil_path(faction: String) -> String:
	var path := "res://assets/ui/cards/faction_%s.svg" % faction.to_lower()
	return path if ResourceLoader.exists(path) else "res://assets/ui/icon_card.png"


static func rarity_icon_path(rarity: String) -> String:
	var path := "res://assets/ui/rarity_%s.png" % rarity
	if ResourceLoader.exists(path):
		return path
	return "res://assets/ui/rarity_common.png"


static func commander_path(faction: String) -> String:
	var path := "res://assets/ui/commander_%s.png" % faction.to_lower()
	if ResourceLoader.exists(path):
		return path
	return "res://assets/ui/commander_une.png"


static func icon_path(name: String) -> String:
	var path := "res://assets/ui/icon_%s.png" % name
	if ResourceLoader.exists(path):
		return path
	return "res://assets/ui/icon_card.png"


# --- Global theme --------------------------------------------------------
static func build_theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font = font_semi()
	t.default_font_size = scale_font_size(18)
	t.set_color("font_color", "Label", COLOR_TEXT)
	t.set_constant("outline_size", "Label", 0)
	t.set_font("font", "RichTextLabel", font_regular())
	t.set_font_size("normal_font_size", "RichTextLabel", scale_font_size(16))
	# Buttons inherit a readable base; screens may still override variants.
	var btn_style := _button_palette("secondary")
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		t.set_stylebox(state, "Button", btn_style[state])
	t.set_color("font_color", "Button", COLOR_TEXT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color(0.6, 0.66, 0.76, 0.75))
	t.set_font("font", "Button", font_semi())
	t.set_font_size("font_size", "Button", scale_font_size(19))
	# Text inputs
	var le := panel_style(Color("0a1424"), COLOR_STROKE, 10, 1)
	le.content_margin_left = 14
	le.content_margin_right = 14
	t.set_stylebox("normal", "LineEdit", le)
	t.set_color("font_color", "LineEdit", COLOR_TEXT)
	t.set_color("font_placeholder_color", "LineEdit", COLOR_TEXT_FAINT)
	t.set_font("font", "LineEdit", font_semi())
	t.set_font_size("font_size", "LineEdit", scale_font_size(18))
	# Scrollbars
	var grabber := StyleBoxFlat.new()
	grabber.bg_color = Color(0.25, 0.4, 0.58, 0.65)
	grabber.set_corner_radius_all(4)
	t.set_stylebox("grabber", "VScrollBar", grabber)
	t.set_stylebox("grabber_highlight", "VScrollBar", grabber)
	t.set_stylebox("grabber_pressed", "VScrollBar", grabber)
	t.set_stylebox("scroll", "VScrollBar", StyleBoxEmpty.new())
	# Tooltips
	var tip := panel_style(Color("0a1424"), COLOR_CYAN, 8, 1)
	tip.content_margin_left = 10
	tip.content_margin_right = 10
	tip.content_margin_top = 6
	tip.content_margin_bottom = 6
	t.set_stylebox("panel", "TooltipPanel", tip)
	t.set_color("font_color", "TooltipLabel", COLOR_TEXT)
	t.set_font("font", "TooltipLabel", font_regular())
	_theme = t
	return t


static func apply_theme(root: Control) -> void:
	root.theme = build_theme()
	root.add_theme_font_override("font", font_semi())


## Adds a full-screen dark backdrop with subtle sci-fi dressing.
static func make_screen_background(bg_path: String, tint: Color = Color(0.01, 0.02, 0.05, 0.45)) -> Control:
	var layer := Control.new()
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tex := TextureRect.new()
	tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	if ResourceLoader.exists(bg_path):
		tex.texture = load(bg_path)
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(tex)
	var overlay := ColorRect.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.color = tint
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(overlay)
	return layer
