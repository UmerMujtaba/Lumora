class_name Lumi
extends Node3D
## Placeholder low-poly Lumi (about 1.5 units tall) with Spark, the golden
## companion. Built from primitives; replace `_build()` with an instanced
## Blender .glb when the real model is ready.
##
## Expressions: "happy", "curious", "surprised", "tired", "celebrating".

@export_enum("happy", "curious", "surprised", "tired", "celebrating") var expression := "happy":
	set(value):
		expression = value
		if is_inside_tree():
			_apply_expression()

@export var bob_amount := 0.04
@export var show_spark := true
## Tap Lumi in 3D to hear her (needs Stage, which turns on physics picking).
@export var tappable := true
## Which skin to wear (a GameState.SKINS id). Empty = the one equipped.
@export var skin_id := "":
	set(value):
		skin_id = value
		if is_inside_tree():
			_apply_skin()

signal poked

var spark: Node3D
var _body: Node3D
var _head: Node3D
var _eyes: Array[MeshInstance3D] = []      # filled ovals (curious, surprised, tired)
var _eye_arcs: Array[Node3D] = []          # "∩" arcs (happy, celebrating)
var _mouth: MeshInstance3D                 # a short line
var _smile: Node3D                         # a "∪" arc
var _mouth_open: MeshInstance3D            # a small round "o" or open smile
var _arm_l: Node3D
var _arm_r: Node3D
var _t := 0.0
var _hop := 0.0
var _spin := 0.0
var _suit_parts: Array[MeshInstance3D] = []
var _dark_parts: Array[MeshInstance3D] = []
var _pack_parts: Array[MeshInstance3D] = []


func _ready() -> void:
	_build()
	_apply_skin()
	_apply_expression()
	_t = randf() * TAU


func _process(delta: float) -> void:
	_t += delta
	var hop := 0.0
	if expression == "celebrating":
		hop = absf(sin(_t * 4.0)) * 0.12
	_body.position.y = sin(_t * 2.0) * bob_amount + hop + _hop
	_body.rotation.y = _spin
	_head.rotation.z = sin(_t * 1.3) * 0.05
	if expression == "curious":
		_head.rotation.z = 0.16 + sin(_t * 1.3) * 0.03
	if spark:
		spark.position = Vector3(0.62 + cos(_t * 1.1) * 0.12, 1.45 + sin(_t * 2.2) * 0.08, 0.15 + sin(_t * 1.1) * 0.15)


## A quick happy hop, e.g. after claiming a reward.
## Lumi reacts to a tap: a little voice line, a hop and sometimes a twirl.
func poke() -> void:
	Sound.lumi("poke")
	poked.emit()
	var t := create_tween()
	t.tween_property(self, "_hop", 0.22, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(self, "_hop", 0.0, 0.22).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	if randf() < 0.35:
		var s := create_tween()
		s.tween_property(self, "_spin", TAU, 0.5).set_trans(Tween.TRANS_CUBIC)
		s.tween_callback(func() -> void: _spin = 0.0)


## Plays the voice line that matches a mood without changing the face.
func say(mood: String) -> void:
	Sound.lumi(mood)


func cheer(seconds := 1.6) -> void:
	if expression == "celebrating":
		return
	Sound.lumi("cheer")
	var before := expression
	expression = "celebrating"
	var timer := Timer.new()
	timer.one_shot = true
	timer.wait_time = seconds
	add_child(timer)
	timer.start()
	await timer.timeout
	timer.queue_free()
	expression = before


func _build() -> void:
	_body = Node3D.new()
	add_child(_body)

	# Legs and suit.
	for x in [-0.12, 0.12]:
		_dark_parts.append(LowPoly.part(_body, LowPoly.cylinder(0.075, 0.085, 0.2, 6), Palette.LUMI_SUIT_DARK, Vector3(x, 0.1, 0)))
	_suit_parts.append(LowPoly.part(_body, LowPoly.cylinder(0.26, 0.33, 0.46, 7), Palette.LUMI_SUIT, Vector3(0, 0.38, 0)))
	LowPoly.part(_body, LowPoly.sphere(0.045, 6, 3), Palette.GOLD, Vector3(0, 0.43, 0.29), 2.5)

	# Arms on shoulder pivots.
	_arm_l = _arm(Vector3(-0.31, 0.55, 0))
	_arm_r = _arm(Vector3(0.31, 0.55, 0))

	# Backpack with its light crystal.
	_pack_parts.append(LowPoly.part(_body, LowPoly.cuboid(Vector3(0.44, 0.4, 0.2)), Palette.LUMI_PACK, Vector3(0, 0.44, -0.3)))
	# The pack's crystal peeks out beside the left shoulder (as in the design),
	# well below the face.
	var c := LowPoly.crystal(_body, Palette.CYAN, 0.3, 0.08, Vector3(-0.36, 0.6, -0.26), 3.0)
	c.rotation_degrees.z = 18.0

	# Head: faceted ivory helmet, dark visor, glowing eyes.
	_head = Node3D.new()
	_head.position = Vector3(0, 0.95, 0)
	_body.add_child(_head)
	# Octagonal ivory helmet with a flat top, seen face-on (the design's head).
	var helmet := LowPoly.part(_head, LowPoly.cylinder(0.45, 0.45, 0.62, 8), Palette.LUMI_IVORY)
	# Spin about its own axis first (flat top), then tip it to face forward.
	helmet.basis = Basis(Vector3.RIGHT, deg_to_rad(90.0)) * Basis(Vector3.UP, deg_to_rad(22.5))
	# Rounded dark visor: a bar with round ends.
	var visor_z := 0.315
	LowPoly.part(_head, LowPoly.cuboid(Vector3(0.26, 0.4, 0.03)), Palette.LUMI_VISOR, Vector3(0, -0.02, visor_z), 0.0, Vector3.ONE, 0.3)
	for sx in [-1.0, 1.0]:
		var cap := LowPoly.part(_head, LowPoly.cylinder(0.2, 0.2, 0.03, 12), Palette.LUMI_VISOR,
			Vector3(0.13 * sx, -0.02, visor_z), 0.0, Vector3.ONE, 0.3)
		cap.rotation_degrees.x = 90.0
	# Eyes: glowing ovals, or "∩" arcs when happy.
	var face_z := visor_z + 0.022
	for x in [-0.135, 0.135]:
		var eye := LowPoly.part(_head, LowPoly.sphere(0.055, 10, 6), Palette.CYAN, Vector3(x, 0.0, face_z), 3.5)
		eye.scale = Vector3(1, 1.25, 0.25)
		_eyes.append(eye)
		_eye_arcs.append(_arc(Vector3(x, 0.0, face_z), 0.06, true))
	_mouth = LowPoly.part(_head, LowPoly.cuboid(Vector3(0.08, 0.016, 0.01)), Palette.AQUA, Vector3(0, -0.14, face_z), 2.0)
	_smile = _arc(Vector3(0, -0.12, face_z), 0.045, false)
	_mouth_open = LowPoly.part(_head, LowPoly.sphere(0.03, 8, 4), Palette.AQUA, Vector3(0, -0.14, face_z), 2.0)
	_mouth_open.scale = Vector3(1, 1, 0.3)
	LowPoly.part(_head, LowPoly.cylinder(0.016, 0.016, 0.16, 5), Palette.LUMI_IVORY, Vector3(0, 0.5, 0))
	LowPoly.part(_head, LowPoly.sphere(0.05, 6, 3), Palette.CYAN, Vector3(0, 0.59, 0), 3.0)

	# Spark — the golden companion, with a small light of its own.
	if show_spark:
		spark = Node3D.new()
		add_child(spark)
		LowPoly.part(spark, LowPoly.sphere(0.075, 6, 3), Palette.GOLD, Vector3.ZERO, 4.0)
		var halo := MeshInstance3D.new()
		halo.mesh = LowPoly.sphere(0.16, 12, 6)
		halo.material_override = LowPoly.halo_material(Palette.GOLD, 0.18)
		spark.add_child(halo)
		var light := OmniLight3D.new()
		light.light_color = Palette.GOLD
		light.light_energy = 1.2
		light.omni_range = 1.6
		spark.add_child(light)

	if tappable:
		var area := Area3D.new()
		area.input_ray_pickable = true
		var shape := CollisionShape3D.new()
		var capsule := CapsuleShape3D.new()
		capsule.radius = 0.5
		capsule.height = 1.6
		shape.shape = capsule
		shape.position = Vector3(0, 0.8, 0)
		area.add_child(shape)
		add_child(area)
		area.input_event.connect(_on_area_input)


func _on_area_input(_camera: Node, event: InputEvent, _pos: Vector3, _normal: Vector3, _shape: int) -> void:
	var mb := event as InputEventMouseButton
	if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		poke()


func _arm(pivot_pos: Vector3) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = pivot_pos
	_body.add_child(pivot)
	_suit_parts.append(LowPoly.part(pivot, LowPoly.capsule(0.065, 0.32), Palette.LUMI_SUIT, Vector3(0, -0.13, 0)))
	return pivot


## A glowing arc of beads, like a pen stroke: "∩" (up) for happy eyes, "∪" for a smile.
func _arc(center: Vector3, radius: float, up: bool) -> Node3D:
	var n := Node3D.new()
	n.position = center
	_head.add_child(n)
	var mat := LowPoly.material(Palette.CYAN, 3.5)
	for i in 7:
		var a := PI * float(i) / 6.0
		var bead := MeshInstance3D.new()
		bead.mesh = LowPoly.sphere(0.017, 6, 3)
		bead.material_override = mat
		var y := sin(a) * radius * 0.75
		bead.position = Vector3(cos(a) * radius, y - radius * 0.35 if up else -y + radius * 0.35, 0)
		n.add_child(bead)
	n.visible = false
	return n


## Softens Lumi's glow (eyes, antenna, crystal) by `factor`, e.g. 0.45 in the
## puzzles so the bright head doesn't compete with the beam.
func set_glow(factor: float) -> void:
	_scale_glow(self, factor)


func _scale_glow(n: Node, factor: float) -> void:
	for c in n.get_children():
		var mi := c as MeshInstance3D
		if mi:
			var m := mi.material_override as StandardMaterial3D
			if m and m.emission_enabled:
				var d := m.duplicate() as StandardMaterial3D   # shared materials stay untouched
				d.emission_energy_multiplier *= factor
				mi.material_override = d
		var light := c as OmniLight3D
		if light:
			light.light_energy *= factor
		_scale_glow(c, factor)


## Recolours the suit, legs and backpack for the chosen skin.
func _apply_skin() -> void:
	var sk: Dictionary = GameState.find_item(skin_id) if skin_id != "" else GameState.skin()
	if sk.is_empty():
		sk = GameState.skin()
	for m in _suit_parts:
		m.material_override = LowPoly.material(sk["suit"])
	for m in _dark_parts:
		m.material_override = LowPoly.material(sk["dark"])
	for m in _pack_parts:
		m.material_override = LowPoly.material(sk["pack"])


func _apply_expression() -> void:
	if _eyes.is_empty():
		return
	var eye_scale := Vector3(1, 1.25, 0.5)
	var eye_y := 0.02
	var arms := Vector2(-0.35, 0.35)   # left, right (radians around Z)
	var mouth_w := 1.0
	match expression:
		"happy":
			eye_scale = Vector3(1.15, 0.45, 0.5)
			mouth_w = 1.2
		"curious":
			eye_scale = Vector3(1, 1.2, 0.5)
			arms = Vector2(-0.3, 2.2)
		"surprised":
			eye_scale = Vector3(1.25, 1.5, 0.5)
			mouth_w = 0.6
			arms = Vector2(-0.9, 0.9)
		"tired":
			eye_scale = Vector3(1.1, 0.35, 0.5)
			eye_y = -0.01
			arms = Vector2(-0.08, 0.08)
		"celebrating":
			eye_scale = Vector3(1.15, 0.45, 0.5)
			mouth_w = 1.5
			arms = Vector2(-2.6, 2.6)
	# Eye and mouth shapes follow the design: arcs when happy, ovals otherwise
	# (the right eye is bigger when curious), a line when tired.
	var arcs := expression == "happy" or expression == "celebrating"
	for i in _eyes.size():
		var e := _eyes[i]
		e.visible = not arcs
		_eye_arcs[i].visible = arcs
		e.scale = Vector3(eye_scale.x, eye_scale.y, 0.25)
		if expression == "curious" and i == 1:
			e.scale *= Vector3(1.25, 1.25, 1)
		e.position.y = eye_y
	_mouth.visible = expression == "tired" or expression == "curious"
	_mouth.scale.x = mouth_w
	_smile.visible = expression == "happy"
	_mouth_open.visible = expression == "surprised" or expression == "celebrating"
	_mouth_open.scale = Vector3(1.6, 1.0, 0.3) if expression == "celebrating" else Vector3(1, 1.2, 0.3)
	var t := create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(_arm_l, "rotation:z", arms.x, 0.35)
	t.tween_property(_arm_r, "rotation:z", arms.y, 0.35)
