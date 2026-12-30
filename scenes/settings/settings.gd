extends Node
## O · Settings: sound and feel, graphics quality, purchases and support,
## and Reset Progress (O2: type RESET to confirm; purchases are kept).

const HOME := "res://scenes/home/home.tscn"
const QUALITY_NOTES := {
	"Low": "Best for battery. Fewer particles, no bloom.",
	"Medium": "Balanced. Light bloom, no soft shadows.",
	"High": "Full bloom, glow and soft shadows.",
}

var _ui: Control
var _quality_buttons: Dictionary = {}
var _quality_note: Label
var _dialog: Control


func _ready() -> void:
	Sound.music("home")
	var stage := Stage.new()
	add_child(stage)
	stage.add_motes(24, Vector3(4, 5, 3), Vector3(0, 0, -2))
	stage.frame(Vector3(0, 0, -3), 6.0, 0.5, 12.0, 6.0)
	_build_ui()
	Billing.purchase_finished.connect(_on_purchase_finished)


func _on_purchase_finished(_id: String, ok: bool, msg: String) -> void:
	Toast.say(msg, "gold" if ok else "lavender")


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _dialog:
			_dialog.queue_free()
			_dialog = null
		else:
			Router.go(HOME)


func _build_ui() -> void:
	_ui = UIKit.ui_root(self)
	var safe := UIKit.safe_box(_ui, 16)
	var outer := UIKit.vbox(12)
	safe.add_child(outer)
	outer.add_child(UIKit.header("Settings", func() -> void: Router.go(HOME)))
	var scroll := ScrollContainer.new()
	UIKit.scroll_friendly(scroll)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(scroll)
	var col := UIKit.vbox(10)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(col)

	col.add_child(_section("SOUND & FEEL"))
	var sound := _group()
	sound.add_child(_toggle("Music", GameState.music_on, func(on: bool) -> void:
		GameState.set_audio(on, GameState.sfx_on)))
	sound.add_child(_toggle("Sound effects", GameState.sfx_on, func(on: bool) -> void:
		GameState.set_audio(GameState.music_on, on)))
	sound.add_child(_toggle("Vibration", GameState.vibe_on, func(on: bool) -> void:
		GameState.set_vibration(on)
		if on and OS.has_feature("mobile"):
			Input.vibrate_handheld(30)))
	col.add_child(sound.get_parent())

	col.add_child(_section("DISPLAY"))
	var display := _group()
	# Label on its own line, then three equal buttons: fits any screen width.
	var ql := UIKit.label("Graphics quality", 15)
	ql.custom_minimum_size = Vector2(0, 36)
	ql.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	display.add_child(ql)
	var seg := UIKit.hbox(6)
	for q in ["Low", "Medium", "High"]:
		var b := UIKit.button(q, "TextButton", "", 36, "tap")
		b.add_theme_font_size_override("font_size", 14)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_set_quality.bind(q))
		_quality_buttons[q] = b
		seg.add_child(b)
	display.add_child(seg)
	_quality_note = UIKit.label("", 12, "MutedLabel")
	_quality_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	display.add_child(_quality_note)
	col.add_child(display.get_parent())
	_style_quality()

	col.add_child(_section("PURCHASES & SUPPORT"))
	var links := _group()
	if GameState.no_ads:
		links.add_child(_info_row("Remove Ads", "Owned · thank you!"))
	links.add_child(_link_row("Restore Purchases", Billing.restore))
	links.add_child(_link_row("Help & Support", func() -> void:
		OS.shell_open("mailto:%s?subject=Glowmend%%20help%%20(%s)" % [ServiceConfig.SUPPORT_EMAIL, GameState.player_id])))
	links.add_child(_link_row("Privacy Policy", func() -> void: OS.shell_open(ServiceConfig.PRIVACY_URL)))
	# Players in the EEA, UK and Switzerland must be able to change their ad
	# consent at any time; Google says when this applies.
	if Ads.privacy_options_required():
		links.add_child(_link_row("Privacy Choices (ads)", Ads.show_privacy_options))
	links.add_child(_link_row("Terms of Service", func() -> void: OS.shell_open(ServiceConfig.TERMS_URL)))
	col.add_child(links.get_parent())

	var reset := UIKit.button("Reset Progress…", "TextButton", "", 44, "tap")
	reset.add_theme_color_override("font_color", Palette.LAVENDER)
	reset.pressed.connect(_ask_reset)
	col.add_child(reset)
	var version := String(ProjectSettings.get_setting("application/config/version", "1.0.0"))
	var foot := UIKit.label("Glowmend %s · Player ID %s" % [version, GameState.player_id], 12, "", Palette.TEXT_3)
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(foot)


func _section(text: String) -> Label:
	var l := UIKit.label(text, 11, "CapsLabel", Palette.AQUA)
	return l


## A glass card holding rows. Returns the inner column; add the card itself
## with `col.get_parent()`.
func _group() -> VBoxContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UIKit.margins(UIKit.glass_box(20), 14, 6))
	var inner := UIKit.vbox(0)
	card.add_child(inner)
	return inner


func _toggle(text: String, on: bool, changed: Callable) -> Control:
	var row := UIKit.hbox(10)
	row.custom_minimum_size = Vector2(0, 48)
	var l := UIKit.label(text, 15)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(l)
	var sw := CheckButton.new()
	sw.button_pressed = on
	sw.focus_mode = Control.FOCUS_NONE
	sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sw.tooltip_text = text
	sw.toggled.connect(func(v: bool) -> void:
		changed.call(v)
		Sound.play("tap"))
	row.add_child(sw)
	return row


func _link_row(text: String, action: Callable) -> Control:
	var b := Button.new()
	b.theme_type_variation = "TextButton"
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 48)
	var row := UIKit.hbox(10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	UIKit.full_rect(row)
	var l := UIKit.label(text, 15)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(l)
	var chev := UIKit.icon_rect("chevron_right", 18, Palette.TEXT_3)
	chev.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(chev)
	b.pressed.connect(func() -> void:
		Sound.play("tap")
		action.call())
	return b


func _info_row(text: String, value: String) -> Control:
	var row := UIKit.hbox(10)
	row.custom_minimum_size = Vector2(0, 48)
	var l := UIKit.label(text, 15)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(l)
	var v := UIKit.label(value, 13, "", Palette.GOLD_LIGHT)
	v.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(v)
	return row


func _set_quality(q: String) -> void:
	GameState.set_quality(q)
	_style_quality()
	Toast.say("Graphics: %s" % q, "cyan")


func _style_quality() -> void:
	for q in _quality_buttons:
		var b: Button = _quality_buttons[q]
		var on: bool = q == GameState.quality
		var sb := UIKit.box(Palette.CYAN if on else Color(0, 0, 0, 0), 12)
		UIKit.margins(sb, 8, 4)
		for s in ["normal", "hover", "pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(s, sb)
		var fg := Color(0.055, 0.173, 0.227) if on else Palette.TEXT_2
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(c, fg)
	_quality_note.text = QUALITY_NOTES.get(GameState.quality, "")
	if GameState.quality_auto:
		_quality_note.text += " Chosen automatically for this phone until you pick one."


# --- Reset (O2) ------------------------------------------------------------------------------

func _ask_reset() -> void:
	var dim := ColorRect.new()
	dim.color = Palette.DIM
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_ui.add_child(dim)
	UIKit.full_rect(dim)
	_dialog = dim
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.add_child(center)
	UIKit.full_rect(center)
	var card := PanelContainer.new()
	var sb := UIKit.margins(UIKit.glass_box(26), 20, 20)
	sb.bg_color = Palette.GLASS_STRONG
	card.add_theme_stylebox_override("panel", sb)
	card.custom_minimum_size = Vector2(320, 0)
	center.add_child(card)
	var col := UIKit.vbox(10)
	card.add_child(col)
	var p := LumiPortrait.new()
	p.expression = "surprised"
	p.custom_minimum_size = Vector2(80, 96)
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(p)
	var t := UIKit.label("Reset all progress?", 22, "TitleLabel")
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(t)
	col.add_child(UIKit.paragraph("This clears %d stars, %d finished levels and your badges on this device. Purchases are kept and can be restored any time." % [GameState.total_stars(), GameState.levels_done_total()], 14))
	col.add_child(UIKit.label("Type RESET to confirm", 12, "CapsLabel", Palette.TEXT_2))
	var field := LineEdit.new()
	field.placeholder_text = "RESET"
	field.custom_minimum_size = Vector2(0, 44)
	field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(field)
	var keep := UIKit.button("Keep my progress", "PrimaryButton", "", 50)
	keep.pressed.connect(func() -> void:
		dim.queue_free()
		_dialog = null)
	col.add_child(keep)
	var go := UIKit.button("Reset Progress", "GhostButton", "", 50, "back")
	go.disabled = true
	field.text_changed.connect(func(txt: String) -> void: go.disabled = txt.strip_edges().to_upper() != "RESET")
	go.pressed.connect(func() -> void:
		Analytics.log_event("progress_reset", {})
		GameState.reset_progress()
		Toast.say("Progress reset. A fresh adventure begins!", "lavender")
		Router.go("res://scenes/boot/splash.tscn"))
	col.add_child(go)
