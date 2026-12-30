extends Node
## Builds the GLOWMEND UI theme once, in code, from the design tokens.
## Every screen's UI root sets `theme = UITheme.theme`.
##
## Type variations you can use on any control (theme_type_variation):
##   Buttons: PrimaryButton, SecondaryButton, GhostButton, TextButton, NavButton, IconButton, PlusButton
##   Labels:  DisplayLabel, TitleLabel, CapsLabel, MutedLabel
##   Panels:  GlassPanel, GoldGlassPanel

const FONT_DIR := "res://assets/fonts/"

var theme: Theme
var display_font: Font   # Fredoka 700 — logo, hero titles
var title_font: Font     # Fredoka 600 — buttons, card titles
var body_font: Font      # Nunito 700 — body text
var strong_font: Font    # Nunito 800 — labels, numbers
var caps_font: Font      # Nunito 800 + letter spacing — CAPS labels


func _init() -> void:
	# Fredoka sits a little low in its line box (tall ascender), so text in
	# buttons and pills looked off-centre. Nudge it up by 3.5% of the line height.
	display_font = _centred(load(FONT_DIR + "fredoka-latin-700-normal.woff2"), -0.035)
	title_font = _centred(load(FONT_DIR + "fredoka-latin-600-normal.woff2"), -0.035)
	body_font = load(FONT_DIR + "nunito-latin-700-normal.woff2")
	strong_font = load(FONT_DIR + "nunito-latin-800-normal.woff2")
	var caps := FontVariation.new()
	caps.base_font = strong_font
	caps.spacing_glyph = 1
	caps_font = caps
	theme = _build()


func _centred(base: Font, offset: float) -> Font:
	var v := FontVariation.new()
	v.base_font = base
	v.baseline_offset = offset
	return v


const TEXT_HALO := Color(0.04, 0.03, 0.12, 0.55)


## Buttons drawn without a solid fill (text-only, ghost, nav) get the same
## halo as labels; buttons on gold or cyan keep their clean text.
func _halo(t: Theme, type: String) -> void:
	t.set_color("font_shadow_color", type, TEXT_HALO)
	t.set_constant("shadow_offset_x", type, 0)
	t.set_constant("shadow_offset_y", type, 1)
	t.set_constant("shadow_outline_size", type, 4)


## Slim, rounded scrollbars in the app's colours: an almost invisible track
## and a soft lavender pill that turns cyan while dragged. No arrow buttons.
func _scrollbars(t: Theme) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Palette.with_alpha(Palette.CLOUD, 0.05)
	track.set_corner_radius_all(3)
	track.content_margin_left = 3
	track.content_margin_right = 3
	var pill := func(c: Color) -> StyleBoxFlat:
		var g := StyleBoxFlat.new()
		g.bg_color = c
		g.set_corner_radius_all(3)
		g.content_margin_left = 3
		g.content_margin_right = 3
		g.content_margin_top = 14   # a short bar never shrinks to a dot
		g.content_margin_bottom = 14
		return g
	var empty := ImageTexture.create_from_image(Image.create(1, 1, false, Image.FORMAT_RGBA8))
	for type in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", type, track)
		t.set_stylebox("scroll_focus", type, track)
		t.set_stylebox("grabber", type, pill.call(Palette.with_alpha(Palette.LAVENDER, 0.45)))
		t.set_stylebox("grabber_highlight", type, pill.call(Palette.with_alpha(Palette.LAVENDER, 0.7)))
		t.set_stylebox("grabber_pressed", type, pill.call(Palette.with_alpha(Palette.CYAN, 0.85)))
		for ic in ["increment", "increment_highlight", "increment_pressed",
				"decrement", "decrement_highlight", "decrement_pressed"]:
			t.set_icon(ic, type, empty)
	# Room between the content and the bar, so cards never touch it.
	var sc := StyleBoxEmpty.new()
	t.set_stylebox("panel", "ScrollContainer", sc)
	t.set_constant("scrollbar_h_separation", "ScrollContainer", 6)
	t.set_constant("scrollbar_v_separation", "ScrollContainer", 6)


func _build() -> Theme:
	var t := Theme.new()
	t.default_font = body_font
	t.default_font_size = 15

	# --- Labels -------------------------------------------------------------
	t.set_color("font_color", "Label", Palette.CLOUD)
	# Every label carries a soft dark halo, so text stays readable over any
	# background: the bright sky world, light islands or the darkest night.
	t.set_color("font_shadow_color", "Label", TEXT_HALO)
	t.set_constant("shadow_offset_x", "Label", 0)
	t.set_constant("shadow_offset_y", "Label", 1)
	t.set_constant("shadow_outline_size", "Label", 4)
	_variation(t, "DisplayLabel", "Label")
	t.set_font("font", "DisplayLabel", display_font)
	t.set_font_size("font_size", "DisplayLabel", 30)
	_variation(t, "TitleLabel", "Label")
	t.set_font("font", "TitleLabel", title_font)
	t.set_font_size("font_size", "TitleLabel", 18)
	_variation(t, "CapsLabel", "Label")
	t.set_font("font", "CapsLabel", caps_font)
	t.set_font_size("font_size", "CapsLabel", 11)
	t.set_color("font_color", "CapsLabel", Palette.LAVENDER)
	_variation(t, "MutedLabel", "Label")
	t.set_color("font_color", "MutedLabel", Palette.TEXT_2)

	# --- Panels -------------------------------------------------------------
	t.set_stylebox("panel", "PanelContainer", UIKit.glass_box(20))
	_variation(t, "GlassPanel", "PanelContainer")
	t.set_stylebox("panel", "GlassPanel", UIKit.glass_box(20))
	_variation(t, "GoldGlassPanel", "PanelContainer")
	t.set_stylebox("panel", "GoldGlassPanel", UIKit.glass_box(20, Palette.with_alpha(Palette.GOLD, 0.55)))

	# --- Base button (glass) ------------------------------------------------
	t.set_font("font", "Button", title_font)
	t.set_font_size("font_size", "Button", 17)
	t.set_constant("icon_max_width", "Button", 24)
	t.set_constant("h_separation", "Button", 10)
	_button_colors(t, "Button", Palette.CLOUD, Palette.CLOUD)
	_button_boxes(t, "Button",
		UIKit.box(Palette.with_alpha(Palette.CLOUD, 0.06), 16, Palette.with_alpha(Palette.CLOUD, 0.2), 1),
		UIKit.box(Palette.with_alpha(Palette.CLOUD, 0.12), 16, Palette.with_alpha(Palette.CLOUD, 0.3), 1))
	t.set_stylebox("focus", "Button", UIKit.focus_box(16))

	# Primary — warm gold with a pressable bottom edge.
	_variation(t, "PrimaryButton", "Button")
	var p_normal := UIKit.box(Palette.GOLD, 18, Palette.GOLD_DEEP, 0, Palette.with_alpha(Palette.GOLD, 0.35), 14)
	p_normal.border_width_bottom = 5
	# Centre the label on the gold face, not on face + pressable edge.
	p_normal.content_margin_bottom = 15
	var p_hover := p_normal.duplicate() as StyleBoxFlat
	p_hover.bg_color = Palette.GOLD_LIGHT
	var p_pressed := p_normal.duplicate() as StyleBoxFlat
	p_pressed.bg_color = Color(0.949, 0.725, 0.294)
	p_pressed.border_width_bottom = 1
	p_pressed.content_margin_top = 14
	p_pressed.content_margin_bottom = 11
	p_pressed.shadow_size = 6
	t.set_stylebox("normal", "PrimaryButton", p_normal)
	t.set_stylebox("hover", "PrimaryButton", p_hover)
	t.set_stylebox("pressed", "PrimaryButton", p_pressed)
	t.set_stylebox("hover_pressed", "PrimaryButton", p_pressed)
	t.set_stylebox("disabled", "PrimaryButton", UIKit.box(Palette.with_alpha(Palette.CLOUD, 0.06), 18, Palette.with_alpha(Palette.CLOUD, 0.1), 1))
	t.set_stylebox("focus", "PrimaryButton", UIKit.focus_box(18))
	_button_colors(t, "PrimaryButton", Palette.ON_GOLD, Palette.ON_GOLD)
	t.set_color("font_disabled_color", "PrimaryButton", Palette.TEXT_3)
	t.set_font_size("font_size", "PrimaryButton", 19)

	# Secondary — cyan outline.
	_variation(t, "SecondaryButton", "Button")
	# A solid dark fill (not see-through), so the cyan text and border read
	# over the brightest world too.
	_button_boxes(t, "SecondaryButton",
		UIKit.box(Color(0.10, 0.13, 0.28, 0.92), 16, Palette.with_alpha(Palette.CYAN, 0.75), 2),
		UIKit.box(Color(0.13, 0.20, 0.36, 0.95), 16, Palette.CYAN, 2))
	_button_colors(t, "SecondaryButton", Palette.AQUA, Palette.AQUA)

	# Ghost — translucent glass.
	_variation(t, "GhostButton", "Button")
	_button_boxes(t, "GhostButton",
		UIKit.box(Palette.with_alpha(Palette.CLOUD, 0.06), 16, Palette.with_alpha(Palette.CLOUD, 0.2), 1),
		UIKit.box(Palette.with_alpha(Palette.CLOUD, 0.14), 16, Palette.with_alpha(Palette.CLOUD, 0.35), 1))
	_button_colors(t, "GhostButton", Palette.CLOUD, Palette.CLOUD)

	# Text — no background (Skip, Maybe later).
	_variation(t, "TextButton", "Button")
	var empty := StyleBoxEmpty.new()
	empty.content_margin_left = 8
	empty.content_margin_right = 8
	for s in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		t.set_stylebox(s, "TextButton", empty)
	t.set_font("font", "TextButton", strong_font)
	t.set_font_size("font_size", "TextButton", 15)
	_button_colors(t, "TextButton", Palette.AQUA, Palette.CLOUD)

	# Nav — glass tile with icon above the label.
	_variation(t, "NavButton", "Button")
	_button_boxes(t, "NavButton", UIKit.glass_box(18), UIKit.glass_box(18, Palette.with_alpha(Palette.CYAN, 0.6)))
	t.set_font("font", "NavButton", strong_font)
	t.set_font_size("font_size", "NavButton", 12)
	_button_colors(t, "NavButton", Color(0.863, 0.847, 0.961), Palette.CLOUD)

	# Icon — square glass button.
	_variation(t, "IconButton", "Button")
	_button_boxes(t, "IconButton", UIKit.glass_box(14), UIKit.glass_box(14, Palette.with_alpha(Palette.CYAN, 0.6)))

	# Plus — small round button inside currency pills.
	_variation(t, "PlusButton", "Button")
	_button_boxes(t, "PlusButton", UIKit.box(Palette.CYAN, 11), UIKit.box(Palette.AQUA, 11))
	t.set_font("font", "PlusButton", display_font)
	t.set_font_size("font_size", "PlusButton", 16)
	for c in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color"]:
		t.set_color(c, "PlusButton", Color(0.055, 0.173, 0.227))
	_button_colors(t, "PlusButton", Palette.MIDNIGHT, Palette.MIDNIGHT)

	# --- Progress bars ------------------------------------------------------
	t.set_stylebox("background", "ProgressBar", UIKit.box(Palette.with_alpha(Palette.CLOUD, 0.12), 4))
	t.set_stylebox("fill", "ProgressBar", UIKit.box(Palette.CYAN, 4, Color(0, 0, 0, 0), 0, Palette.with_alpha(Palette.CYAN, 0.5), 6))
	for type in ["GhostButton", "TextButton", "NavButton", "SecondaryButton"]:
		if t.is_type_variation(type, "Button"):
			_halo(t, type)
	_scrollbars(t)
	return t


func _variation(t: Theme, type_name: String, base: String) -> void:
	t.set_type_variation(type_name, base)


func _button_boxes(t: Theme, type: String, normal: StyleBox, pressed: StyleBox) -> void:
	t.set_stylebox("normal", type, normal)
	t.set_stylebox("hover", type, normal)
	t.set_stylebox("pressed", type, pressed)
	t.set_stylebox("hover_pressed", type, pressed)
	# Disabled keeps a dark fill (only the border and text fade), so a
	# greyed-out button is still visible over light backgrounds.
	var disabled := normal.duplicate() as StyleBox
	if disabled is StyleBoxFlat:
		var d := disabled as StyleBoxFlat
		d.bg_color = Color(0.10, 0.10, 0.22, 0.8)
		d.border_color = Palette.with_alpha(d.border_color, d.border_color.a * 0.4)
	t.set_stylebox("disabled", type, disabled)


func _button_colors(t: Theme, type: String, normal: Color, pressed: Color) -> void:
	for c in ["font_color", "font_hover_color", "font_focus_color"]:
		t.set_color(c, type, normal)
	for c in ["font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(c, type, pressed)
	t.set_color("font_disabled_color", type, Palette.TEXT_3)
	for c in ["icon_normal_color", "icon_hover_color", "icon_focus_color"]:
		t.set_color(c, type, normal)
	for c in ["icon_pressed_color", "icon_hover_pressed_color"]:
		t.set_color(c, type, pressed)
	t.set_color("icon_disabled_color", type, Palette.TEXT_3)
