class_name LightBeamBar
extends Control
## "Lights discovered" as a beam of light: a gold beam runs along a dark
## track, past one diamond marker per world (placed where that world's levels
## end), with a glowing tip that pulses. A marker lights up in its world's
## colour once every level in that world is done. When the value grows (you
## finished levels since the last time Home was shown) the beam stretches
## forward to it.

const TRACK := Color(0.173, 0.157, 0.345)
const OUTLINE := Color(0.106, 0.086, 0.251)
const MARKER_OFF := Color(0.227, 0.200, 0.400)
const BEAM := Color(1.000, 0.827, 0.431)
const TIP := Color(1.000, 0.965, 0.839)
const THICK := 6.0
const MARK := 6.5   # half-diagonal of a marker diamond

## Last value drawn, kept between visits so the beam grows from there.
static var _last_shown := -1.0

var value := 0.0:   # 0..1
	set(v):
		value = clampf(v, 0.0, 1.0)
		queue_redraw()
var markers: Array[Dictionary] = []   # {"f": 0..1, "color": Color, "done": bool}

var _shown := 0.0
var _t := 0.0


func _ready() -> void:
	custom_minimum_size.y = maxf(custom_minimum_size.y, 22.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Sets the progress; the beam animates from the last value shown.
func show_value(v: float) -> void:
	value = v
	var from := value if _last_shown < 0.0 else minf(_last_shown, value)
	_shown = from
	if not is_equal_approx(from, value):
		var t := create_tween()
		t.tween_interval(0.35)
		t.tween_property(self, "_shown", value, 1.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_last_shown = value


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var y := size.y * 0.5
	var x0 := THICK
	var x1 := size.x - THICK
	var x := lerpf(x0, x1, _shown)
	# Track, rounded ends.
	_capsule(x0, x1, y, TRACK)
	# The beam: a soft wide glow under a bright core.
	if x > x0:
		_capsule(x0, x, y, Color(BEAM.r, BEAM.g, BEAM.b, 0.25), THICK * 2.2)
		_capsule(x0, x, y, BEAM)
	# World markers.
	for m in markers:
		var mx := lerpf(x0, x1, float(m["f"]))
		var lit := mx <= x + 0.5
		var fill: Color = m["color"] if bool(m["done"]) else (BEAM if lit else MARKER_OFF)
		_diamond(Vector2(mx, y), MARK + 2.0, OUTLINE)
		_diamond(Vector2(mx, y), MARK, fill)
	# Glowing tip that pulses gently.
	var pulse := 0.5 + 0.5 * sin(_t * 3.0)
	draw_circle(Vector2(x, y), THICK * (1.5 + 0.5 * pulse), Color(BEAM.r, BEAM.g, BEAM.b, 0.22 + 0.15 * pulse))
	draw_circle(Vector2(x, y), THICK + 1.0, BEAM)
	draw_circle(Vector2(x, y), THICK - 1.0, TIP)


func _capsule(a: float, b: float, y: float, color: Color, thick := THICK) -> void:
	draw_line(Vector2(a, y), Vector2(b, y), color, thick, true)
	draw_circle(Vector2(a, y), thick * 0.5, color)
	draw_circle(Vector2(b, y), thick * 0.5, color)


func _diamond(c: Vector2, r: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), color)
