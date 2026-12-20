extends CanvasLayer
## Scene changes with a soft fade through midnight blue.
##     Router.go("res://scenes/home/home.tscn")

signal scene_changed(path: String)

const FADE_OUT := 0.28
const FADE_IN := 0.42

var _veil: ColorRect
var _busy := false


func _ready() -> void:
	layer = 100
	_veil = ColorRect.new()
	_veil.color = Palette.MIDNIGHT
	_veil.modulate.a = 0.0
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_veil)
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func go(path: String) -> void:
	if _busy:
		return
	_busy = true
	Sound.play("whoosh", 1.0, -6.0)
	_veil.mouse_filter = Control.MOUSE_FILTER_STOP
	var out := create_tween()
	out.tween_property(_veil, "modulate:a", 1.0, FADE_OUT).set_trans(Tween.TRANS_SINE)
	await out.finished
	var err := get_tree().change_scene_to_file(path)
	if err != OK:
		push_error("Router: could not open %s (error %d)" % [path, err])
	await get_tree().process_frame
	await get_tree().process_frame
	var back := create_tween()
	back.tween_property(_veil, "modulate:a", 0.0, FADE_IN).set_trans(Tween.TRANS_SINE)
	await back.finished
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_busy = false
	scene_changed.emit(path)
