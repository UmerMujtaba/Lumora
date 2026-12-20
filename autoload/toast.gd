extends CanvasLayer
## Short, non-blocking messages at the top of the screen.
##     Toast.say("+10 light crystals", "cyan")
## Kinds: "gold" (rewards), "cyan" (success / magic), "lavender" (gentle notice).

var _holder: CenterContainer
var _panel: PanelContainer
var _label: Label
var _tween: Tween


func _ready() -> void:
	layer = 90
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UITheme.theme
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_holder = CenterContainer.new()
	_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_holder)
	_holder.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_holder.offset_top = UIKit.safe_insets(root).x + 56.0
	_holder.offset_bottom = _holder.offset_top + 48.0

	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_holder.add_child(_panel)
	_label = UIKit.label("", 14)
	_panel.add_child(_label)
	_panel.modulate.a = 0.0


func say(text: String, kind := "gold", seconds := 2.0) -> void:
	var c := Palette.GOLD
	var text_color := Palette.GOLD_LIGHT
	match kind:
		"cyan":
			c = Palette.CYAN
			text_color = Palette.AQUA
		"lavender":
			c = Palette.LAVENDER
			text_color = Color(0.863, 0.827, 1.0)
	var sb := UIKit.box(Color(0.12, 0.1, 0.25, 0.92), 20, Palette.with_alpha(c, 0.7), 1,
		Palette.with_alpha(c, 0.3), 14)
	UIKit.margins(sb, 16, 9)
	_panel.add_theme_stylebox_override("panel", sb)
	_label.text = text
	_label.add_theme_color_override("font_color", text_color)

	if _tween:
		_tween.kill()
	_panel.modulate.a = 0.0
	_panel.position.y = 10.0
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(_panel, "modulate:a", 1.0, 0.22)
	_tween.tween_property(_panel, "position:y", 0.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.chain().tween_interval(seconds)
	_tween.chain().tween_property(_panel, "modulate:a", 0.0, 0.3)
