extends Node
## J · Score & progress ("Your Journey"): rank and the stars to the next one,
## six headline numbers, stars earned each day this week, and world by world.

const PROFILE := "res://scenes/profile/profile.tscn"
const WORLDS_SCENE := "res://scenes/worlds/worlds.tscn"

var _ui: Control


func _ready() -> void:
	Sound.music("home")
	var stage := Stage.new()
	add_child(stage)
	stage.add_motes(24, Vector3(4, 5, 3), Vector3(0, 0, -2))
	stage.frame(Vector3(0, 0, -3), 6.0, 0.5, 12.0, 6.0)
	_build_ui()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		Router.go(PROFILE)


func _build_ui() -> void:
	_ui = UIKit.ui_root(self)
	var safe := UIKit.safe_box(_ui, 16)
	var outer := UIKit.vbox(12)
	safe.add_child(outer)
	outer.add_child(UIKit.header("Your Journey", func() -> void: Router.go(PROFILE)))
	var scroll := ScrollContainer.new()
	UIKit.scroll_friendly(scroll)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(scroll)
	var col := UIKit.vbox(12)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(col)

	col.add_child(_rank_card())

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	var best := GameState.best_time_overall()
	var best_text := "--:--"
	var best_cap := "Best time"
	if not best.is_empty():
		var secs := int(best["seconds"])
		best_text = "%02d:%02d" % [secs / 60, secs % 60]
		best_cap = "Best time · %s %02d" % [GameState.world_info(int(best["world"]))["short"], int(best["level"])]
	var streak := GameState.play_streak()
	for kpi in [
		[str(GameState.total_stars()), "", "Total stars"],
		[str(GameState.levels_done_total()), " / %d" % GameState.levels_total(), "Levels completed"],
		[str(GameState.worlds_restored()), " / %d" % GameState.WORLDS.size(), "Worlds restored"],
		[str(GameState.crystals_woken), "", "Gates lit"],
		[best_text, "", best_cap],
		["%d %s" % [streak, "day" if streak == 1 else "days"], "", "Play streak"],
	]:
		grid.add_child(_kpi(kpi[0], kpi[1], kpi[2]))
	col.add_child(grid)

	col.add_child(_week_chart())

	col.add_child(UIKit.label("World by world", 20, "TitleLabel"))
	for w in range(1, GameState.WORLDS.size() + 1):
		col.add_child(_world_row(w))


func _rank_card() -> Control:
	var idx := GameState.rank_index()
	var stars := GameState.total_stars()
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", UIKit.margins(UIKit.glass_box(22, Palette.with_alpha(Palette.GOLD, 0.45)), 14, 14))
	var row := UIKit.hbox(14)
	p.add_child(row)
	var badge := PanelContainer.new()
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.custom_minimum_size = Vector2(64, 64)
	badge.add_theme_stylebox_override("panel", UIKit.box(Palette.GOLD, 20, Color(0, 0, 0, 0), 0, Palette.with_alpha(Palette.GOLD, 0.5), 14))
	var n := UIKit.label(str(idx + 1), 30, "DisplayLabel", Color(0.165, 0.122, 0.020))
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_child(n)
	row.add_child(badge)
	var t := UIKit.vbox(4)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.add_child(UIKit.label("RANK %d OF %d" % [idx + 1, GameState.RANKS.size()], 10, "CapsLabel", Palette.AQUA))
	t.add_child(UIKit.label(GameState.rank_name(), 20, "TitleLabel"))
	if idx + 1 < GameState.RANKS.size():
		var lo := int(GameState.RANKS[idx]["stars"])
		var hi := int(GameState.RANKS[idx + 1]["stars"])
		t.add_child(UIKit.progress_bar(100.0 * (stars - lo) / maxf(1.0, float(hi - lo)), 6, Palette.GOLD))
		t.add_child(UIKit.label("%d / %d stars to %s" % [stars, hi, GameState.RANKS[idx + 1]["name"]], 12, "MutedLabel"))
	else:
		t.add_child(UIKit.label("The highest rank. Lumi is proud!", 12, "MutedLabel"))
	row.add_child(t)
	return p


func _kpi(value: String, suffix: String, caption: String) -> Control:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", UIKit.margins(UIKit.glass_box(18), 12, 10))
	var c := UIKit.vbox(2)
	var r := UIKit.hbox(2)
	r.add_child(UIKit.label(value, 24, "DisplayLabel", Palette.GOLD_LIGHT))
	if suffix != "":
		var s := UIKit.label(suffix, 14, "MutedLabel")
		s.size_flags_vertical = Control.SIZE_SHRINK_END
		r.add_child(s)
	c.add_child(r)
	var l := UIKit.label(caption, 12, "MutedLabel")
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	c.add_child(l)
	p.add_child(c)
	return p


func _week_chart() -> Control:
	var days := GameState.week_stars()
	var total := 0
	var most := 1
	for d in days:
		total += int(d["stars"])
		most = maxi(most, int(d["stars"]))
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", UIKit.margins(UIKit.glass_box(20), 14, 12))
	var c := UIKit.vbox(10)
	p.add_child(c)
	var head := UIKit.hbox(8)
	var h := UIKit.label("Stars earned this week", 15, "TitleLabel")
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(h)
	head.add_child(UIKit.label("%d stars" % total, 13, "", Palette.GOLD_LIGHT))
	c.add_child(head)
	var bars := UIKit.hbox(8)
	bars.custom_minimum_size = Vector2(0, 120)
	for i in days.size():
		var d: Dictionary = days[i]
		var v := int(d["stars"])
		var today := i == days.size() - 1
		var bc := UIKit.vbox(4)
		bc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bc.alignment = BoxContainer.ALIGNMENT_END
		var vl := UIKit.label(str(v), 11, "", Palette.TEXT_2)
		vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bc.add_child(vl)
		var bar := Panel.new()
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.custom_minimum_size = Vector2(0, maxf(4.0, 80.0 * v / most))
		var col := Palette.GOLD if today else (Palette.CYAN if v > 0 else Palette.with_alpha(Palette.CLOUD, 0.14))
		bar.add_theme_stylebox_override("panel", UIKit.box(col, 6, Color(0, 0, 0, 0), 0,
			Palette.with_alpha(Palette.GOLD, 0.5) if today else Color(0, 0, 0, 0), 10 if today else 0))
		bc.add_child(bar)
		var dl := UIKit.label(String(d["day"]), 11, "", Palette.GOLD if today else Palette.TEXT_3)
		dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bc.add_child(dl)
		bars.add_child(bc)
	c.add_child(bars)
	return p


func _world_row(w: int) -> Control:
	var info := GameState.world_info(w)
	var locked := not GameState.is_world_unlocked(w)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UIKit.margins(UIKit.glass_box(18), 12, 10))
	p.modulate.a = 0.6 if locked else 1.0
	var row := UIKit.hbox(12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(row)
	row.add_child(UIKit.icon_rect("lock" if locked else "worlds", 26, Palette.LAVENDER if locked else Palette.AQUA))
	var t := UIKit.vbox(4)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.add_child(UIKit.label(String(info["name"]), 15, "TitleLabel"))
	t.add_child(UIKit.progress_bar(GameState.world_progress(w), 6))
	row.add_child(t)
	var right := UIKit.label("%d%% · %d/%d stars" % [int(GameState.world_progress(w)), GameState.world_stars(w),
		GameState.world_max_stars(w)], 12, "", Palette.TEXT_2)
	right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(right)
	UIKit.make_tappable(p, func() -> void:
		GameState.selected_world = w
		Router.go(WORLDS_SCENE), String(info["name"]))
	return p
