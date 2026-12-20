class_name LightBoard
extends Node3D
## One light puzzle as a floating low-poly diorama. Visuals only: the rules
## live in LightRules, and the game screen tells the board what to show with
## show_state(). Tiles start grey and bloom into colour where light touches.

signal shard_revealed

const BEAM_Y := 0.42
const PILLAR_H := 0.78
const GROUP_COLORS: Array[Color] = [Color(0.36, 0.87, 0.95), Color(1.0, 0.6, 0.8)]
## The floor is one seamless slab, 0.19 thick, seen from a true 2:1 isometric
## camera. Colours, tile surface and scenery come from world_look().
const SLAB := 0.19
## Unlit light gates: pale embers on a near-black band, with a dark window.
## Floors (dimmed or lit) sit in the middle tones, so dark + pale stands out
## on every world.
const GATE_OFF := Color(0.82, 0.80, 0.88)   # unlit embers
const GATE_BAND := Color(0.07, 0.06, 0.11)  # the ring's dark backing band
const GATE_HOLE := Color(0.07, 0.06, 0.11, 0.7)   # the window while unlit
const GATE_IDLE_SPIN := 0.12              # an unlit gate's ring barely turns
const LIGHTHOUSE_LAMP_Y := 0.42           # the beam leaves the lighthouse at lamp height
## The lighthouse, the light gates and the exit door share one size, so they
## read as one family; mirrors are about half of it.
const TALL_H := 0.92                      # height of lighthouse, gates and exit door (Lumi is ~0.7)
const TALL_W := 0.66                      # their footprint width
const MIRROR_R := 0.2                     # round mirror radius (diameter ~ half of TALL_H)
const BRIDGE_GHOST_A := 0.22

var rules: LightRules
## Beam colours: the light colour the player has equipped (Shop → Light).
var beam_core := Color(1.0, 0.95, 0.78)
var beam_glow := Color(1.0, 0.82, 0.4)
var theme := "forest"

var _palette: Dictionary
var _look: Dictionary          # this world's colours, tile surface and scenery (see world_look)
var _tops: Dictionary = {}          # Vector2i -> {"mats", "colors", "bloomed"}
var _rock_mats: Array[StandardMaterial3D] = []
var _trees: Array[Dictionary] = []    # {"mat", "color"}
var _mirrors: Dictionary = {}       # Vector2i -> {"pivot", "angle"}
var _crystals: Array[Dictionary] = []   # light gates: {"ring_mat", "pane", "col", "light", "spin", "speed", "sparks", "holder", "awake"}
var _bridges: Array[Dictionary] = []    # {"cell", "bit", "node", "ghost", "on"}
var _pillars: Array[Dictionary] = []    # {"cell", "bit", "node", "up"}
var _rings: Dictionary = {}         # Vector2i -> ring node
var _beam_root: Node3D
var _hint_root: Node3D
var _portal_mat: StandardMaterial3D
var _portal_light: OmniLight3D
var _portal_open := false
var _shard: Node3D
var _shard_shown := false
var _beam_sig := ""
var _beam_core_mat: StandardMaterial3D
var _beam_glow_mat: StandardMaterial3D
var _spark_mat: StandardMaterial3D


# --- Setup ----------------------------------------------------------------------------

func setup(level_rules: LightRules, world_theme: String) -> void:
	rules = level_rules
	theme = world_theme
	_palette = FloatingIsland.THEMES.get(theme, FloatingIsland.THEMES["forest"])
	_look = world_look(theme)
	_dim_tone = DIM_TONES.get(theme, DIM_TONES["forest"])
	var b := GameState.beam()
	beam_core = b["core"]
	beam_glow = b["glow"]
	_beam_core_mat = _unshaded(beam_core, 1.0)
	_beam_glow_mat = _unshaded(beam_glow, 0.28)
	_spark_mat = _unshaded(beam_core.lerp(Color.WHITE, 0.3), 1.0)
	_beam_root = Node3D.new()
	add_child(_beam_root)
	_hint_root = Node3D.new()
	add_child(_hint_root)
	_build()


func cell_to_world(c: Vector2i) -> Vector3:
	return Vector3(c.x - (rules.w - 1) * 0.5, 0.0, c.y - (rules.h - 1) * 0.5)


func point_to_world(p: Vector2) -> Vector3:
	return Vector3(p.x - (rules.w - 1) * 0.5, BEAM_Y, p.y - (rules.h - 1) * 0.5)


func world_to_cell(p: Vector3) -> Vector2i:
	return Vector2i(roundi(p.x + (rules.w - 1) * 0.5), roundi(p.z + (rules.h - 1) * 0.5))


## How high Lumi stands on a cell (a raised pillar lifts her).
func height_at(c: Vector2i, groups: int) -> float:
	var t := rules.tile(c)
	if (t == "!" and groups & 1) or (t == "@" and groups & 2):
		return PILLAR_H
	return 0.0


# --- Showing a state ----------------------------------------------------------------

## Updates everything from a settled state (LightRules.settle with paths).
## Returns the number of mirror bounces in a beam that just changed, or -1
## if the beam didn't change, so the game can play the bounce notes.
func show_state(state: Dictionary, settled: Dictionary, revealed: bool, shard_taken: bool, animate := true) -> int:
	var groups: int = settled["groups"]
	var awake: int = settled["awake"]
	# Mirrors: turns animate through turn_mirror(); undo and restart snap them here.
	if not animate:
		for c in _mirrors:
			var back: bool = (int(state["mir"]) >> int(rules.mirror_index[c])) & 1 == 1
			var m: Dictionary = _mirrors[c]
			m["angle"] = -45.0 if back else 45.0
			(m["pivot"] as Node3D).rotation_degrees.y = float(m["angle"])
	# Crystals.
	for i in _crystals.size():
		_set_crystal(i, awake & (1 << i) != 0, animate)
	# Bridges and pillars.
	var k := 0
	for b in _bridges:
		var on: bool = groups & int(b["bit"]) != 0
		if on != bool(b["on"]) or not animate:
			b["on"] = on
			_set_bridge(b, on, animate, k)
			k += 1
	for p in _pillars:
		var up: bool = groups & int(p["bit"]) != 0
		if up != bool(p["up"]) or not animate:
			p["up"] = up
			_set_pillar(p, up, animate)
	# Portal.
	if bool(state["open"]) != _portal_open:
		_set_portal(bool(state["open"]), animate)
	# Shard.
	if _shard:
		var show := revealed and not shard_taken
		if show and not _shard_shown:
			_shard_shown = true
			_shard.visible = true
			if animate:
				_shard.scale = Vector3.ONE * 0.05
				_shard.create_tween().tween_property(_shard, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_BACK)
				shard_revealed.emit()
		elif not show and _shard_shown and not animate:
			_shard_shown = false
			_shard.visible = false
	# Bloom where light falls.
	for c in settled["cells"]:
		_bloom(c, animate, 0.0)
	for i in rules.crystals.size():
		if awake & (1 << i):
			for d in LightRules.STEP:
				_bloom(rules.crystals[i] + d, animate, 0.15)
	# Beam.
	var paths: Array = settled["paths"]
	var sig := str(paths)
	if sig == _beam_sig:
		return -1
	_beam_sig = sig
	_draw_beam(paths, animate)
	return int(settled.get("bounces", 0))


func turn_mirror(c: Vector2i, animate := true) -> void:
	var m: Dictionary = _mirrors[c]
	m["angle"] = float(m["angle"]) + 90.0
	var pivot: Node3D = m["pivot"]
	if animate:
		var t := pivot.create_tween()
		t.tween_property(pivot, "rotation_degrees:y", float(m["angle"]), 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var hop := pivot.create_tween()
		hop.tween_property(pivot, "position:y", 0.12, 0.12)
		hop.tween_property(pivot, "position:y", 0.0, 0.16)
	else:
		pivot.rotation_degrees.y = float(m["angle"])


## Rings under the mirrors Lumi can turn right now.
func set_turnable(cells: Array) -> void:
	for c in _rings:
		var ring: Node3D = _rings[c]
		var on := cells.has(c)
		if on and not ring.visible:
			ring.visible = true
			ring.scale = Vector3.ONE * 0.6
			ring.create_tween().tween_property(ring, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK)
		elif not on:
			ring.visible = false


func take_shard() -> void:
	if not _shard:
		return
	var t := _shard.create_tween().set_parallel(true)
	t.tween_property(_shard, "position:y", _shard.position.y + 1.2, 0.5).set_ease(Tween.EASE_OUT)
	t.tween_property(_shard, "scale", Vector3.ONE * 0.05, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	t.chain().tween_callback(func() -> void:
		_shard.visible = false
		_shard.position.y -= 1.2
		_shard.scale = Vector3.ONE)
	_shard_shown = false


## The whole island blooms into colour, rippling out from `from`.
func bloom_all(from: Vector2i) -> void:
	for c in _tops:
		var dist := Vector2(c - from).length()
		_bloom(c, true, 0.06 * dist)
	_bloom_scenery(0.2)


# --- Hints and taps ---------------------------------------------------------------------

## Golden dots along the walk, and a gold ring on the mirror to turn next.
func show_hint(plan: Array, from: Vector2i) -> void:
	clear_hint()
	var i := 0
	var at := from
	for a in plan:
		if a.has("turn"):
			var ring := _ring_node(Palette.GOLD, 0.5)
			ring.position = cell_to_world(a["turn"]) + Vector3(0, 0.05, 0)
			_hint_root.add_child(ring)
			_pop_in(ring, 0.08 * i)
			break
		at = a["walk"]
		var dot := MeshInstance3D.new()
		dot.mesh = LowPoly.sphere(0.09, 6, 3)
		dot.material_override = LowPoly.material(Palette.GOLD, 3.0)
		dot.position = cell_to_world(at) + Vector3(0, 0.12, 0)
		_hint_root.add_child(dot)
		_pop_in(dot, 0.08 * i)
		i += 1
		if i >= 8:
			break


func clear_hint() -> void:
	for n in _hint_root.get_children():
		n.queue_free()


func pulse_target(c: Vector2i, ok: bool) -> void:
	var ring := _ring_node(Palette.CYAN if ok else Palette.LAVENDER, 0.42)
	ring.position = cell_to_world(c) + Vector3(0, 0.03, 0)
	add_child(ring)
	var mat := (ring.material_override as StandardMaterial3D)
	var t := ring.create_tween().set_parallel(true)
	t.tween_property(ring, "scale", Vector3(1.4, 1, 1.4), 0.4)
	t.tween_property(mat, "albedo_color:a", 0.0, 0.4)
	t.chain().tween_callback(ring.queue_free)


# --- Pieces ---------------------------------------------------------------------------

## A light gate: a dull, slowly turning ring of grey embers while off; once
## the beam reaches it the ring flares into its colour (cyan or pink), spins
## fast, throws sparks and the window inside shimmers.
func _set_crystal(i: int, on: bool, animate: bool) -> void:
	var c: Dictionary = _crystals[i]
	if bool(c["awake"]) == on and animate:
		return
	c["awake"] = on
	var col: Color = c["col"]
	var ring: StandardMaterial3D = c["ring_mat"]
	var pane: StandardMaterial3D = c["pane"]
	var light: OmniLight3D = c["light"]
	var spin: Tween = c["spin"]
	var sparks: CPUParticles3D = c["sparks"]
	sparks.emitting = on
	var old_speed := float(c["speed"])
	c["speed"] = 1.0 if on else GATE_IDLE_SPIN
	var ring_col := col if on else GATE_OFF
	var pane_col := Color(col.r, col.g, col.b, 0.45) if on else GATE_HOLE
	if animate:
		var t := create_tween().set_parallel(true)
		t.tween_property(ring, "albedo_color", ring_col, 0.35)
		t.tween_property(ring, "emission_energy_multiplier", 2.6 if on else 0.0, 0.4)
		t.tween_property(pane, "albedo_color", pane_col, 0.5)
		t.tween_property(pane, "emission_energy_multiplier", 1.2 if on else 0.0, 0.5)
		t.tween_property(light, "light_energy", 1.2 if on else 0.0, 0.45)
		t.tween_method(spin.set_speed_scale, old_speed, float(c["speed"]), 0.6)
		# The ring "opens": a quick flare in size as it lights.
		if on:
			var holder: Node3D = c["holder"]
			var pop := create_tween()
			pop.tween_property(holder, "scale", Vector3.ONE * 1.15, 0.18).set_trans(Tween.TRANS_BACK)
			pop.tween_property(holder, "scale", Vector3.ONE, 0.25)
	else:
		ring.albedo_color = ring_col
		ring.emission_energy_multiplier = 2.6 if on else 0.0
		pane.albedo_color = pane_col
		pane.emission_energy_multiplier = 1.2 if on else 0.0
		light.light_energy = 1.2 if on else 0.0
		spin.set_speed_scale(1.0 if on else GATE_IDLE_SPIN)


func _set_bridge(b: Dictionary, on: bool, animate: bool, order: int) -> void:
	var node: Node3D = b["node"]
	var ghost: Node3D = b["ghost"]
	ghost.visible = not on
	var target := Vector3.ONE if on else Vector3(1, 0.05, 1)
	if on:
		node.visible = true
	if animate:
		var t := node.create_tween()
		t.tween_interval(0.07 * order)
		t.tween_property(node, "scale", target, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if on:
			t.tween_callback(Sound.play.bind("tap", 0.9 + 0.08 * order, -6.0))
		else:
			t.tween_callback(func() -> void: node.visible = false)
	else:
		node.scale = target
		node.visible = on


func _set_pillar(p: Dictionary, up: bool, animate: bool) -> void:
	var node: Node3D = p["node"]
	var target := Vector3.ONE if up else Vector3(1, 0.04, 1)
	if animate:
		node.create_tween().tween_property(node, "scale", target, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if up:
			Sound.play("locked", 0.7, -8.0)
	else:
		node.scale = target


func _set_portal(open: bool, animate: bool) -> void:
	_portal_open = open
	var col := Palette.CYAN if open else Palette.LAVENDER
	_portal_mat.emission = col
	_portal_mat.albedo_color = Palette.CYAN if open else Color(0.3, 0.25, 0.55)
	if animate:
		var t := create_tween().set_parallel(true)
		t.tween_property(_portal_mat, "emission_energy_multiplier", 3.0 if open else 0.0, 0.8)
		t.tween_property(_portal_light, "light_energy", 2.5 if open else 0.0, 0.8)
	else:
		_portal_mat.emission_energy_multiplier = 3.0 if open else 0.0
		_portal_light.light_energy = 2.5 if open else 0.0


func _bloom(c: Vector2i, animate: bool, delay: float) -> void:
	if not _tops.has(c):
		return
	var t: Dictionary = _tops[c]
	if t["bloomed"]:
		return
	t["bloomed"] = true
	var mats: Array = t["mats"]
	var colors: Array = t["colors"]
	for i in mats.size():
		var mat: StandardMaterial3D = mats[i]
		if animate:
			var tw := create_tween()
			tw.tween_interval(delay)
			tw.tween_property(mat, "albedo_color", colors[i], 0.6)
		else:
			mat.albedo_color = colors[i]


## Rock and trees turn from dusk to colour once the portal opens.
func _bloom_scenery(delay: float) -> void:
	for m in _rock_mats:
		create_tween().tween_property(m, "albedo_color", _look["rock"], 1.2).set_delay(delay)
	for tr in _trees:
		var mat: StandardMaterial3D = tr["mat"]
		create_tween().tween_property(mat, "albedo_color", tr["color"], 0.8).set_delay(delay)
		if float(tr.get("glow", 0.0)) > 0.0:
			mat.emission_enabled = true
			mat.emission = tr["color"]
			mat.emission_energy_multiplier = 0.0
			create_tween().tween_property(mat, "emission_energy_multiplier", float(tr["glow"]), 0.8).set_delay(delay)


func _draw_beam(paths: Array, animate: bool) -> void:
	for n in _beam_root.get_children():
		n.queue_free()
	for pts in paths:
		var delay := 0.0
		for i in range(pts.size() - 1):
			var a := point_to_world(pts[i])
			var b := point_to_world(pts[i + 1])
			var length := a.distance_to(b)
			if length < 0.05:
				continue
			var seg := _segment(a, b, length)
			_beam_root.add_child(seg)
			if animate:
				seg.scale = Vector3(0.01, 1, 1)
				var t := seg.create_tween()
				t.tween_interval(delay)
				t.tween_property(seg, "scale:x", 1.0, 0.07 * length)
				delay += 0.07 * length
			if i > 0:
				var glint := MeshInstance3D.new()
				glint.mesh = LowPoly.sphere(0.11, 8, 4)
				glint.material_override = _beam_core_mat
				glint.position = a
				_beam_root.add_child(glint)
		# A soft burst where the beam ends.
		var end := point_to_world(pts[pts.size() - 1])
		var flare := MeshInstance3D.new()
		flare.mesh = LowPoly.sphere(0.16, 10, 5)
		flare.material_override = _beam_glow_mat
		flare.position = end
		_beam_root.add_child(flare)


func _segment(a: Vector3, b: Vector3, length: float) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = a
	var dir := b - a
	pivot.rotation.y = atan2(-dir.z, dir.x)
	var core := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(length, 0.06, 0.06)
	core.mesh = cm
	core.material_override = _beam_core_mat
	core.position = Vector3(length * 0.5, 0, 0)
	pivot.add_child(core)
	var glow := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(length, 0.2, 0.2)
	glow.mesh = gm
	glow.material_override = _beam_glow_mat
	glow.position = core.position
	pivot.add_child(glow)
	var sparks := CPUParticles3D.new()
	sparks.amount = maxi(4, int(length * 4))
	sparks.lifetime = 0.9
	sparks.local_coords = true
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	sparks.emission_box_extents = Vector3(length * 0.5, 0.06, 0.06)
	sparks.position = core.position
	sparks.direction = Vector3.UP
	sparks.spread = 60.0
	sparks.gravity = Vector3.ZERO
	sparks.initial_velocity_min = 0.05
	sparks.initial_velocity_max = 0.25
	sparks.scale_amount_min = 0.5
	sparks.scale_amount_max = 1.0
	var sm := SphereMesh.new()
	sm.radius = 0.025
	sm.height = 0.05
	sm.radial_segments = 4
	sm.rings = 2
	sparks.mesh = sm
	sparks.material_override = _spark_mat
	pivot.add_child(sparks)
	return pivot


func _unshaded(color: Color, alpha: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(color, alpha)
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return m


func _ring_node(color: Color, radius: float) -> MeshInstance3D:
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = radius - 0.06
	tm.outer_radius = radius
	tm.rings = 24
	tm.ring_segments = 6
	ring.mesh = tm
	var m := _unshaded(color, 0.85)
	m.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	ring.material_override = m
	return ring


func _pop_in(n: Node3D, delay: float) -> void:
	n.scale = Vector3.ONE * 0.01
	var t := n.create_tween()
	t.tween_interval(delay)
	t.tween_property(n, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK)


# --- World looks ---------------------------------------------------------------------------

## Each world's own look (jewel tones): lit tile colours (checker pair), side,
## rim, rock, the tile surface style and its scenery props. Colour rule: gold
## is only the light (lighthouse, beam, coin), cyan and pink are only the
## light gates and what they control; floors and scenery never use them. Before the light
## arrives every piece shows a dim, greyed version of the same colours.
static func world_look(world_theme: String) -> Dictionary:
	match world_theme:
		"crystal":    # Glimmer Caverns: amethyst tiles, lilac trim
			return {"top": [Color(0.604, 0.537, 0.961), Color(0.557, 0.486, 0.941)], "side": Color(0.290, 0.239, 0.600), "rim": Color(0.800, 0.745, 1.000),
				"rim_glow": 0.0, "rock": Color(0.173, 0.137, 0.400), "accent": Color(0.760, 0.700, 1.000), "surface": "crystal", "prop": "crystals"}
		"ruins":      # Sunlit Ruins: warm sandstone bricks
			return {"top": [Color(0.910, 0.761, 0.529), Color(0.886, 0.725, 0.478)], "side": Color(0.604, 0.455, 0.282), "rim": Color(0.965, 0.886, 0.714),
				"rim_glow": 0.0, "rock": Color(0.420, 0.306, 0.200), "accent": Color(0.788, 0.545, 0.290), "surface": "bricks", "prop": "columns"}
		"sky":        # Skybound Isles: periwinkle marble with white trim. Mid-tone on
			# purpose: white floors hid Lumi, clouds and mirrors against the bright sky.
			return {"top": [Color(0.600, 0.690, 0.910), Color(0.560, 0.650, 0.885)], "side": Color(0.360, 0.440, 0.700), "rim": Color(0.960, 0.970, 1.000),
				"rim_glow": 0.0, "rock": Color(0.330, 0.410, 0.660), "accent": Color(0.900, 0.930, 1.000), "surface": "marble", "prop": "clouds"}
		"night":      # Starlit Night: deep indigo glass with silver
			return {"top": [Color(0.204, 0.235, 0.486), Color(0.180, 0.208, 0.439)], "side": Color(0.102, 0.122, 0.271), "rim": Color(0.788, 0.827, 1.000),
				"rim_glow": 0.0, "rock": Color(0.078, 0.094, 0.212), "accent": Color(0.788, 0.827, 1.000), "surface": "starglass", "prop": "lanterns"}
	# Whispering Forest: emerald grass (the design's colours)
	return {"top": [Color(0.420, 0.831, 0.604), Color(0.373, 0.796, 0.557)], "side": Color(0.239, 0.561, 0.416), "rim": Color(0.561, 0.890, 0.682),
		"rim_glow": 0.0, "rock": Color(0.165, 0.157, 0.314), "accent": Color(0.247, 0.682, 0.478), "surface": "grass", "prop": "trees"}


## Floor colours are matte: a little less saturated and never near-white, so
## the island never looks lit up or blooms. Only gameplay pieces glow.
static func _dull(c: Color) -> Color:
	return Color.from_hsv(c.h, c.s * 0.85, minf(c.v * 0.9, 0.82))


## The "asleep" version of a colour: greyed and darker.
## Each world fades unlit tiles toward its own shade, not one shared grey:
## a single purple-grey looked muddy on the bright sky world and off-key on
## the warm ruins. Set by setup() for the board being built.
const DIM_TONES := {
	"forest": [Color(0.12, 0.22, 0.22), 0.12],
	"crystal": [Color(0.20, 0.15, 0.38), 0.12],
	"ruins": [Color(0.34, 0.24, 0.21), 0.10],
	"sky": [Color(0.40, 0.46, 0.66), 0.05],
	"night": [Color(0.10, 0.11, 0.25), 0.10],
}
static var _dim_tone: Array = DIM_TONES["forest"]


static func dim(c: Color) -> Color:
	return c.lerp(_dim_tone[0], 0.55).darkened(_dim_tone[1])


# --- Building the diorama -----------------------------------------------------------------

func _build() -> void:
	var top: Color = _look["top"][1]
	var side: Color = _look["side"]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(rules.rows))
	_build_rock()
	for y in rules.h:
		for x in rules.w:
			var c := Vector2i(x, y)
			var t := rules.tile(c)
			var p := cell_to_world(c)
			if t == "#" or t == "":
				continue
			if t == "1" or t == "2":
				_bridge(c, t, p)
				continue
			_floor_tile(c, p, top, side)
			match t:
				"T":
					_footprint(p)
					_build_prop(p, rng)
				"R":
					_footprint(p)
					_build_boulder(p, rng)
				"/", "\\":
					_build_mirror(c, p, t == "\\")
				"A", "B", "a", "b":
					_build_crystal(t, p)
				">", "<", "^", "v":
					_build_source(p, LightRules.DIRS[t])
				"!", "@":
					_build_pillar(c, t, p)
				"P":
					_build_portal(p)
				"H":
					_build_shard(p)


func _bridge(c: Vector2i, kind: String, p: Vector3) -> void:
	# A slab of light the same size as a floor tile: a faint outline while its
	# crystal sleeps, a solid glowing tile while it is awake.
	var col := GROUP_COLORS[0 if kind == "1" else 1]
	var node := Node3D.new()
	node.position = p
	add_child(node)
	var top := MeshInstance3D.new()
	top.mesh = LowPoly.cuboid(Vector3(1.0, 0.04, 1.0))
	top.material_override = _flat(col, 0.6)
	top.position = Vector3(0, -0.02, 0)
	node.add_child(top)
	var side := MeshInstance3D.new()
	side.mesh = LowPoly.cuboid(Vector3(1.0, SLAB - 0.04, 1.0))
	side.material_override = _flat(col.darkened(0.3))
	side.position = Vector3(0, -0.04 - (SLAB - 0.04) * 0.5, 0)
	node.add_child(side)
	var ghost := MeshInstance3D.new()
	ghost.mesh = LowPoly.cuboid(Vector3(1.0, 0.02, 1.0))
	var gm := _flat(col)
	gm.albedo_color.a = BRIDGE_GHOST_A
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ghost.material_override = gm
	ghost.position = p + Vector3(0, -0.01, 0)
	add_child(ghost)
	# A coloured outline (in the ghost, so it hides with it) says "a bridge
	# goes here once its gate is lit". Until then the gap can't be walked.
	var edge := _flat(col)
	for k in 4:
		var bar := MeshInstance3D.new()
		var along_x := k < 2
		bar.mesh = LowPoly.cuboid(Vector3(0.9 if along_x else 0.05, 0.03, 0.05 if along_x else 0.9))
		bar.material_override = edge
		var off := 0.45 * (1.0 if k % 2 == 0 else -1.0)
		bar.position = Vector3(0, 0.0, off) if along_x else Vector3(off, 0.0, 0)
		ghost.add_child(bar)
	node.scale = Vector3(1, 0.05, 1)
	node.visible = false
	_bridges.append({"cell": c, "bit": LightRules.group_bit(kind), "node": node, "ghost": ghost, "on": false})


## One floor tile, polished version of the design's slab: a continuous dark
## base (its top shows as thin grout lines between tiles), a slightly inset
## checker cap with a soft lighter centre (reads as a bevel), and a raised rim
## along the island's outer edges. Every piece blooms into colour with light.
func _floor_tile(c: Vector2i, p: Vector3, _top: Color, side: Color) -> void:
	var alt := (c.x + c.y) % 2 == 0
	var lit_top: Color = _dull(_look["top"][0 if alt else 1])
	var mats: Array = []
	var colors: Array = []
	# Base: the full cell, so neighbouring tiles join into one slab.
	var base_mat := _flat(dim(side))
	_box(p + Vector3(0, -SLAB * 0.5 - 0.02, 0), Vector3(1.0, SLAB - 0.04, 1.0), base_mat)
	mats.append(base_mat)
	colors.append(side)
	# Cap(s): inset so the base shows between them as grout.
	var surface := String(_look["surface"])
	if surface == "bricks":
		# Two bricks per tile, turning each tile so the pattern weaves.
		for k in 2:
			var bm := _flat(dim(lit_top.darkened(0.04 * k)))
			var off := (k - 0.5) * 0.47
			var pos := p + (Vector3(off, -0.02, 0) if alt else Vector3(0, -0.02, off))
			var size := Vector3(0.44, 0.04, 0.92) if alt else Vector3(0.92, 0.04, 0.44)
			_box(pos, size, bm)
			mats.append(bm)
			colors.append(lit_top.darkened(0.04 * k))
	else:
		var cap_mat := _flat(dim(lit_top))
		_box(p + Vector3(0, -0.02, 0), Vector3(0.92, 0.04, 0.92), cap_mat)
		mats.append(cap_mat)
		colors.append(lit_top)
	match surface:
		"grass", "marble":
			# A slightly lighter centre reads as a bevel.
			var glow_mat := _flat(dim(lit_top.lightened(0.03)))
			_box(p + Vector3(0, 0.002, 0), Vector3(0.72, 0.004, 0.72), glow_mat)
			mats.append(glow_mat)
			colors.append(lit_top.lightened(0.03))
			if surface == "marble" and alt:
				# A thin gold inlay on every other tile.
				var inlay := _flat(dim(_dull(_look["accent"])))
				var ring := _box(p + Vector3(0, 0.006, 0), Vector3(0.18, 0.004, 0.18), inlay)
				ring.rotation_degrees.y = 45.0
				mats.append(inlay)
				colors.append(_dull(_look["accent"]))
		"crystal":
			# A matte facet diamond in each tile.
			var facet := _flat(dim(_dull(_look["accent"])))
			var d := _box(p + Vector3(0, 0.003, 0), Vector3(0.36, 0.006, 0.36), facet)
			d.rotation_degrees.y = 45.0
			mats.append(facet)
			colors.append(_dull(_look["accent"]).lerp(lit_top, 0.45))
		"starglass":
			# A few silver star specks in the dark glass.
			var rng := RandomNumberGenerator.new()
			rng.seed = c.x * 73 + c.y * 191 + 5
			for i in rng.randi_range(1, 3):
				var sm := _flat(dim(_dull(_look["accent"])))
				_box(p + Vector3(rng.randf_range(-0.32, 0.32), 0.003, rng.randf_range(-0.32, 0.32)),
					Vector3(0.05, 0.006, 0.05), sm)
				mats.append(sm)
				colors.append(_dull(_look["accent"]))
	# Rim on outer edges (where the neighbour isn't floor).
	var rim_col: Color = _dull(_look["rim"])
	for d in LightRules.STEP:
		if _is_floor(c + d):
			continue
		var rim_mat := _flat(dim(rim_col))
		var along := Vector3(absf(float(d.y)), 0, absf(float(d.x)))   # the edge runs across the step
		var size := Vector3(1.0, 0.07, 1.0) * (along + Vector3(0, 1, 0)) + Vector3(absf(float(d.x)), 0, absf(float(d.y))) * 0.07
		# East/west rims sit 2 mm higher so the corner pieces never share a face.
		_box(p + Vector3(d.x * 0.465, 0.002 * absf(float(d.x)), d.y * 0.465), size, rim_mat)
		mats.append(rim_mat)
		colors.append(rim_col)
	_tops[c] = {"mats": mats, "colors": colors, "bloomed": false}


## World scenery on "T" tiles: trees, crystal clusters, broken columns, cloud
## puffs or lanterns. Dim until the portal opens, then bloom with the island.
func _build_prop(p: Vector3, rng: RandomNumberGenerator) -> void:
	var accent: Color = _look["accent"]
	match String(_look["prop"]):
		"crystals":
			for k in 3:
				var a := TAU * k / 3.0 + rng.randf() * 0.5
				var hgt := rng.randf_range(0.4, 0.75) * (1.0 if k == 0 else 0.7)
				var col: Color = accent if k == 1 else (_look["side"] as Color).lightened(0.2)
				var m := _scenery(LowPoly.cone(0.12, hgt, 4), col, p + Vector3(cos(a) * 0.14, hgt * 0.5, sin(a) * 0.14))
				m.rotation_degrees.z = 12.0 * cos(a)
				m.rotation_degrees.x = 12.0 * sin(a)
		"columns":
			var hgt := rng.randf_range(0.5, 0.85)
			_scenery(LowPoly.cylinder(0.17, 0.2, hgt, 8), _look["top"][0], p + Vector3(0, hgt * 0.5, 0))
			var cap := _scenery(LowPoly.cuboid(Vector3(0.46, 0.09, 0.46)), _look["rim"], p + Vector3(0, hgt + 0.045, 0))
			cap.rotation_degrees.y = rng.randf_range(-15, 15)
			cap.rotation_degrees.z = rng.randf_range(-6, 6)
		"clouds":
			for k in 3:
				var r := 0.2 - 0.04 * k
				_scenery(LowPoly.sphere(r, 8, 4), Color(1.000, 1.000, 1.000), p + Vector3(-0.14 + 0.15 * k, 0.24 + 0.05 * (k % 2), 0.05 * k))
		"lanterns":
			_scenery(LowPoly.cylinder(0.035, 0.05, 0.7, 6), _look["side"].lightened(0.3), p + Vector3(0, 0.35, 0))
			_scenery(LowPoly.sphere(0.1, 8, 4), Color(1.000, 0.890, 0.651), p + Vector3(0, 0.75, 0), 0.5)
		_:
			# Forest: a single cone tree (the design's tree).
			var hgt := rng.randf_range(0.78, 0.95)
			_scenery(LowPoly.cone(0.3, hgt, 6), accent, p + Vector3(0, hgt * 0.5, 0))


## A boulder blocks the tile: a big grey stone with a smaller one leaning on
## it, the same neutral stone in every world so it always reads as "rock".
func _build_boulder(p: Vector3, rng: RandomNumberGenerator) -> void:
	var col := Color(0.38, 0.36, 0.42)
	var r := _scenery(LowPoly.sphere(0.34, 6, 3), col, p + Vector3(0, 0.2, 0))
	r.scale = Vector3(1.05, 0.85, 1.0)
	r.rotation_degrees.y = rng.randf_range(0, 90)
	var small := _scenery(LowPoly.sphere(0.17, 5, 3), col.lightened(0.12), p + Vector3(0.24, 0.12, 0.18))
	small.rotation_degrees.y = rng.randf_range(0, 90)


## A dark shadow under anything that blocks a tile, so blocked tiles read at
## a glance on every world.
func _footprint(p: Vector3) -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(GATE_BAND.r, GATE_BAND.g, GATE_BAND.b, 0.45)
	var disc := CylinderMesh.new()
	disc.top_radius = 0.4
	disc.bottom_radius = 0.4
	disc.height = 0.004
	disc.radial_segments = 8
	var mi := MeshInstance3D.new()
	mi.mesh = disc
	mi.material_override = m
	mi.position = p + Vector3(0, 0.008, 0)
	add_child(mi)


## A flat-coloured scenery piece that starts dim and blooms when the portal opens.
func _scenery(mesh: PrimitiveMesh, color: Color, pos: Vector3, glow := 0.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = LowPoly.faceted(mesh)
	# Lit (not flat) so each facet catches light and the shape reads, and only
	# half-dimmed before the portal opens so it never melts into the floor.
	var mat := StandardMaterial3D.new()
	mat.roughness = 0.95
	mat.albedo_color = color.lerp(dim(color), 0.5)
	m.material_override = mat
	m.position = pos
	add_child(m)
	_trees.append({"mat": mat, "color": color, "glow": glow})
	return m


func _is_floor(c: Vector2i) -> bool:
	var t := rules.tile(c)
	return t != "" and t != "#" and t != "1" and t != "2"


func _box(pos: Vector3, size: Vector3, mat: StandardMaterial3D) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	m.mesh = bm
	m.material_override = mat
	m.position = pos
	add_child(m)
	return m


## One tidy rock under each separate island, kept inside its outline so none
## of it pokes out from under the slab (overlapping rocks used to flicker).
func _build_rock() -> void:
	var seen := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(rules.rows)) + 7
	var k := 0
	for y in rules.h:
		for x in rules.w:
			var start := Vector2i(x, y)
			if seen.has(start) or not _is_floor(start):
				continue
			# Flood-fill one island.
			var cells: Array[Vector2i] = []
			var queue: Array[Vector2i] = [start]
			seen[start] = true
			while not queue.is_empty():
				var c: Vector2i = queue.pop_back()
				cells.append(c)
				for d in LightRules.STEP:
					var n := c + d
					if not seen.has(n) and _is_floor(n):
						seen[n] = true
						queue.append(n)
			var lo := Vector2(cells[0])
			var hi := Vector2(cells[0])
			var sum := Vector2.ZERO
			for c in cells:
				lo = lo.min(Vector2(c))
				hi = hi.max(Vector2(c))
				sum += Vector2(c)
			var mid := sum / float(cells.size())
			var span := (hi - lo) + Vector2.ONE
			var radius := maxf(0.4, minf(span.x, span.y) * 0.42)
			var depth := clampf(radius * 1.6, 0.8, 2.2) + rng.randf_range(-0.1, 0.2)
			var mat := _flat(dim(_look["rock"]))
			_rock_mats.append(mat)
			var rock := MeshInstance3D.new()
			rock.mesh = LowPoly.faceted(LowPoly.cylinder(radius, 0.06, depth, 6))
			rock.material_override = mat
			var centre := cell_to_world(Vector2i(roundi(mid.x), roundi(mid.y)))
			# Each rock's top sits a hair lower than the last, so no two faces share a plane.
			rock.position = Vector3(centre.x, -SLAB - 0.004 * (k + 1) - depth * 0.5, centre.z)
			rock.rotation_degrees.y = rng.randf_range(0, 60)
			add_child(rock)
			k += 1


func _flat(color: Color, emission := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	return m


func _build_mirror(c: Vector2i, p: Vector3, back: bool) -> void:
	# A small stone foot and post holding a round gold-rimmed mirror that
	# turns. About half the height of the lighthouse and gates; its centre
	# sits at beam height.
	var stone := Color(0.62, 0.6, 0.72)
	LowPoly.part(self, LowPoly.cylinder(0.15, 0.19, 0.08, 8), stone, p + Vector3(0, 0.04, 0))
	var pivot := Node3D.new()
	pivot.position = p
	add_child(pivot)
	var post := MeshInstance3D.new()
	post.mesh = LowPoly.cuboid(Vector3(0.06, BEAM_Y - MIRROR_R - 0.04, 0.06))
	post.material_override = LowPoly.material(stone.darkened(0.1))
	post.position = Vector3(0, 0.08 + (BEAM_Y - MIRROR_R - 0.08) * 0.5, 0)
	pivot.add_child(post)
	# Deep blue glass with a white glint and a gold rim: dark-on-light and
	# gold-on-dark, so a mirror reads clearly on every world's floor.
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.22, 0.32, 0.58)
	glass.metallic = 0.6
	glass.roughness = 0.15
	var disc := CylinderMesh.new()
	disc.top_radius = MIRROR_R
	disc.bottom_radius = MIRROR_R
	disc.height = 0.04
	disc.radial_segments = 24
	var plate := MeshInstance3D.new()
	plate.mesh = disc
	plate.material_override = glass
	plate.rotation_degrees.x = 90.0
	plate.position = Vector3(0, BEAM_Y, 0)
	pivot.add_child(plate)
	var rim := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = MIRROR_R - 0.01
	tm.outer_radius = MIRROR_R + 0.035
	tm.rings = 24
	tm.ring_segments = 6
	rim.mesh = tm
	rim.material_override = LowPoly.material(Palette.GOLD_DEEP, 0.2)
	rim.rotation_degrees.x = 90.0
	rim.position = Vector3(0, BEAM_Y, 0)
	pivot.add_child(rim)
	for side in [-1.0, 1.0]:
		var glint := MeshInstance3D.new()
		glint.mesh = LowPoly.cuboid(Vector3(0.05, MIRROR_R * 1.1, 0.012))
		glint.material_override = _flat(Color(0.95, 0.97, 1.0))
		glint.position = Vector3(-0.05, BEAM_Y + 0.02, 0.024 * side)
		glint.rotation_degrees.z = -35.0
		pivot.add_child(glint)
	var angle := -45.0 if back else 45.0
	pivot.rotation_degrees.y = angle
	_mirrors[c] = {"pivot": pivot, "angle": angle}
	var ring := _ring_node(Palette.AQUA, 0.34)
	ring.position = p + Vector3(0, 0.1, 0)
	ring.visible = false
	add_child(ring)
	var pulse := ring.create_tween().set_loops()
	pulse.tween_property(ring, "scale", Vector3(1.08, 1, 1.08), 0.6).set_trans(Tween.TRANS_SINE)
	pulse.tween_property(ring, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_SINE)
	_rings[c] = ring


## Light gates (the puzzle targets) are spark-ring portals standing upright
## on a small stone foot, facing the camera's corner of the island. They are
## nothing like the exit door (a stone doorway). Kinds:
##   A, B: stay open once reached; drawn as a double ring of sparks.
##   a, b: open only while the beam is on them; a single, broken ring.
## A coloured stone in the foot says which bridges the gate controls.
func _build_crystal(kind: String, p: Vector3) -> void:
	var col := GROUP_COLORS[0 if kind.to_upper() == "A" else 1]
	var latching := kind == "A" or kind == "B"
	var stone := Color(0.5, 0.49, 0.58)
	var gate := Node3D.new()
	gate.position = p
	gate.rotation_degrees.y = 45.0
	add_child(gate)
	LowPoly.part(gate, LowPoly.cylinder(0.2, 0.25, 0.07, 8), stone, Vector3(0, 0.035, 0))
	LowPoly.part(gate, LowPoly.cuboid(Vector3(0.12, 0.04, 0.12)), col.darkened(0.2), Vector3(0, 0.08, 0.12))
	var radius := TALL_H * 0.5 - 0.06
	var cy := 0.08 + radius + 0.02
	var holder := Node3D.new()
	holder.position = Vector3(0, cy, 0)
	gate.add_child(holder)
	var spinner := Node3D.new()
	holder.add_child(spinner)
	var ring_mat := StandardMaterial3D.new()
	ring_mat.roughness = 1.0
	ring_mat.albedo_color = GATE_OFF
	ring_mat.emission_enabled = true
	ring_mat.emission = col
	ring_mat.emission_energy_multiplier = 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = int(p.x * 31.0 + p.z * 97.0) + 7
	# Short sparks around the circle, slightly ragged, like a ring drawn
	# by a spinning sparkler.
	var rings := [radius, radius - 0.07] if latching else [radius]
	for r in rings:
		var count := 26
		for k in count:
			if not latching and k % 4 == 3:
				continue   # gaps make the live gate's ring broken
			var a := TAU * k / count + rng.randf_range(-0.05, 0.05)
			var spark := MeshInstance3D.new()
			spark.mesh = LowPoly.cuboid(Vector3(0.1 + rng.randf_range(0.0, 0.05), 0.03, 0.03))
			spark.material_override = ring_mat
			var rr: float = r + rng.randf_range(-0.012, 0.012)
			spark.position = Vector3(cos(a) * rr, sin(a) * rr, 0)
			spark.rotation.z = a + PI * 0.5
			spinner.add_child(spark)
	# A solid dark band behind the sparks outlines the ring against any floor.
	var band := MeshInstance3D.new()
	var bt := TorusMesh.new()
	bt.outer_radius = radius + 0.05
	bt.inner_radius = (rings.back() as float) - 0.05
	bt.rings = 28
	bt.ring_segments = 6
	band.mesh = bt
	band.material_override = LowPoly.material(GATE_BAND, 0.0, 1.0)
	band.rotation_degrees.x = 90.0
	band.scale = Vector3(1, 0.35, 1)   # flatten the tube into a thin band
	band.position = Vector3(0, 0, -0.04)   # just behind the sparks, so they never fight
	holder.add_child(band)
	var spin := spinner.create_tween().set_loops()
	spin.tween_property(spinner, "rotation:z", -TAU, 1.6).from(0.0)
	spin.set_speed_scale(GATE_IDLE_SPIN)
	# The window inside the ring.
	var pane := StandardMaterial3D.new()
	pane.roughness = 1.0
	pane.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pane.albedo_color = GATE_HOLE
	pane.emission_enabled = true
	pane.emission = col
	pane.emission_energy_multiplier = 0.0
	var disc := CylinderMesh.new()
	disc.top_radius = radius - (0.1 if latching else 0.03)
	disc.bottom_radius = disc.top_radius
	disc.height = 0.01
	disc.radial_segments = 24
	var window := MeshInstance3D.new()
	window.mesh = disc
	window.material_override = pane
	window.rotation_degrees.x = 90.0
	holder.add_child(window)
	# Sparks thrown off the ring while it is open.
	var sparks := CPUParticles3D.new()
	sparks.emitting = false
	sparks.amount = 28
	sparks.lifetime = 0.5
	sparks.local_coords = false
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	sparks.emission_ring_axis = Vector3(0, 0, 1)
	sparks.emission_ring_radius = radius
	sparks.emission_ring_inner_radius = radius - 0.02
	sparks.emission_ring_height = 0.0
	sparks.direction = Vector3(0, -1, 0)
	sparks.spread = 70.0
	sparks.gravity = Vector3(0, -1.5, 0)
	sparks.initial_velocity_min = 0.4
	sparks.initial_velocity_max = 0.9
	sparks.scale_amount_min = 0.5
	sparks.scale_amount_max = 1.0
	var spark_mesh := BoxMesh.new()
	spark_mesh.size = Vector3(0.025, 0.025, 0.025)
	# Brighter than white so the sparks catch the glow.
	spark_mesh.material = _unshaded(Color(col.r * 1.6, col.g * 1.6, col.b * 1.6), 1.0)
	sparks.mesh = spark_mesh
	holder.add_child(sparks)
	var light := OmniLight3D.new()
	light.light_color = col
	light.light_energy = 0.0
	light.omni_range = 2.0
	light.position = p + Vector3(0, cy, 0)
	add_child(light)
	_crystals.append({"ring_mat": ring_mat, "pane": pane, "col": col, "light": light, "spin": spin,
		"speed": GATE_IDLE_SPIN, "sparks": sparks, "holder": holder, "awake": false})


func _build_source(p: Vector3, d: Vector2i) -> void:
	var brick_red := Color(0.72, 0.30, 0.25)
	var brick_white := Color(0.93, 0.90, 0.84)
	var mortar := Color(0.45, 0.40, 0.40)
	LowPoly.part(self, LowPoly.cylinder(TALL_W * 0.45, TALL_W * 0.5, 0.08, 8), Color(0.55, 0.53, 0.6), p + Vector3(0, 0.04, 0))
	var bands := 4
	var y := 0.08
	var band_h := (LIGHTHOUSE_LAMP_Y - 0.1 - y) / bands
	for k in bands:
		var r_bottom := 0.21 - 0.012 * k
		var r_top := r_bottom - 0.012
		LowPoly.part(self, LowPoly.cylinder(r_top, r_bottom, band_h - 0.012, 8),
			brick_red if k % 2 == 0 else brick_white, p + Vector3(0, y + band_h * 0.5, 0))
		# A thin mortar ring between bands reads as brickwork.
		LowPoly.part(self, LowPoly.cylinder(r_top + 0.004, r_top + 0.004, 0.012, 8), mortar,
			p + Vector3(0, y + band_h - 0.006, 0))
		y += band_h
	# Gallery (balcony) ring and lamp room.
	LowPoly.part(self, LowPoly.cylinder(0.2, 0.2, 0.04, 8), Color(0.25, 0.25, 0.32), p + Vector3(0, y + 0.02, 0))
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.75, 0.88, 0.95, 0.35)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.1
	var room := MeshInstance3D.new()
	room.mesh = LowPoly.cylinder(0.12, 0.12, 0.16, 8)
	room.material_override = glass
	room.position = p + Vector3(0, LIGHTHOUSE_LAMP_Y, 0)
	add_child(room)
	LowPoly.part(self, LowPoly.sphere(0.065, 8, 4), beam_core, p + Vector3(0, LIGHTHOUSE_LAMP_Y, 0), 2.0)
	# Roof and finial.
	var roof_base := LIGHTHOUSE_LAMP_Y + 0.08
	var roof_h := TALL_H - 0.05 - roof_base
	LowPoly.part(self, LowPoly.cone(0.17, roof_h, 8), brick_red.darkened(0.1), p + Vector3(0, roof_base + roof_h * 0.5, 0))
	LowPoly.part(self, LowPoly.sphere(0.03, 6, 3), Color(0.25, 0.25, 0.32), p + Vector3(0, TALL_H - 0.03, 0))
	# A small hood on the lamp's open side shows where it shines.
	var hood := LowPoly.part(self, LowPoly.cuboid(Vector3(0.05, 0.12, 0.14)), Color(0.25, 0.25, 0.32),
		p + Vector3(-d.x * 0.12, LIGHTHOUSE_LAMP_Y, -d.y * 0.12))
	if d.y != 0:
		hood.rotation_degrees.y = 90.0
	var light := OmniLight3D.new()
	light.light_color = beam_glow
	light.light_energy = 0.6
	light.omni_range = 1.4
	light.position = p + Vector3(0, LIGHTHOUSE_LAMP_Y, 0)
	add_child(light)


func _build_pillar(c: Vector2i, kind: String, p: Vector3) -> void:
	var col := GROUP_COLORS[0 if kind == "!" else 1]
	# A rune on the floor shows which crystal raises it.
	# A dark hex with a solid coloured outline marks where it will rise.
	_footprint(p)
	var rune := MeshInstance3D.new()
	var rm := TorusMesh.new()
	rm.inner_radius = 0.33
	rm.outer_radius = 0.39
	rm.rings = 6
	rm.ring_segments = 4
	rune.mesh = rm
	rune.material_override = _flat(col)
	rune.scale = Vector3(1, 0.15, 1)
	rune.position = p + Vector3(0, 0.012, 0)
	add_child(rune)
	var node := Node3D.new()
	node.position = p
	add_child(node)
	var stone := LowPoly.material(Color(0.40, 0.38, 0.47))
	var column := MeshInstance3D.new()
	column.mesh = LowPoly.faceted(LowPoly.cylinder(0.32, 0.36, PILLAR_H, 6))
	column.material_override = stone
	column.position = Vector3(0, PILLAR_H * 0.5, 0)
	node.add_child(column)
	var band := MeshInstance3D.new()
	band.mesh = LowPoly.cylinder(0.335, 0.335, 0.08, 6)
	band.material_override = LowPoly.material(col, 1.6)
	band.position = Vector3(0, PILLAR_H * 0.62, 0)
	node.add_child(band)
	var cap := MeshInstance3D.new()
	cap.mesh = LowPoly.cylinder(0.3, 0.32, 0.05, 6)
	cap.material_override = LowPoly.material(Color(0.82, 0.80, 0.88))
	cap.position = Vector3(0, PILLAR_H + 0.025, 0)
	node.add_child(cap)
	node.scale = Vector3(1, 0.04, 1)
	_pillars.append({"cell": c, "bit": LightRules.group_bit(kind), "node": node, "up": false})


## The exit door: same height and width as the lighthouse and gates, warm
## sandstone with a violet pane (cyan and glowing once open). It faces the
## level's exit side (rules.exit_dir) and its back is a solid stone wall, so
## it's clear Lumi can only walk in from the front.
func _build_portal(p: Vector3) -> void:
	var stone := Color(0.79, 0.71, 0.54)
	var door := Node3D.new()
	door.position = p
	door.rotation.y = atan2(float(rules.exit_dir.x), float(rules.exit_dir.y))
	add_child(door)
	var post_h := TALL_H - 0.12
	var z := -0.2
	for side in [-1.0, 1.0]:
		LowPoly.part(door, LowPoly.cuboid(Vector3(0.12, post_h, 0.2)), stone, Vector3((TALL_W * 0.5 - 0.06) * side, post_h * 0.5, z))
	LowPoly.part(door, LowPoly.cuboid(Vector3(TALL_W + 0.06, 0.12, 0.24)), stone.lightened(0.15), Vector3(0, TALL_H - 0.06, z))
	# Back wall closing the doorway from behind.
	LowPoly.part(door, LowPoly.cuboid(Vector3(TALL_W - 0.2, post_h, 0.06)), stone.darkened(0.25), Vector3(0, post_h * 0.5, z - 0.07))
	# A step on the front side says "walk in here".
	LowPoly.part(door, LowPoly.cuboid(Vector3(TALL_W - 0.1, 0.04, 0.22)), stone.lightened(0.05), Vector3(0, 0.02, z + 0.2))
	_portal_mat = LowPoly.material(Palette.VIOLET, 0.4).duplicate() as StandardMaterial3D
	_portal_mat.albedo_color = Color(0.3, 0.25, 0.55)
	_portal_mat.emission = Palette.LAVENDER
	var inner := MeshInstance3D.new()
	inner.mesh = LowPoly.cuboid(Vector3(TALL_W - 0.24, post_h, 0.03))
	inner.material_override = _portal_mat
	inner.position = Vector3(0, post_h * 0.5, z - 0.02)
	door.add_child(inner)
	_portal_light = OmniLight3D.new()
	_portal_light.light_color = Palette.CYAN
	_portal_light.light_energy = 0.0
	_portal_light.omni_range = 2.5
	_portal_light.position = p + Vector3(rules.exit_dir.x * 0.3, 0.6, rules.exit_dir.y * 0.3)
	add_child(_portal_light)


## The hidden coin: the same gold coin as in the Shop (gold face with a
## darker ring), turning slowly. No glow.
func _build_shard(p: Vector3) -> void:
	_shard = Node3D.new()
	_shard.position = p + Vector3(0, 0.42, 0)
	add_child(_shard)
	var coin := Node3D.new()
	_shard.add_child(coin)
	var face := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.2
	cm.bottom_radius = 0.2
	cm.height = 0.05
	cm.radial_segments = 20
	face.mesh = cm
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.827, 0.431)
	gold.metallic = 0.3
	gold.roughness = 0.45
	face.material_override = gold
	face.rotation_degrees.x = 90.0
	coin.add_child(face)
	for side in [-1.0, 1.0]:
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.105
		tm.outer_radius = 0.13
		tm.rings = 20
		tm.ring_segments = 4
		ring.mesh = tm
		ring.material_override = LowPoly.material(Color(0.788, 0.561, 0.165), 0.0, 0.5)
		ring.rotation_degrees.x = 90.0
		ring.position = Vector3(0, 0, 0.026 * side)
		ring.scale = Vector3(1, 0.3, 1)
		coin.add_child(ring)
	var spin := coin.create_tween().set_loops()
	spin.tween_property(coin, "rotation_degrees:y", 360.0, 3.0).from(0.0)
	_shard.visible = false
