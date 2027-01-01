extends Node
## M · Shop. Tabs: Skins (Lumi's colours), Light (beam colours), Coins (free
## video coins and real-money packs), plus the Remove Ads card. Coin and
## crystal prices use the in-game wallet; real-money prices come from Google
## Play (shown in PKR) and always ask before buying.

const HOME := "res://scenes/home/home.tscn"
const TABS := [["skins", "Skins"], ["light", "Light"], ["coins", "Coins"]]
const PACKS := ["glowmend_starter", "glowmend_coins_1000", "glowmend_coins_5500", "glowmend_coins_12000", "glowmend_crystals_100"]

var _ui: Control
var _tab := "skins"
var _tab_buttons: Dictionary = {}
var _grid: GridContainer
var _list: VBoxContainer
var _coins: Label
var _crystals: Label
var _no_ads_card: PanelContainer
var _scroll: ScrollContainer
var _no_ads_btn: Button
var _dialog: Control


func _ready() -> void:
	Sound.music("home")
	_build_world()
	_build_ui()
	var focus := GameState.shop_focus
	GameState.shop_focus = ""
	_show_tab("coins" if focus != "" else _tab)
	if focus == "no_ads":
		_focus_no_ads.call_deferred()
	GameState.changed.connect(_refresh_wallet)
	Billing.products_updated.connect(_on_products_updated)
	Billing.purchase_finished.connect(_on_purchase_finished)
	# Ask Google Play again, so products made live after launch appear.
	Billing.refresh_products()
	Analytics.log_event("shop_view", {})


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _dialog:
			_dialog.queue_free()
			_dialog = null
		else:
			Router.go(HOME)


func _on_products_updated() -> void:
	_show_tab(_tab)


# --- Tabs -------------------------------------------------------------------------------

## Opened from the home screen's Remove Ads chip: scroll to the plan and
## give it a little bounce so it's obvious.
func _focus_no_ads() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(_no_ads_card):
		return
	_scroll.ensure_control_visible(_no_ads_card)
	_no_ads_card.pivot_offset = _no_ads_card.size * 0.5
	var t := create_tween()
	t.tween_property(_no_ads_card, "scale", Vector2.ONE * 1.04, 0.18).set_trans(Tween.TRANS_SINE)
	t.tween_property(_no_ads_card, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_SINE)
	t.tween_property(_no_ads_card, "scale", Vector2.ONE * 1.04, 0.18).set_trans(Tween.TRANS_SINE)
	t.tween_property(_no_ads_card, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_SINE)


func _show_tab(tab: String) -> void:
	_tab = tab
	for key in _tab_buttons:
		_style_tab(_tab_buttons[key], key == tab)
	for c in _grid.get_children():
		c.queue_free()
	for c in _list.get_children():
		c.queue_free()
	_grid.visible = tab != "coins"
	_list.visible = tab == "coins"
	match tab:
		"skins":
			for it in GameState.SKINS:
				_grid.add_child(_item_card(it, true))
		"light":
			for it in GameState.BEAMS:
				_grid.add_child(_item_card(it, false))
		"coins":
			_list.add_child(_video_coins_row())
			for id in PACKS:
				_list.add_child(_pack_row(id))
	_refresh_wallet()


func _style_tab(b: Button, on: bool) -> void:
	var sb := UIKit.box(Palette.CYAN if on else Palette.with_alpha(Palette.CLOUD, 0.06), 16,
		Color(0, 0, 0, 0) if on else Palette.GLASS_BORDER, 0 if on else 1)
	UIKit.margins(sb, 12, 6)
	for s in ["normal", "hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(s, sb)
	var fg := Color(0.055, 0.173, 0.227) if on else Palette.TEXT_2
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, fg)


func _refresh_wallet() -> void:
	if not is_inside_tree():
		return
	_coins.text = UIKit.compact(GameState.coins)
	_crystals.text = UIKit.compact(GameState.crystals)
	_no_ads_card.visible = not GameState.no_ads
	_no_ads_btn.text = Billing.price("glowmend_no_ads")


# --- Cards ------------------------------------------------------------------------------

## A skin or light colour: preview, name and a price / equip button.
func _item_card(it: Dictionary, is_skin: bool) -> Control:
	var id := String(it["id"])
	var card := PanelContainer.new()
	var equipped := GameState.is_equipped(id)
	var sb := UIKit.margins(UIKit.glass_box(20, Palette.with_alpha(Palette.GOLD, 0.6) if equipped else Palette.GLASS_BORDER), 10, 10)
	card.add_theme_stylebox_override("panel", sb)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var col := UIKit.vbox(8)
	card.add_child(col)
	var art := Control.new()
	art.custom_minimum_size = Vector2(0, 112)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(art)
	if is_skin:
		var p := LumiPortrait.new()
		p.skin_id = id
		p.live = false   # seven previews: draw each once instead of every frame
		p.expression = "happy"
		art.add_child(p)
		UIKit.full_rect(p)
	else:
		art.add_child(_beam_swatch(it))
	if it.has("tag"):
		var tag := UIKit.label(String(it["tag"]), 10, "CapsLabel", Color(0.165, 0.122, 0.020))
		var tp := PanelContainer.new()
		tp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tp.add_theme_stylebox_override("panel", UIKit.margins(UIKit.box(Palette.GOLD, 8), 6, 2))
		tp.add_child(tag)
		art.add_child(tp)
		tp.position = Vector2(2, 2)
	var title := UIKit.label(String(it["name"]), 14, "TitleLabel")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(title)
	col.add_child(_price_button(it))
	return card


func _price_button(it: Dictionary) -> Button:
	var id := String(it["id"])
	var b: Button
	if GameState.is_equipped(id):
		b = UIKit.button("Equipped", "GhostButton", "check", 40, "")
		b.disabled = true
	elif GameState.owns(id):
		b = UIKit.button("Equip", "SecondaryButton", "", 40, "select")
		b.pressed.connect(func() -> void:
			GameState.equip(id)
			Toast.say("%s equipped" % it["name"], "cyan")
			_show_tab(_tab))
	elif String(it["cur"]) == "free":
		b = UIKit.button(String(it.get("how", "Earn it")), "GhostButton", "", 40, "")
		b.disabled = true
		b.add_theme_font_size_override("font_size", 11)
		return b
	else:
		var is_coin := String(it["cur"]) == "coin"
		var price := int(it["price"])
		b = UIKit.button(_thousands(price), "PrimaryButton", "coin" if is_coin else "crystal", 40, "tap")
		b.add_theme_color_override("icon_normal_color", Color.WHITE)
		b.add_theme_color_override("icon_pressed_color", Color.WHITE)
		b.add_theme_color_override("icon_disabled_color", Color(1, 1, 1, 0.5))
		var have := GameState.coins if is_coin else GameState.crystals
		if have < price:
			b.theme_type_variation = "SecondaryButton"
		b.pressed.connect(_ask_buy_item.bind(it))
	b.add_theme_font_size_override("font_size", 14)
	return b


func _beam_swatch(it: Dictionary) -> Control:
	var box := CenterContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(box)
	var glow := Panel.new()
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glow.custom_minimum_size = Vector2(120, 26)
	var col: Color = it["glow"]
	glow.add_theme_stylebox_override("panel", UIKit.box(Palette.with_alpha(col, 0.35), 13, Color(0, 0, 0, 0), 0,
		Palette.with_alpha(col, 0.8), 18))
	var core := Panel.new()
	core.mouse_filter = Control.MOUSE_FILTER_IGNORE
	core.add_theme_stylebox_override("panel", UIKit.box(it["core"], 3))
	core.anchor_left = 0.05
	core.anchor_right = 0.95
	core.anchor_top = 0.5
	core.anchor_bottom = 0.5
	core.offset_top = -3
	core.offset_bottom = 3
	glow.add_child(core)
	box.add_child(glow)
	return box


func _video_coins_row() -> Control:
	var left := GameState.video_coins_left()
	var row := _row_card("coin", "%d free coins" % GameState.VIDEO_COINS, "Watch a short video · %d left today" % left, "FREE")
	var b := UIKit.button("Watch", "PrimaryButton", "play", 44, "select")
	b.custom_minimum_size = Vector2(96, 44)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.disabled = left <= 0 or not Ads.is_rewarded_ready()
	b.pressed.connect(func() -> void:
		if not Ads.show_rewarded("shop_coins"):
			Toast.say("No video right now. Try again in a moment.", "lavender")
			return
		b.disabled = true
		var res: Array = await Ads.rewarded_finished
		if not is_inside_tree():
			return
		if res.size() > 1 and bool(res[1]):
			GameState.claim_video_coins()
			Sound.play("coin")
			Toast.say("+%d coins!" % GameState.VIDEO_COINS, "gold")
		_show_tab("coins"))
	row.get_meta("row").add_child(b)
	return row


func _pack_row(id: String) -> Control:
	var info: Dictionary = Billing.PRODUCTS[id]
	var icon_name := "crystal" if info.has("crystals") and not info.has("coins") else "coin"
	if id == "glowmend_starter":
		icon_name = "gift"
	var sub := String(info.get("desc", "Paid with Google Play"))
	var row := _row_card(icon_name, String(info["name"]), sub, String(info.get("tag", "")))
	var b := UIKit.button(Billing.price(id), "PrimaryButton", "", 44, "tap")
	b.custom_minimum_size = Vector2(96, 44)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.disabled = not Billing.is_available() or (id == "glowmend_starter" and GameState.no_ads)
	if id == "glowmend_starter" and GameState.no_ads:
		b.text = "Owned"
	b.pressed.connect(_ask_buy_real.bind(id))
	row.get_meta("row").add_child(b)
	return row


func _row_card(icon_name: String, title: String, sub: String, tag: String) -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UIKit.margins(UIKit.glass_box(20), 12, 10))
	var row := UIKit.hbox(12)
	card.add_child(row)
	var ic := UIKit.icon_rect(icon_name, 34, Color.WHITE if icon_name != "gift" else Palette.GOLD)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(ic)
	# The text column takes whatever width is left and never pushes the row
	# wider than the screen: the tag sits on its own line above the title, the
	# title shortens with "…" and the description wraps.
	var tcol := UIKit.vbox(2)
	tcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tcol.custom_minimum_size.x = 0
	tcol.alignment = BoxContainer.ALIGNMENT_CENTER
	if tag != "":
		var tp := PanelContainer.new()
		tp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tp.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		tp.add_theme_stylebox_override("panel", UIKit.margins(UIKit.box(Palette.GOLD, 8), 6, 1))
		tp.add_child(UIKit.label(tag, 9, "CapsLabel", Color(0.165, 0.122, 0.020)))
		tcol.add_child(tp)
	var tl := UIKit.label(title, 15, "TitleLabel")
	tl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	tcol.add_child(tl)
	var s := UIKit.label(sub, 12, "MutedLabel")
	s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	s.custom_minimum_size.x = 60
	tcol.add_child(s)
	row.add_child(tcol)
	card.set_meta("row", row)
	return card


# --- Buying -------------------------------------------------------------------------------

func _ask_buy_item(it: Dictionary) -> void:
	var is_coin := String(it["cur"]) == "coin"
	var price := int(it["price"])
	var have := GameState.coins if is_coin else GameState.crystals
	var unit := "coins" if is_coin else "crystals"
	if have < price:
		Toast.say("You need %s more %s" % [_thousands(price - have), unit], "lavender")
		Sound.play("locked")
		if is_coin:
			_show_tab("coins")
		return
	_dialog = UIKit.confirm(_ui, "Get %s?" % it["name"],
		"%s %s will be spent. You have %s." % [_thousands(price), unit, _thousands(have)],
		"Buy for %s %s" % [_thousands(price), unit], "Not now",
		func() -> void: _dialog = null,
		func() -> void:
			_dialog = null
			if GameState.buy_item(String(it["id"])):
				Sound.play("reward")
				Toast.say("%s is yours!" % it["name"], "gold")
				Analytics.log_event("shop_buy", {"item": it["id"], "currency": it["cur"], "price": price})
				_show_tab(_tab))


func _ask_buy_real(id: String) -> void:
	var info: Dictionary = Billing.PRODUCTS[id]
	_dialog = UIKit.confirm(_ui, "Buy %s?" % info["name"],
		"%s, paid with Google Play (Google Pay, card or mobile balance). You'll confirm it on the next screen." % Billing.price(id),
		"Continue to Google Play", "Cancel",
		func() -> void: _dialog = null,
		func() -> void:
			_dialog = null
			Billing.buy(id))


func _on_purchase_finished(_product_id: String, ok: bool, message: String) -> void:
	if not is_inside_tree():
		return
	Toast.say(message, "gold" if ok else "lavender")
	if ok:
		Sound.play("reward")
	_show_tab(_tab)


# --- Building -------------------------------------------------------------------------------

func _build_world() -> void:
	var stage := Stage.new()
	add_child(stage)
	stage.add_motes(30, Vector3(4, 5, 3), Vector3(0, 0, -2))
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
	col.add_child(UIKit.header("Shop", func() -> void: Router.go(HOME), wallet))

	var tabs := UIKit.hbox(8)
	for t in TABS:
		var b := UIKit.button(t[1], "TextButton", "", 36, "tap")
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 15)
		b.pressed.connect(_show_tab.bind(String(t[0])))
		_tab_buttons[t[0]] = b
		tabs.add_child(b)
	col.add_child(tabs)

	var scroll := ScrollContainer.new()
	UIKit.scroll_friendly(scroll)
	_scroll = scroll
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(scroll)
	var inner := UIKit.vbox(12)
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(inner)
	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	inner.add_child(_grid)
	_list = UIKit.vbox(10)
	inner.add_child(_list)

	# Remove Ads.
	_no_ads_card = _row_card("shop", "Remove Ads", "No ads between levels, forever. Bonus videos stay optional.", "")
	var sb := UIKit.margins(UIKit.glass_box(20, Palette.with_alpha(Palette.GOLD, 0.55)), 12, 10)
	_no_ads_card.add_theme_stylebox_override("panel", sb)
	_no_ads_btn = UIKit.button(Billing.price("glowmend_no_ads"), "PrimaryButton", "", 44, "tap")
	_no_ads_btn.custom_minimum_size = Vector2(96, 44)
	_no_ads_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_no_ads_btn.disabled = not Billing.is_available()
	_no_ads_btn.pressed.connect(_ask_buy_real.bind("glowmend_no_ads"))
	_no_ads_card.get_meta("row").add_child(_no_ads_btn)
	inner.add_child(_no_ads_card)

	var note := UIKit.label("Prices in rupees are real-money purchases through Google Play and always ask first.", 12, "", Palette.TEXT_3)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	inner.add_child(note)
	var restore := UIKit.button("Restore purchases", "TextButton", "", 36, "tap")
	restore.pressed.connect(Billing.restore)
	inner.add_child(restore)


static func _thousands(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out
