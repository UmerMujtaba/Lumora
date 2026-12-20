class_name OrbDot
extends Control
## The glowing gold light orb used as the "O" in the GLOWMEND logo.

@export var diameter := 46.0
@export var pulse := true

var _t := 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(diameter, diameter) * 1.25
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if pulse:
		_t += delta
		queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var r := diameter * 0.5
	var breathe := 1.0 + sin(_t * 2.2) * 0.06
	# Soft glow: stacked translucent circles.
	for i in 6:
		var k := 1.0 + float(i) * 0.14 * breathe
		draw_circle(c, r * k, Color(1.0, 0.83, 0.43, 0.10 - float(i) * 0.014))
	# Cyan ring.
	draw_arc(c, r + 2.0, 0.0, TAU, 48, Palette.with_alpha(Palette.CYAN, 0.6), 3.0, true)
	# Core with a warm-to-pale gradient look.
	draw_circle(c, r, Color(0.914, 0.663, 0.227))
	draw_circle(c + Vector2(-r * 0.08, -r * 0.08), r * 0.82, Palette.GOLD)
	draw_circle(c + Vector2(-r * 0.22, -r * 0.24), r * 0.42, Color(1.000, 0.945, 0.769))
	draw_circle(c + Vector2(-r * 0.3, -r * 0.32), r * 0.16, Color(1, 1, 1, 0.9))
