class_name UIKit
extends RefCounted
## Small helpers that build GLOWMEND UI pieces in code, so every screen
## uses the same styles, spacing and press feedback.

const ICON_DIR := "res://assets/icons/"


# --- Style boxes ------------------------------------------------------------

static func box(bg: Color, radius: int, border := Color(0, 0, 0, 0), border_width := 0,
		shadow := Color(0, 0, 0, 0), shadow_size := 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.corner_detail = 10
	sb.border_color = border
	sb.set_border_width_all(border_width)
	sb.shadow_color = shadow
	sb.shadow_size = shadow_size
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb


static func glass_box(radius := 20, border := Palette.GLASS_BORDER) -> StyleBoxFlat:
	var sb := box(Palette.GLASS, radius, border, 1, Color(0, 0, 0, 0.3), 12)
	sb.shadow_offset = Vector2(0, 6)
	return sb


static func focus_box(radius: int) -> StyleBoxFlat:
	var sb := box(Color(0, 0, 0, 0), radius, Palette.AQUA, 2)
	sb.draw_center = false
	sb.expand_margin_left = 3
	sb.expand_margin_right = 3
	sb.expand_margin_top = 3
	sb.expand_margin_bottom = 3
	return sb


static func margins(sb: StyleBoxFlat, h: float, v: float) -> StyleBoxFlat:
	sb.content_margin_left = h
	sb.content_margin_right = h
	sb.content_margin_top = v
	sb.content_margin_bottom = v
	return sb


# --- Layout -----------------------------------------------------------------

static func full_rect(c: Control) -> Control:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c


## Creates a CanvasLayer + full-screen themed Control under `owner`.
static func ui_root(owner: Node, layer := 1) -> Control:
	var canvas := CanvasLayer.new()
	canvas.layer = layer
	owner.add_child(canvas)
	var root := Control.new()
	root.name = "UI"
	root.theme = UITheme.theme
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(root)
	full_rect(root)
	return root


## Top and bottom insets (in UI units) that keep content out of the
## status bar, camera cut-outs and the gesture bar.
static func safe_insets(node: CanvasItem) -> Vector2:
	var top := 0.0
	var bottom := 0.0
	if OS.has_feature("mobile"):
		var win := Vector2(DisplayServer.window_get_size())
		var vp := node.get_viewport_rect().size
		if win.y > 0.0:
			var k := vp.y / win.y
			var safe := DisplayServer.get_display_safe_area()
			top = safe.position.y * k
			bottom = (win.y - float(safe.end.y)) * k
	return Vector2(maxf(top + 8.0, 40.0), maxf(bottom + 8.0, 20.0))


## Full-screen MarginContainer that respects safe areas and 16 px side margins.
static func safe_box(parent: Control, side := 16) -> MarginContainer:
	var m := MarginContainer.new()
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(m)
	full_rect(m)
	var insets := safe_insets(parent)
	# On tablets and foldables keep the phone layout's width, centred.
	var extra := maxi(0, int((parent.get_viewport_rect().size.x - MAX_CONTENT_WIDTH) * 0.5))
	m.add_theme_constant_override("margin_left", side + extra)
	m.add_theme_constant_override("margin_right", side + extra)
	m.add_theme_constant_override("margin_top", int(insets.x))
	m.add_theme_constant_override("margin_bottom", int(insets.y))
	return m


static func vbox(sep := 12) -> VBoxContainer:
	var b := VBoxContainer.new()
	b.add_theme_constant_override("separation", sep)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


static func hbox(sep := 8) -> HBoxContainer:
	var b := HBoxContainer.new()
	b.add_theme_constant_override("separation", sep)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


static func spacer(min_height := 0.0, expand := true) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.custom_minimum_size = Vector2(0, min_height)
	if expand:
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


# --- Text -------------------------------------------------------------------

static func label(text: String, size := 15, variation := "", color := Color(0, 0, 0, 0)) -> Label:
	var l := Label.new()
	l.text = text
	if variation != "":
		l.theme_type_variation = variation
	l.add_theme_font_size_override("font_size", size)
	if color.a > 0.0:
		l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Labels next to icons in rows sit in the middle of the row, not at the top.
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


static func paragraph(text: String, size := 16, color := Palette.TEXT_2) -> Label:
	var l := label(text, size, "MutedLabel", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_constant_override("line_spacing", 4)
	return l


static func glow(l: Label, c: Color, size := 10) -> Label:
	l.add_theme_color_override("font_shadow_color", Palette.with_alpha(c, 0.45))
	l.add_theme_constant_override("shadow_outline_size", size)
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 0)
	return l


# --- Icons & buttons --------------------------------------------------------

static func icon(icon_name: String) -> Texture2D:
	return load(ICON_DIR + icon_name + ".svg") as Texture2D


static func icon_rect(icon_name: String, size := 24.0, tint := Color.WHITE) -> TextureRect:
	var r := TextureRect.new()
	r.texture = icon(icon_name)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(size, size)
	r.modulate = tint
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func button(text: String, variation := "PrimaryButton", icon_name := "", height := 52.0,
		sound := "tap") -> Button:
	var b := Button.new()
	b.text = text
	b.theme_type_variation = variation
	b.custom_minimum_size = Vector2(0, height)
	b.focus_mode = Control.FOCUS_NONE
	if icon_name != "":
		b.icon = icon(icon_name)
	if text == "":
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center_contents(b)
	add_press_feedback(b)
	if sound != "":
		b.pressed.connect(func() -> void: Sound.play(sound))
	return b


## Widest the content column gets (wider screens add space at the sides).
const MAX_CONTENT_WIDTH := 540
const _STATES: Array[String] = ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]


## Keeps a button's icon and text centered as one group. (Godot pins the icon
## to the far edge and centers only the text, which looks off-center.)
## The icon is taken over and drawn right beside the text, and the text is
## shifted by exactly the icon's width with a fixed margin. Nothing depends on
## the button's current size, so layouts never grow or jump because of it.
static func center_contents(b: Button) -> void:
	# Styles come from the screen's theme, so wait until the button is on screen.
	if b.is_inside_tree():
		_capture_icon(b)
	else:
		b.ready.connect(func() -> void: _capture_icon(b), CONNECT_ONE_SHOT)
	b.draw.connect(func() -> void: _draw_centered(b))


## Moves the button's icon (if it has text too) into our own drawing and
## shifts the text by the icon's width. Safe to call again after the icon changes.
static func _capture_icon(b: Button) -> void:
	if b.icon == null or b.text == "" or b.vertical_icon_alignment != VERTICAL_ALIGNMENT_CENTER:
		return
	var right := b.icon_alignment == HORIZONTAL_ALIGNMENT_RIGHT
	var tex := b.icon
	var shift := _icon_size(b, tex).x + float(b.get_theme_constant("h_separation"))
	b.set_meta("_icon", tex)
	b.set_meta("_icon_right", right)
	b.icon = null
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	for state in _STATES:
		if not b.has_theme_stylebox(state):
			continue
		var base: StyleBox = b.get_meta("_base_" + state) if b.has_meta("_base_" + state) else b.get_theme_stylebox(state)
		b.set_meta("_base_" + state, base)
		var copy := base.duplicate() as StyleBox
		if right:
			copy.content_margin_right = base.get_margin(SIDE_RIGHT) + shift
		else:
			copy.content_margin_left = base.get_margin(SIDE_LEFT) + shift
		b.add_theme_stylebox_override(state, copy)


static func _icon_size(b: Button, icon_tex: Texture2D) -> Vector2:
	var sz := Vector2(icon_tex.get_size())
	var max_w := b.get_theme_constant("icon_max_width")
	if max_w > 0 and sz.x > max_w:
		sz *= float(max_w) / sz.x
	var sb := b.get_theme_stylebox("normal")
	var inner_h := b.custom_minimum_size.y - (sb.get_margin(SIDE_TOP) + sb.get_margin(SIDE_BOTTOM) if sb else 0.0)
	if inner_h > 4.0 and sz.y > inner_h:
		sz *= inner_h / sz.y
	return sz


static func _draw_centered(b: Button) -> void:
	# Icon-only buttons: Godot can center those itself.
	if b.text == "":
		if b.icon != null and b.icon_alignment == HORIZONTAL_ALIGNMENT_LEFT:
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if not b.has_meta("_icon"):
			return
	if b.vertical_icon_alignment != VERTICAL_ALIGNMENT_CENTER:
		return   # stacked icon-over-text buttons are already centered
	# A new icon was set after creation: take it over (this redraws the button).
	if b.icon != null and b.text != "":
		(func() -> void: _capture_icon(b)).call_deferred()
		return
	if not b.has_meta("_icon"):
		return
	var icon_tex: Texture2D = b.get_meta("_icon")
	var sz := _icon_size(b, icon_tex)
	var color_name := "icon_normal_color"
	match b.get_draw_mode():
		BaseButton.DRAW_PRESSED:
			color_name = "icon_pressed_color"
		BaseButton.DRAW_HOVER:
			color_name = "icon_hover_color"
		BaseButton.DRAW_HOVER_PRESSED:
			color_name = "icon_hover_pressed_color"
		BaseButton.DRAW_DISABLED:
			color_name = "icon_disabled_color"
	var tint := b.get_theme_color(color_name)
	# Centre the icon on the same band as the text (inside the content
	# margins of the current state, e.g. above a primary button's edge).
	var state := {BaseButton.DRAW_PRESSED: "pressed", BaseButton.DRAW_HOVER: "hover",
		BaseButton.DRAW_HOVER_PRESSED: "hover_pressed", BaseButton.DRAW_DISABLED: "disabled"}.get(b.get_draw_mode(), "normal") as String
	var cur := b.get_theme_stylebox(state)
	var top := cur.get_margin(SIDE_TOP) if cur else 0.0
	var bottom := cur.get_margin(SIDE_BOTTOM) if cur else 0.0
	var y := top + (b.size.y - top - bottom - sz.y) * 0.5
	if b.text == "":
		b.draw_texture_rect(icon_tex, Rect2(Vector2((b.size.x - sz.x) * 0.5, y), sz), false, tint)
		return
	var font := b.get_theme_font("font")
	var text_w := font.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x
	var sb := b.get_theme_stylebox("normal")
	var left := sb.get_margin(SIDE_LEFT) if sb else 0.0
	var right_m := sb.get_margin(SIDE_RIGHT) if sb else 0.0
	var avail := b.size.x - left - right_m
	var text_left := left + maxf(0.0, (avail - text_w) * 0.5)
	var sep := float(b.get_theme_constant("h_separation"))
	var x := text_left - sep - sz.x
	if bool(b.get_meta("_icon_right", false)):
		x = text_left + minf(text_w, avail) + sep
	b.draw_texture_rect(icon_tex, Rect2(Vector2(x, y), sz), false, tint)


## Square glass back button with the "back" sound.
static func back_button(on_press: Callable) -> Button:
	var b := button("", "IconButton", "back", 44, "back")
	b.custom_minimum_size = Vector2(44, 44)
	b.tooltip_text = "Back"
	b.pressed.connect(on_press)
	return b


## Standard screen header: back button, title, optional control on the right.
static func header(title: String, on_back: Callable, right: Control = null) -> HBoxContainer:
	var row := hbox(12)
	row.custom_minimum_size = Vector2(0, 52)
	row.add_child(back_button(on_back))
	var t := label(title, 24, "DisplayLabel")
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(t)
	if right:
		right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(right)
	return row


## Small glass pill with an icon and a value, e.g. stars "8 / 240".
static func stat_pill(icon_name: String, text: String, tint := Color.WHITE) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", margins(glass_box(17), 10, 6))
	var row := hbox(6)
	p.add_child(row)
	row.add_child(icon_rect(icon_name, 16, tint))
	var l := label(text, 14)
	l.add_theme_font_override("font", UITheme.strong_font)
	l.name = "Value"
	row.add_child(l)
	return p


## Three stars, filled up to `count`.
static func star_row(count: int, size := 16.0, sep := 1) -> HBoxContainer:
	var row := hbox(sep)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in 3:
		var s := icon_rect("star", size, Color.WHITE if i < count else Color(1, 1, 1, 0.22))
		row.add_child(s)
	return row


## Squash-and-release scale on press (80 ms), per the motion spec.
static func add_press_feedback(c: Control, amount := 0.95) -> void:
	c.resized.connect(func() -> void: c.pivot_offset = c.size * 0.5)
	if c is BaseButton:
		var b := c as BaseButton
		b.button_down.connect(func() -> void: _scale_to(c, amount))
		b.button_up.connect(func() -> void: _scale_to(c, 1.0))


static func _scale_to(c: Control, s: float) -> void:
	var t := c.create_tween()
	t.tween_property(c, "scale", Vector2(s, s), 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


static func panel(variation := "GlassPanel", radius := -1, h := 14.0, v := 12.0) -> PanelContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = variation
	if radius >= 0:
		var border := Palette.GLASS_BORDER
		if variation == "GoldGlassPanel":
			border = Palette.with_alpha(Palette.GOLD, 0.55)
		p.add_theme_stylebox_override("panel", margins(glass_box(radius, border), h, v))
	return p


## A small pill showing a currency amount with a "+" button.
## Returns {"root": PanelContainer, "label": Label, "plus": Button}.
static func currency_pill(icon_name: String, amount: String, plus_color: Color) -> Dictionary:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", margins(glass_box(17), 6, 4))
	var row := hbox(6)
	p.add_child(row)
	row.add_child(icon_rect(icon_name, 18))
	var l := label(amount, 14)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(l)
	var plus := Button.new()
	# A drawn "+" icon rather than a "+" character: glyphs sit on the text
	# baseline and never look quite centred in a small circle.
	plus.icon = icon("plus")
	plus.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plus.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	plus.add_theme_constant_override("icon_max_width", 12)
	plus.theme_type_variation = "PlusButton"
	plus.custom_minimum_size = Vector2(24, 24)
	plus.focus_mode = Control.FOCUS_NONE
	var sb := box(plus_color, 12)
	margins(sb, 0, 0)
	plus.add_theme_stylebox_override("normal", sb)
	plus.add_theme_stylebox_override("hover", sb)
	row.add_child(plus)
	add_press_feedback(plus, 0.85)
	plus.pressed.connect(func() -> void: Sound.play("tap"))
	return {"root": p, "label": l, "plus": plus}


## Short wallet numbers so pills never outgrow the screen: 950, 9,999, 12.4K, 1.2M.
static func compact(n: int) -> String:
	if n >= 1000000:
		return "%.1fM" % (n / 1000000.0)
	if n >= 10000:
		return "%.1fK" % (n / 1000.0)
	var t := str(n)
	return t.substr(0, t.length() - 3) + "," + t.substr(t.length() - 3) if n >= 1000 else t


static func progress_bar(value: float, height := 6.0, fill := Palette.CYAN) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.min_value = 0
	bar.max_value = 100
	bar.value = value
	bar.custom_minimum_size = Vector2(0, height)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if fill != Palette.CYAN:
		bar.add_theme_stylebox_override("fill", box(fill, int(height * 0.5)))
	return bar


## Page dots for onboarding / banners. Returns the HBox; call set_dots() to update.
static func dots(count: int) -> HBoxContainer:
	var row := hbox(8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in count:
		var d := Panel.new()
		d.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(d)
	set_dots(row, 0)
	return row


static func set_dots(row: HBoxContainer, active: int, done_color := Palette.with_alpha(Palette.CYAN, 0.5)) -> void:
	var i := 0
	for d in row.get_children():
		var p := d as Panel
		var on := i == active
		var col := Palette.CYAN if on else (done_color if i < active else Palette.with_alpha(Palette.CLOUD, 0.25))
		var sb := box(col, 4, Color(0, 0, 0, 0), 0, Palette.with_alpha(Palette.CYAN, 0.6) if on else Color(0, 0, 0, 0), 8 if on else 0)
		p.add_theme_stylebox_override("panel", sb)
		var target := Vector2(28 if on else 8, 8)
		p.create_tween().tween_property(p, "custom_minimum_size", target, 0.25).set_trans(Tween.TRANS_CUBIC)
		i += 1


## Makes a whole panel tappable: adds an invisible full-size button on top,
## plus the shared press feedback. Returns the button.
## Makes a ScrollContainer scroll by dragging anywhere on its content, cards
## and buttons included. Godot gives a press to the button under the finger and
## stops it there, so lists full of cards (Shop skins and lights) barely
## scrolled. Here every control inside lets the drag through to the list, and
## a press that turns into a scroll (finger moved more than DRAG_SLOP) is not
## treated as a tap. Content added later is handled too.
const DRAG_SLOP := 12.0


static func scroll_friendly(scroll: ScrollContainer) -> void:
	scroll.scroll_deadzone = int(DRAG_SLOP)
	var on_added := func(n: Node) -> void:
		if n is Control and scroll.is_ancestor_of(n):
			_let_drag_through(n as Control)
	scroll.tree_entered.connect(func() -> void:
		for n in scroll.find_children("*", "Control", true, false):
			_let_drag_through(n as Control)
		if not scroll.get_tree().node_added.is_connected(on_added):
			scroll.get_tree().node_added.connect(on_added))
	scroll.tree_exiting.connect(func() -> void:
		if scroll.get_tree().node_added.is_connected(on_added):
			scroll.get_tree().node_added.disconnect(on_added))


static func _let_drag_through(c: Control) -> void:
	if c is ScrollBar or c.has_meta("_drag_ok"):
		return
	c.set_meta("_drag_ok", true)
	if c.mouse_filter == Control.MOUSE_FILTER_STOP:
		c.mouse_filter = Control.MOUSE_FILTER_PASS
	if c is BaseButton:
		var b := c as BaseButton
		b.gui_input.connect(_guard_drag.bind(b))


## Cancels a button's tap when the finger moved: the press was a scroll.
static func _guard_drag(event: InputEvent, b: BaseButton) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			b.set_meta("_down_at", mb.global_position)
			b.set_meta("_dragged", false)
		elif bool(b.get_meta("_dragged", false)):
			# Swallow the release so the button doesn't fire, and reset its look.
			b.get_viewport().set_input_as_handled()
			var was := b.disabled
			b.disabled = true
			b.set_deferred("disabled", was)
			b.set_meta("_dragged", false)
	elif event is InputEventMouseMotion and b.has_meta("_down_at"):
		var mm := event as InputEventMouseMotion
		if mm.button_mask & MOUSE_BUTTON_MASK_LEFT \
				and mm.global_position.distance_to(b.get_meta("_down_at")) > DRAG_SLOP:
			b.set_meta("_dragged", true)


static func make_tappable(p: Control, on_tap: Callable, accessible_name := "", sound := "tap") -> Button:
	var b := Button.new()
	b.theme_type_variation = "TextButton"
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = accessible_name
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	p.add_child(b)
	if sound != "":
		b.pressed.connect(func() -> void: Sound.play(sound))
	b.pressed.connect(on_tap)
	p.resized.connect(func() -> void: p.pivot_offset = p.size * 0.5)
	b.button_down.connect(func() -> void: _scale_to(p, 0.97))
	b.button_up.connect(func() -> void: _scale_to(p, 1.0))
	return b


## A little burst of glowing sparks at a point (reward feedback).
static func burst(root: Control, at: Vector2, count := 12) -> void:
	for i in count:
		var s := Panel.new()
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var col := Palette.GOLD if i % 2 == 0 else Palette.CYAN
		s.add_theme_stylebox_override("panel", box(col, 4, Color(0, 0, 0, 0), 0, Palette.with_alpha(col, 0.7), 6))
		s.size = Vector2(7, 7)
		root.add_child(s)
		s.global_position = at
		var dir := Vector2.from_angle(TAU * float(i) / float(count) + randf() * 0.4) * randf_range(40, 90)
		var t := s.create_tween().set_parallel(true)
		t.tween_property(s, "global_position", at + dir, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		t.tween_property(s, "modulate:a", 0.0, 0.6).set_delay(0.15)
		t.chain().tween_callback(s.queue_free)


## Runs `fn` after `seconds`, but only while `owner` still exists (safe across scene changes).
static func later(owner: Node, seconds: float, fn: Callable) -> void:
	owner.create_tween().tween_callback(fn).set_delay(seconds)


static func format_duration(seconds: int) -> String:
	return "%02d:%02d:%02d" % [seconds / 3600, (seconds % 3600) / 60, seconds % 60]


# --- Modal --------------------------------------------------------------------

## Simple confirmation dialog over a dimmed screen. Gold button = the safe choice.
static func confirm(parent: Control, title: String, body: String, safe_text: String,
		other_text: String, on_other: Callable, on_safe := Callable()) -> Control:
	var dim := ColorRect.new()
	dim.color = Palette.DIM
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(dim)
	full_rect(dim)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.add_child(center)
	full_rect(center)
	var card := PanelContainer.new()
	var sb := margins(glass_box(26), 20, 20)
	sb.bg_color = Palette.GLASS_STRONG
	card.add_theme_stylebox_override("panel", sb)
	card.custom_minimum_size = Vector2(310, 0)
	center.add_child(card)
	var col := vbox(10)
	card.add_child(col)
	var t := label(title, 22, "TitleLabel")
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(t)
	col.add_child(paragraph(body, 14))
	col.add_child(spacer(4, false))
	var safe := button(safe_text, "PrimaryButton", "", 50)
	var other := button(other_text, "GhostButton", "", 50)
	col.add_child(safe)
	col.add_child(other)
	safe.pressed.connect(func() -> void:
		dim.queue_free()
		if on_safe.is_valid():
			on_safe.call())
	other.pressed.connect(func() -> void:
		dim.queue_free()
		on_other.call())
	dim.modulate.a = 0.0
	dim.create_tween().tween_property(dim, "modulate:a", 1.0, 0.18)
	return dim
