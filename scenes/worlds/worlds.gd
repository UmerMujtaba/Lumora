extends Node
## D · World selection — a 3D map of floating islands joined by a glowing
## path. Drag (or scroll) to explore; Lumi waits on the world you're playing.
## Each island has an info card: progress, stars, and Continue / Enter, or
## the unlock requirement when it's still asleep.

const HOME := "res://scenes/home/home.tscn"
const LEVELS := "res://scenes/levels/levels.tscn"
const SPACING := 4.4
const X_OFFSET := 0.95
const CARD_W := 196.0

var _stage: Stage
var _islands: Array[FloatingIsland] = []
var _cards: Array[Control] = []
var _lumi: Lumi
var _ui: Control
var _hint: Label
var _velocity := 0.0
var _dragging := false
var _drag_moved := 0.0
var _min_y := 0.0
var _max_y := 0.0


func _ready() -> void:
	Sound.music("home")
	_build_world()
	_build_ui()
	var start := _island_pos(GameState.current_world).y
	_stage.set_focus(Vector3(0, start - 0.3, 0))
	Analytics.log_event("worlds_view", {"stars": GameState.total_stars()})


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		Router.go(HOME)


func _island_pos(world: int) -> Vector3:
	var i := world - 1
	return Vector3(-X_OFFSET if i % 2 == 0 else X_OFFSET, -i * SPACING, 0)


# --- Scrolling ------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	var drag := event as InputEventScreenDrag
	if drag:
		_dragging = true
		_drag_moved += absf(drag.relative.y)
		var dy := drag.relative.y / _units_to_px()
		_scroll_by(dy)
		_velocity = dy / maxf(get_process_delta_time(), 0.001)
		if _drag_moved > 12.0 and _hint.modulate.a > 0.0:
			create_tween().tween_property(_hint, "modulate:a", 0.0, 0.4)
		return
	var touch := event as InputEventScreenTouch
	if touch:
		if touch.pressed:
			_dragging = true
			_drag_moved = 0.0
			_velocity = 0.0
		else:
			_dragging = false
		return
	var wheel := event as InputEventMouseButton
	if wheel and wheel.pressed:
		if wheel.button_index == MOUSE_BUTTON_WHEEL_UP:
			_velocity = 6.0
		elif wheel.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_velocity = -6.0


func _process(delta: float) -> void:
	if not _dragging and absf(_velocity) > 0.01:
		_scroll_by(_velocity * delta)
		_velocity = lerpf(_velocity, 0.0, clampf(delta * 4.0, 0.0, 1.0))
	_place_cards()


func _scroll_by(dy: float) -> void:
	var f := _stage.focus
	f.y = clampf(f.y + dy, _min_y, _max_y)
	_stage.set_focus(f)


func _units_to_px() -> float:
	return get_viewport().get_visible_rect().size.x / _stage.visible_width


## A tap that was really the end of a drag should not press a card button.
func _was_drag() -> bool:
	return _drag_moved > 12.0


# --- Cards follow their islands ---------------------------------------------------

func _place_cards() -> void:
	var vp := get_viewport().get_visible_rect().size
	for i in _islands.size():
		var card := _cards[i]
		var island := _islands[i]
		var p := _stage.camera.unproject_position(island.global_position + Vector3(0, -0.25, 0))
		var left_island := island.position.x < 0.0
		card.size.x = CARD_W
		card.position.x = vp.x - CARD_W - 14.0 if left_island else 14.0
		card.position.y = p.y - card.size.y * 0.5
		card.visible = p.y > -card.size.y and p.y < vp.y + card.size.y


# --- Actions --------------------------------------------------------------------

func _open_world(world: int) -> void:
	if _was_drag():
		return
	GameState.selected_world = world
	Sound.play("select")
	Analytics.log_event("world_open", {"world": world})
	Router.go(LEVELS)


func _locked(world: int) -> void:
	if _was_drag():
		return
	Sound.play("locked")
	_lumi.say("curious")
	Toast.say(GameState.unlock_text(world), "lavender")


# --- Building -------------------------------------------------------------------

func _build_world() -> void:
	_stage = Stage.new()
	add_child(_stage)
	_stage.distance = 13.0
	_stage.pitch_deg = 6.0
	_stage.visible_width = 4.4
	_stage.screen_y = 0.48
	var count := GameState.WORLDS.size()
	for w in range(1, count + 1):
		var info := GameState.world_info(w)
		var isl := FloatingIsland.new()
		isl.theme = info["theme"]
		isl.radius = 0.95
		isl.position = _island_pos(w)
		isl.art_seed = w * 5
		isl.dimmed = not GameState.is_world_unlocked(w)
		_stage.add_child(isl)
		_islands.append(isl)
		if w < count:
			_path(w)

	# Lumi stands on the world you're playing; a light orb hovers nearby.
	_lumi = Lumi.new()
	_lumi.expression = "happy"
	_lumi.scale = Vector3.ONE * 0.75
	var home_island := _islands[GameState.current_world - 1]
	_lumi.position = Vector3(0.1, FloatingIsland.TOP_Y, 0.35)
	home_island.add_child(_lumi)
	var orb := LightOrb.new()
	orb.scale = Vector3.ONE * 0.7
	orb.position = home_island.position + Vector3(0.75 if home_island.position.x < 0 else -0.75, 1.3, 0.4)
	_stage.add_child(orb)

	_stage.add_motes(70, Vector3(4, SPACING * count * 0.5, 3), Vector3(0, -SPACING * (count - 1) * 0.5, -1))
	_max_y = _island_pos(1).y + 0.4
	_min_y = _island_pos(count).y - 0.4


## Glowing dotted path from world `w` down to world `w + 1`.
func _path(w: int) -> void:
	var a := _island_pos(w) + Vector3(0, -0.5, 0.5)
	var b := _island_pos(w + 1) + Vector3(0, 0.25, 0.5)
	var ctrl := Vector3(0, (a.y + b.y) * 0.5, 0.9)
	var lit := GameState.is_world_unlocked(w + 1)
	var col := Palette.CYAN if lit else Palette.LAVENDER
	var mat := LowPoly.material(col, 2.2 if lit else 0.35)
	var dot := LowPoly.sphere(0.05, 6, 3)
	var steps := 16
	for i in range(1, steps):
		var k := float(i) / float(steps)
		var p := a.lerp(ctrl, k).lerp(ctrl.lerp(b, k), k)
		var mi := MeshInstance3D.new()
		mi.mesh = dot
		mi.material_override = mat
		mi.position = p
		_stage.add_child(mi)


func _build_ui() -> void:
	_ui = UIKit.ui_root(self)

	# Top fade so the header reads over the sky.
	var shade := TextureRect.new()
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Palette.with_alpha(Palette.MIDNIGHT, 0.95), Palette.with_alpha(Palette.MIDNIGHT, 0.0)])
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_to = Vector2(0, 1)
	gt.width = 8
	gt.height = 64
	shade.texture = gt
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(shade)
	shade.set_anchors_preset(Control.PRESET_TOP_WIDE)
	shade.offset_bottom = 170

	# Cards live directly on the UI root and are positioned every frame.
	for w in range(1, GameState.WORLDS.size() + 1):
		var card := _world_card(w)
		_ui.add_child(card)
		_cards.append(card)

	var safe := UIKit.safe_box(_ui, 16)
	var col := UIKit.vbox(6)
	safe.add_child(col)
	var stars := UIKit.stat_pill("star", "%d / %d" % [GameState.total_stars(), _max_stars()])
	col.add_child(UIKit.header("Worlds", func() -> void: Router.go(HOME), stars))
	var sub := UIKit.label("Follow the glowing path. Earn stars to wake the next world.", 13, "MutedLabel")
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(sub)
	col.add_child(UIKit.spacer())
	_hint = UIKit.label("Drag to explore", 13, "", Palette.TEXT_3)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_hint)


func _max_stars() -> int:
	var n := 0
	for w in range(1, GameState.WORLDS.size() + 1):
		n += GameState.world_max_stars(w)
	return n


func _world_card(w: int) -> Control:
	var info := GameState.world_info(w)
	var unlocked := GameState.is_world_unlocked(w)
	var current := w == GameState.current_world
	var border := Palette.with_alpha(Palette.GOLD, 0.6) if current \
		else (Palette.with_alpha(Palette.CYAN, 0.45) if unlocked else Palette.with_alpha(Palette.LAVENDER, 0.25))
	var p := PanelContainer.new()
	var sb := UIKit.margins(UIKit.glass_box(20, border), 14, 12)
	sb.bg_color = Palette.with_alpha(Palette.VIOLET, 0.78)
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = Vector2(CARD_W, 0)
	var col := UIKit.vbox(6)
	p.add_child(col)

	var tag_colors := [Color(0.56, 0.89, 0.68), Palette.LAVENDER, Palette.GOLD, Palette.AQUA, Palette.LAVENDER]
	col.add_child(UIKit.label("WORLD %d · %d LEVELS" % [w, int(info["levels"])], 10, "CapsLabel", tag_colors[w - 1]))
	var name_l := UIKit.label(info["name"], 18, "TitleLabel")
	name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(name_l)
	col.add_child(UIKit.label(info["tag"], 12, "MutedLabel"))

	var pct := GameState.world_progress(w)
	var row := UIKit.hbox(8)
	var bar := UIKit.progress_bar(pct, 6)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)
	row.add_child(UIKit.label("%d%%" % int(pct), 12))
	row.add_child(UIKit.icon_rect("star", 13))
	row.add_child(UIKit.label("%d/%d" % [GameState.world_stars(w), GameState.world_max_stars(w)], 12))
	col.add_child(row)

	if unlocked:
		var text := "Continue" if current else ("Replay" if GameState.is_world_restored(w) else "Enter World")
		var b := UIKit.button(text, "PrimaryButton" if current else "SecondaryButton", "", 40, "")
		b.add_theme_font_size_override("font_size", 16)
		b.pressed.connect(_open_world.bind(w))
		col.add_child(b)
	else:
		var lock := PanelContainer.new()
		var lsb := UIKit.margins(UIKit.box(Palette.with_alpha(Palette.LAVENDER, 0.12), 12,
			Palette.with_alpha(Palette.LAVENDER, 0.5), 1), 10, 8)
		lock.add_theme_stylebox_override("panel", lsb)
		var lrow := UIKit.hbox(8)
		lrow.add_child(UIKit.icon_rect("lock", 16, Palette.LAVENDER))
		var req := UIKit.label(GameState.unlock_text(w), 12, "", Color(0.863, 0.827, 1.0))
		req.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		req.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lrow.add_child(req)
		lock.add_child(lrow)
		col.add_child(lock)
		UIKit.make_tappable(p, _locked.bind(w), "Locked world", "")
	return p
