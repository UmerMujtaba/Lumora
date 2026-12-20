class_name GlowmendLogo
extends HBoxContainer
## "GL ◉ WMEND" wordmark: Fredoka letters with the glowing light orb (OrbDot)
## in place of the O. Shrinks itself to fit when its row is narrower than the
## word (small phones, big font sizes); never grows past font_size.

@export var font_size := 58


func _ready() -> void:
	alignment = BoxContainer.ALIGNMENT_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", int(font_size * 0.04))
	add_child(_letters("GL"))
	var orb := OrbDot.new()
	orb.diameter = font_size * 0.78
	orb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(orb)
	add_child(_letters("WMEND"))
	resized.connect(_fit)
	var parent := get_parent_control()
	if parent:
		parent.resized.connect(_fit)
	_fit.call_deferred()


## Scales the wordmark down (never up) to the width its parent gives it.
func _fit() -> void:
	var parent := get_parent_control()
	var room := parent.size.x if parent else size.x
	var need := get_combined_minimum_size().x
	if need <= 0.0 or room <= 0.0:
		return
	var k := minf(1.0, room / need)
	pivot_offset = size * 0.5
	scale = Vector2(k, k)


func _letters(text: String) -> Label:
	var l := UIKit.label(text, font_size, "DisplayLabel", Palette.CLOUD)
	l.add_theme_constant_override("outline_size", 0)
	UIKit.glow(l, Palette.CYAN, int(font_size * 0.3))
	# Wide tracking, like the logo on the splash board.
	var f := FontVariation.new()
	f.base_font = UITheme.display_font
	f.spacing_glyph = int(font_size * 0.08)
	l.add_theme_font_override("font", f)
	return l
