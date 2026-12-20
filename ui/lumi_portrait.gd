class_name LumiPortrait
extends TextureRect
## Shows the real 3D Lumi inside a 2D layout (level map, rewards, dialogs),
## rendered live in a small transparent SubViewport. Same model, same
## expressions and voice as everywhere else, so she always looks the same.
##     var p := LumiPortrait.new(); p.expression = "happy"; p.custom_minimum_size = Vector2(96, 120)

@export_enum("happy", "curious", "surprised", "tired", "celebrating") var expression := "happy":
	set(value):
		expression = value
		if lumi:
			lumi.expression = value

## Bigger = Lumi fills more of the frame.
@export var zoom := 1.0
## Skin to show (a GameState.SKINS id); empty = the equipped one.
@export var skin_id := ""
## false = draw once and stop (for grids of previews, e.g. the Shop). A live
## portrait redraws at 30 fps: plenty for Lumi's gentle bob, half the GPU work.
@export var live := true

var lumi: Lumi
var _vp: SubViewport
var _camera: Camera3D


func _ready() -> void:
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	_vp = SubViewport.new()
	_vp.transparent_bg = true
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_2X if GameState.quality == "High" else Viewport.MSAA_DISABLED
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_vp)

	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.52, 0.85)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC

	_camera = Camera3D.new()
	_camera.environment = env
	_camera.fov = 28.0
	_vp.add_child(_camera)
	_camera.position = Vector3(0, 0.95, 4.6 / zoom)
	_camera.look_at(Vector3(0, 0.78, 0), Vector3.UP)

	var key := DirectionalLight3D.new()
	key.light_color = Color(1.0, 0.95, 0.86)
	key.light_energy = 1.15
	key.rotation_degrees = Vector3(-40, -30, 0)
	_vp.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.light_color = Palette.CYAN
	rim.light_energy = 0.6
	rim.rotation_degrees = Vector3(-15, 150, 0)
	_vp.add_child(rim)

	# Soft contact shadow so she doesn't float.
	var shadow := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.42
	disc.bottom_radius = 0.42
	disc.height = 0.01
	shadow.mesh = disc
	shadow.material_override = LowPoly.halo_material(Color.BLACK, 0.25)
	_vp.add_child(shadow)

	lumi = Lumi.new()
	lumi.skin_id = skin_id
	lumi.expression = expression
	lumi.tappable = false
	_vp.add_child(lumi)

	texture = _vp.get_texture()
	resized.connect(_fit)
	_fit()
	if not live:
		set_process(false)
		# Draw a couple of frames so the model is fully built, then stop.
		get_tree().process_frame.connect(_redraw, CONNECT_ONE_SHOT)
		get_tree().create_timer(0.25).timeout.connect(_redraw)


var _tick := 0


func _process(_delta: float) -> void:
	_tick += 1
	if _tick % 2 == 0 and is_visible_in_tree():
		_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func _redraw() -> void:
	if is_instance_valid(_vp):
		_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func _fit() -> void:
	var scale_k := get_viewport().get_final_transform().get_scale()
	var px := Vector2i(maxi(int(size.x * scale_k.x), 8), maxi(int(size.y * scale_k.y), 8))
	_vp.size = px


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		lumi.poke()
		accept_event()
		if not live:
			live = true   # animate the poke, then keep going
			set_process(true)


func cheer(seconds := 1.6) -> void:
	lumi.cheer(seconds)
	if not live:
		live = true
		set_process(true)
