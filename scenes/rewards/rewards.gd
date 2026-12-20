extends Node
## K · Rewards — 7-day login calendar with claimed / available / upcoming
## states and the weekly chest on day 7. Lumi cheers when you claim.

const HOME := "res://scenes/home/home.tscn"
const CHALLENGE := "res://scenes/daily/daily_challenge.tscn"
const ICON_TINT := {"coin": Color.WHITE, "crystal": Color.WHITE, "hint": Palette.GOLD, "star": Color.WHITE, "gift": Palette.GOLD}

var _ui: Control
var _portrait: LumiPortrait
var _bubble: Label
var _coins: Label
var _crystals: Label
var _cards: Array[PanelContainer] = []
var _chest: RewardChest
var _chest_card: PanelContainer
var _chest_state: Label
var _claim: Button
var _double: Button
var _last_reward := {}
var _busy := false
var _tick := 0.0


func _ready() -> void:
	Sound.music("home")
	_build_world()
	_build_ui()
	_refresh()
	Analytics.log_event("rewards_view", {"day": GameState.reward_day + 1})
	if GameState.can_claim_daily():
		UIKit.later(self, 0.6, func() -> void: _portrait.lumi.say("happy"))


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		Router.go(HOME)


func _process(delta: float) -> void:
	_tick += delta
	if _tick >= 1.0:
		_tick = 0.0
		if not GameState.can_claim_daily() and not _busy:
			_claim.text = "Next gift in " + UIKit.format_duration(GameState.seconds_until_tomorrow())


# --- State -> UI --------------------------------------------------------------------

func _claimed_count() -> int:
	if GameState.reward_day == 0 and not GameState.can_claim_daily():
		return 7  # the full week was just completed today
	return GameState.reward_day


func _refresh() -> void:
	_coins.text = UIKit.compact(GameState.coins)
	_crystals.text = UIKit.compact(GameState.crystals)
	var can := GameState.can_claim_daily()
	var claimed := _claimed_count()
	for i in _cards.size():
		_style_day(_cards[i], i, claimed, can)
	var chest_claimed := claimed >= 7
	var chest_available := can and GameState.reward_day == 6
	_chest_state.text = "Opened this week" if chest_claimed else ("Ready to open!" if chest_available else
		"Opens in %d %s" % [6 - GameState.reward_day, "day" if 6 - GameState.reward_day == 1 else "days"])
	_chest_state.add_theme_color_override("font_color", Palette.GOLD if chest_available else Palette.TEXT_2)
	var csb := _chest_card.get_theme_stylebox("panel") as StyleBoxFlat
	csb.border_color = Palette.GOLD if chest_available else Palette.with_alpha(Palette.LAVENDER, 0.5)
	csb.shadow_color = Palette.with_alpha(Palette.GOLD, 0.45) if chest_available else Color(0, 0, 0, 0.3)

	_claim.disabled = not can
	if can:
		var r := GameState.next_reward()
		_claim.text = "Open the Weekly Chest" if r["kind"] == "chest" else "Claim Reward · %s" % r["label"]
		_bubble.text = "A gift is waiting for you!"
	else:
		_claim.text = "Next gift in " + UIKit.format_duration(GameState.seconds_until_tomorrow())
		_bubble.text = "See you tomorrow, explorer!"


func _style_day(card: PanelContainer, i: int, claimed: int, can: bool) -> void:
	var is_claimed := i < claimed
	var available := can and i == GameState.reward_day
	var border := Palette.GOLD if available else Palette.GLASS_BORDER
	var sb := UIKit.margins(UIKit.glass_box(18, border), 6, 10)
	if available:
		sb.set_border_width_all(2)
		sb.shadow_color = Palette.with_alpha(Palette.GOLD, 0.45)
		sb.shadow_size = 16
	card.add_theme_stylebox_override("panel", sb)
	card.modulate.a = 0.55 if is_claimed else 1.0
	var day_label := card.find_child("Day", true, false) as Label
	day_label.add_theme_color_override("font_color", Palette.GOLD if available else Palette.TEXT_2)
	(card.find_child("Check", true, false) as Control).visible = is_claimed


# --- Claim --------------------------------------------------------------------------

func _on_claim() -> void:
	if _busy or not GameState.can_claim_daily():
		return
	_busy = true
	var day := GameState.reward_day
	if String(GameState.next_reward()["kind"]) == "chest":
		_claim.disabled = true
		_chest.open()
		await _chest.opened
		_grant(day, _chest_card)
	else:
		_grant(day, _cards[day])
	_busy = false


func _grant(day: int, from: Control) -> void:
	var r := GameState.claim_daily()
	if r.is_empty():
		return
	if day != 6:
		Sound.play("reward")
	get_tree().create_timer(0.35).timeout.connect(Sound.play.bind("coin"))
	Analytics.log_event("daily_reward_claim", {"day": day + 1, "reward": r["kind"]})
	UIKit.burst(_ui, from.get_global_rect().get_center(), 14)
	from.pivot_offset = from.size * 0.5
	var t := from.create_tween()
	t.tween_property(from, "scale", Vector2(1.12, 1.12), 0.12).set_trans(Tween.TRANS_BACK)
	t.tween_property(from, "scale", Vector2.ONE, 0.2)
	_portrait.cheer(1.8)
	Toast.say("Day %d: %s" % [day + 1, r["label"]], "gold")
	_refresh()
	# Offer to double it with an optional video (not for skins).
	_last_reward = r
	_double.visible = String(r["kind"]) != "cosmetic"
	_double.text = "Watch video · Double it (+%s)" % r["label"]
	_double.disabled = not Ads.is_rewarded_ready()


func _on_double() -> void:
	if _last_reward.is_empty() or not Ads.show_rewarded("daily_double"):
		Toast.say("No video right now. Try again in a moment.", "lavender")
		return
	_double.disabled = true
	var res: Array = await Ads.rewarded_finished
	if not is_inside_tree():
		return
	if res.size() > 1 and bool(res[1]) and GameState.grant_reward(_last_reward):
		Sound.play("coin")
		UIKit.burst(_ui, _double.get_global_rect().get_center(), 14)
		_portrait.cheer(1.2)
		Toast.say("Doubled! +%s" % _last_reward["label"], "gold")
		_last_reward = {}
		_double.visible = false
		_refresh()
	else:
		_double.disabled = false
		Toast.say("The video didn't finish, so no bonus this time.", "lavender")


# --- Building -------------------------------------------------------------------

func _build_world() -> void:
	var stage := Stage.new()
	add_child(stage)
	for spec in [
		{"theme": "crystal", "r": 0.7, "pos": Vector3(-2.4, 1.6, -6.0), "seed": 2},
		{"theme": "forest", "r": 0.6, "pos": Vector3(2.5, -2.6, -5.0), "seed": 6},
	]:
		var far := FloatingIsland.new()
		far.theme = spec["theme"]
		far.radius = spec["r"]
		far.position = spec["pos"]
		far.art_seed = spec["seed"]
		stage.add_child(far)
	stage.add_motes(40, Vector3(4, 5, 3), Vector3(0, 0, -2))
	stage.frame(Vector3(0, 0, -3), 6.0, 0.5, 12.0, 6.0)


func _build_ui() -> void:
	_ui = UIKit.ui_root(self)
	var safe := UIKit.safe_box(_ui, 16)
	var col := UIKit.vbox(12)
	safe.add_child(col)

	var wallet := UIKit.hbox(6)
	var cr := UIKit.stat_pill("crystal", "0")
	_crystals = cr.find_child("Value", true, false) as Label
	wallet.add_child(cr)
	var co := UIKit.stat_pill("coin", "0")
	_coins = co.find_child("Value", true, false) as Label
	wallet.add_child(co)
	col.add_child(UIKit.header("Rewards", func() -> void: Router.go(HOME), wallet))

	# Lumi + speech bubble.
	var lumi_row := UIKit.hbox(8)
	_portrait = LumiPortrait.new()
	_portrait.expression = "happy"
	_portrait.custom_minimum_size = Vector2(96, 116)
	lumi_row.add_child(_portrait)
	var bubble := PanelContainer.new()
	var bsb := UIKit.margins(UIKit.glass_box(20, Palette.with_alpha(Palette.AQUA, 0.35)), 14, 12)
	bsb.corner_radius_bottom_left = 6
	bubble.add_theme_stylebox_override("panel", bsb)
	bubble.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bubble.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var bcol := UIKit.vbox(4)
	_bubble = UIKit.label("", 16, "TitleLabel")
	_bubble.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bcol.add_child(_bubble)
	var sub := UIKit.label("Visit every day. Day 7 opens the Weekly Chest.", 13, "MutedLabel")
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bcol.add_child(sub)
	bubble.add_child(bcol)
	lumi_row.add_child(bubble)
	col.add_child(lumi_row)

	# Days 1–6.
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 6:
		var card := _day_card(i)
		grid.add_child(card)
		_cards.append(card)
	col.add_child(grid)

	# Day 7 — the weekly chest.
	_chest_card = PanelContainer.new()
	var csb := UIKit.margins(UIKit.glass_box(20, Palette.with_alpha(Palette.LAVENDER, 0.5)), 14, 10)
	csb.bg_color = Color(0.25, 0.2, 0.45, 0.75)
	csb.set_border_width_all(2)
	_chest_card.add_theme_stylebox_override("panel", csb)
	var crow := UIKit.hbox(14)
	_chest = RewardChest.new()
	_chest.custom_minimum_size = Vector2(88, 76)
	_chest.is_open = _claimed_count() >= 7
	crow.add_child(_chest)
	var ctext := UIKit.vbox(3)
	ctext.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ctext.alignment = BoxContainer.ALIGNMENT_CENTER
	ctext.add_child(UIKit.label("DAY 7 · WEEKLY CHEST", 11, "CapsLabel", Color(0.863, 0.827, 1.0)))
	var what := UIKit.label("500 coins, 25 light crystals and a surprise", 14)
	what.add_theme_font_override("font", UITheme.strong_font)
	what.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ctext.add_child(what)
	_chest_state = UIKit.label("", 12)
	_chest_state.add_theme_font_override("font", UITheme.strong_font)
	ctext.add_child(_chest_state)
	crow.add_child(ctext)
	_chest_card.add_child(crow)
	col.add_child(_chest_card)

	_claim = UIKit.button("Claim Reward", "PrimaryButton", "gift", 58, "")
	_claim.pressed.connect(_on_claim)
	col.add_child(_claim)
	_double = UIKit.button("Watch video · Double it", "SecondaryButton", "play", 50, "select")
	_double.add_theme_font_size_override("font_size", 15)
	_double.pressed.connect(_on_double)
	_double.visible = false
	col.add_child(_double)

	col.add_child(UIKit.spacer())
	col.add_child(_challenge_link())


func _day_card(i: int) -> PanelContainer:
	var r := GameState.DAILY_REWARDS[i]
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(0, 108)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var col := UIKit.vbox(4)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(col)
	var day := UIKit.label("DAY %d" % (i + 1), 11, "CapsLabel")
	day.name = "Day"
	day.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(day)
	var icon_name := String(r["icon"])
	var icon := UIKit.icon_rect(icon_name, 32, ICON_TINT.get(icon_name, Color.WHITE))
	col.add_child(icon)
	var l := UIKit.label(String(r["short"]), 13)
	l.add_theme_font_override("font", UITheme.strong_font)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(l)

	# Small cyan check in the corner once claimed.
	var check := PanelContainer.new()
	check.name = "Check"
	check.mouse_filter = Control.MOUSE_FILTER_IGNORE
	check.add_theme_stylebox_override("panel", UIKit.margins(UIKit.box(Palette.CYAN, 11), 4, 4))
	check.add_child(UIKit.icon_rect("check", 13, Color(0.055, 0.173, 0.227)))
	check.size_flags_horizontal = Control.SIZE_SHRINK_END
	check.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	card.add_child(check)
	return card


func _challenge_link() -> Control:
	var p := UIKit.panel("GlassPanel", 20, 14, 12)
	var row := UIKit.hbox(12)
	p.add_child(row)
	var icon_box := PanelContainer.new()
	icon_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_box.add_theme_stylebox_override("panel", UIKit.margins(UIKit.box(Palette.with_alpha(Palette.GOLD, 0.18), 12,
		Palette.with_alpha(Palette.GOLD, 0.6), 1), 9, 9))
	icon_box.add_child(UIKit.icon_rect("calendar", 22, Palette.GOLD))
	row.add_child(icon_box)
	var text := UIKit.vbox(2)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title := UIKit.label("Daily Challenge", 15)
	title.add_theme_font_override("font", UITheme.strong_font)
	text.add_child(title)
	var ch := GameState.todays_challenge()
	var status := "Done today · streak %d" % GameState.challenge_streak if GameState.challenge_done_today() \
		else "%s · new puzzle every day" % ch["name"]
	text.add_child(UIKit.label(status, 13, "MutedLabel"))
	row.add_child(text)
	row.add_child(UIKit.icon_rect("chevron_right", 20, Palette.AQUA))
	UIKit.make_tappable(p, func() -> void: Router.go(CHALLENGE), "Daily challenge")
	return p
