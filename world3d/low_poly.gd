class_name LowPoly
extends RefCounted
## Helpers for the flat-shaded "premium low-poly" placeholder art.
## Swap any of these for Blender .glb models later: the scenes only care
## about Node3D positions, not how the meshes were made.

static var _materials := {}
static var _meshes := {}   # faceted meshes, shared by shape (they are never edited)

const _SHAPE_KEYS: Array[String] = ["size", "top_radius", "bottom_radius", "height", "radius",
	"radial_segments", "rings", "left_to_right", "is_hemisphere", "cap_top", "cap_bottom"]


## Re-builds a primitive mesh with flat (per-face) normals for the faceted look.
## Results are cached by shape, so a forest of identical cones (or Lumi's parts
## on every screen) is only built once: this keeps scene changes quick.
static func faceted(src: Mesh) -> ArrayMesh:
	var key := ""
	if src is PrimitiveMesh:
		key = src.get_class()
		for k in _SHAPE_KEYS:
			var v: Variant = src.get(k)
			if v != null:
				key += "|%s" % str(v)
		if _meshes.has(key):
			return _meshes[key]
	var built := _build_faceted(src)
	if key != "":
		_meshes[key] = built
	return built


static func _build_faceted(src: Mesh) -> ArrayMesh:
	var arrays := src.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	if indices.is_empty():
		for v in verts:
			st.add_vertex(v)
	else:
		for i in indices:
			st.add_vertex(verts[i])
	st.generate_normals()
	return st.commit()


static func material(color: Color, emission := 0.0, roughness := 0.85) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f" % [color.to_html(), emission, roughness]
	if _materials.has(key):
		return _materials[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = 0.0
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	_materials[key] = m
	return m


## A soft see-through halo (for orbs and crystals).
static func halo_material(color: Color, alpha := 0.25) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	return m


## Adds a faceted mesh part to `parent` and returns it.
static func part(parent: Node3D, mesh: PrimitiveMesh, color: Color, pos := Vector3.ZERO,
		emission := 0.0, scale := Vector3.ONE, roughness := 0.85) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = faceted(mesh)
	mi.material_override = material(color, emission, roughness)
	mi.position = pos
	mi.scale = scale
	parent.add_child(mi)
	return mi


# --- Primitive shortcuts -------------------------------------------------------

static func sphere(radius: float, segments := 8, rings := 5) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = segments
	m.rings = rings
	return m


static func cylinder(top: float, bottom: float, height: float, segments := 8) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = height
	m.radial_segments = segments
	m.rings = 1
	return m


static func cone(radius: float, height: float, segments := 6) -> CylinderMesh:
	return cylinder(0.0, radius, height, segments)


static func cuboid(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


static func capsule(radius: float, height: float) -> CapsuleMesh:
	var m := CapsuleMesh.new()
	m.radius = radius
	m.height = height
	m.radial_segments = 8
	m.rings = 2
	return m


## A glowing double-pyramid crystal. Returns its root Node3D.
static func crystal(parent: Node3D, color: Color, height := 0.6, radius := 0.16,
		pos := Vector3.ZERO, emission := 2.0) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)
	part(root, cone(radius, height * 0.65, 4), color, Vector3(0, height * 0.325, 0), emission)
	var bottom := part(root, cone(radius, height * 0.35, 4), color, Vector3(0, -height * 0.175, 0), emission)
	bottom.rotation_degrees.x = 180.0
	return root
