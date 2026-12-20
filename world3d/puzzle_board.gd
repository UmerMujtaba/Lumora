class_name PuzzleBoard
extends Node3D
## One puzzle level as a floating low-poly diorama built from LevelData rows.
## Owns the puzzle state (orbs, switch, crystal, portal), path-finding for
## tap-to-walk, and a solver used by hints. See tools/level_tool.py for the
## tile legend; the same rules are implemented here and in the solver there.

signal orb_collected(count: int, total: int)
signal switch_flipped(is_on: bool)
signal crystal_lit
signal portal_opened

const DIRS: Array[Vector2i] = [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]
const FLOOR := ".SOPW"

var rows: Array = []
var w := 0
var h := 0
var theme := "forest"
var need := 1
var switch_on := false
var lit := false
var start := Vector2i.ZERO
var portal := Vector2i.ZERO
var crystal := Vector2i(-1, -1)
var total_orbs := 0
var collected: Dictionary = {}          # Vector2i -> true
var _orb_nodes: Dictionary = {}         # Vector2i -> LightOrb
var _orb_index: Dictionary = {}         # Vector2i -> bit index
var _bridges: Array[Dictionary] = []    # {"cell", "kind", "node", "ghost"}
var _switch_mats: Array[StandardMaterial3D] = []
var _crystal_mat: StandardMaterial3D
var _crystal_halo: MeshInstance3D
var _portal_mat: StandardMaterial3D
var _portal_light: OmniLight3D
var _hint_marks: Array[Node3D] = []
var _palette: Dictionary


# --- Setup ----------------------------------------------------------------------

func setup(level: Dictionary, world_theme: String) -> void:
	theme = world_theme
	rows = level["rows"]
	need = int(level.get("need", 1))
	h = rows.size()
	w = 0
	for r in rows:
		w = maxi(w, String(r).length())
	_palette = FloatingIsland.THEMES.get(theme, FloatingIsland.THEMES["forest"])
	for y in h:
		for x in w:
			var c := Vector2i(x, y)
			match char_at(c):
				"S":
					start = c
				"P":
					portal = c
				"C":
					crystal = c
				"O":
					_orb_index[c] = total_orbs
					total_orbs += 1
	_build()


func char_at(c: Vector2i) -> String:
	if c.y < 0 or c.y >= h or c.x < 0:
		return "#"
	var r := String(rows[c.y])
	return r[c.x] if c.x < r.length() else "#"


func cell_to_world(c: Vector2i) -> Vector3:
	return Vector3(c.x - (w - 1) * 0.5, 0.0, c.y - (h - 1) * 0.5)


func world_to_cell(p: Vector3) -> Vector2i:
	return Vector2i(roundi(p.x + (w - 1) * 0.5), roundi(p.z + (h - 1) * 0.5))


func in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < w and c.y < h


# --- Rules ----------------------------------------------------------------------

func is_walkable(c: Vector2i, sw := switch_on, crystal_lit := lit) -> bool:
	var t := char_at(c)
	if FLOOR.contains(t):
		return true
	match t:
		"g":
			return sw
		"h":
			return not sw
		"b":
			return crystal_lit
	return false


func all_orbs() -> bool:
	return collected.size() == total_orbs


func next_to_crystal(c: Vector2i) -> bool:
	return crystal.x >= 0 and absi(crystal.x - c.x) + absi(crystal.y - c.y) == 1


func can_place_light(at: Vector2i) -> bool:
	return not lit and next_to_crystal(at) and collected.size() >= need


## Shortest walk from `from` to `to` with the current switch state, flipping
## it when the walk crosses a switch. Returns cells to step on (not `from`).
func find_path(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if from == to or not in_bounds(to):
		return result
	var s0 := [from, switch_on]
	var prev := {s0: null}
	var queue: Array = [s0]
	var goal: Variant = null
	while not queue.is_empty():
		var s: Array = queue.pop_front()
		var pos: Vector2i = s[0]
		var sw: bool = s[1]
		if pos == to:
			goal = s
			break
		for d in DIRS:
			var n := pos + d
			if not in_bounds(n) or not is_walkable(n, sw, lit):
				continue
			var sw2 := (not sw) if char_at(n) == "W" else sw
			var ns := [n, sw2]
			if not prev.has(ns):
				prev[ns] = s
				queue.append(ns)
	if goal == null:
		return result
	var cur: Variant = goal
	while cur != null and cur != s0:
		result.push_front((cur as Array)[0])
		cur = prev[cur]
	return result


## Applies the effects of stepping onto `c`. Returns what happened.
func step_onto(c: Vector2i) -> Dictionary:
	var events := {}
	if _orb_nodes.has(c) and not collected.has(c):
		collected[c] = true
		events["orb"] = true
		var orb: LightOrb = _orb_nodes[c]
		orb.collect_to(orb.global_position + Vector3(0, 1.2, 0), 0.4)
		orb.create_tween().tween_callback(orb.queue_free).set_delay(0.45)
		orb_collected.emit(collected.size(), total_orbs)
		if all_orbs():
			_open_portal()
			events["portal"] = true
	if char_at(c) == "W":
		set_switch(not switch_on)
		events["switch"] = switch_on
	return events


func set_switch(on: bool) -> void:
	switch_on = on
	for m in _switch_mats:
		create_tween().tween_property(m, "emission_energy_multiplier", 2.5 if on else 0.3, 0.25)
	_update_bridges(true)
	switch_flipped.emit(on)


func place_light() -> void:
	if lit:
		return
	lit = true
	var t := create_tween().set_parallel(true)
	t.tween_property(_crystal_mat, "emission_energy_multiplier", 4.0, 0.6)
	t.tween_property(_crystal_halo, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_BACK)
	_update_bridges(true)
	crystal_lit.emit()


func _open_portal() -> void:
	var t := create_tween().set_parallel(true)
	t.tween_property(_portal_mat, "emission_energy_multiplier", 3.5, 0.8)
	t.tween_property(_portal_light, "light_energy", 2.5, 0.8)
	_portal_mat.albedo_color = Palette.CYAN
	_portal_mat.emission = Palette.CYAN
	portal_opened.emit()


## Bridges rise one plank at a time; inactive ones show a faint ghost outline.
func _update_bridges(animate: bool) -> void:
	var i := 0
	for b in _bridges:
		var active := is_walkable(b["cell"])
		var node: Node3D = b["node"]
		var ghost: Node3D = b["ghost"]
		var target := Vector3.ONE if active else Vector3(1, 0.05, 1)
		ghost.visible = not active
		if animate:
			var t := create_tween()
			t.tween_interval(0.07 * i)
			t.tween_property(node, "scale", target, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			if active:
				t.tween_callback(Sound.play.bind("tap", 0.9 + 0.08 * i, -6.0))
			i += 1
		else:
			node.scale = target


# --- Solver (for hints) -------------------------------------------------------------

## Fewest-steps plan from `pos` in the current state.
## Returns a list of actions: Vector2i = step onto that cell, "light" = place light.
func solve(pos: Vector2i) -> Array:
	var mask := 0
	for c in collected:
		mask |= 1 << int(_orb_index[c])
	var full := (1 << total_orbs) - 1
	var s0 := [pos, mask, switch_on, lit]
	var prev := {s0: null}
	var act := {s0: null}
	var dq: Array = [s0]
	var goal: Variant = null
	while not dq.is_empty():
		var s: Array = dq.pop_front()
		var p: Vector2i = s[0]
		var m: int = s[1]
		var sw: bool = s[2]
		var l: bool = s[3]
		if p == portal and m == full:
			goal = s
			break
		if crystal.x >= 0 and not l and _bits(m) >= need and next_to_crystal(p):
			var ls := [p, m, sw, true]
			if not prev.has(ls):
				prev[ls] = s
				act[ls] = "light"
				dq.push_front(ls)
		for d in DIRS:
			var n := p + d
			if not in_bounds(n) or not is_walkable(n, sw, l):
				continue
			var m2 := m
			if _orb_index.has(n):
				m2 = m | (1 << int(_orb_index[n]))
			var sw2 := (not sw) if char_at(n) == "W" else sw
			var ns := [n, m2, sw2, l]
			if not prev.has(ns):
				prev[ns] = s
				act[ns] = n
				dq.append(ns)
	var plan: Array = []
	if goal == null:
		return plan
	var cur: Variant = goal
	while cur != null and prev[cur] != null:
		plan.push_front(act[cur])
		cur = prev[cur]
	return plan


func _bits(m: int) -> int:
	var n := 0
	while m > 0:
		n += m & 1
		m >>= 1
	return n


func show_hint_path(cells: Array) -> void:
	clear_hint()
	var mat := LowPoly.material(Palette.GOLD, 3.0)
	var i := 0
	for c in cells:
		var mark := MeshInstance3D.new()
		mark.mesh = LowPoly.sphere(0.09, 6, 3)
		mark.material_override = mat
		mark.position = cell_to_world(c) + Vector3(0, 0.12, 0)
		mark.scale = Vector3.ONE * 0.01
		add_child(mark)
		_hint_marks.append(mark)
		var t := mark.create_tween()
		t.tween_interval(0.08 * i)
		t.tween_property(mark, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK)
		i += 1


func show_hint_crystal() -> void:
	clear_hint()
	if crystal.x < 0:
		return
	var ring := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = 0.48
	m.bottom_radius = 0.48
	m.height = 0.02
	ring.mesh = m
	ring.material_override = LowPoly.halo_material(Palette.GOLD, 0.45)
	ring.position = cell_to_world(crystal) + Vector3(0, 0.03, 0)
	add_child(ring)
	_hint_marks.append(ring)


func clear_hint() -> void:
	for m in _hint_marks:
		if is_instance_valid(m):
			m.queue_free()
	_hint_marks.clear()


func pulse_target(c: Vector2i, ok: bool) -> void:
	var ring := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = 0.42
	m.bottom_radius = 0.42
	m.height = 0.02
	ring.mesh = m
	ring.material_override = LowPoly.halo_material(Palette.CYAN if ok else Palette.LAVENDER, 0.5)
	ring.position = cell_to_world(c) + Vector3(0, 0.02, 0)
	add_child(ring)
	var t := ring.create_tween().set_parallel(true)
	t.tween_property(ring, "scale", Vector3(1.4, 1, 1.4), 0.4)
	t.tween_property(ring.material_override, "albedo_color:a", 0.0, 0.4)
	t.chain().tween_callback(ring.queue_free)


# --- Building the diorama -------------------------------------------------------------

func _build() -> void:
	var top: Color = _palette["top"]
	var side: Color = _palette["side"]
	var rock: Color = _palette["rock"]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(rows))
	for y in h:
		for x in w:
			var c := Vector2i(x, y)
			var t := char_at(c)
			if t == "#":
				continue
			var p := cell_to_world(c)
			if "gbh".contains(t):
				_bridge(c, t, p)
				continue
			var shade := top.lightened(0.07) if (x + y) % 2 == 0 else top
			LowPoly.part(self, LowPoly.cuboid(Vector3(0.94, 0.3, 0.94)), shade, p + Vector3(0, -0.15, 0))
			LowPoly.part(self, LowPoly.cuboid(Vector3(0.9, 0.12, 0.9)), side, p + Vector3(0, -0.36, 0))
			var under := LowPoly.part(self, LowPoly.cylinder(0.42, 0.04, rng.randf_range(0.5, 1.1), 4), rock,
				p + Vector3(0, -0.72, 0))
			under.rotation_degrees.y = 45.0 + rng.randf_range(-12, 12)
			match t:
				"O":
					var orb := LightOrb.new()
					orb.position = p + Vector3(0, 0.5, 0)
					orb.scale = Vector3.ONE * 0.85
					add_child(orb)
					_orb_nodes[c] = orb
				"T":
					LowPoly.part(self, LowPoly.cylinder(0.05, 0.07, 0.2, 5), Color(0.42, 0.29, 0.23), p + Vector3(0, 0.1, 0))
					var hgt := rng.randf_range(0.7, 0.95)
					LowPoly.part(self, LowPoly.cone(0.34, hgt, 6), Color(0.247, 0.682, 0.478), p + Vector3(0, 0.2 + hgt * 0.5, 0))
					LowPoly.part(self, LowPoly.cone(0.24, hgt * 0.6, 6), top.lightened(0.12), p + Vector3(0, 0.2 + hgt * 0.85, 0))
				"R":
					var r := LowPoly.part(self, LowPoly.sphere(0.32, 6, 3), rock.lightened(0.25), p + Vector3(0, 0.18, 0))
					r.scale = Vector3(1.1, 0.75, 1.0)
				"W":
					var mat := LowPoly.material(Palette.CYAN, 0.3).duplicate() as StandardMaterial3D
					_switch_mats.append(mat)
					var plate := LowPoly.part(self, LowPoly.cylinder(0.3, 0.34, 0.07, 8), Palette.CYAN, p + Vector3(0, 0.035, 0))
					plate.material_override = mat
				"C":
					_build_crystal(p)
				"P":
					_build_portal(p)
	for b in _bridges:
		(b["node"] as Node3D).scale = Vector3(1, 0.05, 1)
	_update_bridges(false)


func _bridge(c: Vector2i, kind: String, p: Vector3) -> void:
	var col := Palette.CYAN if kind != "h" else Palette.LAVENDER
	var node := Node3D.new()
	node.position = p + Vector3(0, -0.06, 0)
	add_child(node)
	var mat := LowPoly.material(col, 1.6)
	for k in 3:
		var plank := MeshInstance3D.new()
		plank.mesh = LowPoly.faceted(LowPoly.cuboid(Vector3(0.28, 0.12, 0.9)))
		plank.material_override = mat
		plank.position = Vector3(-0.31 + k * 0.31, 0, 0)
		node.add_child(plank)
	var ghost := MeshInstance3D.new()
	ghost.mesh = LowPoly.cuboid(Vector3(0.9, 0.04, 0.9))
	ghost.material_override = LowPoly.halo_material(col, 0.14)
	ghost.position = p + Vector3(0, -0.04, 0)
	add_child(ghost)
	_bridges.append({"cell": c, "kind": kind, "node": node, "ghost": ghost})


func _build_crystal(p: Vector3) -> void:
	var stone := Color(0.61, 0.58, 0.79)
	LowPoly.part(self, LowPoly.cylinder(0.22, 0.27, 0.26, 6), stone, p + Vector3(0, 0.13, 0))
	_crystal_mat = LowPoly.material(Palette.CYAN, 0.25).duplicate() as StandardMaterial3D
	var top := LowPoly.part(self, LowPoly.cone(0.16, 0.5, 4), Palette.CYAN, p + Vector3(0, 0.62, 0))
	var bottom := LowPoly.part(self, LowPoly.cone(0.16, 0.24, 4), Palette.CYAN, p + Vector3(0, 0.25, 0))
	bottom.rotation_degrees.x = 180.0
	top.material_override = _crystal_mat
	bottom.material_override = _crystal_mat
	_crystal_halo = MeshInstance3D.new()
	_crystal_halo.mesh = LowPoly.sphere(0.5, 16, 8)
	_crystal_halo.material_override = LowPoly.halo_material(Palette.CYAN, 0.16)
	_crystal_halo.position = p + Vector3(0, 0.5, 0)
	_crystal_halo.scale = Vector3.ONE * 0.2
	add_child(_crystal_halo)


func _build_portal(p: Vector3) -> void:
	var stone := Color(0.79, 0.71, 0.54)
	for side in [-1.0, 1.0]:
		LowPoly.part(self, LowPoly.cuboid(Vector3(0.14, 0.95, 0.18)), stone, p + Vector3(0.36 * side, 0.475, -0.25))
	LowPoly.part(self, LowPoly.cuboid(Vector3(0.9, 0.16, 0.22)), stone.lightened(0.15), p + Vector3(0, 1.0, -0.25))
	_portal_mat = LowPoly.material(Palette.VIOLET, 0.4).duplicate() as StandardMaterial3D
	_portal_mat.albedo_color = Color(0.3, 0.25, 0.55)
	_portal_mat.emission = Palette.LAVENDER
	var inner := MeshInstance3D.new()
	inner.mesh = LowPoly.cuboid(Vector3(0.56, 0.86, 0.04))
	inner.material_override = _portal_mat
	inner.position = p + Vector3(0, 0.47, -0.25)
	add_child(inner)
	_portal_light = OmniLight3D.new()
	_portal_light.light_color = Palette.CYAN
	_portal_light.light_energy = 0.0
	_portal_light.omni_range = 2.5
	_portal_light.position = p + Vector3(0, 0.6, 0.1)
	add_child(_portal_light)
