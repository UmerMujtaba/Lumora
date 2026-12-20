class_name LightRules
extends RefCounted
## The light-puzzle rules, with no visuals. (Mirrors turn from anywhere.) This is a line-for-line port of
## tools/level_tool.py (class Level), so the game and the level checker always
## agree on what a move does. Change one, change the other.
##
## A state is four values: Lumi's cell, a bitmask of mirrors that are "\"
## (bit i = mirror i), a bitmask of latched crystals (bit i = crystal i), and
## whether the portal has opened.

const DIRS := {">": Vector2i(1, 0), "<": Vector2i(-1, 0), "^": Vector2i(0, -1), "v": Vector2i(0, 1)}
const STEP: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const BLOCKERS := "TR<>^v"

var rows: Array = []
var w := 0
var h := 0
var mirrors: Array[Vector2i] = []
var mirror0 := 0
var mirror_index: Dictionary = {}       # Vector2i -> int
var crystals: Array[Vector2i] = []
var crystal_kind: Array[String] = []    # "A", "a", "B" or "b"
var crystal_index: Dictionary = {}      # Vector2i -> int
var sources: Array = []                 # [Vector2i cell, Vector2i dir]
var start := Vector2i(-1, -1)
var portal := Vector2i(-1, -1)
var shard := Vector2i(-1, -1)
## The exit door's front. Lumi can only step onto or off the exit tile
## through `exit_front`, the tile in front of the door (the level tool picks
## the side; it matches tools/level_tool.py's can_step).
const EXITS := {"S": Vector2i(0, 1), "N": Vector2i(0, -1), "E": Vector2i(1, 0), "W": Vector2i(-1, 0)}
var exit_dir := Vector2i(0, 1)
var exit_front := Vector2i(-1, -1)


func _init(level_rows: Array, exit_side := "S") -> void:
	rows = level_rows
	exit_dir = EXITS.get(exit_side, Vector2i(0, 1))
	h = rows.size()
	for r in rows:
		w = maxi(w, String(r).length())
	for y in h:
		for x in w:
			var c := Vector2i(x, y)
			var t := tile(c)
			if t == "/" or t == "\\":
				if t == "\\":
					mirror0 |= 1 << mirrors.size()
				mirror_index[c] = mirrors.size()
				mirrors.append(c)
			elif "AaBb".contains(t):
				crystal_index[c] = crystals.size()
				crystals.append(c)
				crystal_kind.append(t)
			elif DIRS.has(t):
				sources.append([c, DIRS[t]])
			elif t == "S":
				start = c
			elif t == "P":
				portal = c
			elif t == "H":
				shard = c
	exit_front = portal + exit_dir


func tile(c: Vector2i) -> String:
	if c.x < 0 or c.y < 0 or c.y >= h or c.x >= w:
		return ""
	var r := String(rows[c.y])
	return r[c.x] if c.x < r.length() else "#"


func in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < w and c.y < h


## Group bit for a crystal, bridge or pillar letter: 1 for A a 1 !, 2 for B b 2 @.
static func group_bit(t: String) -> int:
	return 1 if "Aa1!".contains(t) else 2


func all_crystals_mask() -> int:
	return (1 << crystals.size()) - 1


func is_latching(i: int) -> bool:
	return crystal_kind[i] == "A" or crystal_kind[i] == "B"


func groups_of(mask: int) -> int:
	var g := 0
	for i in crystals.size():
		if mask & (1 << i):
			g |= group_bit(crystal_kind[i])
	return g


# --- Light ----------------------------------------------------------------------------

## Follows every beam. Returns {"lit": crystal mask, "cells": {Vector2i: true}}
## and, when `with_paths` is set, "paths": one Array of points per source
## (Vector2 cell coordinates: start, each bounce, end) and "bounces".
func trace(pos: Vector2i, mir: int, groups: int, with_paths := false) -> Dictionary:
	var lit := 0
	var cells := {}
	var seen := {}
	var paths: Array = []
	var bounces := 0
	for src in sources:
		var p: Vector2i = src[0]
		var d: Vector2i = src[1]
		var pts: Array[Vector2] = [Vector2(p)]
		var end := Vector2.ZERO
		var ended := false
		for _i in 200:
			p += d
			var t := tile(p)
			var key := Vector4i(p.x, p.y, d.x, d.y)
			if t == "":
				end = Vector2(p) + Vector2(d) * 0.6      # out over the sky
				ended = true
				break
			if seen.has(key):
				end = Vector2(p)
				ended = true
				break
			seen[key] = true
			if p == pos:
				end = Vector2(p) - Vector2(d) * 0.3      # Lumi's shadow
				ended = true
				break
			if BLOCKERS.contains(t) or (t == "!" and groups & 1) or (t == "@" and groups & 2):
				end = Vector2(p) - Vector2(d) * 0.45
				ended = true
				break
			cells[p] = true
			if crystal_index.has(p):
				lit |= 1 << int(crystal_index[p])
				end = Vector2(p)
				ended = true
				break
			if mirror_index.has(p):
				var back := (mir >> int(mirror_index[p])) & 1
				d = Vector2i(d.y, d.x) if back else Vector2i(-d.y, -d.x)
				pts.append(Vector2(p))
				bounces += 1
		if not ended:
			end = Vector2(p)
		pts.append(end)
		paths.append(pts)
	var out := {"lit": lit, "cells": cells}
	if with_paths:
		out["paths"] = paths
		out["bounces"] = bounces
	return out


## Crystal states once the light settles (pillars depend on crystals and back).
## Returns {"latched", "awake", "groups", "cells", "lit"} (+ "paths" if asked).
func settle(pos: Vector2i, mir: int, latched: int, with_paths := false) -> Dictionary:
	var groups := groups_of(latched)
	var awake := latched
	var traced := {}
	for _i in 4:
		traced = trace(pos, mir, groups, with_paths)
		var lit: int = traced["lit"]
		var new_latched := latched
		var live := 0
		for i in crystals.size():
			if lit & (1 << i):
				if is_latching(i):
					new_latched |= 1 << i
				else:
					live |= 1 << i
		awake = new_latched | live
		var g2 := groups_of(awake)
		var stable := g2 == groups and new_latched == latched
		groups = g2
		latched = new_latched
		if stable:
			break
	var out := {"latched": latched, "awake": awake, "groups": groups, "cells": traced["cells"], "lit": traced["lit"]}
	if with_paths:
		out["paths"] = traced["paths"]
		out["bounces"] = traced["bounces"]
	return out


func walkable(c: Vector2i, groups: int) -> bool:
	var t := tile(c)
	match t:
		".", "S", "P", "H":
			return true
		"1":
			return groups & 1 != 0
		"2":
			return groups & 2 != 0
		"!":
			return groups & 1 == 0
		"@":
			return groups & 2 == 0
	return false


func is_adjacent(a: Vector2i, b: Vector2i) -> bool:
	return absi(a.x - b.x) + absi(a.y - b.y) == 1


# --- States ---------------------------------------------------------------------------

## The state at the start of the level.
func initial() -> Dictionary:
	var s := settle(start, mirror0, 0)
	return {"pos": start, "mir": mirror0, "latched": s["latched"],
		"open": s["awake"] == all_crystals_mask()}


## Applies one action: {"walk": cell} or {"turn": mirror cell}. Returns the new state.
func apply(state: Dictionary, action: Dictionary) -> Dictionary:
	var pos: Vector2i = state["pos"]
	var mir: int = state["mir"]
	if action.has("walk"):
		pos = action["walk"]
	else:
		mir ^= 1 << int(mirror_index[action["turn"]])
	var s := settle(pos, mir, state["latched"])
	return {"pos": pos, "mir": mir, "latched": s["latched"],
		"open": bool(state["open"]) or s["awake"] == all_crystals_mask()}


## A single step between neighbours: the exit only through its front tile.
func can_step(a: Vector2i, b: Vector2i, groups: int) -> bool:
	if not walkable(b, groups):
		return false
	if b == portal and a != exit_front:
		return false
	if a == portal and b != exit_front:
		return false
	return true


func actions(state: Dictionary, groups: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var pos: Vector2i = state["pos"]
	for d in STEP:
		if can_step(pos, pos + d, groups):
			out.append({"walk": pos + d})
	# Any mirror can be turned, wherever Lumi stands.
	for m in mirrors:
		out.append({"turn": m})
	return out


func _key(s: Dictionary) -> int:
	var p: Vector2i = s["pos"]
	return (((p.y * w + p.x) * 65536 + int(s["mir"])) * 256 + int(s["latched"])) * 2 + (1 if s["open"] else 0)


## Fewest-moves plan from `state` to the open portal (an Array of actions),
## or an empty Array if there is none. Used by hints.
func solve(state: Dictionary) -> Array:
	var k0 := _key(state)
	var prev := {k0: null}
	var states := {k0: state}
	var queue: Array[int] = [k0]
	var head := 0
	while head < queue.size():
		var k := queue[head]
		head += 1
		var s: Dictionary = states[k]
		if s["open"] and s["pos"] == portal:
			var plan: Array = []
			while prev[k] != null:
				plan.push_front(prev[k][1])
				k = prev[k][0]
			return plan
		var groups: int = settle(s["pos"], s["mir"], s["latched"])["groups"]
		for a in actions(s, groups):
			var ns := apply(s, a)
			var nk := _key(ns)
			if not prev.has(nk):
				prev[nk] = [k, a]
				states[nk] = ns
				queue.append(nk)
	return []


## Shortest walk (cells to step on) from `from` to `to` without changing the
## light, used for tap-to-walk. Each step is still checked as Lumi walks.
## Shortest walk from `from` to `to`. Cells in `avoid` are never stepped on
## on the way (the target itself is always allowed).
func walk_path(from: Vector2i, to: Vector2i, groups: int, avoid: Array[Vector2i] = []) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if from == to or not walkable(to, groups):
		return out
	var prev := {from: from}
	var queue: Array[Vector2i] = [from]
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		if c == to:
			while c != from:
				out.push_front(c)
				c = prev[c]
			return out
		for d in STEP:
			var n := c + d
			if not prev.has(n) and can_step(c, n, groups) and (n == to or not avoid.has(n)):
				prev[n] = c
				queue.append(n)
	return out
