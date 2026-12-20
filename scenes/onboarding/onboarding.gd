extends Node
## B · Onboarding — three slides in one 3D world. The camera glides between
## three little sets: a dark world, Lumi collecting an orb, and a crystal
## that raises a bridge. Swipe or tap Continue; Skip goes straight Home.

const HOME := "res://scenes/home/home.tscn"
const SET_SPACING := 16.0

const SLIDES: Array[Dictionary] = [
	{"title": "A World Lost in Darkness",
		"body": "The floating worlds once glowed with ancient light. Now they drift in shadow, waiting for someone small and brave.",
		"width": 4.4},
	{"title": "Collect the Light",
		"body": "Guide Lumi across tiny islands to find the lost light orbs hidden in every corner of the world.",
		"width": 4.4},
	{"title": "Restore the World",
		"body": "Guide light into ancient gates to wake old mechanisms, raise bridges and open the way to the portal.",
		"width": 6.2},
]

var _index := 0
var _stage: Stage
var _art: Control
var _step: Label
var _skip: Button
var _title: Label
var _body: Label
var _dots: HBoxContainer
var _next: Button
var _swipe_from := Vector2.ZERO
var _swiping := false

# Slide 2 actors
var _orb: LightOrb
var _orb_home := Vector3.ZERO
var _lumi_2: Lumi
# Slide 3 actors
var _planks: Array[MeshInstance3D] = []
var _gate_crystal_mat: StandardMaterial3D
var _gate_halo: MeshInstance3D


func _ready() -> void:
	_build_world()
	_build_ui()
	_show(0, false)
	_art.resized.connect(_align_camera)
	_align_camera.call_deferred()
	_loop_orb()
	_loop_bridge()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and _index > 0:
		_show(_index - 1)


func _unhandled_input(event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	if touch == null:
		return
	if touch.pressed:
		_swipe_from = touch.position
		_swiping = true
	elif _swiping:
		_swiping = false
		var dx := touch.position.x - _swipe_from.x
		if dx < -60.0:
			_advance()
		elif dx > 60.0 and _index > 0:
			_show(_index - 1)


# --- Flow -------------------------------------------------------------------------

func _advance() -> void:
	if _index < SLIDES.size() - 1:
		_show(_index + 1)
	else:
		_finish(false)


func _finish(skipped: bool) -> void:
	if skipped:
		Analytics.log_event("onboarding_skip", {"step": _index + 1})
	else:
		Analytics.log_event("onboarding_complete")
	_next.disabled = true
	GameState.complete_onboarding()
	Router.go(HOME)


func _show(i: int, animate := true) -> void:
	_index = clampi(i, 0, SLIDES.size() - 1)
	var s := SLIDES[_index]
	var last := _index == SLIDES.size() - 1
	Analytics.log_event("onboarding_step", {"step": _index + 1})

	_step.text = "%d OF %d" % [_index + 1, SLIDES.size()]
	_skip.visible = not last
	_next.text = "Start Adventure" if last else "Continue"
	_next.icon = UIKit.icon("play" if last else "arrow_right")
	UIKit.set_dots(_dots, _index)

	if animate:
		var voice: String = ["curious", "surprised", "cheer"][_index]
		get_tree().create_timer(0.45).timeout.connect(Sound.lumi.bind(voice))
	var focus := Vector3(_index * SET_SPACING, -0.1, 0)
	var width: float = s["width"]
	if not animate:
		_title.text = s["title"]
		_body.text = s["body"]
		_stage.visible_width = width
		_stage.set_focus(focus)
		return

	# Text: fade out, swap, fade in. Camera: glide to the next set.
	var t := create_tween()
	t.tween_property(_title.get_parent(), "modulate:a", 0.0, 0.15)
	t.tween_callback(func() -> void:
		_title.text = s["title"]
		_body.text = s["body"])
	t.tween_property(_title.get_parent(), "modulate:a", 1.0, 0.3)

	var cam := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	cam.tween_method(_stage.set_focus, _stage.focus, focus, 0.75)
	cam.tween_property(_stage, "visible_width", width, 0.75)


func _align_camera() -> void:
	var r := _art.get_global_rect()
	_stage.set_screen_y(_stage.ratio_for_ui_y(r.position.y + r.size.y * 0.55))


# --- Slide animations ---------------------------------------------------------

func _loop_orb() -> void:
	while is_inside_tree():
		await _wait(2.4)
		if not is_inside_tree():
			return
		var target := _lumi_2.global_position + Vector3(0, 0.75, -0.3)
		await _orb.collect_to(target).finished
		_pop_text("+1", target + Vector3(0, 0.6, 0))
		if _index == 1:
			Sound.play("orb")
			_lumi_2.cheer(1.2)
		else:
			_lumi_2.expression = "celebrating"
			UIKit.later(self, 1.2, func() -> void: _lumi_2.expression = "surprised")
		await _wait(1.4)
		_orb.respawn(_orb_home)


func _loop_bridge() -> void:
	while is_inside_tree():
		for p in _planks:
			p.scale = Vector3(0.01, 0.01, 0.01)
		_gate_crystal_mat.emission_energy_multiplier = 0.2
		_gate_halo.scale = Vector3.ONE * 0.3
		await _wait(1.0)
		if not is_inside_tree():
			return
		if _index == 2:
			Sound.play("select", 0.8)
		var light := create_tween().set_parallel(true)
		light.tween_property(_gate_crystal_mat, "emission_energy_multiplier", 3.5, 0.6)
		light.tween_property(_gate_halo, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_BACK)
		await light.finished
		var build := create_tween()
		var step := 0
		for p in _planks:
			if _index == 2:
				build.tween_callback(Sound.play.bind("tap", 0.9 + step * 0.08, -4.0))
			build.tween_property(p, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			step += 1
		await build.finished
		await _wait(2.6)


## Waits using a child Timer, so loops stop cleanly when the scene is freed.
func _wait(seconds: float) -> void:
	var timer := Timer.new()
	timer.one_shot = true
	timer.wait_time = seconds
	add_child(timer)
	timer.start()
	await timer.timeout
	timer.queue_free()


func _pop_text(text: String, at: Vector3) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = UITheme.display_font
	l.font_size = 96
	l.pixel_size = 0.004
	l.modulate = Palette.GOLD
	l.outline_modulate = Palette.with_alpha(Palette.GOLD_DEEP, 0.8)
	l.outline_size = 12
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	_stage.add_child(l)
	l.global_position = at
	var t := create_tween().set_parallel(true)
	t.tween_property(l, "global_position", at + Vector3(0, 0.5, 0), 0.9)
	t.tween_property(l, "modulate:a", 0.0, 0.9).set_delay(0.3)
	t.chain().tween_callback(l.queue_free)


# --- Building -------------------------------------------------------------------

func _build_world() -> void:
	_stage = Stage.new()
	add_child(_stage)
	_stage.distance = 12.0
	_stage.pitch_deg = 9.0
	_build_set_dark(Vector3(0, 0, 0))
	_build_set_orb(Vector3(SET_SPACING, 0, 0))
	_build_set_bridge(Vector3(SET_SPACING * 2.0, 0, 0))
	_stage.add_motes(70, Vector3(SET_SPACING * 1.6, 4, 3), Vector3(SET_SPACING, 0.5, -1))


func _island(theme: String, r: float, pos: Vector3, art_seed := 7, bob := 0.06) -> FloatingIsland:
	var isl := FloatingIsland.new()
	isl.theme = theme
	isl.radius = r
	isl.position = pos
	isl.art_seed = art_seed
	isl.bob_amount = bob
	_stage.add_child(isl)
	return isl


func _build_set_dark(o: Vector3) -> void:
	var isl := _island("night", 1.3, o)
	var lumi := Lumi.new()
	lumi.expression = "curious"
	lumi.position = Vector3(0, FloatingIsland.TOP_Y, 0.3)
	isl.add_child(lumi)
	_island("crystal", 0.7, o + Vector3(-2.3, 2.0, -5.0), 4)
	_island("night", 0.6, o + Vector3(2.4, 1.0, -6.0), 9)


func _build_set_orb(o: Vector3) -> void:
	var isl := _island("forest", 1.3, o, 5)
	_lumi_2 = Lumi.new()
	_lumi_2.expression = "surprised"
	_lumi_2.position = Vector3(-0.35, FloatingIsland.TOP_Y, 0.3)
	isl.add_child(_lumi_2)
	_orb = LightOrb.new()
	_orb_home = o + Vector3(0.8, 1.35, 0.45)
	_orb.position = _orb_home
	_stage.add_child(_orb)
	_island("forest", 0.6, o + Vector3(2.3, 1.8, -5.0), 12)


func _build_set_bridge(o: Vector3) -> void:
	var left := _island("ruins", 1.1, o + Vector3(-1.6, 0, 0), 8, 0.0)
	var right := _island("sky", 1.0, o + Vector3(1.8, 0.45, -0.2), 2, 0.0)

	var lumi := Lumi.new()
	lumi.expression = "celebrating"
	lumi.position = Vector3(0.15, FloatingIsland.TOP_Y, 0.35)
	left.add_child(lumi)

	# Crystal pedestal that "receives" the light.
	var stone := Color(0.612, 0.576, 0.788)
	var ped_pos := Vector3(-0.55, FloatingIsland.TOP_Y, -0.25)
	LowPoly.part(left, LowPoly.cylinder(0.2, 0.24, 0.22, 6), stone, ped_pos + Vector3(0, 0.11, 0))
	_gate_crystal_mat = LowPoly.material(Palette.CYAN, 0.2).duplicate() as StandardMaterial3D
	var crystal_top := LowPoly.part(left, LowPoly.cone(0.12, 0.36, 4), Palette.CYAN, ped_pos + Vector3(0, 0.52, 0))
	var crystal_bottom := LowPoly.part(left, LowPoly.cone(0.12, 0.18, 4), Palette.CYAN, ped_pos + Vector3(0, 0.25, 0))
	crystal_bottom.rotation_degrees.x = 180.0
	crystal_top.material_override = _gate_crystal_mat
	crystal_bottom.material_override = _gate_crystal_mat
	_gate_halo = MeshInstance3D.new()
	_gate_halo.mesh = LowPoly.sphere(0.4, 16, 8)
	_gate_halo.material_override = LowPoly.halo_material(Palette.CYAN, 0.18)
	_gate_halo.position = ped_pos + Vector3(0, 0.42, 0)
	left.add_child(_gate_halo)

	# Bridge planks between the two islands (start hidden, grow in one by one).
	var a := left.position + Vector3(1.0, FloatingIsland.TOP_Y - 0.02, 0.05)
	var b := right.position + Vector3(-0.92, FloatingIsland.TOP_Y - 0.02, 0.15)
	var plank_mat := LowPoly.material(Palette.CYAN, 1.6)
	var count := 7
	for i in count:
		var k := (float(i) + 0.5) / float(count)
		var p := MeshInstance3D.new()
		p.mesh = LowPoly.faceted(LowPoly.cuboid(Vector3(0.17, 0.05, 0.42)))
		p.material_override = plank_mat
		p.position = a.lerp(b, k)
		p.rotation.z = atan2(b.y - a.y, b.x - a.x)
		_stage.add_child(p)
		_planks.append(p)


func _build_ui() -> void:
	var root := UIKit.ui_root(self)

	# Soft fade at the bottom so text stays readable over the 3D world.
	var shade := TextureRect.new()
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Palette.with_alpha(Palette.MIDNIGHT, 0.0), Palette.with_alpha(Palette.MIDNIGHT, 0.92)])
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 8
	gt.height = 128
	shade.texture = gt
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shade)
	shade.anchor_left = 0.0
	shade.anchor_right = 1.0
	shade.anchor_top = 0.5
	shade.anchor_bottom = 1.0

	var safe := UIKit.safe_box(root, 24)
	var col := UIKit.vbox(0)
	safe.add_child(col)

	var top := UIKit.hbox()
	top.custom_minimum_size = Vector2(0, 44)
	_step = UIKit.label("1 OF 3", 13, "CapsLabel")
	_step.add_theme_constant_override("outline_size", 0)
	_step.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(_step)
	top.add_child(UIKit.spacer(0))
	_skip = UIKit.button("Skip", "TextButton", "", 44, "back")
	_skip.pressed.connect(_finish.bind(true))
	top.add_child(_skip)
	col.add_child(top)

	_art = UIKit.spacer()
	col.add_child(_art)

	var text_box := UIKit.vbox(12)
	text_box.custom_minimum_size = Vector2(0, 150)
	_title = UIKit.label("", 30, "DisplayLabel")
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_box.add_child(_title)
	_body = UIKit.paragraph("", 16)
	text_box.add_child(_body)
	col.add_child(text_box)

	col.add_child(UIKit.spacer(20, false))
	_dots = UIKit.dots(SLIDES.size())
	col.add_child(_dots)
	col.add_child(UIKit.spacer(22, false))

	_next = UIKit.button("Continue", "PrimaryButton", "arrow_right", 56)
	_next.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_next.pressed.connect(_advance)
	col.add_child(_next)
	col.add_child(UIKit.spacer(8, false))
