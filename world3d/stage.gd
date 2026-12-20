class_name Stage
extends Node3D
## Shared 3D set-up for every screen: night sky, glow, soft key + rim
## lights, and a portrait camera that frames a subject at a chosen
## height on screen (so the 3D world lines up with the UI layout).

const SKY_SHADER := preload("res://world3d/night_sky.gdshader")

var camera: Camera3D
var focus := Vector3.ZERO
## Width of the world (in units) visible across the screen at the focus point.
var visible_width := 4.0
## Where the focus point sits on screen: 0 = top, 1 = bottom.
var screen_y := 0.45
var distance := 11.0
var pitch_deg := 10.0
var sway := 0.04
## True isometric (orthographic) view, used by the puzzle diorama. visible_width
## is then the world width across the screen.
var orthographic := false
var _sky_mat: ShaderMaterial
var _env: Environment
var _key: DirectionalLight3D
var _rim: DirectionalLight3D
var _motes: Array[CPUParticles3D] = []

## Sky tints per world: zenith, horizon, depth, star amount (higher = fewer),
## fog and ambient colour.
const SKIES := {
	"forest": [Color(0.110, 0.200, 0.270), Color(0.070, 0.165, 0.180), Color(0.030, 0.070, 0.085), 0.988,
		Color(0.25, 0.45, 0.42), Color(0.50, 0.62, 0.75)],
	"crystal": [Color(0.190, 0.110, 0.330), Color(0.095, 0.060, 0.205), Color(0.040, 0.020, 0.100), 0.980,
		Color(0.36, 0.25, 0.62), Color(0.58, 0.50, 0.90)],
	"ruins": [Color(0.300, 0.185, 0.245), Color(0.560, 0.355, 0.225), Color(0.130, 0.075, 0.085), 0.997,
		Color(0.62, 0.42, 0.32), Color(0.78, 0.62, 0.60)],
	"sky": [Color(0.360, 0.600, 0.920), Color(0.760, 0.860, 0.980), Color(0.560, 0.720, 0.950), 1.0,
		Color(0.80, 0.88, 1.00), Color(0.80, 0.84, 0.98)],
	"night": [Color(0.040, 0.050, 0.170), Color(0.075, 0.095, 0.250), Color(0.015, 0.020, 0.065), 0.972,
		Color(0.18, 0.20, 0.42), Color(0.45, 0.48, 0.85)],
}

var _t := 0.0


func _ready() -> void:
	_build_environment()
	_build_lights()
	# Follow quality changes straight away (Settings, or automatic on slow phones).
	GameState.changed.connect(_apply_quality)
	camera = Camera3D.new()
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.near = 0.1
	camera.far = 200.0
	add_child(camera)
	camera.make_current()
	get_viewport().physics_object_picking = true
	get_viewport().size_changed.connect(apply_camera)
	apply_camera()


func _process(delta: float) -> void:
	_t += delta
	if camera:
		camera.h_offset = sin(_t * 0.35) * sway


func frame(new_focus: Vector3, width: float, y_on_screen: float, dist := 11.0, pitch := 10.0) -> void:
	focus = new_focus
	visible_width = width
	screen_y = y_on_screen
	distance = dist
	pitch_deg = pitch
	apply_camera()


func set_focus(f: Vector3) -> void:
	focus = f
	apply_camera()


func set_screen_y(y: float) -> void:
	screen_y = y
	apply_camera()


func apply_camera() -> void:
	if camera == null or not camera.is_inside_tree():
		return
	var p := deg_to_rad(pitch_deg)
	camera.global_position = focus + Vector3(0.0, sin(p) * distance, cos(p) * distance)
	camera.look_at(focus, Vector3.UP)
	if orthographic:
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = visible_width
	else:
		camera.projection = Camera3D.PROJECTION_PERSPECTIVE
		camera.fov = rad_to_deg(2.0 * atan(visible_width * 0.5 / distance))
	var vp := get_viewport().get_visible_rect().size
	var visible_height := visible_width * vp.y / maxf(vp.x, 1.0)
	camera.v_offset = -(0.5 - screen_y) * visible_height


## Converts a UI y position (in UI units) to the screen_y ratio.
func ratio_for_ui_y(ui_y: float) -> float:
	var vp := get_viewport().get_visible_rect().size
	return clampf(ui_y / maxf(vp.y, 1.0), 0.0, 1.0)


func add_motes(count := 36, extents := Vector3(4, 3, 2.5), center := Vector3(0, 0.8, 0)) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var k := {"Low": 0.3, "Medium": 0.65}.get(GameState.quality, 1.0) as float
	p.amount = maxi(4, int(count * k))
	p.set_meta("base", count)
	_motes.append(p)
	p.lifetime = 7.0
	p.preprocess = 3.0   # enough to fill the scene; less work when a screen opens
	p.position = center
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = extents
	p.direction = Vector3.UP
	p.spread = 60.0
	p.gravity = Vector3(0, 0.04, 0)
	p.initial_velocity_min = 0.03
	p.initial_velocity_max = 0.12
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var mesh := SphereMesh.new()
	mesh.radius = 0.025
	mesh.height = 0.05
	mesh.radial_segments = 6
	mesh.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(1.3, 1.9, 1.8)   # above 1.0 so the glow picks it up
	mesh.material = mat
	p.mesh = mesh
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.2, 0.8, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	p.color_ramp = fade
	add_child(p)
	return p


func _build_environment() -> void:
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = SKY_SHADER
	_sky_mat = sky_mat
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32

	var env := Environment.new()
	_env = env
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.52, 0.85)
	env.ambient_light_energy = 0.6
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	# Graphics quality (Settings): Low drops bloom, only High has soft shadows.
	env.glow_enabled = GameState.quality != "Low"
	env.glow_intensity = 0.9
	env.glow_strength = 1.0
	env.glow_bloom = 0.0          # no whole-screen bloom: only real light sources glow
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.fog_enabled = true
	env.fog_light_color = Palette.VIOLET
	env.fog_density = 0.01
	env.fog_sky_affect = 0.0

	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)


## Tints the sky, fog and ambient light for a world ("forest", "crystal",
## "ruins", "sky", "night"). The default stays the menu's violet night.
func _apply_quality() -> void:
	if _env:
		_env.glow_enabled = GameState.quality != "Low"
	if _key:
		_key.shadow_enabled = GameState.quality == "High"
	var k := {"Low": 0.3, "Medium": 0.65}.get(GameState.quality, 1.0) as float
	for m in _motes:
		if is_instance_valid(m):
			m.amount = maxi(4, int(int(m.get_meta("base", m.amount)) * k))


func set_world_look(world_theme: String) -> void:
	if not SKIES.has(world_theme) or _sky_mat == null:
		return
	var k: Array = SKIES[world_theme]
	_sky_mat.set_shader_parameter("zenith_color", k[0])
	_sky_mat.set_shader_parameter("horizon_color", k[1])
	_sky_mat.set_shader_parameter("depth_color", k[2])
	_sky_mat.set_shader_parameter("star_amount", k[3])
	_env.fog_light_color = k[4]
	_env.ambient_light_color = k[5]
	# The back light takes the world's own tint; cyan is kept for gameplay.
	if _rim:
		_rim.light_color = k[5]
	if world_theme == "sky":
		_env.ambient_light_energy = 0.9


func _build_lights() -> void:
	var key := DirectionalLight3D.new()
	_key = key
	key.light_color = Color(1.0, 0.95, 0.86)
	key.light_energy = 1.15
	key.rotation_degrees = Vector3(-48, -32, 0)
	key.shadow_enabled = GameState.quality == "High"
	# Steadier shadows (no shimmering/acne), especially under the isometric camera.
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key.directional_shadow_max_distance = 40.0
	key.shadow_bias = 0.08
	key.shadow_normal_bias = 1.5
	key.shadow_blur = 1.5
	add_child(key)

	var rim := DirectionalLight3D.new()
	_rim = rim
	rim.light_color = Palette.CYAN
	rim.light_energy = 0.55
	rim.rotation_degrees = Vector3(-18, 150, 0)
	add_child(rim)
