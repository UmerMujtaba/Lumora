extends Node
## F · Gameplay: guide the light. A sun-stone shines a beam; Lumi walks the
## island and turns mirrors (only when standing right next to one) to bend
## the beam onto crystals. Awake crystals raise light bridges and stone
## pillars; when every crystal is awake at once the portal opens.
##
## No fail state: Undo is free and unlimited. Stars are for skill:
## reach the portal, do it within the move goal (the best route, plus 2-4 spare moves, worked out
## by tools/level_tool.py), and find the hidden shard that only a clever beam
## reveals. Levels 1-3 teach with tips; after that there is no guidance unless
## the player asks for a hint.
##
## HUD: pause, title and hint along the top with the objective chips under
## them; turn-camera buttons and Undo along the bottom.

const HOME := "res://scenes/home/home.tscn"
const LEVELS := "res://scenes/levels/levels.tscn"
const CHALLENGE := "res://scenes/daily/daily_challenge.tscn"
const GAME := "res://scenes/game/game.tscn"
const WORLDS_SCENE := "res://scenes/worlds/worlds.tscn"
const HINT_COINS := 100
const STEP_TIME := 0.19
## The light meter (a move limit with an out-of-light screen) is switched off:
## levels can't be failed; stars reward the best route and the shard. Set
## this to true to bring the meter, its "+8 light" video/coins offer and the
## out-of-light screen back.
const USE_LIGHT_METER := false
const LIGHT_CONTINUE := 8      # light a video or coins give back when it runs out
const CONTINUE_COINS := 60
const ISO_YAW := -45.0         # turns the grid so it reads as the design's isometric diamond
const SCALE := [1.0, 1.122, 1.26, 1.335, 1.498, 1.682, 1.888, 2.0]   # a major scale, for bounce notes

## Tutorial tips (levels 1-3 only). Each advances on an event.
const TUTORIAL := {
	"beam": [
		"The sun-stone shines a beam of light. Tap the mirror to turn it.",
		"The mirror bends the light. Aim it at the light gate!",
		"The gate lit up and raised a light bridge! Walk into the portal.",
	],
	"turn": [
		"Tap any mirror to turn it, wherever Lumi is. Every step and turn is a move.",
		"Slipped up? Undo is always free.",
		"Bridge awake! Reach the portal within the move goal for a star.",
	],
	"block": [
		"Lumi blocks light: she's standing in the beam! Step out of it.",
		"Her shadow can turn gates off again, so watch where she stands.",
	],
}

## Shown on the intro card the first time a level uses something.
const NEW_RULES := [
	["/\\", "Mirrors bend light. Tap one to turn it, from anywhere."],
	["A", "Light gates light up when the beam reaches them, and stay lit."],
	["1", "Light bridges appear while their gate is lit."],
	["H", "A hidden coin waits where only a clever beam reaches."],
	["B2", "Pink gates raise pink bridges."],
	["ab", "Round gates stay lit only while the beam is on them."],
	["!@", "Stone pillars rise while their gate is lit. They block Lumi and light."],
]

static var _queue_hint_on_start := false

var _mode := "level"
var _world := 1
var _level_no := 1
var _level: Dictionary
var _rules: LightRules
var _board: LightBoard
var _turntable: Node3D
var _lumi: Lumi
var _stage: Stage
var _state: Dictionary
var _settled: Dictionary
var _moves := 0
var _goal := 0
var _revealed := false
var _shard_taken := false
var _history: Array[Dictionary] = []
var _busy := false
var _queued := Vector2i(-1, -1)
## Where the current walk is heading. The open exit only ends the level when
## it is the tile the player tapped, never when Lumi just passes over it.
var _walk_target := Vector2i(-1, -1)
var _elapsed := 0.0
var _over := false
var _overlay: Control
var _press_pos := Vector2.ZERO
var _yaw := 0
var _tutorial_key := ""
var _tutorial_step := 0
var _hints_used := 0
var _undos := 0
var _shown_open_banner := false
var _light := 0
var _light_max := 0
var _limited := false           # tutorials never run out of light
var _ad_due := false
var _fails := 0
var _doubled := false
var _undo_queued := false       # Undo pressed while Lumi was walking

# HUD
var _ui: Control
var _crystal_label: Label
var _moves_label: Label
var _moves_pill: PanelContainer
var _shard_pill: PanelContainer
var _shard_label: Label
var _undo: Button
var _bubble: PanelContainer
var _bubble_text: Label
var _banner: PanelContainer
var _light_bar: ProgressBar
var _light_label: Label
var _light_row: Control


func _ready() -> void:
	_mode = GameState.play_mode
	_world = GameState.play_world
	_level_no = GameState.play_level
	if _mode == "challenge":
		_level = GameState.challenge_level()
	else:
		_level = LevelData.get_level(_world, _level_no)
	_goal = int(_level["goal"])
	_limited = USE_LIGHT_METER and String(_level.get("tutorial", "")) == ""
	_light_max = int(_level.get("light", _goal * 2))
	_light = _light_max
	_rules = LightRules.new(_level["rows"], String(_level.get("exit", "S")))
	_state = _rules.initial()
	Sound.music("home")
	_build_world()
	_build_hud()
	_refresh(false)
	_tutorial_key = String(_level.get("tutorial", ""))
	_show_intro()
	Analytics.log_event("level_start", {"world": _world, "level": _level_no, "mode": _mode})


func _process(delta: float) -> void:
	if not _over and _overlay == null:
		_elapsed += delta


func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_GO_BACK_REQUEST:
		return
	if _overlay:
		_close_overlay()
	elif not _over:
		_confirm_exit()


# --- Input ------------------------------------------------------------------------------

## Mouse events: on phones touches arrive as emulated mouse clicks, and HUD
## buttons consume them first. A tap picks a tile or mirror; a sideways swipe
## turns the island.
func _unhandled_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or mb.button_index != MOUSE_BUTTON_LEFT or _over or _overlay != null:
		return
	if mb.pressed:
		_press_pos = mb.position
		return
	var drag := mb.position - _press_pos
	if absf(drag.x) > 70.0 and absf(drag.x) > absf(drag.y) * 1.5:
		_turn_camera(1 if drag.x > 0 else -1)
		return
	if drag.length() > 14.0:
		return
	var cell := _cell_under(mb.position)
	if cell.x >= 0:
		_on_cell_tapped(cell)


func _cell_under(screen_pos: Vector2) -> Vector2i:
	# A mirror stands tall, so first look for one at beam height.
	var high := _cell_at_height(screen_pos, LightBoard.BEAM_Y)
	if _rules.mirror_index.has(high):
		return high
	var c := _cell_at_height(screen_pos, 0.0)
	return c if _rules.in_bounds(c) else Vector2i(-1, -1)


func _cell_at_height(screen_pos: Vector2, y: float) -> Vector2i:
	var cam := _stage.camera
	var origin := cam.project_ray_origin(screen_pos)
	var dir := cam.project_ray_normal(screen_pos)
	if absf(dir.y) < 0.0001:
		return Vector2i(-1, -1)
	var t := (y - origin.y) / dir.y
	if t < 0.0:
		return Vector2i(-1, -1)
	return _board.world_to_cell(_board.to_local(origin + dir * t))


func _on_cell_tapped(cell: Vector2i) -> void:
	if _busy:
		_queued = cell
		return
	var pos: Vector2i = _state["pos"]
	if _rules.mirror_index.has(cell):
		# Mirrors turn from anywhere: tap one and it swings round.
		_turn(cell)
		return
	if cell == pos:
		# Already standing on the open exit (passed over it): tap it to leave.
		if cell == _rules.portal and bool(_state["open"]):
			_walk_target = cell
			_win()
		return
	var walk: Array[Vector2i] = []
	if bool(_state["open"]) and cell != _rules.portal:
		# Go round the open exit when there is another way (e.g. to the coin).
		walk = _rules.walk_path(pos, cell, _settled["groups"], [_rules.portal])
	if walk.is_empty():
		walk = _rules.walk_path(pos, cell, _settled["groups"])
	if walk.is_empty():
		_board.pulse_target(cell, false)
		Sound.play("locked", 1.0, -6.0)
		return
	_board.pulse_target(cell, true)
	Sound.play("tap", 1.1, -6.0)
	_walk(walk)


# --- Moves --------------------------------------------------------------------------------

func _push_history() -> void:
	_history.append({"state": _state.duplicate(), "moves": _moves, "revealed": _revealed, "taken": _shard_taken,
		"light": _light})


func _walk(path: Array[Vector2i]) -> void:
	_busy = true
	_walk_target = path.back()
	_board.clear_hint()
	for next in path:
		if _over or _queued.x >= 0 or _undo_queued:
			break
		if not _rules.can_step(_state["pos"], next, _settled["groups"]):
			break   # the light changed and closed the way
		_push_history()
		var before: Vector2i = _state["pos"]
		_state = _rules.apply(_state, {"walk": next})
		_moves += 1
		_spend_light()
		var from := _lumi.position
		var to := _board.cell_to_world(next) + Vector3(0, _board.height_at(next, _settled["groups"]), 0)
		var dir := Vector2(next - before)
		_lumi.rotation.y = atan2(dir.x, dir.y)
		var t := create_tween()
		t.tween_property(_lumi, "position", to, STEP_TIME).from(from).set_trans(Tween.TRANS_SINE)
		t.parallel().tween_property(_lumi, "_hop", 0.12, STEP_TIME * 0.5).set_ease(Tween.EASE_OUT)
		t.chain().tween_property(_lumi, "_hop", 0.0, STEP_TIME * 0.5)
		await t.finished
		if not is_inside_tree():
			return
		_refresh(true)
		if _out_of_light_check():
			break
	_busy = false
	if _undo_queued:
		_undo_queued = false
		_queued = Vector2i(-1, -1)
		_undo_move()
		return
	if _queued.x >= 0 and not _over:
		var target := _queued
		_queued = Vector2i(-1, -1)
		_on_cell_tapped(target)


func _turn(cell: Vector2i) -> void:
	_board.clear_hint()
	_push_history()
	_state = _rules.apply(_state, {"turn": cell})
	_moves += 1
	_spend_light()
	var pos: Vector2i = _state["pos"]
	_lumi.rotation.y = atan2(float(cell.x - pos.x), float(cell.y - pos.y))
	_lumi.poke()
	_board.turn_mirror(cell)
	Sound.play("mirror")
	_buzz(18)
	_refresh(true)
	if _tutorial_key != "":
		_tutorial_event("turn")
	_out_of_light_check()


func _undo_move() -> void:
	if _busy:
		_undo_queued = true   # stop after this step, then undo it
		return
	if _history.is_empty() or _over:
		return
	var h: Dictionary = _history.pop_back()
	_state = h["state"]
	_moves = h["moves"]
	_revealed = h["revealed"]
	_shard_taken = h["taken"]
	_light = maxi(_light, int(h.get("light", _light)))   # Undo gives the light back
	_undos += 1
	_board.clear_hint()
	Sound.play("back", 1.1)
	_refresh(false)
	var pos: Vector2i = _state["pos"]
	_lumi.position = _board.cell_to_world(pos) + Vector3(0, _board.height_at(pos, _settled["groups"]), 0)


func _restart_board() -> void:
	if _busy or _over:
		return
	_close_overlay()
	_history.clear()
	_state = _rules.initial()
	_moves = 0
	_light = _light_max
	_revealed = false
	_shard_taken = false
	_board.clear_hint()
	_refresh(false)
	var pos: Vector2i = _state["pos"]
	_lumi.position = _board.cell_to_world(pos)
	_lumi.rotation.y = deg_to_rad(-ISO_YAW)
	Sound.play("whoosh")


## Shows the current state and reacts to what changed.
func _refresh(animate: bool) -> void:
	var prev_awake: int = _settled.get("awake", -1) if animate else -1
	var prev_open := bool(_settled.get("open", false))
	_settled = _rules.settle(_state["pos"], _state["mir"], _state["latched"], true)
	_settled["open"] = _state["open"]
	var pos: Vector2i = _state["pos"]
	var cells: Dictionary = _settled["cells"]
	var newly_revealed := false
	if _rules.shard.x >= 0 and not _revealed and cells.has(_rules.shard):
		_revealed = true
		newly_revealed = true
	var picked := false
	if _revealed and not _shard_taken and pos == _rules.shard:
		_shard_taken = true
		picked = true
	var bounces := _board.show_state(_state, _settled, _revealed, _shard_taken and not picked, animate)
	if picked:
		_board.take_shard()
	# Tutorials ring every mirror to show what can be tapped; later levels don't.
	_board.set_turnable(_rules.mirrors if _tutorial_key != "" and not _over else [])
	_refresh_hud()
	if not animate:
		return
	# Musical bounces: each mirror the beam passes rings a note higher.
	if bounces >= 0:
		for i in mini(bounces + 1, SCALE.size()):
			UIKit.later(self, 0.09 * i, Sound.play.bind("note", SCALE[i], -4.0))
	var awake: int = _settled["awake"]
	var woke := awake & ~prev_awake if prev_awake >= 0 else 0
	if woke != 0:
		Sound.play("wake")
		for i in _rules.crystals.size():
			if woke & (1 << i):
				GameState.count_crystal_woken()
		_buzz(40)
		_lumi.cheer(1.0)
		_float_text("Gate lit!", Palette.AQUA)
		_tutorial_event("crystal")
		if (_settled["latched"] as int) & woke:
			UIKit.later(self, 0.6, _check_stuck)
	elif prev_awake >= 0 and awake & ~prev_awake == 0 and prev_awake & ~awake != 0:
		Sound.play("back", 0.7, -6.0)   # a live crystal fell asleep
	if newly_revealed:
		Sound.play("star", 1.2)
		Toast.say("A coin appeared where the light touched!", "gold")
		_lumi.say("surprised")
	if picked:
		Sound.play("orb", 1.1)
		_buzz(30)
		_bump(_shard_pill)
		_float_text("Coin found!", Palette.GOLD)
	if bool(_state["open"]) and not prev_open and not _shown_open_banner:
		_on_portal_open()
	if _tutorial_key != "":
		if _tutorial_key == "block" and pos != _rules.start:
			_tutorial_event("moved")
	if bool(_state["open"]) and pos == _rules.portal and _walk_target == _rules.portal:
		_win()


## After a crystal latches, check the puzzle can still be finished.
func _check_stuck() -> void:
	if _over or not is_inside_tree():
		return
	if _rules.solve(_state).is_empty():
		_lumi.say("curious")
		_show_bubble("Hmm, this way is closed now. Tap Undo to step back.")


func _on_portal_open() -> void:
	_shown_open_banner = true
	Sound.play("reward")
	_buzz(60)
	_lumi.cheer(1.4)
	_board.bloom_all(_rules.portal)
	_banner.visible = true
	_banner.modulate.a = 0.0
	var t := create_tween()
	t.tween_property(_banner, "modulate:a", 1.0, 0.3)
	t.tween_interval(2.4)
	t.tween_property(_banner, "modulate:a", 0.0, 0.5)
	t.tween_callback(func() -> void: _banner.visible = false)


func _buzz(ms: int) -> void:
	if OS.has_feature("mobile") and GameState.vibe_on:
		Input.vibrate_handheld(ms)


# --- Light --------------------------------------------------------------------------------

func _spend_light() -> void:
	if _limited:
		_light = maxi(0, _light - 1)


## After a move: if the light ran out and the level isn't finished, offer a
## second chance. Returns true when it ran out.
func _out_of_light_check() -> bool:
	if not _limited or _light > 0 or _over:
		return false
	if bool(_state["open"]) and _state["pos"] == _rules.portal:
		return false
	_fails += 1
	Analytics.log_event("level_out_of_light", {"world": _world, "level": _level_no, "moves": _moves})
	UIKit.later(self, 0.35, _show_out_of_light)
	return true


func _add_light(amount: int) -> void:
	_light += amount
	_close_overlay()
	_refresh_hud()
	Sound.play("orb")
	_lumi.cheer(0.8)
	Toast.say("+%d light! Keep going." % amount, "gold")


func _show_out_of_light() -> void:
	if _over or not is_inside_tree():
		return
	_lumi.expression = "tired"
	var col := _make_overlay(0.6)
	col.add_child(_portrait("tired"))
	col.add_child(_centered(UIKit.label("Out of light!", 28, "DisplayLabel", Palette.GOLD_LIGHT)))
	var awake: int = _settled["awake"]
	var n := 0
	for i in _rules.crystals.size():
		if awake & (1 << i):
			n += 1
	var line := "The light faded before the portal opened."
	if n > 0:
		line += " %d of %d gates were lit." % [n, _rules.crystals.size()]
	col.add_child(_centered(UIKit.paragraph(line, 15)))
	var video := UIKit.button("Watch video · +%d light" % LIGHT_CONTINUE, "PrimaryButton", "play", 54, "select")
	video.disabled = not Ads.is_rewarded_ready()
	video.pressed.connect(func() -> void:
		if not Ads.show_rewarded("continue"):
			Toast.say("No video right now. Try again in a moment.", "lavender")
			return
		var res: Array = await Ads.rewarded_finished
		if not is_inside_tree():
			return
		if res.size() > 1 and bool(res[1]):
			Analytics.log_event("continue_used", {"source": "video"})
			_add_light(LIGHT_CONTINUE)
		else:
			Toast.say("The video didn't finish, so no light this time.", "lavender"))
	col.add_child(video)
	var pay := UIKit.button("Use %d coins · +%d light" % [CONTINUE_COINS, LIGHT_CONTINUE], "SecondaryButton", "coin", 50, "coin")
	pay.add_theme_color_override("icon_normal_color", Color.WHITE)
	pay.add_theme_color_override("icon_pressed_color", Color.WHITE)
	pay.disabled = GameState.coins < CONTINUE_COINS
	pay.pressed.connect(func() -> void:
		if GameState.spend_coins(CONTINUE_COINS):
			Analytics.log_event("continue_used", {"source": "coins"})
			_add_light(LIGHT_CONTINUE))
	col.add_child(pay)
	if not _history.is_empty():
		var back := UIKit.button("Undo last move", "SecondaryButton", "undo", 50, "back")
		back.add_theme_font_size_override("font_size", 15)
		back.pressed.connect(func() -> void:
			_close_overlay()
			_lumi.expression = "happy"
			_undo_move())
		col.add_child(back)
	var row := UIKit.hbox(10)
	var retry := UIKit.button("Try Again", "GhostButton", "undo", 50)
	retry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	retry.pressed.connect(func() -> void:
		_lumi.expression = "happy"
		# Every second retry may show a between-levels ad (never with Remove Ads).
		if _fails % 2 == 0 and not GameState.no_ads and Ads.show_interstitial("retry"):
			await Ads.interstitial_closed
			if not is_inside_tree():
				return
		_restart_board())
	row.add_child(retry)
	var map := UIKit.button("Level Map", "GhostButton", "worlds", 50, "back")
	map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map.pressed.connect(_to_map)
	row.add_child(map)
	col.add_child(row)
	col.add_child(_centered(UIKit.label("Tip: Undo gives light back, so step back and try another way.", 12, "", Palette.TEXT_3)))


# --- Camera ---------------------------------------------------------------------------------

func _turn_camera(dir: int) -> void:
	_yaw += dir
	Sound.play("whoosh", 1.3, -10.0)
	var t := _turntable.create_tween()
	t.tween_property(_turntable, "rotation_degrees:y", ISO_YAW + 90.0 * _yaw, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


# --- Win -----------------------------------------------------------------------------------

func _win() -> void:
	_over = true
	_hide_bubble()
	_board.set_turnable([])
	Sound.play("whoosh")
	_lumi.expression = "celebrating"
	var t := create_tween().set_parallel(true)
	t.tween_property(_lumi, "scale", Vector3.ONE * 0.05, 0.6).set_delay(0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	t.tween_property(_lumi, "position:y", 0.5, 0.6).set_delay(0.3)
	await t.finished
	if not is_inside_tree():
		return
	var got_shard := _shard_taken or _rules.shard.x < 0   # no shard here: that star is free
	var stars := LevelData.stars_for(_moves, _goal, got_shard)
	var result := {}
	var coins_before := GameState.coins
	if _mode == "challenge":
		GameState.complete_challenge()
	else:
		result = GameState.complete_run(_world, _level_no, _moves <= _goal, got_shard)
		stars = int(result["stars"])
		GameState.record_time(_world, _level_no, _elapsed)
		_ad_due = GameState.ad_due_after_level(_world, _level_no)
		for gift in result.get("gifts", []):
			Toast.say("New skin unlocked: %s!" % GameState.find_item(String(gift))["name"], "gold")
	Analytics.log_event("level_complete", {"world": _world, "level": _level_no, "mode": _mode,
		"stars": stars, "moves": _moves, "goal": _goal, "shard": 1 if _shard_taken else 0,
		"seconds": int(_elapsed), "hints": _hints_used, "undos": _undos})
	_show_complete(stars, GameState.coins - coins_before, result)


## Leaves the finished level, first showing a between-levels ad if one is
## due (never with Remove Ads).
func _leave(go: Callable) -> void:
	if _ad_due:
		_ad_due = false
		if Ads.show_interstitial("between_levels"):
			await Ads.interstitial_closed
			if not is_inside_tree():
				return
	go.call()


func _replay() -> void:
	GameState.play_mode = _mode
	Router.go(GAME)


func _next_level() -> void:
	var nxt := GameState.level_after(_world, _level_no)
	if nxt.is_empty():
		GameState.selected_world = _world
		Toast.say("World restored! Wake the next one with your stars.", "gold")
		Router.go(WORLDS_SCENE)
		return
	GameState.start_level(int(nxt["world"]), int(nxt["level"]))
	Router.go(GAME)


func _to_map() -> void:
	if _mode == "challenge":
		Router.go(CHALLENGE)
	else:
		GameState.selected_world = _world
		Router.go(LEVELS)


# --- Hints ----------------------------------------------------------------------------------

func _show_hint() -> void:
	_hints_used += 1
	var plan := _rules.solve(_state)
	if plan.is_empty():
		Toast.say("This way is closed. Tap Undo to step back.", "lavender")
		return
	_board.show_hint(plan, _state["pos"])
	var first: Dictionary = plan[0]
	if first.has("turn"):
		Toast.say("Turn the mirror with the gold ring", "gold")
	else:
		Toast.say("Follow the gold dots, then turn the ringed mirror", "gold")
	_lumi.say("curious")


# --- Tutorial -------------------------------------------------------------------------------

func _tutorial_event(what: String) -> void:
	if not TUTORIAL.has(_tutorial_key):
		return
	var lines: Array = TUTORIAL[_tutorial_key]
	var next := -1
	match _tutorial_key:
		"beam", "turn":
			if what == "turn":
				next = 1
			elif what == "crystal":
				next = 2
		"block":
			if what == "moved" or what == "crystal":
				next = 1
	if next > _tutorial_step and next < lines.size():
		_tutorial_step = next
		_show_bubble(lines[next])


func _start_tutorial() -> void:
	if TUTORIAL.has(_tutorial_key):
		_tutorial_step = 0
		_show_bubble(TUTORIAL[_tutorial_key][0])
		if _tutorial_key == "beam" and not _rules.mirrors.is_empty():
			var plan := _rules.solve(_state)
			if not plan.is_empty():
				_board.show_hint(plan, _state["pos"])
	if _queue_hint_on_start:
		_queue_hint_on_start = false
		UIKit.later(self, 0.4, _open_hint_sheet)


# --- HUD --------------------------------------------------------------------------------------

func _refresh_hud() -> void:
	var awake: int = _settled["awake"]
	var n := 0
	for i in _rules.crystals.size():
		if awake & (1 << i):
			n += 1
	_crystal_label.text = "%d/%d" % [n, _rules.crystals.size()]
	_moves_label.text = "%d / %d" % [_moves, _goal]
	var over := _moves > _goal
	_moves_label.add_theme_color_override("font_color", Palette.LAVENDER if over else Palette.CLOUD)
	if _shard_pill:
		_shard_label.text = "Found" if _shard_taken else ("Grab it!" if _revealed else "Hidden")
		_shard_pill.modulate = Color.WHITE if _revealed or _shard_taken else Color(1, 1, 1, 0.55)
	_undo.disabled = _history.is_empty() or _over
	if _limited:
		_light_bar.value = 100.0 * _light / maxf(1.0, float(_light_max))
		_light_label.text = str(_light)
		_light_label.add_theme_color_override("font_color", Palette.LAVENDER if _light <= 3 else Palette.GOLD_LIGHT)


func _show_bubble(text: String) -> void:
	_bubble_text.text = text
	_bubble.visible = true
	_bubble.modulate.a = 0.0
	_bubble.create_tween().tween_property(_bubble, "modulate:a", 1.0, 0.25)


func _hide_bubble() -> void:
	_bubble.visible = false


func _bump(c: Control) -> void:
	if c == null:
		return
	c.pivot_offset = c.size * 0.5
	var t := c.create_tween()
	t.tween_property(c, "scale", Vector2(1.18, 1.18), 0.1).set_trans(Tween.TRANS_BACK)
	t.tween_property(c, "scale", Vector2.ONE, 0.18)


func _float_text(text: String, color: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = UITheme.title_font
	l.font_size = 64
	l.pixel_size = 0.004
	l.modulate = color
	l.outline_size = 10
	l.outline_modulate = Color(0.06, 0.1, 0.2, 0.8)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	_board.add_child(l)
	l.position = _lumi.position + Vector3(0, 1.2, 0)
	var t := l.create_tween().set_parallel(true)
	t.tween_property(l, "position:y", l.position.y + 0.6, 0.9)
	t.tween_property(l, "modulate:a", 0.0, 0.9).set_delay(0.3)
	t.chain().tween_callback(l.queue_free)


# --- Building -------------------------------------------------------------------------------

func _build_world() -> void:
	_stage = Stage.new()
	add_child(_stage)
	var theme: String = GameState.world_info(_world)["theme"] if _mode == "level" else String(GameState.todays_challenge()["theme"])
	_stage.set_world_look(theme)
	if theme == "sky":
		_add_sky_clouds()
	_turntable = Node3D.new()
	_turntable.rotation_degrees.y = ISO_YAW
	_stage.add_child(_turntable)
	_board = LightBoard.new()
	_turntable.add_child(_board)
	_board.setup(_rules, theme)
	_lumi = Lumi.new()
	_lumi.tappable = false
	_lumi.expression = "happy"
	_lumi.scale = Vector3.ONE * 0.55
	_lumi.bob_amount = 0.02
	_lumi.show_spark = false   # no glowing spark above the head while playing
	_board.add_child(_lumi)
	_add_lumi_shadow()
	_lumi.set_glow(0.4)   # a softer face glow, so the beam stays the brightest thing
	_lumi.position = _board.cell_to_world(_state["pos"])
	_lumi.rotation.y = deg_to_rad(-ISO_YAW)   # facing the camera

	for spec in [
		{"theme": theme, "r": 0.7, "pos": Vector3(-4.5, -1.5, -6.0), "seed": 4},
		{"theme": theme, "r": 0.6, "pos": Vector3(4.6, -2.5, -4.0), "seed": 8},
	]:
		var far := FloatingIsland.new()
		far.theme = spec["theme"]
		far.radius = spec["r"]
		far.position = spec["pos"]
		far.art_seed = spec["seed"]
		_stage.add_child(far)
	_stage.add_motes(40, Vector3(6, 3, 5), Vector3(0, 1, -1))
	# True 2:1 isometric view, as in the design: an orthographic camera 30°
	# above the ground looking at the grid's diagonal. The diamond is
	# (w + h) / sqrt(2) wide, the same after any quarter turn.
	_stage.orthographic = true
	# Fill the width: just a small margin around the diamond, so tiles read large.
	var span := float(_rules.w + _rules.h) / sqrt(2.0) + 0.3
	_stage.frame(Vector3(0, -0.25, 0), span, 0.5, 24.0, 30.0)
	_stage.sway = 0.0


## A soft dark disc under Lumi's feet, so the robot stands out from light
## floors (sky world) as well as dark ones.
func _add_lumi_shadow() -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.05, 0.04, 0.12, 0.5)
	var disc := CylinderMesh.new()
	disc.top_radius = 0.6
	disc.bottom_radius = 0.6
	disc.height = 0.01
	disc.radial_segments = 16
	var mi := MeshInstance3D.new()
	mi.mesh = disc
	mi.material_override = m
	mi.position = Vector3(0, 0.02, 0)
	_lumi.add_child(mi)


## Skybound Isles: soft white cloud banks drifting below and behind the island.
func _add_sky_clouds() -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1, 1, 1, 0.85)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 7:
		var bank := Node3D.new()
		bank.position = Vector3(rng.randf_range(-7, 7), rng.randf_range(-4.5, -2.0), rng.randf_range(-6, 4))
		_stage.add_child(bank)
		for k in 4:
			var puff := MeshInstance3D.new()
			puff.mesh = LowPoly.sphere(rng.randf_range(0.6, 1.1), 10, 5)
			puff.material_override = mat
			puff.position = Vector3(k * 0.8 - 1.2, rng.randf_range(-0.1, 0.3), rng.randf_range(-0.3, 0.3))
			puff.scale = Vector3(1.2, 0.6, 1.0)
			bank.add_child(puff)
		var drift := bank.create_tween().set_loops()
		drift.tween_property(bank, "position:x", bank.position.x + 0.6, rng.randf_range(5, 8)).set_trans(Tween.TRANS_SINE)
		drift.tween_property(bank, "position:x", bank.position.x, rng.randf_range(5, 8)).set_trans(Tween.TRANS_SINE)


func _chip(icon_name: String, tint: Color) -> Array:
	var pill := PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override("panel", UIKit.margins(UIKit.glass_box(16), 10, 5))
	var row := UIKit.hbox(6)
	row.add_child(UIKit.icon_rect(icon_name, 16, tint))
	var l := UIKit.label("", 14, "TitleLabel")
	row.add_child(l)
	pill.add_child(row)
	return [pill, l]


func _round_button(icon_name: String, size: float, tip: String, tint := Palette.CLOUD) -> Button:
	var b := Button.new()
	b.theme_type_variation = "IconButton"
	b.icon = UIKit.icon(icon_name)
	b.custom_minimum_size = Vector2(size, size)
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = tip
	var ring := UIKit.box(Palette.GLASS, int(size * 0.5), Palette.GLASS_BORDER, 1)
	UIKit.margins(ring, 0, 0)
	for s in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		b.add_theme_stylebox_override(s, ring)
	for c in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color"]:
		b.add_theme_color_override(c, tint)
	b.add_theme_color_override("icon_disabled_color", Palette.with_alpha(tint, 0.3))
	b.add_theme_constant_override("icon_max_width", int(size * 0.45))
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.expand_icon = false
	UIKit.add_press_feedback(b, 0.9)
	return b


func _build_hud() -> void:
	_ui = UIKit.ui_root(self)
	var safe := UIKit.safe_box(_ui, 16)
	var col := UIKit.vbox(8)
	safe.add_child(col)

	# Top row: pause · title · hint
	var top := UIKit.hbox(10)
	var pause := _round_button("pause", 48, "Pause")
	pause.pressed.connect(func() -> void:
		Sound.play("tap")
		_open_pause())
	top.add_child(pause)
	var title_pill := PanelContainer.new()
	title_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_pill.add_theme_stylebox_override("panel", UIKit.margins(UIKit.glass_box(18), 14, 5))
	title_pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL | Control.SIZE_SHRINK_CENTER
	var tcol := UIKit.vbox(0)
	var sub := "DAILY CHALLENGE" if _mode == "challenge" else "%s · LEVEL %02d" % [String(GameState.world_info(_world)["short"]).to_upper(), _level_no]
	var cap := UIKit.label(sub, 10, "CapsLabel", Palette.AQUA)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tcol.add_child(cap)
	var title := UIKit.label(String(_level["name"]), 16, "TitleLabel")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	cap.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tcol.add_child(title)
	title_pill.add_child(tcol)
	top.add_child(title_pill)
	var hint := _round_button("hint", 48, "Get a hint", Palette.GOLD)
	hint.pressed.connect(func() -> void:
		Sound.play("tap")
		_open_hint_sheet())
	top.add_child(hint)
	col.add_child(top)

	# Objective chips: crystals awake · moves vs goal · shard
	var chips := UIKit.hbox(8)
	chips.alignment = BoxContainer.ALIGNMENT_CENTER
	var c1 := _chip("gate", Palette.AQUA)
	_crystal_label = c1[1]
	chips.add_child(c1[0])
	var c2 := _chip("star", Palette.GOLD)
	_moves_pill = c2[0]
	_moves_label = c2[1]
	chips.add_child(_moves_pill)
	if _rules.shard.x >= 0:
		var c3 := _chip("coin", Color.WHITE)
		_shard_pill = c3[0]
		_shard_label = c3[1]
		chips.add_child(_shard_pill)
	col.add_child(chips)

	# Light meter: every step and turn uses one light; Undo gives it back.
	_light_row = UIKit.hbox(8)
	_light_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_light_row.custom_minimum_size = Vector2(0, 18)
	var lcap := UIKit.label("LIGHT", 10, "CapsLabel", Palette.GOLD_LIGHT)
	lcap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_light_row.add_child(lcap)
	_light_bar = UIKit.progress_bar(100, 8, Palette.GOLD)
	_light_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_light_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_light_row.add_child(_light_bar)
	_light_label = UIKit.label("", 12, "TitleLabel", Palette.GOLD_LIGHT)
	_light_label.custom_minimum_size = Vector2(28, 0)
	_light_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_light_row.add_child(_light_label)
	_light_row.visible = _limited
	col.add_child(_light_row)

	# "Portal open" banner.
	_banner = PanelContainer.new()
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bsb := UIKit.margins(UIKit.glass_box(18, Palette.with_alpha(Palette.CYAN, 0.6)), 16, 10)
	bsb.bg_color = Palette.GLASS_STRONG
	bsb.shadow_color = Palette.with_alpha(Palette.CYAN, 0.35)
	_banner.add_theme_stylebox_override("panel", bsb)
	_banner.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var bcol := UIKit.vbox(2)
	var b1 := UIKit.label("Every gate is lit!", 18, "TitleLabel", Palette.AQUA)
	b1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bcol.add_child(b1)
	var b2 := UIKit.label("The portal is open. Walk into it.", 13, "MutedLabel")
	b2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bcol.add_child(b2)
	_banner.add_child(bcol)
	_banner.visible = false
	col.add_child(_banner)

	col.add_child(UIKit.spacer())

	# Tutorial / status bubble.
	_bubble = PanelContainer.new()
	var tsb := UIKit.margins(UIKit.glass_box(20, Palette.with_alpha(Palette.AQUA, 0.45)), 14, 12)
	tsb.bg_color = Color(0.16, 0.14, 0.31, 0.88)
	tsb.shadow_color = Palette.with_alpha(Palette.CYAN, 0.2)
	_bubble.add_theme_stylebox_override("panel", tsb)
	var trow := UIKit.hbox(10)
	var face := UIKit.icon_rect("lumi_face", 34)
	face.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	trow.add_child(face)
	var bcol2 := UIKit.vbox(6)
	bcol2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bcol2.add_child(UIKit.label("TIP", 10, "CapsLabel", Palette.AQUA))
	_bubble_text = UIKit.label("", 15)
	_bubble_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bcol2.add_child(_bubble_text)
	trow.add_child(bcol2)
	var got := UIKit.button("Got it", "SecondaryButton", "", 36)
	got.add_theme_font_size_override("font_size", 14)
	got.size_flags_vertical = Control.SIZE_SHRINK_END
	got.pressed.connect(_hide_bubble)
	trow.add_child(got)
	_bubble.add_child(trow)
	_bubble.visible = false
	col.add_child(_bubble)

	# Bottom row: turn left · Undo · turn right
	var bottom := UIKit.hbox(14)
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.custom_minimum_size = Vector2(0, 72)
	var left := _round_button("rotate_left", 54, "Turn the island")
	left.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	left.pressed.connect(_turn_camera.bind(-1))
	bottom.add_child(left)
	_undo = UIKit.button("Undo", "SecondaryButton", "undo", 56, "back")
	_undo.custom_minimum_size = Vector2(150, 56)
	_undo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_undo.pressed.connect(_undo_move)
	bottom.add_child(_undo)
	var right := _round_button("rotate_right", 54, "Turn the island")
	right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	right.pressed.connect(_turn_camera.bind(1))
	bottom.add_child(right)
	col.add_child(bottom)


# --- Overlays ------------------------------------------------------------------------------

func _make_overlay(dim := 0.62) -> VBoxContainer:
	_close_overlay()
	var bg := ColorRect.new()
	bg.color = Color(0.039, 0.055, 0.125, dim)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	_ui.add_child(bg)
	UIKit.full_rect(bg)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(center)
	UIKit.full_rect(center)
	var card := PanelContainer.new()
	var sb := UIKit.margins(UIKit.glass_box(30, Palette.with_alpha(Palette.AQUA, 0.3)), 22, 22)
	sb.bg_color = Color(0.16, 0.14, 0.31, 0.94)
	card.add_theme_stylebox_override("panel", sb)
	card.custom_minimum_size = Vector2(326, 0)
	center.add_child(card)
	var col := UIKit.vbox(12)
	card.add_child(col)
	_overlay = bg
	bg.modulate.a = 0.0
	bg.create_tween().tween_property(bg, "modulate:a", 1.0, 0.2)
	card.pivot_offset = Vector2(163, 200)
	card.scale = Vector2(0.94, 0.94)
	card.create_tween().tween_property(card, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK)
	return col


func _close_overlay() -> void:
	if _overlay:
		_overlay.queue_free()
		_overlay = null


func _centered(l: Label) -> Label:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _portrait(expression: String) -> LumiPortrait:
	var p := LumiPortrait.new()
	p.expression = expression
	p.custom_minimum_size = Vector2(110, 130)
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return p


## A row with a check (or an empty circle) and a line of text.
func _goal_row(icon_name: String, text: String, done: bool, tint: Color) -> Control:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", UIKit.margins(UIKit.box(Color(0.063, 0.102, 0.196, 0.55), 14,
		Palette.with_alpha(tint, 0.45 if done else 0.15), 1), 12, 8))
	var row := UIKit.hbox(10)
	row.add_child(UIKit.icon_rect(icon_name, 20, tint if done else Color(1, 1, 1, 0.35)))
	var l := UIKit.label(text, 14, "", Palette.CLOUD if done else Palette.TEXT_2)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(l)
	if done:
		row.add_child(UIKit.icon_rect("check", 18, Palette.AQUA))
	p.add_child(row)
	return p


## The intro card: level name, the three star goals, and any new rule.
func _show_intro() -> void:
	var col := _make_overlay(0.5)
	var caps := "DAILY CHALLENGE" if _mode == "challenge" else "%s · LEVEL %02d" % [String(GameState.world_info(_world)["name"]).to_upper(), _level_no]
	col.add_child(_centered(UIKit.label(caps, 11, "CapsLabel", Palette.AQUA)))
	col.add_child(_centered(UIKit.label(String(_level["name"]), 28, "DisplayLabel")))
	col.add_child(_centered(UIKit.label("Light every gate to open the portal.", 14, "MutedLabel")))
	# Goals already earned on an earlier try show their check.
	var marks := GameState.level_mark(_world, _level_no) if _mode == "level" else 0
	var done := _mode == "level" and GameState.is_level_done(_world, _level_no)
	col.add_child(_goal_row("star", "Reach the portal", done, Palette.GOLD))
	col.add_child(_goal_row("star", "Finish in %d moves or fewer" % _goal, marks & 1 != 0, Palette.GOLD))
	if _rules.shard.x >= 0:
		col.add_child(_goal_row("coin", "Find the hidden coin", marks & 2 != 0, Palette.GOLD))
		if _mode == "level":
			col.add_child(_centered(UIKit.label("Stars are kept between tries.", 12, "MutedLabel")))
	if _limited:
		var lrow := UIKit.hbox(8)
		lrow.alignment = BoxContainer.ALIGNMENT_CENTER
		lrow.add_child(UIKit.icon_rect("crystal", 16, Palette.GOLD_LIGHT))
		lrow.add_child(UIKit.label("%d light · each step or turn uses one" % _light_max, 13, "", Palette.GOLD_LIGHT))
		col.add_child(lrow)
	var news := _new_rules()
	if not news.is_empty():
		var box := PanelContainer.new()
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := UIKit.margins(UIKit.box(Palette.with_alpha(Palette.CYAN, 0.1), 14, Palette.with_alpha(Palette.AQUA, 0.45), 1), 12, 10)
		box.add_theme_stylebox_override("panel", sb)
		var nc := UIKit.vbox(4)
		nc.add_child(UIKit.label("NEW", 10, "CapsLabel", Palette.AQUA))
		for line in news:
			var l := UIKit.label(line, 14)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			nc.add_child(l)
		box.add_child(nc)
		col.add_child(box)
	var play := UIKit.button("Play", "PrimaryButton", "play", 56, "select")
	play.pressed.connect(func() -> void:
		_close_overlay()
		_start_tutorial())
	col.add_child(play)


## Rules that appear in this level for the first time in the adventure
## (looking at every earlier level in every earlier world).
func _new_rules() -> Array[String]:
	var out: Array[String] = []
	if _mode != "level":
		return out
	var here := "".join(PackedStringArray(_level["rows"]))
	var earlier := ""
	for w in range(1, _world + 1):
		var count := LevelData.level_count(w) if w < _world else _level_no - 1
		for i in count:
			earlier += "".join(PackedStringArray(LevelData.get_level(w, i + 1)["rows"]))
	for rule in NEW_RULES:
		var chars: String = rule[0]
		var now := false
		var before := false
		for ch in chars:
			now = now or here.contains(ch)
			before = before or earlier.contains(ch)
		if now and not before:
			out.append(rule[1])
	return out


func _open_pause() -> void:
	if _over:
		return
	var col := _make_overlay()
	col.add_child(_portrait("curious"))
	col.add_child(_centered(UIKit.label("Paused", 28, "DisplayLabel")))
	var sub := "%s · %s" % ["Daily Challenge" if _mode == "challenge" else "Level %d" % _level_no, _level["name"]]
	col.add_child(_centered(UIKit.label(sub, 14, "MutedLabel")))
	var resume := UIKit.button("Resume", "PrimaryButton", "play", 54)
	resume.pressed.connect(_close_overlay)
	col.add_child(resume)
	var restart := UIKit.button("Restart Level", "SecondaryButton", "", 50)
	restart.pressed.connect(_restart_board)
	col.add_child(restart)
	col.add_child(_toggle_row("Music", GameState.music_on, func(on: bool) -> void: GameState.set_audio(on, GameState.sfx_on)))
	col.add_child(_toggle_row("Sound effects", GameState.sfx_on, func(on: bool) -> void: GameState.set_audio(GameState.music_on, on)))
	var exit := UIKit.button("Exit to Level Map", "GhostButton", "worlds", 50, "back")
	exit.pressed.connect(_to_map)
	col.add_child(exit)
	col.add_child(_centered(UIKit.label("Your progress in this world is saved.", 12, "", Palette.TEXT_3)))


func _toggle_row(text: String, on: bool, changed: Callable) -> Control:
	var row := UIKit.hbox(10)
	row.custom_minimum_size = Vector2(0, 40)
	var l := UIKit.label(text, 15)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(l)
	var sw := CheckButton.new()
	sw.button_pressed = on
	sw.focus_mode = Control.FOCUS_NONE
	sw.toggled.connect(func(v: bool) -> void:
		changed.call(v)
		Sound.play("tap"))
	row.add_child(sw)
	return row


func _open_hint_sheet() -> void:
	if _over:
		return
	var col := _make_overlay(0.55)
	col.add_child(_centered(UIKit.label("Need a little help?", 24, "TitleLabel")))
	col.add_child(_centered(UIKit.paragraph("Gold dots show where to walk, and a gold ring shows which mirror to turn.", 15)))
	if GameState.hints > 0:
		var free := UIKit.button("Use a free hint (%d left)" % GameState.hints, "PrimaryButton", "hint", 54, "select")
		free.pressed.connect(func() -> void:
			if GameState.use_free_hint():
				Analytics.log_event("hint_used", {"source": "free"})
				_close_overlay()
				_show_hint())
		col.add_child(free)
	var video := UIKit.button("Watch Video — Get Hint", "PrimaryButton" if GameState.hints <= 0 else "SecondaryButton", "play", 54, "select")
	video.disabled = not Ads.is_rewarded_ready()
	video.pressed.connect(_hint_by_video)
	col.add_child(video)
	var coins := UIKit.button("Use %d Coins  ·  you have %d" % [HINT_COINS, GameState.coins], "SecondaryButton", "", 50, "coin")
	coins.icon = UIKit.icon("coin")
	coins.add_theme_color_override("icon_normal_color", Color.WHITE)
	coins.add_theme_color_override("icon_pressed_color", Color.WHITE)
	coins.add_theme_font_size_override("font_size", 15)
	coins.disabled = GameState.coins < HINT_COINS
	coins.pressed.connect(func() -> void:
		if GameState.spend_coins(HINT_COINS):
			Analytics.log_event("hint_used", {"source": "coins"})
			_close_overlay()
			_show_hint())
	col.add_child(coins)
	var later := UIKit.button("Maybe Later", "TextButton", "", 44, "back")
	later.pressed.connect(_close_overlay)
	col.add_child(later)
	col.add_child(_centered(UIKit.label("Videos are always optional. You can keep playing without one.", 12, "", Palette.TEXT_3)))


func _hint_by_video() -> void:
	if not Ads.show_rewarded("hint"):
		Toast.say("No video right now. Try again in a moment.", "lavender")
		return
	var result: Array = await Ads.rewarded_finished
	if not is_inside_tree():
		return
	var earned: bool = result[1] if result.size() > 1 else false
	if earned:
		Analytics.log_event("hint_used", {"source": "video"})
		_close_overlay()
		_show_hint()
	else:
		Toast.say("No hint this time, the video didn't finish.", "lavender")


## Island Restored: the star checklist, rewards, world progress and what's next.
func _show_complete(stars: int, coins: int, result: Dictionary) -> void:
	var col := _make_overlay(0.45)
	col.add_theme_constant_override("separation", 10)
	col.add_child(_portrait("celebrating"))
	var title := "CHALLENGE COMPLETE!" if _mode == "challenge" else "ISLAND RESTORED!"
	var t := _centered(UIKit.label(title, 26, "DisplayLabel", Palette.GOLD_LIGHT))
	UIKit.glow(t, Palette.GOLD, 12)
	col.add_child(t)

	var star_row := UIKit.hbox(6)
	star_row.alignment = BoxContainer.ALIGNMENT_CENTER
	var star_nodes: Array[TextureRect] = []
	for i in 3:
		var s := UIKit.icon_rect("star", 56.0 if i == 1 else 42.0, Color(1, 1, 1, 0.18))
		s.size_flags_vertical = Control.SIZE_SHRINK_END
		star_row.add_child(s)
		star_nodes.append(s)
	col.add_child(star_row)
	for i in stars:
		var s := star_nodes[i]
		UIKit.later(self, 0.35 + 0.3 * i, func() -> void:
			s.modulate = Palette.GOLD_LIGHT
			s.pivot_offset = s.size * 0.5
			s.scale = Vector2(0.2, 0.2)
			s.create_tween().tween_property(s, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK)
			Sound.play("star", 1.0 + 0.12 * i))
	UIKit.later(self, 0.35 + 0.3 * stars, Sound.play.bind("reward"))

	var marks := int(result.get("marks", 0))
	col.add_child(_goal_row("star", "Reached the portal", true, Palette.GOLD))
	var goal_text := "%d moves · goal %d" % [_moves, _goal]
	if _moves > _goal:
		goal_text += " (earned before)" if marks & 1 else ". Replay to beat it!"
	col.add_child(_goal_row("star", goal_text, _moves <= _goal or marks & 1 != 0, Palette.GOLD))
	if _rules.shard.x >= 0:
		var shard_text := "Found the hidden coin"
		if not _shard_taken:
			shard_text = "Coin found on an earlier try" if marks & 2 else "The coin is still hidden somewhere…"
		col.add_child(_goal_row("coin", shard_text, _shard_taken or marks & 2 != 0, Palette.GOLD))

	var reward_row := UIKit.hbox(8)
	reward_row.alignment = BoxContainer.ALIGNMENT_CENTER
	reward_row.add_child(UIKit.icon_rect("coin", 18, Color.WHITE))
	var coin_label := UIKit.label("+%d coins" % coins, 15, "TitleLabel", Palette.GOLD_LIGHT)
	reward_row.add_child(coin_label)
	col.add_child(reward_row)
	# Optional video: double the coins from this level.
	if coins > 0:
		var double := UIKit.button("Watch video · ×2 coins", "SecondaryButton", "play", 48, "select")
		double.add_theme_font_size_override("font_size", 15)
		double.disabled = not Ads.is_rewarded_ready()
		double.pressed.connect(func() -> void:
			if _doubled or not Ads.show_rewarded("double_coins"):
				return
			double.disabled = true
			var res: Array = await Ads.rewarded_finished
			if not is_inside_tree():
				return
			if res.size() > 1 and bool(res[1]):
				_doubled = true
				GameState.add_coins(coins)
				coin_label.text = "+%d coins (doubled!)" % (coins * 2)
				Sound.play("coin")
				UIKit.burst(_ui, coin_label.get_global_rect().get_center(), 12)
				double.visible = false
			else:
				double.disabled = false
				Toast.say("The video didn't finish, so no bonus this time.", "lavender"))
		col.add_child(double)

	if _mode == "challenge":
		var back := UIKit.button("Back to Challenge", "PrimaryButton", "arrow_right", 56, "select")
		back.pressed.connect(func() -> void: Router.go(CHALLENGE))
		col.add_child(back)
		var home := UIKit.button("Home", "GhostButton", "", 50, "back")
		home.pressed.connect(func() -> void: Router.go(HOME))
		col.add_child(home)
		return

	# World progress toward waking the next world.
	var wcol := UIKit.vbox(4)
	var have := GameState.world_stars(_world)
	var most := GameState.world_max_stars(_world)
	var wl := UIKit.label("%s  ·  %d/%d stars" % [GameState.world_info(_world)["name"], have, most], 12, "MutedLabel")
	wcol.add_child(wl)
	var bar := UIKit.progress_bar(100, 6, Palette.GOLD)
	bar.value = 100.0 * have / maxf(1.0, float(most))
	wcol.add_child(bar)
	var unlocked: Array = result.get("unlocked_worlds", [])
	if not unlocked.is_empty():
		wcol.add_child(UIKit.label("%s is awake!" % GameState.world_info(int(unlocked[0]))["name"], 14, "TitleLabel", Palette.GOLD))
	elif _world < GameState.WORLDS.size():
		var need := int(GameState.world_info(_world + 1)["unlock"])
		if need > 0 and not GameState.is_world_unlocked(_world + 1):
			wcol.add_child(UIKit.label("%s wakes at %d stars (you have %d)" % [GameState.world_info(_world + 1)["short"],
				need, GameState.total_stars()], 12, "", Palette.AQUA))
	col.add_child(wcol)

	var nxt := GameState.level_after(_world, _level_no)
	var next_text := "Next Level"
	if not nxt.is_empty():
		next_text = "Next: %s" % GameState.level_name(int(nxt["world"]), int(nxt["level"]))
	var next_btn := UIKit.button(next_text, "PrimaryButton", "arrow_right", 56, "select")
	next_btn.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	# Long level names trim with "…" instead of widening the card off-screen.
	next_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	next_btn.add_theme_font_size_override("font_size", 17)
	next_btn.pressed.connect(_leave.bind(_next_level))
	col.add_child(next_btn)
	var row := UIKit.hbox(10)
	var replay := UIKit.button("Replay", "SecondaryButton", "", 50)
	replay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	replay.pressed.connect(_leave.bind(_replay))
	row.add_child(replay)
	var map := UIKit.button("Level Map", "GhostButton", "worlds", 50, "back")
	map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map.pressed.connect(_leave.bind(_to_map))
	row.add_child(map)
	col.add_child(row)


func _confirm_exit() -> void:
	_overlay = UIKit.confirm(_ui, "Leave your adventure?",
		"This attempt won't be saved. Your level progress stays safe.",
		"Continue Playing", "Exit to Home",
		func() -> void: Router.go(HOME),
		func() -> void: _overlay = null)
