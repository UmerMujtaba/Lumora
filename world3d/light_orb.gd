class_name LightOrb
extends Node3D
## A collectible light orb: glowing core, soft halo and a small gold light.

@export var color := Palette.GOLD
@export var bob_amount := 0.08

var _core: MeshInstance3D
var _halo: MeshInstance3D
var _base_y := 0.0
var _t := 0.0


func _ready() -> void:
	_base_y = position.y
	_core = LowPoly.part(self, LowPoly.sphere(0.13, 8, 5), color, Vector3.ZERO, 4.0)
	_halo = MeshInstance3D.new()
	_halo.mesh = LowPoly.sphere(0.3, 16, 8)
	_halo.material_override = LowPoly.halo_material(color, 0.16)
	add_child(_halo)
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 1.4
	light.omni_range = 2.2
	add_child(light)


func _process(delta: float) -> void:
	_t += delta
	position.y = _base_y + sin(_t * 2.0) * bob_amount
	_core.rotation.y += delta * 1.2
	var pulse := 1.0 + sin(_t * 3.0) * 0.08
	_halo.scale = Vector3.ONE * pulse


## Flies the orb to `target` (global position), shrinking as it goes.
func collect_to(target: Vector3, seconds := 0.45) -> Tween:
	var t := create_tween().set_parallel(true)
	t.tween_property(self, "global_position", target, seconds).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	t.tween_property(self, "scale", Vector3.ONE * 0.1, seconds).set_ease(Tween.EASE_IN)
	set_process(false)
	return t


## Pops the orb back in at `pos` (local).
func respawn(pos: Vector3) -> void:
	position = pos
	_base_y = pos.y
	scale = Vector3.ONE * 0.01
	set_process(true)
	create_tween().tween_property(self, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
