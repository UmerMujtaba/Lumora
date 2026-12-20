extends Node
## L · Daily challenge — one featured puzzle per day with a countdown to the
## next one, a special reward, and a completed state. Lumi waits on today's
## island (curious), and celebrates once it's done.

const HOME := "res://scenes/home/home.tscn"
const GAME := "res://scenes/game/game.tscn"
const MONTHS := ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]

var _stage: Stage
var _lumi: Lumi
var _art: Control
var _badge: Control
var _countdown: Label
var _reward_state: Label
var _reward_check: Control
var _play: Button
var _wait: Button
var _streak_label: Label
var _streak_dots: HBoxContainer
var _tick := 0.0


func _ready() -> void:
	Sound.music("home")
	_build_world()
	_build_ui()
	_refresh()
	_art.resized.connect(_align_camera)
	_align_camera.call_deferred()
	Analytics.log_event("challenge_view", {"done": 1 if GameState.challenge_done_today() else 0})


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		Router.go(HOME)


func _process(delta: float) -> void:
	_tick += delta
	if _tick >= 1.0:
		_tick = 0.0
		_update_clock()


func _update_clock() -> void:
	var left := UIKit.format_duration(GameState.seconds_until_tomorrow())
	_countdown.text = left
	if GameState.challenge_done_today():
		_wait.text = "New puzzle in " + left


func _refresh() -> void:
	var done := GameState.challenge_done_today()
	_badge.visible = done
	_play.visible = not done
	_wait.visible = done
	_reward_state.text = "Collected" if done else "Win to earn"
	_reward_state.add_theme_color_override("font_color", Palette.AQUA if done else Palette.TEXT_2)
	_reward_check.visible = done
	_lumi.expression = "celebrating" if done else "curious"
	var streak := GameState.challenge_streak if done else _live_streak()
	_streak_label.text = "%d %s" % [streak, "day" if streak == 1 else "days"]
	var i := 0
	for d in _streak_dots.get_children():
		var on := i < mini(streak, 7)
		var next := i == mini(streak, 7) and not done
		var sb := UIKit.box(Palette.CYAN if on else Palette.with_alpha(Palette.CLOUD, 0.06), 17,
			Palette.AQUA if on else (Palette.GOLD if next else Palette.with_alpha(Palette.CLOUD, 0.2)), 2)
		(d as PanelContainer).add_theme_stylebox_override("panel", UIKit.margins(sb, 8, 8))
		(d.get_child(0) as Control).visible = on
		i += 1
	_update_clock()


## Streak that still counts if you play today (yesterday was done).
func _live_streak() -> int:
	return GameState.challenge_streak if GameState.challenge_done_date == GameState._yesterday() else 0


func _align_camera() -> void:
	var r := _art.get_global_rect()
	_stage.set_screen_y(_stage.ratio_for_ui_y(r.position.y + r.size.y * 0.58))


# --- Actions --------------------------------------------------------------------

func _on_play() -> void:
	Analytics.log_event("challenge_play_pressed", {"name": GameState.todays_challenge()["name"]})
	_lumi.say("happy")
	GameState.start_challenge()
	Router.go(GAME)


func _simulate_win() -> void:
	GameState.complete_challenge()
	Sound.play("reward")
	get_tree().create_timer(0.4).timeout.connect(Sound.play.bind("coin"))
	UIKit.burst(get_node("CanvasLayer/UI") as Control, _art.get_global_rect().get_center(), 16)
	_lumi.cheer(1.8)
	Toast.say("Challenge complete: +%d coins and the Lantern Glow trail" % GameState.CHALLENGE_REWARD_COINS, "gold")
	_refresh()


# --- Building -------------------------------------------------------------------

func _build_world() -> void:
	_stage = Stage.new()
	add_child(_stage)
	var ch := GameState.todays_challenge()
	_stage.set_world_look(String(ch["theme"]))
	var isl := FloatingIsland.new()
	isl.theme = ch["theme"]
	isl.radius = 1.25
	_stage.add_child(isl)
	_lumi = Lumi.new()
	_lumi.expression = "curious"
	_lumi.position = Vector3(0.15, FloatingIsland.TOP_Y, 0.35)
	isl.add_child(_lumi)
	var orb := LightOrb.new()
	orb.position = Vector3(-1.05, 1.25, 0.4)
	_stage.add_child(orb)
	_stage.add_motes(30, Vector3(3, 2, 2), Vector3(0, 0.8, 0))
	_stage.frame(Vector3(0, -0.1, 0), 5.2, 0.3, 12.0, 9.0)


func _build_ui() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "CanvasLayer"
	add_child(canvas)
	var root := Control.new()
	root.name = "UI"
	root.theme = UITheme.theme
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(root)
	UIKit.full_rect(root)

	var safe := UIKit.safe_box(root, 16)
	var col := UIKit.vbox(0)
	safe.add_child(col)

	var clock := UIKit.stat_pill("clock", "00:00:00", Palette.AQUA)
	_countdown = clock.find_child("Value", true, false) as Label
	col.add_child(UIKit.header("Daily Challenge", func() -> void: Router.go(HOME), clock))
	col.add_child(UIKit.spacer(12, false))

	# Art window: the 3D island shows through this framed area.
	_art = Control.new()
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.custom_minimum_size = Vector2(0, 205)
	var frame := Panel.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fsb := UIKit.box(Color(0, 0, 0, 0), 26, Palette.with_alpha(Palette.GOLD, 0.5), 1)
	fsb.draw_center = false
	fsb.border_width_bottom = 0
	fsb.corner_radius_bottom_left = 0
	fsb.corner_radius_bottom_right = 0
	frame.add_theme_stylebox_override("panel", fsb)
	_art.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var date := Time.get_date_dict_from_system()
	var tag := PanelContainer.new()
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.add_theme_stylebox_override("panel", UIKit.margins(UIKit.box(Palette.with_alpha(Palette.GOLD, 0.18), 14,
		Palette.with_alpha(Palette.GOLD, 0.6), 1), 12, 5))
	tag.add_child(UIKit.label("TODAY · %s %d" % [MONTHS[int(date["month"]) - 1], int(date["day"])], 11, "CapsLabel", Palette.GOLD_LIGHT))
	_art.add_child(tag)
	tag.position = Vector2(14, 14)

	var badge := PanelContainer.new()
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_theme_stylebox_override("panel", UIKit.margins(UIKit.box(Palette.CYAN, 16), 12, 6))
	var brow := UIKit.hbox(6)
	brow.add_child(UIKit.icon_rect("check", 14, Color(0.055, 0.173, 0.227)))
	brow.add_child(UIKit.label("Completed", 13, "", Color(0.055, 0.173, 0.227)))
	badge.add_child(brow)
	_art.add_child(badge)
	badge.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE)
	badge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	badge.offset_left -= 14
	badge.offset_right -= 14
	badge.offset_top += 14
	badge.offset_bottom += 14
	_badge = badge
	col.add_child(_art)

	col.add_child(_info_panel())
	col.add_child(UIKit.spacer(14, false))

	_play = UIKit.button("Play Challenge", "PrimaryButton", "play", 60, "select")
	_play.add_theme_font_size_override("font_size", 20)
	_play.pressed.connect(_on_play)
	col.add_child(_play)
	_wait = UIKit.button("New puzzle in --", "GhostButton", "clock", 60, "")
	_wait.disabled = true
	col.add_child(_wait)
	if OS.is_debug_build():
		var dbg := UIKit.button("Simulate a win (debug only)", "TextButton", "", 30, "")
		dbg.add_theme_font_size_override("font_size", 12)
		dbg.add_theme_color_override("font_color", Palette.TEXT_3)
		dbg.pressed.connect(_simulate_win)
		col.add_child(dbg)

	col.add_child(UIKit.spacer())
	col.add_child(_streak_card())


func _info_panel() -> Control:
	var ch := GameState.todays_challenge()
	var p := PanelContainer.new()
	var sb := UIKit.margins(UIKit.glass_box(26, Palette.with_alpha(Palette.GOLD, 0.5)), 18, 14)
	sb.corner_radius_top_left = 0
	sb.corner_radius_top_right = 0
	sb.border_width_top = 0
	p.add_theme_stylebox_override("panel", sb)
	var col := UIKit.vbox(10)
	p.add_child(col)
	col.add_child(UIKit.label(ch["name"], 24, "TitleLabel"))

	var diff := UIKit.hbox(8)
	diff.add_child(UIKit.label("Difficulty", 13, "MutedLabel"))
	var level := int(ch["difficulty"])
	var bars := UIKit.hbox(4)
	for i in 5:
		var b := Panel.new()
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.custom_minimum_size = Vector2(18, 6)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.add_theme_stylebox_override("panel", UIKit.box(Palette.GOLD if i < level else Palette.with_alpha(Palette.CLOUD, 0.2), 3))
		bars.add_child(b)
	diff.add_child(bars)
	var words := ["Gentle", "Easy", "Medium", "Tricky", "Expert"]
	diff.add_child(UIKit.label(words[clampi(level - 1, 0, 4)], 13, "", Palette.GOLD_LIGHT))
	col.add_child(diff)

	var goal := UIKit.label(ch["goal"], 15, "", Color(0.863, 0.847, 0.961))
	goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(goal)

	var reward := PanelContainer.new()
	reward.mouse_filter = Control.MOUSE_FILTER_IGNORE
	reward.add_theme_stylebox_override("panel", UIKit.margins(UIKit.box(Color(0.063, 0.102, 0.196, 0.55), 16,
		Palette.with_alpha(Palette.GOLD, 0.35), 1), 12, 10))
	var rrow := UIKit.hbox(12)
	var ibox := PanelContainer.new()
	ibox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ibox.add_theme_stylebox_override("panel", UIKit.margins(UIKit.box(Palette.with_alpha(Palette.GOLD, 0.25), 12), 9, 9))
	ibox.add_child(UIKit.icon_rect("gift", 22, Palette.GOLD))
	rrow.add_child(ibox)
	var rtext := UIKit.vbox(2)
	rtext.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rtext.add_child(UIKit.label("SPECIAL REWARD", 10, "CapsLabel", Palette.GOLD))
	var what := UIKit.label("Lantern Glow trail + %d coins" % GameState.CHALLENGE_REWARD_COINS, 14)
	what.add_theme_font_override("font", UITheme.strong_font)
	what.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rtext.add_child(what)
	rrow.add_child(rtext)
	var state := UIKit.hbox(4)
	state.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_reward_check = UIKit.icon_rect("check", 14, Palette.AQUA)
	state.add_child(_reward_check)
	_reward_state = UIKit.label("", 12)
	_reward_state.add_theme_font_override("font", UITheme.strong_font)
	state.add_child(_reward_state)
	rrow.add_child(state)
	reward.add_child(rrow)
	col.add_child(reward)
	return p


func _streak_card() -> Control:
	var p := UIKit.panel("GlassPanel", 20, 16, 14)
	var col := UIKit.vbox(10)
	p.add_child(col)
	var top := UIKit.hbox()
	var title := UIKit.label("Challenge streak", 14)
	title.add_theme_font_override("font", UITheme.strong_font)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	_streak_label = UIKit.label("", 14, "", Palette.GOLD)
	_streak_label.add_theme_font_override("font", UITheme.strong_font)
	top.add_child(_streak_label)
	col.add_child(top)
	_streak_dots = UIKit.hbox(8)
	_streak_dots.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in 7:
		var d := PanelContainer.new()
		d.mouse_filter = Control.MOUSE_FILTER_IGNORE
		d.custom_minimum_size = Vector2(34, 34)
		d.add_child(UIKit.icon_rect("check", 14, Color(0.055, 0.173, 0.227)))
		_streak_dots.add_child(d)
	col.add_child(_streak_dots)
	return p
