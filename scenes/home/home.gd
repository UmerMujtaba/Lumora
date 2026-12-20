extends Node
## C · Home. Lumi's island is the hero and PLAY the one big action; the rest
## is kept small so the screen breathes. Layout, top to bottom: wallet bar,
## logo, island (daily gift and Remove Ads chips in its corners), the Daily
## Challenge card, PLAY, and a four-button nav (Worlds, Rewards, Shop,
## Settings). The avatar opens the Profile.

const WORLDS := "res://scenes/worlds/worlds.tscn"
const LEVELS := "res://scenes/levels/levels.tscn"
const REWARDS := "res://scenes/rewards/rewards.tscn"
const CHALLENGE := "res://scenes/daily/daily_challenge.tscn"
const GAME := "res://scenes/game/game.tscn"
const SHOP := "res://scenes/shop/shop.tscn"
const SETTINGS := "res://scenes/settings/settings.tscn"
const PROFILE := "res://scenes/profile/profile.tscn"

var _stage: Stage
var _lumi: Lumi
var _hero: Control
var _coins: Label
var _crystals: Label
var _name: Label
var _daily_panel: PanelContainer
var _daily_day: Label
var _daily_state: Label
var _daily_badge: Control
var _rewards_dot: Control
var _continue_title: Label
var _modal_open := false
var _challenge_name: Label
var _challenge_state: Label
var _lights_value: Label
var _lights_bar: LightBeamBar
var _lights_next: Label
var _no_ads_chip: Control
static var _greeted := false


func _ready() -> void:
	Sound.music("home")
	_build_world()
	_build_ui()
	_refresh()
	GameState.changed.connect(_refresh)
	_hero.resized.connect(_align_camera)
	_align_camera.call_deferred()
	Analytics.log_event("home_view")
	if not _greeted:
		_greeted = true
		UIKit.later(self, 0.7, func() -> void: _lumi.say("happy"))


func _notification(what: int) -> void:
	# Android back on Home asks before closing the game.
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and not _modal_open:
		_modal_open = true
		UIKit.confirm(get_node("CanvasLayer/UI") as Control, "Close Glowmend?",
			"Your adventure is saved. Lumi will be waiting.", "Keep Playing", "Close Game",
			func() -> void: get_tree().quit(),
			func() -> void: _modal_open = false)


# --- State -> UI ------------------------------------------------------------------

## "Remove Ads" chip in the hero's top-left corner (the daily gift sits
## top-right). Opens the Shop at the Remove Ads plan; hidden once bought.
func _add_no_ads_chip(hero: Control) -> void:
	var p := UIKit.panel("GlassPanel", 14, 8, 6)
	var col := UIKit.vbox(1)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.custom_minimum_size = Vector2(52, 0)
	col.add_child(UIKit.icon_rect("no_ads", 22, Palette.GOLD_LIGHT))
	for line in ["Remove", "Ads"]:
		var l := UIKit.label(line, 10)
		l.add_theme_font_override("font", UITheme.strong_font)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(l)
	p.add_child(col)
	UIKit.make_tappable(p, _open_shop.bind("no_ads", "home_remove_ads"), "Remove ads")
	hero.add_child(p)
	p.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT, Control.PRESET_MODE_MINSIZE)
	p.offset_top += 6.0
	p.offset_bottom += 6.0
	_no_ads_chip = p


func _refresh() -> void:
	_no_ads_chip.visible = not GameState.no_ads
	var done := GameState.challenge_done_today()
	_challenge_name.text = String(GameState.todays_challenge()["name"])
	var found := GameState.levels_done_total()
	var total := maxi(GameState.levels_total(), 1)
	_lights_value.text = "%d / %d" % [found, total]
	_update_beam(found, total)
	_challenge_state.text = "Done" if done else "New"
	_challenge_state.add_theme_color_override("font_color", Palette.AQUA if done else Palette.GOLD_LIGHT)
	_coins.text = UIKit.compact(GameState.coins)
	_crystals.text = UIKit.compact(GameState.crystals)
	_name.text = GameState.player_name

	if _continue_title:
		_continue_title.text = "World %d · Level %d · %s" % [GameState.current_world, GameState.current_level,
			GameState.level_name(GameState.current_world, GameState.current_level)]

	var day := GameState.reward_day + 1
	var can := GameState.can_claim_daily()
	_daily_day.text = "Day %d" % day
	_daily_state.text = "Claim!" if can else "Tomorrow"
	_daily_state.add_theme_color_override("font_color", Palette.GOLD if can else Palette.TEXT_3)
	_daily_badge.visible = can
	_rewards_dot.visible = can
	_daily_panel.theme_type_variation = "GoldGlassPanel" if can else "GlassPanel"


static func _fmt(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out


# --- Actions --------------------------------------------------------------------

func _on_play() -> void:
	Analytics.log_event("play_pressed", {"world": GameState.current_world, "level": GameState.current_level})
	_lumi.say("cheer")
	GameState.start_level(GameState.current_world, GameState.current_level)
	Router.go(GAME)


func _open_levels() -> void:
	GameState.selected_world = GameState.current_world
	Router.go(LEVELS)


func _on_daily() -> void:
	Router.go(REWARDS)


## Opens the Shop on a given section ("coins" tab, or the Remove Ads card).
func _open_shop(focus: String, target: String) -> void:
	GameState.shop_focus = focus
	_go(SHOP, target)


func _go(scene: String, target: String) -> void:
	Analytics.log_event("nav_pressed", {"target": target})
	Router.go(scene)


# --- Small animations ---------------------------------------------------------

func _wait(seconds: float) -> void:
	var timer := Timer.new()
	timer.one_shot = true
	timer.wait_time = seconds
	add_child(timer)
	timer.start()
	await timer.timeout
	timer.queue_free()


func _align_camera() -> void:
	var r := _hero.get_global_rect()
	_stage.set_screen_y(_stage.ratio_for_ui_y(r.position.y + r.size.y * 0.52))


# --- Building -------------------------------------------------------------------

func _build_world() -> void:
	_stage = Stage.new()
	add_child(_stage)
	var island := FloatingIsland.new()
	island.theme = "forest"
	island.radius = 1.3
	_stage.add_child(island)
	_lumi = Lumi.new()
	_lumi.expression = "happy"
	_lumi.position = Vector3(0, FloatingIsland.TOP_Y, 0.3)
	island.add_child(_lumi)

	for spec in [
		{"theme": "crystal", "r": 0.55, "pos": Vector3(-2.2, 1.7, -4.5), "seed": 3},
		{"theme": "ruins", "r": 0.5, "pos": Vector3(2.4, 2.4, -6.0), "seed": 5},
		{"theme": "sky", "r": 0.45, "pos": Vector3(2.0, -1.4, -4.0), "seed": 9},
	]:
		var far := FloatingIsland.new()
		far.theme = spec["theme"]
		far.radius = spec["r"]
		far.position = spec["pos"]
		far.art_seed = spec["seed"]
		_stage.add_child(far)

	var orb := LightOrb.new()
	orb.position = Vector3(-1.25, 1.2, 0.5)
	_stage.add_child(orb)
	_stage.add_motes(36, Vector3(4, 3, 2.5), Vector3(0, 0.6, -0.5))
	_stage.frame(Vector3(0, -0.15, 0), 4.6, 0.38, 12.0, 10.0)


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

	col.add_child(_top_bar())
	# The logo sits a little lower, clear of the wallet bar.
	col.add_child(UIKit.spacer(44, false))
	var logo := GlowmendLogo.new()
	logo.font_size = 30
	col.add_child(logo)

	# The island fills whatever height is left, so small phones lose sky,
	# not buttons, and tall phones get breathing room.
	_hero = UIKit.spacer(190)
	_hero.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_hero)
	_add_daily_chip(_hero)
	_add_no_ads_chip(_hero)

	# The "World · Level ›" line is switched off for now; the Daily
	# Challenge card takes its place.
	# col.add_child(_level_line())
	col.add_child(_challenge_card())
	col.add_child(UIKit.spacer(8, false))
	col.add_child(_lights_card())
	col.add_child(UIKit.spacer(12, false))
	col.add_child(_play_button())
	col.add_child(UIKit.spacer(16, false))
	col.add_child(_nav())


func _top_bar() -> Control:
	var bar := UIKit.hbox(8)
	bar.custom_minimum_size = Vector2(0, 42)

	var avatar := Button.new()
	avatar.theme_type_variation = "IconButton"
	avatar.custom_minimum_size = Vector2(40, 40)
	avatar.focus_mode = Control.FOCUS_NONE
	avatar.tooltip_text = "Player profile"
	var ring := UIKit.box(Palette.VIOLET, 20, Palette.CYAN, 2)
	UIKit.margins(ring, 2, 2)
	avatar.add_theme_stylebox_override("normal", ring)
	avatar.add_theme_stylebox_override("hover", ring)
	avatar.add_theme_stylebox_override("pressed", ring)
	avatar.add_theme_constant_override("icon_max_width", 0)
	avatar.icon = UIKit.icon("lumi_face")
	avatar.expand_icon = true
	avatar.add_theme_color_override("icon_normal_color", Color.WHITE)
	avatar.add_theme_color_override("icon_pressed_color", Color.WHITE)
	avatar.add_theme_color_override("icon_hover_color", Color.WHITE)
	avatar.pressed.connect(_go.bind(PROFILE, "profile"))
	UIKit.add_press_feedback(avatar, 0.9)
	bar.add_child(avatar)

	# Name and rank take whatever room is left and trim with "…" on small
	# screens, so the wallet pills always fit.
	var who := UIKit.vbox(0)
	who.alignment = BoxContainer.ALIGNMENT_CENTER
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.custom_minimum_size = Vector2(40, 0)
	_name = UIKit.label("Explorer", 13)
	_name.add_theme_font_override("font", UITheme.strong_font)
	_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	who.add_child(_name)
	var lvl := UIKit.label("Lv %d · %s" % [GameState.rank_index() + 1, GameState.rank_name()], 11, "", Palette.LAVENDER)
	lvl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	who.add_child(lvl)
	bar.add_child(who)

	var crystals := UIKit.currency_pill("crystal", "0", Palette.CYAN)
	_crystals = crystals["label"]
	(crystals["plus"] as Button).pressed.connect(_open_shop.bind("coins", "shop_crystals"))
	bar.add_child(crystals["root"])
	var coins := UIKit.currency_pill("coin", "0", Palette.GOLD)
	_coins = coins["label"]
	(coins["plus"] as Button).pressed.connect(_open_shop.bind("coins", "shop_coins"))
	bar.add_child(coins["root"])
	for pill in [crystals["root"], coins["root"]]:
		(pill as Control).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return bar


func _add_daily_chip(hero: Control) -> void:
	_daily_panel = UIKit.panel("GoldGlassPanel", 14, 8, 6)
	var col := UIKit.vbox(1)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.custom_minimum_size = Vector2(52, 0)
	var gift := UIKit.icon_rect("gift", 22, Palette.GOLD)
	col.add_child(gift)
	_daily_day = UIKit.label("Day 1", 10)
	_daily_day.add_theme_font_override("font", UITheme.strong_font)
	_daily_day.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_daily_day)
	_daily_state = UIKit.label("Claim!", 10, "", Palette.GOLD)
	_daily_state.add_theme_font_override("font", UITheme.strong_font)
	_daily_state.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_daily_state)
	_daily_panel.add_child(col)
	UIKit.make_tappable(_daily_panel, _on_daily, "Daily reward")
	hero.add_child(_daily_panel)
	# Pinned to the hero's top-right corner; grows leftwards if the text gets longer.
	_daily_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE)
	_daily_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_daily_panel.offset_top += 6.0
	_daily_panel.offset_bottom += 6.0

	# "1" claim badge on the chip's corner.
	var badge := PanelContainer.new()
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bsb := UIKit.box(Palette.GOLD, 9, Color(0, 0, 0, 0), 0, Palette.with_alpha(Palette.GOLD, 0.8), 8)
	UIKit.margins(bsb, 6, 1)
	badge.add_theme_stylebox_override("panel", bsb)
	var one := UIKit.label("1", 11, "", Palette.ON_GOLD)
	one.add_theme_font_override("font", UITheme.strong_font)
	badge.add_child(one)
	hero.add_child(badge)
	_daily_badge = badge
	_daily_panel.item_rect_changed.connect(func() -> void:
		badge.position = _daily_panel.position + Vector2(_daily_panel.size.x - 14.0, -8.0))


## The Daily Challenge card above PLAY: today's puzzle name and whether it's
## done. Tapping it opens the challenge screen.
func _challenge_card() -> Control:
	var p := UIKit.panel("GoldGlassPanel", 16, 12, 8)
	var row := UIKit.hbox(10)
	p.add_child(row)
	var ibox := PanelContainer.new()
	ibox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ibox.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ibox.add_theme_stylebox_override("panel", UIKit.margins(UIKit.box(Palette.with_alpha(Palette.GOLD, 0.22), 10,
		Palette.with_alpha(Palette.GOLD, 0.6), 1), 7, 7))
	ibox.add_child(UIKit.icon_rect("calendar", 18, Palette.GOLD))
	row.add_child(ibox)
	var text := UIKit.vbox(0)
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_child(UIKit.label("DAILY CHALLENGE", 10, "CapsLabel", Palette.GOLD))
	_challenge_name = UIKit.label("", 14)
	_challenge_name.add_theme_font_override("font", UITheme.strong_font)
	_challenge_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	text.add_child(_challenge_name)
	row.add_child(text)
	_challenge_state = UIKit.label("", 12)
	_challenge_state.add_theme_font_override("font", UITheme.strong_font)
	_challenge_state.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_challenge_state)
	var chevron := UIKit.icon_rect("chevron_right", 16, Palette.GOLD_LIGHT)
	chevron.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(chevron)
	UIKit.make_tappable(p, _go.bind(CHALLENGE, "challenge"), "Daily challenge")
	return p


## How much light Lumi has brought back: every finished level relights one
## island, out of all levels in the game. Drawn as a beam of light with one
## marker per world (LightBeamBar) and the next world to reach underneath.
func _lights_card() -> Control:
	var p := UIKit.panel("GlassPanel", 16, 14, 8)
	var col := UIKit.vbox(4)
	p.add_child(col)
	var top := UIKit.hbox(8)
	top.add_child(UIKit.icon_rect("hint", 16, Palette.GOLD))
	var title := UIKit.label("LIGHTS DISCOVERED", 10, "CapsLabel", Palette.GOLD_LIGHT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	_lights_value = UIKit.label("", 13)
	_lights_value.add_theme_font_override("font", UITheme.strong_font)
	top.add_child(_lights_value)
	col.add_child(top)
	_lights_bar = LightBeamBar.new()
	_lights_bar.custom_minimum_size = Vector2(0, 22)
	col.add_child(_lights_bar)
	_lights_next = UIKit.label("", 11, "", Palette.TEXT_2)
	_lights_next.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(_lights_next)
	UIKit.make_tappable(p, _go.bind(WORLDS, "lights_progress"), "Lights discovered")
	return p


func _update_beam(found: int, total: int) -> void:
	var marks: Array[Dictionary] = []
	var cum := 0
	var next_name := ""
	var left := 0
	for w in range(1, GameState.WORLDS.size() + 1):
		var info := GameState.world_info(w)
		cum += int(info["levels"])
		var done := GameState.world_done_count(w) >= int(info["levels"])
		var look := LightBoard.world_look(String(info["theme"]))
		marks.append({"f": float(cum) / total, "color": (look["top"] as Array)[0], "done": done})
		if not done and next_name == "":
			next_name = String(info["name"])
			left = int(info["levels"]) - GameState.world_done_count(w)
	_lights_bar.markers = marks
	_lights_bar.show_value(float(found) / total)
	if next_name == "":
		_lights_next.text = "Every island is lit"
	else:
		_lights_next.text = "Next: %s · %d %s left" % [next_name, left, "light" if left == 1 else "lights"]


## One slim line above PLAY: where PLAY will take you. Tapping it opens the
## level map instead.
func _level_line() -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UIKit.margins(UIKit.glass_box(14), 12, 6))
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var row := UIKit.hbox(6)
	p.add_child(row)
	_continue_title = UIKit.label("", 13, "", Color(0.863, 0.847, 0.961))
	_continue_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_continue_title.custom_minimum_size = Vector2(0, 0)
	row.add_child(_continue_title)
	var chevron := UIKit.icon_rect("chevron_right", 14, Palette.AQUA)
	chevron.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(chevron)
	UIKit.make_tappable(p, _open_levels, "Level map")
	return p


func _play_button() -> Control:
	var play := UIKit.button("PLAY", "PrimaryButton", "play", 54, "select")
	play.add_theme_font_override("font", UITheme.display_font)
	play.add_theme_font_size_override("font_size", 22)
	play.add_theme_constant_override("icon_max_width", 18)
	play.add_theme_constant_override("h_separation", 10)
	# Same width, height and corners as the Daily Challenge card above it.
	play.size_flags_horizontal = Control.SIZE_FILL
	play.pressed.connect(_on_play)
	# Slow "breathing" glow so PLAY is always the most alive thing on screen.
	var glow_box := (UITheme.theme.get_stylebox("normal", "PrimaryButton") as StyleBoxFlat).duplicate() as StyleBoxFlat
	glow_box.set_corner_radius_all(16)
	play.add_theme_stylebox_override("normal", glow_box)
	play.add_theme_stylebox_override("hover", glow_box)
	var pressed_box := (UITheme.theme.get_stylebox("pressed", "PrimaryButton") as StyleBoxFlat).duplicate() as StyleBoxFlat
	pressed_box.set_corner_radius_all(16)
	play.add_theme_stylebox_override("pressed", pressed_box)
	play.add_theme_stylebox_override("hover_pressed", pressed_box)
	var t := play.create_tween().set_loops()
	t.tween_property(glow_box, "shadow_size", 16, 1.4).set_trans(Tween.TRANS_SINE)
	t.tween_property(glow_box, "shadow_size", 6, 1.4).set_trans(Tween.TRANS_SINE)
	return play


func _nav() -> Control:
	var row := UIKit.hbox(8)
	var items := [
		["Worlds", "worlds", Palette.CYAN, WORLDS],
		["Rewards", "gift", Palette.GOLD, "Rewards"],
		["Shop", "shop", Palette.LAVENDER, SHOP],
		["Settings", "settings", Color(0.863, 0.847, 0.961), SETTINGS],
	]
	for it in items:
		var b := UIKit.button(it[0], "NavButton", it[1], 58)
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.x = 0
		b.add_theme_font_size_override("font_size", 11)
		b.add_theme_constant_override("icon_max_width", 20)
		b.clip_text = true
		var tint: Color = it[2]
		for c in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color"]:
			b.add_theme_color_override(c, tint)
		if it[0] == "Worlds":
			b.pressed.connect(func() -> void: Router.go(WORLDS))
		elif it[0] == "Rewards":
			b.pressed.connect(_on_daily)
			var dot := Panel.new()
			dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			dot.add_theme_stylebox_override("panel", UIKit.box(Palette.GOLD, 5, Color(0, 0, 0, 0), 0, Palette.with_alpha(Palette.GOLD, 0.8), 6))
			dot.size = Vector2(10, 10)
			b.add_child(dot)
			b.resized.connect(func() -> void: dot.position = Vector2(b.size.x - 16.0, 6.0))
			_rewards_dot = dot
		else:
			b.pressed.connect(_go.bind(it[3], String(it[0]).to_lower()))
		row.add_child(b)
	return row
