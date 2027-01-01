extends Node
## A · Splash. Shows the logo and Lumi on a floating island while the next
## screen loads in the background.
##   First launch  -> "Tap to begin" -> Onboarding
##   Returning     -> straight to Home once loaded

const HOME := "res://scenes/home/home.tscn"
const ONBOARDING := "res://scenes/onboarding/onboarding.tscn"
## Long enough to see the logo, short enough not to wait.
const MIN_SECONDS := 0.7

var _target := ""
var _stage: Stage
var _bar: ProgressBar
var _status: Label
var _tap: Button
var _elapsed := 0.0
var _done := false
var _packed: Resource


func _ready() -> void:
	_target = HOME if GameState.onboarding_done else ONBOARDING
	Analytics.log_event("app_open", {"first_run": 0 if GameState.onboarding_done else 1})
	Sound.music("home", 2.5)
	_build_world()
	_build_ui()
	ResourceLoader.load_threaded_request(_target)
	Sound.preload_all()   # load sound effects in the background, so first taps don't stutter


func _process(delta: float) -> void:
	if _done:
		return
	_elapsed += delta
	var progress := []
	var status := ResourceLoader.load_threaded_get_status(_target, progress)
	var real := 0.0
	if status == ResourceLoader.THREAD_LOAD_LOADED:
		real = 100.0
	elif progress.size() > 0:
		real = float(progress[0]) * 100.0
	# Never run ahead of the minimum show time, so the logo gets its moment.
	var shown := minf(real, _elapsed / MIN_SECONDS * 100.0)
	_bar.value = lerpf(_bar.value, shown, 0.15)
	_status.text = "Gathering light… %d%%" % int(round(_bar.value))
	if status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		_finish_loading()
	elif status == ResourceLoader.THREAD_LOAD_LOADED and _elapsed >= MIN_SECONDS:
		_finish_loading()


func _finish_loading() -> void:
	_done = true
	if ResourceLoader.load_threaded_get_status(_target) == ResourceLoader.THREAD_LOAD_LOADED:
		_packed = ResourceLoader.load_threaded_get(_target)   # keeps it cached for the switch
	_bar.value = 100.0
	if GameState.onboarding_done:
		_status.text = "Welcome back"
		get_tree().create_timer(0.15).timeout.connect(func() -> void: Router.go(_target))
		return
	_status.text = "Ready"
	_tap.disabled = false
	var t := create_tween()
	t.tween_property(_tap, "modulate:a", 1.0, 0.4)
	# Gentle breathing so the prompt is noticed.
	var loop := create_tween().set_loops()
	loop.tween_property(_tap, "scale", Vector2(1.06, 1.06), 0.9).set_trans(Tween.TRANS_SINE)
	loop.tween_property(_tap, "scale", Vector2.ONE, 0.9).set_trans(Tween.TRANS_SINE)


func _unhandled_input(event: InputEvent) -> void:
	# Tapping anywhere works too, once loading is done.
	var touch := event as InputEventScreenTouch
	if touch and touch.pressed and _done and not _tap.disabled:
		_begin()


func _begin() -> void:
	_tap.disabled = true
	Sound.play("select")
	Sound.lumi("happy")
	Router.go(_target)


# --- Building ---------------------------------------------------------------

func _build_world() -> void:
	_stage = Stage.new()
	add_child(_stage)

	var island := FloatingIsland.new()
	island.theme = "forest"
	island.radius = 1.35
	_stage.add_child(island)

	var lumi := Lumi.new()
	lumi.expression = "happy"
	lumi.position = Vector3(0, FloatingIsland.TOP_Y, 0.25)
	island.add_child(lumi)

	var far_a := FloatingIsland.new()
	far_a.theme = "crystal"
	far_a.radius = 0.8
	far_a.position = Vector3(-2.6, 2.2, -6.0)
	far_a.art_seed = 3
	_stage.add_child(far_a)

	var far_b := FloatingIsland.new()
	far_b.theme = "night"
	far_b.radius = 0.7
	far_b.position = Vector3(2.8, -1.2, -5.0)
	far_b.art_seed = 11
	_stage.add_child(far_b)

	_stage.add_motes(40, Vector3(4, 4, 3), Vector3(0, 0.5, -1))
	# Island + Lumi centred a little below the middle of the screen.
	_stage.frame(Vector3(0, 0.0, 0), 4.4, 0.58, 12.0, 9.0)


func _build_ui() -> void:
	var root := UIKit.ui_root(self)
	var safe := UIKit.safe_box(root, 24)
	var col := UIKit.vbox(0)
	col.alignment = BoxContainer.ALIGNMENT_BEGIN
	safe.add_child(col)

	col.add_child(UIKit.spacer(72, false))
	var logo := GlowmendLogo.new()
	logo.font_size = 56
	col.add_child(logo)
	col.add_child(UIKit.spacer(16, false))
	var tagline := UIKit.label("Bring the Light Back.", 17, "", Palette.AQUA)
	tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tagline.add_theme_font_override("font", UITheme.caps_font)
	col.add_child(tagline)

	col.add_child(UIKit.spacer())

	_tap = UIKit.button("Tap to begin", "TextButton", "", 48)
	_tap.add_theme_font_override("font", UITheme.title_font)
	_tap.add_theme_font_size_override("font_size", 17)
	_tap.add_theme_color_override("font_color", Palette.CLOUD)
	_tap.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_tap.disabled = true
	_tap.modulate.a = 0.0
	_tap.pressed.connect(_begin)
	col.add_child(_tap)
	col.add_child(UIKit.spacer(14, false))

	var bar_row := CenterContainer.new()
	bar_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar = UIKit.progress_bar(0.0, 6.0)
	_bar.custom_minimum_size = Vector2(180, 6)
	bar_row.add_child(_bar)
	col.add_child(bar_row)
	col.add_child(UIKit.spacer(10, false))
	_status = UIKit.label("Gathering light… 0%", 13, "", Palette.LAVENDER)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_status)
	col.add_child(UIKit.spacer(12, false))
