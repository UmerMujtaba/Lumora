extends Node
## P · Profile & achievements: Lumi in the equipped skin, an editable player
## name, rank, three headline numbers, a link to Score & Progress, and the
## achievement list with progress bars.

const HOME := "res://scenes/home/home.tscn"
const STATS := "res://scenes/stats/stats.tscn"
const SHOP := "res://scenes/shop/shop.tscn"

var _ui: Control


func _ready() -> void:
	Sound.music("home")
	var stage := Stage.new()
	add_child(stage)
	stage.add_motes(24, Vector3(4, 5, 3), Vector3(0, 0, -2))
	stage.frame(Vector3(0, 0, -3), 6.0, 0.5, 12.0, 6.0)
	_build_ui()
	Analytics.log_event("profile_view", {})


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		Router.go(HOME)


func _build_ui() -> void:
	_ui = UIKit.ui_root(self)
	var safe := UIKit.safe_box(_ui, 16)
	var outer := UIKit.vbox(12)
	safe.add_child(outer)
	outer.add_child(UIKit.header("Profile", func() -> void: Router.go(HOME)))
	var scroll := ScrollContainer.new()
	UIKit.scroll_friendly(scroll)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(scroll)
	var col := UIKit.vbox(12)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(col)

	# Lumi, name and rank.
	var who := UIKit.hbox(12)
	var p := LumiPortrait.new()
	p.expression = "happy"
	p.custom_minimum_size = Vector2(104, 128)
	who.add_child(p)
	var info := UIKit.vbox(6)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.add_child(UIKit.label("PLAYER NAME", 10, "CapsLabel", Palette.AQUA))
	var name_field := LineEdit.new()
	name_field.text = GameState.player_name
	name_field.max_length = 16
	name_field.custom_minimum_size = Vector2(0, 44)
	name_field.add_theme_font_size_override("font_size", 18)
	name_field.text_submitted.connect(func(t: String) -> void:
		GameState.set_player_name(t)
		name_field.release_focus()
		Toast.say("Nice to meet you, %s!" % GameState.player_name, "cyan"))
	name_field.focus_exited.connect(func() -> void: GameState.set_player_name(name_field.text))
	info.add_child(name_field)
	info.add_child(UIKit.label("Lv %d · %s" % [GameState.rank_index() + 1, GameState.rank_name()], 14, "TitleLabel", Palette.GOLD_LIGHT))
	var skin := UIKit.button("Change skin", "GhostButton", "shop", 36, "tap")
	skin.add_theme_font_size_override("font_size", 13)
	skin.pressed.connect(func() -> void: Router.go(SHOP))
	info.add_child(skin)
	who.add_child(info)
	col.add_child(who)

	# Headline numbers.
	var badges := GameState.achievements()
	var earned := 0
	for b in badges:
		if int(b["cur"]) >= int(b["max"]):
			earned += 1
	var tiles := UIKit.hbox(8)
	tiles.add_child(_tile(str(GameState.total_stars()), "Total stars"))
	tiles.add_child(_tile(str(GameState.levels_done_total()), "Levels done"))
	tiles.add_child(_tile("%d/%d" % [earned, badges.size()], "Badges"))
	col.add_child(tiles)

	var stats := PanelContainer.new()
	stats.add_theme_stylebox_override("panel", UIKit.margins(UIKit.glass_box(18), 14, 12))
	var srow := UIKit.hbox(10)
	srow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	srow.add_child(UIKit.icon_rect("star", 20, Palette.GOLD))
	var sl := UIKit.label("Score & progress", 15, "TitleLabel")
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	srow.add_child(sl)
	srow.add_child(UIKit.icon_rect("chevron_right", 18, Palette.TEXT_3))
	stats.add_child(srow)
	UIKit.make_tappable(stats, func() -> void: Router.go(STATS), "Score and progress")
	col.add_child(stats)

	col.add_child(UIKit.label("Achievements", 20, "TitleLabel"))
	for b in badges:
		col.add_child(_badge(b))


func _tile(value: String, caption: String) -> Control:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", UIKit.margins(UIKit.glass_box(18), 8, 10))
	var c := UIKit.vbox(2)
	var v := UIKit.label(value, 24, "DisplayLabel", Palette.GOLD_LIGHT)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(v)
	var l := UIKit.label(caption, 12, "MutedLabel")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(l)
	p.add_child(c)
	return p


func _badge(b: Dictionary) -> Control:
	var cur := int(b["cur"])
	var most := int(b["max"])
	var done := cur >= most
	var started := cur > 0
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var border := Palette.with_alpha(Palette.GOLD, 0.55) if done else Palette.with_alpha(Palette.AQUA, 0.2)
	p.add_theme_stylebox_override("panel", UIKit.margins(UIKit.glass_box(18, border), 12, 10))
	var row := UIKit.hbox(12)
	p.add_child(row)
	var hexbg := PanelContainer.new()
	hexbg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hexbg.custom_minimum_size = Vector2(44, 44)
	var bg := Palette.GOLD if done else (Color(0.231, 0.298, 0.541) if started else Palette.with_alpha(Palette.CLOUD, 0.08))
	hexbg.add_theme_stylebox_override("panel", UIKit.box(bg, 14))
	var ic := UIKit.icon_rect(String(b["icon"]), 22, Color(0.165, 0.122, 0.020) if done else (Palette.AQUA if started else Color(0.549, 0.525, 0.722)))
	var cc := CenterContainer.new()
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.add_child(ic)
	hexbg.add_child(cc)
	row.add_child(hexbg)
	var t := UIKit.vbox(4)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.add_child(UIKit.label(String(b["name"]), 15, "TitleLabel"))
	var d := UIKit.label(String(b["desc"]), 12, "MutedLabel")
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.add_child(d)
	var bar := UIKit.progress_bar(100.0 * cur / maxf(1.0, float(most)), 6, Palette.GOLD if done else Palette.CYAN)
	t.add_child(bar)
	row.add_child(t)
	var prog := UIKit.label("Earned" if done else "%d/%d" % [cur, most], 13, "TitleLabel", Palette.GOLD if done else Palette.TEXT_2)
	prog.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(prog)
	return p
