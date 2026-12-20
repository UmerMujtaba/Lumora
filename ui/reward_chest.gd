class_name RewardChest
extends Control
## The weekly reward chest, drawn in code. Call open() for the reward
## animation: wobble → lid bursts open with light → sparks fly out.

signal opened

@export var is_open := false

var lid_angle := 0.0        # 0 closed, about 1.9 open
var glow := 0.0             # 0..1 light from inside
var wobble := 0.0
var _sparks: Array = []
var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(84, 72)
	if is_open:
		lid_angle = 1.9
		glow = 0.6


func _process(delta: float) -> void:
	_t += delta
	for s in _sparks:
		s["p"] += s["v"] * delta
		s["v"] += Vector2(0, 60) * delta
		s["life"] -= delta
	_sparks = _sparks.filter(func(s: Dictionary) -> bool: return s["life"] > 0.0)
	queue_redraw()


func open() -> void:
	if is_open:
		return
	is_open = true
	var t := create_tween()
	for i in 3:
		t.tween_property(self, "wobble", 0.12, 0.07)
		t.tween_property(self, "wobble", -0.12, 0.07)
	t.tween_property(self, "wobble", 0.0, 0.05)
	t.tween_callback(func() -> void: Sound.play("chest"))
	t.tween_property(self, "lid_angle", 1.9, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(self, "glow", 1.0, 0.3)
	t.tween_callback(_burst)
	t.tween_property(self, "glow", 0.6, 0.8)
	t.tween_callback(func() -> void: opened.emit())


func _burst() -> void:
	var colors := [Palette.GOLD, Palette.CYAN, Palette.LAVENDER, Palette.GOLD_LIGHT]
	for i in 26:
		var a := randf_range(-PI * 0.95, -PI * 0.05)
		_sparks.append({
			"p": Vector2(size.x * 0.5, size.y * 0.45),
			"v": Vector2.from_angle(a) * randf_range(60, 170),
			"life": randf_range(0.6, 1.2),
			"c": colors[i % colors.size()],
		})


func _draw() -> void:
	var w := size.x
	var h := size.y
	var base_w := w * 0.8
	var base_h := h * 0.42
	var cx := w * 0.5
	var floor_y := h * 0.92
	draw_set_transform(Vector2(cx, floor_y), wobble, Vector2.ONE)

	# Shadow and inner light.
	draw_circle(Vector2(0, 2), base_w * 0.42, Color(0, 0, 0, 0.25))
	if glow > 0.0:
		for i in 5:
			draw_circle(Vector2(0, -base_h), base_w * (0.35 + i * 0.12),
				Color(1.0, 0.83, 0.43, 0.12 * glow * (1.0 - i * 0.15)))

	# Base.
	var base := Rect2(-base_w * 0.5, -base_h, base_w, base_h)
	draw_rect(base, Color(0.42, 0.29, 0.62))
	draw_rect(Rect2(base.position, Vector2(base_w, base_h * 0.18)), Palette.GOLD)
	for x in [-0.32, 0.27]:
		draw_rect(Rect2(base_w * x, -base_h, base_w * 0.07, base_h), Palette.with_alpha(Palette.GOLD, 0.85))
	# Gem lock.
	var gem := Vector2(0, -base_h * 0.55)
	draw_colored_polygon(PackedVector2Array([gem + Vector2(0, -8), gem + Vector2(7, 0), gem + Vector2(0, 8), gem + Vector2(-7, 0)]), Palette.CYAN)

	# Lid, hinged at the back-top edge.
	var hinge := Vector2(base_w * 0.5, -base_h)
	draw_set_transform(Vector2(cx, floor_y) + hinge.rotated(wobble), wobble + lid_angle, Vector2.ONE)
	var lid := PackedVector2Array()
	for i in 13:
		var k := float(i) / 12.0
		lid.append(Vector2(-base_w * k, -sin(k * PI) * base_h * 0.55))
	lid.append(Vector2(-base_w, 0))
	lid.append(Vector2(0, 0))
	draw_colored_polygon(lid, Color(0.54, 0.42, 0.82))
	draw_rect(Rect2(-base_w, -3, base_w, 5), Palette.GOLD)

	# Sparks (in local space).
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for s in _sparks:
		var c: Color = s["c"]
		c.a = clampf(float(s["life"]) * 1.5, 0.0, 1.0)
		draw_circle(s["p"], 3.0, c)
		draw_circle(s["p"], 6.0, Color(c.r, c.g, c.b, c.a * 0.3))
