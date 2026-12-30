extends Node
## Store screenshot helper. Only active when you press Play in the Godot
## editor; it does nothing in any exported build (debug APK or store .aab).
##   F11  resize the game window to the largest 9:16 portrait size that fits
##        your screen (the shape Google Play wants), without a title bar
##   F12  save exactly what's on screen, at full resolution, to
##        store_shots/ in the project folder
## Then hand the PNGs to tools/frame_store_shots.py (or to Claude) to add
## captions and size them for Play Console.

const DIR := "res://store_shots/"
const TOAST_LINE := "Store shot %d saved (%d x %d)"

var _count := 0


func _ready() -> void:
	if not OS.has_feature("editor"):
		set_process_unhandled_input(false)
		queue_free()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_F11:
		_store_size()
		get_viewport().set_input_as_handled()
	elif key.keycode == KEY_F12:
		_save.call_deferred()
		get_viewport().set_input_as_handled()


func _store_size() -> void:
	var win := get_window()
	var screen := DisplayServer.window_get_current_screen()
	var usable := DisplayServer.screen_get_usable_rect(screen)
	var h := int(usable.size.y * 0.96)
	var w := int(h * 9.0 / 16.0)
	win.borderless = true
	win.size = Vector2i(w, h)
	win.position = usable.position + Vector2i((usable.size.x - w) / 2, (usable.size.y - h) / 2)
	Toast.say("Store size: %d x %d. Press F12 on each screen." % [w, h], "gold")


func _save() -> void:
	# Wait for the frame to finish so the capture is complete.
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	var img := get_viewport().get_texture().get_image()
	_count += 1
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	var path := DIR + "shot_%s_%02d.png" % [stamp, _count]
	img.save_png(path)
	print("Store shot saved: ", ProjectSettings.globalize_path(path), " ", img.get_size())
	Toast.say(TOAST_LINE % [_count, img.get_width(), img.get_height()], "gold", 1.0)
