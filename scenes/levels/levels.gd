extends Node
## E · Level selection — a winding path of level nodes (bottom to top) over
## the world's own island. Lumi stands on the current level. Tap a level to
## see it in the panel below; locked levels stay muted.

const WORLDS := "res://scenes/worlds/worlds.tscn"
const GAME := "res://scenes/game/game.tscn"
const ROW_H := 150.0
const PER_ROW := 4

var _world := 1
var _selected := 1
var _stage: Stage
var _ui: Control
var _scroll: ScrollContainer
var _map: Control
var _path: LevelPath
var _portrait: LumiPortrait
var _progress_bar: ProgressBar
var _progress_label: Label
var _stars_pill: PanelContainer
var _panel_tag: Label
var _panel_title: Label
var _panel_body: Label
var _panel_stars: HBoxContainer
var _play: Button
var _centers: Array[Vector2] = []


## Draws the dotted path between level nodes; the finished part glows cyan.
class LevelPath:
	extends Control
	var points: Array[Vector2] = []
	var done := 0

	func _draw() -> void:
		for i in range(points.size() - 1):
			var a := points[i]
			var b := points[i + 1]
			var lit := i < done
			var col := Palette.with_alpha(Palette.CYAN, 0.85) if lit else Palette.with_alpha(Palette.LAVENDER, 0.3)
			if lit:
				draw_line(a, b, Palette.with_alpha(Palette.CYAN, 0.18), 14.0, true)
				draw_line(a, b, col, 5.0, true)
			else:
				var n := int(a.distance_to(b) / 14.0)
				for k in range(n):
					draw_circle(a.lerp(b, (float(k) + 0.5) / float(n)), 3.0, col)


func _ready() -> void:
	_world = clampi(GameState.selected_world, 1, GameState.WORLDS.size())
	_selected = GameState.next_level_in(_world)
	Sound.music("home")
	_build_world()
	_build_ui()
	_build_map()
	_select(_selected, false)
	_scroll_to_selected.call_deferred()
	Analytics.log_event("levels_view", {"world": _world})


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		Router.go(WORLDS)


# --- Map ------------------------------------------------------------------------

func _level_count() -> int:
	return int(GameState.world_info(_world)["levels"])


func _build_map() -> void:
	for c in _map.get_children():
		c.queue_free()
	_centers.clear()

	var width := get_viewport().get_visible_rect().size.x - 32.0
	var count := _level_count()
	var rows := int(ceil(float(count) / PER_ROW))
	var height := rows * ROW_H + 150.0
	_map.custom_minimum_size = Vector2(width, height)
	var xs := [0.13, 0.38, 0.62, 0.87]
	for i in count:
		var r := i / PER_ROW
		var j := i % PER_ROW
		var col := (PER_ROW - 1 - j) if r % 2 == 1 else j
		var y := height - 80.0 - r * ROW_H + (-20.0 if j % 2 == 1 else 18.0)
		_centers.append(Vector2(width * xs[col], y))

	_path = LevelPath.new()
	_path.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_path.points = _centers
	_path.done = GameState.world_done_count(_world)
	_map.add_child(_path)
	_path.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var current := GameState.next_level_in(_world)
	for i in count:
		_map.add_child(_node(i + 1, current))

	_portrait = LumiPortrait.new()
	_portrait.expression = "happy"
	_portrait.custom_minimum_size = Vector2(88, 110)
	_portrait.size = Vector2(88, 110)
	_map.add_child(_portrait)
	var c := _centers[current - 1]
	_portrait.position = Vector2(c.x - 44.0, c.y - 36.0 - 110.0 + 8.0)


func _node(level: int, current: int) -> Control:
	var center := _centers[level - 1]
	var done := GameState.is_level_done(_world, level)
	var unlocked := GameState.is_level_unlocked(_world, level)
	var is_current := level == current and not (done and level == _level_count() and GameState.is_world_restored(_world))
	var d := 72.0 if is_current else (56.0 if done else 48.0)

	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.position = center - Vector2(d, d) * 0.5
	holder.size = Vector2(d, d)

	var b := Button.new()
	b.text = "%02d" % level
	b.focus_mode = Control.FOCUS_NONE
	b.size = Vector2(d, d)
	b.add_theme_font_override("font", UITheme.display_font if is_current else UITheme.title_font)
	b.add_theme_font_size_override("font_size", 26 if is_current else (20 if done else 17))
	var sb: StyleBoxFlat
	if is_current:
		sb = UIKit.box(Palette.CYAN, int(d * 0.5), Palette.CLOUD, 3, Palette.with_alpha(Palette.CYAN, 0.7), 18)
		b.add_theme_color_override("font_color", Color(0.055, 0.173, 0.227))
	elif done:
		sb = UIKit.box(Color(0.18, 0.43, 0.47), int(d * 0.5), Palette.GOLD, 3, Color(0.05, 0.17, 0.23, 0.9), 2)
		sb.shadow_offset = Vector2(0, 4)
		b.add_theme_color_override("font_color", Palette.CLOUD)
	else:
		sb = UIKit.box(Color(0.16, 0.14, 0.31, 0.92), int(d * 0.5), Palette.with_alpha(Palette.LAVENDER, 0.35), 2)
		b.add_theme_color_override("font_color", Color(0.61, 0.58, 0.79))
	UIKit.margins(sb, 0, 0)
	for s in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		b.add_theme_stylebox_override(s, sb)
	for c in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, b.get_theme_color("font_color"))
	UIKit.add_press_feedback(b, 0.9)
	b.pressed.connect(_on_node.bind(level, unlocked))
	b.tooltip_text = "Level %d%s" % [level, "" if unlocked else ", locked"]
	holder.add_child(b)

	if is_current:
		var t := b.create_tween().set_loops()
		t.tween_property(sb, "shadow_size", 30, 1.1).set_trans(Tween.TRANS_SINE)
		t.tween_property(sb, "shadow_size", 14, 1.1).set_trans(Tween.TRANS_SINE)
	if done:
		var stars := UIKit.star_row(GameState.stars_for(_world, level), 17)
		stars.position = Vector2(d * 0.5 - 27.0, d + 2.0)
		stars.size = Vector2(54, 18)
		holder.add_child(stars)
	return holder


func _on_node(level: int, unlocked: bool) -> void:
	if not unlocked:
		Sound.play("locked")
		Toast.say("Finish level %d first" % (level - 1), "lavender")
		return
	Sound.play("select")
	_select(level, true)


func _select(level: int, animate: bool) -> void:
	_selected = level
	var stars := GameState.stars_for(_world, level)
	var done := stars > 0
	_panel_tag.text = "LEVEL %02d · %s" % [level, ("BEST RESULT" if done else "NEW")]
	_panel_title.text = GameState.level_name(_world, level)
	var data := LevelData.get_level(_world, level)
	var crystals := int(data["crystals"])
	var parts: PackedStringArray = []
	parts.append("%d %s" % [crystals, "gate" if crystals == 1 else "gates"])
	parts.append("%d %s" % [int(data["mirrors"]), "mirror" if int(data["mirrors"]) == 1 else "mirrors"])
	parts.append("goal %d moves" % int(data["goal"]))
	_panel_body.text = " · ".join(parts)
	for i in _panel_stars.get_child_count():
		(_panel_stars.get_child(i) as Control).modulate = Color.WHITE if i < stars else Color(1, 1, 1, 0.22)
	_panel_stars.visible = done
	_play.text = "Replay" if done else "Play"
	if animate:
		var p := _play.get_parent().get_parent() as Control
		p.pivot_offset = p.size * 0.5
		p.scale = Vector2(0.97, 0.97)
		p.create_tween().tween_property(p, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK)


func _scroll_to_selected() -> void:
	await get_tree().process_frame
	var c := _centers[_selected - 1]
	_scroll.scroll_vertical = int(c.y - _scroll.size.y * 0.6)


func _refresh_header() -> void:
	var pct := GameState.world_progress(_world)
	_progress_bar.value = maxf(pct, 2.0)
	_progress_label.text = "%d%% · %d of %d levels" % [int(pct), GameState.world_done_count(_world), _level_count()]
	(_stars_pill.find_child("Value", true, false) as Label).text = "%d / %d" % [GameState.world_stars(_world), GameState.world_max_stars(_world)]


# --- Actions --------------------------------------------------------------------

func _on_play() -> void:
	Analytics.log_event("level_play_pressed", {"world": _world, "level": _selected})
	_portrait.lumi.say("happy")
	GameState.start_level(_world, _selected)
	Router.go(GAME)


## Debug builds only: pretend the selected level was won, to test progress.
func _simulate_win() -> void:
	var stars := randi_range(2, 3)
	var result := GameState.complete_level(_world, _selected, stars)
	for i in stars:
		get_tree().create_timer(0.15 * i).timeout.connect(Sound.play.bind("star", 1.0 + 0.12 * i))
	Toast.say("%s complete · %d stars" % [GameState.level_name(_world, _selected), stars], "gold")
	var unlocked: Array = result["unlocked_worlds"]
	if not unlocked.is_empty():
		get_tree().create_timer(0.6).timeout.connect(func() -> void:
			Sound.play("reward")
			Toast.say("%s is awake!" % GameState.world_info(int(unlocked[0]))["name"], "gold"))
	_selected = GameState.next_level_in(_world)
	_build_map()
	_refresh_header()
	_select(_selected, true)
	_portrait.cheer(1.4)
	_scroll_to_selected()


# --- Building -------------------------------------------------------------------

func _build_world() -> void:
	_stage = Stage.new()
	add_child(_stage)
	var info := GameState.world_info(_world)
	_stage.set_world_look(String(info["theme"]))
	var isl := FloatingIsland.new()
	isl.theme = info["theme"]
	isl.radius = 2.4
	isl.position = Vector3(0, -1.2, -5.0)
	isl.bob_amount = 0.12
	_stage.add_child(isl)
	_stage.add_motes(40, Vector3(5, 5, 3), Vector3(0, 0, -2))
	_stage.frame(Vector3(0, -1.5, -5.0), 7.0, 0.72, 14.0, 12.0)


func _build_ui() -> void:
	_ui = UIKit.ui_root(self)
	var safe := UIKit.safe_box(_ui, 16)
	var col := UIKit.vbox(8)
	safe.add_child(col)

	var info := GameState.world_info(_world)
	_stars_pill = UIKit.stat_pill("star", "")
	col.add_child(UIKit.header(info["name"], func() -> void: Router.go(WORLDS), _stars_pill))

	var prog := UIKit.hbox(10)
	prog.add_child(UIKit.label("WORLD %d" % _world, 11, "CapsLabel", Color(0.56, 0.89, 0.68)))
	_progress_bar = UIKit.progress_bar(0, 8)
	_progress_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progress_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	prog.add_child(_progress_bar)
	_progress_label = UIKit.label("", 13, "", Palette.AQUA)
	_progress_label.add_theme_font_override("font", UITheme.strong_font)
	prog.add_child(_progress_label)
	col.add_child(prog)

	_scroll = ScrollContainer.new()
	UIKit.scroll_friendly(_scroll)
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	col.add_child(_scroll)
	_map = Control.new()
	_map.mouse_filter = Control.MOUSE_FILTER_PASS
	_scroll.add_child(_map)

	col.add_child(_level_panel())
	_refresh_header()


func _level_panel() -> Control:
	var p := UIKit.panel("GlassPanel", 22, 14, 14)
	var sb := p.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
	sb.border_color = Palette.with_alpha(Palette.CYAN, 0.4)
	p.add_theme_stylebox_override("panel", sb)
	var outer := UIKit.vbox(6)
	p.add_child(outer)
	var row := UIKit.hbox(12)
	outer.add_child(row)

	var text := UIKit.vbox(3)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tag_row := UIKit.hbox(8)
	_panel_tag = UIKit.label("", 11, "CapsLabel", Palette.AQUA)
	tag_row.add_child(_panel_tag)
	_panel_stars = UIKit.star_row(0, 13)
	tag_row.add_child(_panel_stars)
	text.add_child(tag_row)
	_panel_title = UIKit.label("", 18, "TitleLabel")
	_panel_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	text.add_child(_panel_title)
	_panel_body = UIKit.label("", 13, "MutedLabel")
	_panel_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_child(_panel_body)
	row.add_child(text)

	_play = UIKit.button("Play", "PrimaryButton", "play", 52, "select")
	_play.custom_minimum_size.x = 112
	_play.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_play.pressed.connect(_on_play)
	row.add_child(_play)

	if OS.is_debug_build():
		var dbg := UIKit.button("Simulate a win (debug only)", "TextButton", "", 30, "")
		dbg.add_theme_font_size_override("font_size", 12)
		dbg.add_theme_color_override("font_color", Palette.TEXT_3)
		dbg.pressed.connect(_simulate_win)
		outer.add_child(dbg)
	return p
