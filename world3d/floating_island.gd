class_name FloatingIsland
extends Node3D
## Placeholder low-poly floating island in one of the five world themes.
## The walkable top surface sits at local y = TOP_Y.

const TOP_Y := 0.14

## World island colours, the same as the puzzle floors (LightBoard.world_look).
## "glow" is each world's own accent (never the cyan/pink/gold kept for
## gameplay), used for the small crystal under the island and the details.
const THEMES := {
	"forest": {"top": Color(0.373, 0.796, 0.557), "side": Color(0.239, 0.561, 0.416), "rock": Color(0.165, 0.157, 0.314), "glow": Color(0.561, 0.890, 0.682)},
	"crystal": {"top": Color(0.557, 0.486, 0.941), "side": Color(0.290, 0.239, 0.600), "rock": Color(0.173, 0.137, 0.400), "glow": Color(0.760, 0.700, 1.000)},
	"ruins": {"top": Color(0.886, 0.725, 0.478), "side": Color(0.604, 0.455, 0.282), "rock": Color(0.420, 0.306, 0.200), "glow": Color(0.965, 0.886, 0.714)},
	"sky": {"top": Color(0.918, 0.949, 1.000), "side": Color(0.624, 0.706, 0.847), "rock": Color(0.494, 0.588, 0.769), "glow": Color(0.700, 0.780, 0.930)},
	"night": {"top": Color(0.180, 0.208, 0.439), "side": Color(0.102, 0.122, 0.271), "rock": Color(0.078, 0.094, 0.212), "glow": Color(0.788, 0.827, 1.000)},
}

@export_enum("forest", "crystal", "ruins", "sky", "night") var theme := "forest"
@export var radius := 1.5
@export var decorate := true
@export var bob_amount := 0.06
@export var bob_speed := 0.9
@export var art_seed := 7
## Locked worlds: muted colours and faint glow.
@export var dimmed := false

var _base_y := 0.0
var _t := 0.0


func _ready() -> void:
	_base_y = position.y
	_t = float(art_seed)
	_build()
	if dimmed:
		_apply_dim(self)


func _process(delta: float) -> void:
	_t += delta * bob_speed
	position.y = _base_y + sin(_t) * bob_amount


func _build() -> void:
	var c: Dictionary = THEMES.get(theme, THEMES["forest"])
	var top: Color = c["top"]
	var side: Color = c["side"]
	var rock: Color = c["rock"]
	var glow: Color = c["glow"]
	var r := radius

	LowPoly.part(self, LowPoly.cylinder(r, r * 0.94, 0.28, 9), top)
	LowPoly.part(self, LowPoly.cylinder(r * 0.94, r * 0.78, 0.26, 9), side, Vector3(0, -0.27, 0))
	var under := LowPoly.part(self, LowPoly.cylinder(r * 0.78, 0.06, r * 1.15, 8), rock,
		Vector3(0, -0.4 - r * 0.575, 0))
	under.rotation_degrees.y = 17.0
	var chunk := LowPoly.part(self, LowPoly.cone(r * 0.22, r * 0.5, 5), rock, Vector3(r * 0.5, -0.55, 0.2))
	chunk.rotation_degrees.x = 180.0
	LowPoly.crystal(self, glow, 0.24, 0.05, Vector3(-r * 0.2, -0.5 - r * 1.1, 0.05), 0.8)

	if decorate:
		# Each world's own scenery, matching its puzzle islands.
		match theme:
			"forest":
				_trees(top.darkened(0.25))
				_glow_plants(glow)
			"crystal", "night":
				_crystals(theme == "night", glow)
			"ruins":
				_pillars(Color(0.788, 0.706, 0.541))
			"sky":
				_pillars(Color(0.93, 0.95, 1.0))
				_clouds()


func _apply_dim(node: Node) -> void:
	for child in node.get_children():
		var mi := child as MeshInstance3D
		if mi and mi.material_override is StandardMaterial3D:
			var m := (mi.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
			var c := m.albedo_color
			m.albedo_color = Color.from_hsv(c.h, c.s * 0.35, c.v * 0.55, c.a)
			m.emission_energy_multiplier *= 0.2
			mi.material_override = m
		_apply_dim(child)


func _rng() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = art_seed
	return rng


func _trees(leaf: Color) -> void:
	var spots := [Vector2(-0.62, -0.35), Vector2(0.7, -0.45), Vector2(0.15, -0.8), Vector2(-0.95, 0.25)]
	var rng := _rng()
	for s in spots:
		var p := Vector3(s.x * radius, TOP_Y, s.y * radius)
		var h := rng.randf_range(0.7, 1.05)
		LowPoly.part(self, LowPoly.cylinder(0.05, 0.07, 0.2, 5), Color(0.420, 0.290, 0.227), p + Vector3(0, 0.1, 0))
		LowPoly.part(self, LowPoly.cone(0.3, h, 6), Color(0.247, 0.682, 0.478), p + Vector3(0, 0.2 + h * 0.5, 0))
		LowPoly.part(self, LowPoly.cone(0.22, h * 0.6, 6), leaf.lightened(0.15), p + Vector3(0, 0.2 + h * 0.85, 0))


## Small flowers: white and the world's accent, softly lit.
func _glow_plants(accent: Color) -> void:
	var spots := [Vector3(0.45, 0, 0.55), Vector3(-0.5, 0, 0.6), Vector3(0.95, 0, 0.2), Vector3(-0.2, 0, -0.3)]
	var i := 0
	for s in spots:
		var col := Color(0.97, 0.96, 1.0) if i % 2 == 0 else accent
		LowPoly.part(self, LowPoly.sphere(0.045, 6, 3), col, Vector3(s.x * radius, TOP_Y + 0.08, s.z * radius), 0.6)
		i += 1


func _crystals(dim: bool, accent: Color) -> void:
	var spots := [Vector3(-0.6, 0, -0.4), Vector3(0.65, 0, -0.5), Vector3(0.1, 0, -0.85), Vector3(-0.9, 0, 0.3)]
	var rng := _rng()
	var i := 0
	for s in spots:
		var col := accent if i % 2 == 0 else accent.darkened(0.25)
		var h := rng.randf_range(0.45, 0.9)
		var cr := LowPoly.crystal(self, col, h, 0.12, Vector3(s.x * radius, TOP_Y + h * 0.3, s.z * radius),
			0.3 if dim else 0.7)
		cr.rotation_degrees = Vector3(rng.randf_range(-12, 12), rng.randf_range(0, 90), rng.randf_range(-12, 12))
		i += 1


func _pillars(stone: Color) -> void:
	for s in [Vector3(-0.65, 0, -0.45), Vector3(0.7, 0, -0.4)]:
		var h := 0.9 if s.x < 0 else 0.55
		LowPoly.part(self, LowPoly.cylinder(0.11, 0.13, h, 6), stone, Vector3(s.x * radius, TOP_Y + h * 0.5, s.z * radius))
		LowPoly.part(self, LowPoly.cuboid(Vector3(0.32, 0.08, 0.32)), stone.lightened(0.2),
			Vector3(s.x * radius, TOP_Y + h + 0.04, s.z * radius))
	LowPoly.part(self, LowPoly.cuboid(Vector3(0.4, 0.12, 0.2)), stone.darkened(0.2), Vector3(0.2, TOP_Y + 0.06, -0.85))


func _clouds() -> void:
	var white := Color(0.961, 0.961, 1.000)
	for s in [Vector3(-1.2, -0.7, 0.4), Vector3(1.3, -0.9, 0.2)]:
		for k in 3:
			LowPoly.part(self, LowPoly.sphere(0.22 - k * 0.04, 7, 4), white,
				Vector3(s.x * radius + k * 0.2, s.y, s.z), 0.3)
