extends Node
## Store screenshot helper. Only active when you press Play in the Godot
## editor; it does nothing in any exported build (debug APK or store .aab).
##
## By hand:
##   F11  resize the game window to the largest 9:16 portrait size that fits
##        your screen (the shape Google Play wants), without a title bar
##   F12  save exactly what's on screen, at full resolution, to store_shots/
##
## Automatic tour: create an empty file store_shots/run_tour and press Play.
## Screens render offscreen at 1440 x 2560 (and 2048 x 1000 for the feature
## graphic), so the captures are full store size on any Mac screen.
## The game then visits Home, the world map, the daily challenge and the Shop,
## and plays real levels in several worlds using the game's own solver,
## saving a capture at each moment (store_shots/tour_*.png). It backs up your
## save first and restores it at the end, then closes, so your progress is
## unchanged. The run_tour file is deleted so the next Play is normal.

const DIR := "res://store_shots/"
const TOUR_FLAG := "res://store_shots/run_tour"
const TOAST_LINE := "Store shot %d saved (%d x %d)"
const HOME := "res://scenes/home/home.tscn"
const WORLDS := "res://scenes/worlds/worlds.tscn"
const CHALLENGE := "res://scenes/daily/daily_challenge.tscn"
const GAME := "res://scenes/game/game.tscn"
const SHOP := "res://scenes/shop/shop.tscn"

const PHONE := Vector2i(1440, 2560)     # 9:16; phone sets are scaled from this
const WIDE := Vector2i(2048, 1000)      # 1024:500 feature graphic, at 2x
const BASE := Vector2(390.0, 844.0)     # the project's design size

var _count := 0
var _touring := false
var _sv: SubViewport


func _ready() -> void:
	if not OS.has_feature("editor"):
		set_process_unhandled_input(false)
		queue_free()
		return
	if FileAccess.file_exists(TOUR_FLAG):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TOUR_FLAG))
		_tour.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or _touring:
		return
	if key.keycode == KEY_F11:
		_store_size(true)
		get_viewport().set_input_as_handled()
	elif key.keycode == KEY_F12:
		_save.call_deferred("")
		get_viewport().set_input_as_handled()


## Portrait 9:16 (store screenshots) or a wide 1024:500 frame (feature graphic).
func _store_size(portrait: bool) -> void:
	var win := get_window()
	var screen := DisplayServer.window_get_current_screen()
	var usable := DisplayServer.screen_get_usable_rect(screen)
	var w: int
	var h: int
	if portrait:
		h = int(usable.size.y * 0.96)
		w = int(h * 9.0 / 16.0)
	else:
		w = int(minf(usable.size.x * 0.94, usable.size.y * 0.94 * 1024.0 / 500.0))
		h = int(w * 500.0 / 1024.0)
	win.borderless = true
	win.size = Vector2i(w, h)
	win.position = usable.position + Vector2i((usable.size.x - w) / 2, (usable.size.y - h) / 2)
	if not _touring:
		Toast.say("Store size: %d x %d. Press F12 on each screen." % [w, h], "gold")


func _save(tag: String) -> void:
	# Wait for the frame to finish so the capture is complete.
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	var img := (_sv.get_texture() if _sv else get_viewport().get_texture()).get_image()
	_count += 1
	var path: String
	if tag != "":
		path = DIR + "tour_%02d_%s.png" % [_count, tag]
	else:
		var stamp := Time.get_datetime_string_from_system().replace(":", "-")
		path = DIR + "shot_%s_%02d.png" % [stamp, _count]
	img.save_png(path)
	print("Store shot saved: ", ProjectSettings.globalize_path(path), " ", img.get_size())
	if not _touring:
		Toast.say(TOAST_LINE % [_count, img.get_width(), img.get_height()], "gold", 1.0)


# --- Automatic tour -------------------------------------------------------------

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


## Opens a screen and moves it into the offscreen viewport as soon as it
## exists, so it lays out and renders at store size whatever the Mac screen is.
func _open(path: String, settle := 3.0) -> void:
	var old := get_tree().current_scene
	Router.go(path)
	var guard := 0
	while (get_tree().current_scene == old or get_tree().current_scene == null) and guard < 300:
		await get_tree().process_frame
		guard += 1
	_adopt()
	await _wait(settle)
	_tidy()


func _make_viewport(px: Vector2i) -> void:
	if _sv == null:
		_sv = SubViewport.new()
		_sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		_sv.msaa_3d = Viewport.MSAA_4X
		_sv.size_2d_override_stretch = true
		add_child(_sv)
	_sv.size = px
	# Same "expand" stretch the project uses: keep 844 tall (or 390 wide).
	var k := minf(px.x / BASE.x, px.y / BASE.y)
	_sv.size_2d_override = Vector2i(roundi(px.x / k), roundi(px.y / k))
	var scene := get_tree().current_scene
	if scene and scene.get_parent() == _sv:
		scene.propagate_notification(Control.NOTIFICATION_RESIZED)


func _adopt() -> void:
	var scene := get_tree().current_scene
	if scene and _sv and scene.get_parent() != _sv:
		scene.reparent(_sv, false)
		# Leaving the root clears current_scene; point it back so the next
		# scene change frees this one instead of stacking on top of it.
		get_tree().current_scene = scene


## Hide debug-only helpers so they never appear in store images.
func _tidy() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	for b in scene.find_children("*", "Button", true, false):
		if "debug only" in (b as Button).text:
			(b as Button).visible = false


func _tour() -> void:
	_touring = true
	var save := ProjectSettings.globalize_path(GameState.SAVE_PATH)
	var backup := save + ".tour-backup"
	var had_save := FileAccess.file_exists(GameState.SAVE_PATH)
	if had_save:
		DirAccess.copy_absolute(save, backup)
	GameState.onboarding_done = true
	# A player some way into the game: most of World 1 restored.
	for lv in range(1, 10):
		GameState.complete_level(1, lv, 3 if lv != 4 else 2)
	await _wait(1.0)
	_make_viewport(PHONE)
	print("Store tour: rendering at ", PHONE, " and ", WIDE)

	await _open(HOME, 3.5)
	await _save("home")
	await _open(WORLDS, 3.0)
	await _save("worlds")

	# World 1: beam on its way, exit open, level complete.
	await _play(1, 10, [4, 1], ["level_beam", "door_open"], true)
	await _play(2, 6, [3], ["caverns"], false)
	await _play(3, 5, [3], ["ruins"], false)
	await _play(4, 4, [3], ["sky"], false)
	await _play(5, 6, [3], ["night"], false)

	await _open(CHALLENGE, 3.0)
	await _save("daily_challenge")
	await _open(SHOP, 3.0)
	await _save("shop")

	# A wide frame of a level with the HUD hidden, for the feature graphic.
	GameState.start_level(1, 7)
	await _open(GAME, 0.2)
	_make_viewport(WIDE)
	await _wait(2.5)
	_close_intro()
	await _wait(0.8)
	var fg := _game()
	if fg:
		var fplan: Array = (fg.get("_rules") as Object).call("solve", fg.get("_state"))
		await _steps(fg, fplan, 0, maxi(fplan.size() - 2, 0))
	_hide_hud(true)
	await _wait(1.2)
	await _save("feature_wide")
	_hide_hud(false)

	# Put everything back as it was, then close.
	if had_save:
		DirAccess.copy_absolute(backup, save)
		DirAccess.remove_absolute(backup)
	elif FileAccess.file_exists(GameState.SAVE_PATH):
		DirAccess.remove_absolute(save)
	print("Store tour: your saved progress was put back")
	print("Store tour finished: ", _count, " captures in ", ProjectSettings.globalize_path(DIR))
	get_tree().quit()


## Opens a level and plays its best route through the game's own tap handler.
## `stops` are step counts from the end of the route (2 = two steps before the
## exit); a capture is saved at each. With `finish`, the route is completed
## and the Level complete screen is captured too.
func _play(world: int, level: int, stops: Array, tags: Array, finish: bool) -> void:
	GameState.start_level(world, level)
	await _open(GAME, 3.0)
	_close_intro()
	await _wait(0.8)
	var g := _game()
	if g == null:
		return
	var plan: Array = (g.get("_rules") as Object).call("solve", g.get("_state"))
	var done := 0
	for k in stops.size():
		var stop_at := maxi(plan.size() - int(stops[k]), done)
		await _steps(g, plan, done, stop_at)
		done = stop_at
		await _wait(2.8)
		await _save(String(tags[k]))
	if finish:
		await _steps(g, plan, done, plan.size())
		await _wait(3.5)
		await _save("level_complete")


func _game() -> Node:
	var g := get_tree().current_scene
	return g if g and g.has_method("_on_cell_tapped") else null


func _close_intro() -> void:
	var g := _game()
	if g and g.get("_overlay") != null:
		g.call("_close_overlay")


func _steps(g: Node, plan: Array, from: int, to: int) -> void:
	for i in range(from, to):
		var a: Dictionary = plan[i]
		var cell: Vector2i = a["turn"] if a.has("turn") else a["walk"]
		g.call("_on_cell_tapped", cell)
		await _wait(0.12)
		var guard := 0
		while bool(g.get("_busy")) and guard < 100:
			await _wait(0.05)
			guard += 1
		await _wait(0.2)


func _hide_hud(hidden: bool) -> void:
	var g := get_tree().current_scene
	if g == null:
		return
	for n in g.find_children("*", "CanvasLayer", true, false):
		(n as CanvasLayer).visible = not hidden
