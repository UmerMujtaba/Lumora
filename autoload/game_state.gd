extends Node
## Player progress, currencies, rewards and settings, saved on the device.
## Other scripts read fields / call the helpers and listen to `changed`.

signal changed

const SAVE_PATH := "user://glowmend_save.cfg"
const OLD_SAVE_PATH := "user://lumora_save.cfg"   # pre-rename saves are moved over once
const SAVE_VERSION := 2

## unlock: stars needed (total), or -1 = "restore all previous worlds".
const WORLDS: Array[Dictionary] = [
	{"name": "Whispering Forest", "short": "Forest", "levels": 12, "theme": "forest", "unlock": 0,
		"tag": "Peaceful beginnings"},
	{"name": "Crystal Caverns", "short": "Caverns", "levels": 15, "theme": "crystal", "unlock": 24,
		"tag": "Light bends in the deep"},
	{"name": "Forgotten Ruins", "short": "Ruins", "levels": 15, "theme": "ruins", "unlock": 40,
		"tag": "Golden mechanisms sleep"},
	{"name": "Skybound Islands", "short": "Skybound", "levels": 18, "theme": "sky", "unlock": 75,
		"tag": "Above the clouds"},
	{"name": "The Eternal Night", "short": "Night", "levels": 20, "theme": "night", "unlock": -1,
		"tag": "Where the light began"},
]


## 7-day login sequence. Day 7 is the weekly chest.
const DAILY_REWARDS: Array[Dictionary] = [
	{"kind": "coins", "amount": 100, "label": "100 coins", "short": "100", "icon": "coin"},
	{"kind": "hints", "amount": 1, "label": "1 hint", "short": "1 hint", "icon": "hint"},
	{"kind": "crystals", "amount": 10, "label": "10 light crystals", "short": "10", "icon": "crystal"},
	{"kind": "coins", "amount": 200, "label": "200 coins", "short": "200", "icon": "coin"},
	{"kind": "hints", "amount": 2, "label": "2 hints", "short": "2 hints", "icon": "hint"},
	{"kind": "cosmetic", "id": "skin_moss", "label": "Moss Ranger skin", "short": "Skin", "icon": "star"},
	{"kind": "chest", "coins": 500, "crystals": 25, "label": "Weekly Chest: 500 coins + 25 crystals",
		"short": "Chest", "icon": "gift"},
]

## Daily challenges rotate by date. Each one is a mirrored World 1 puzzle
## (see challenge_level); these give it a name and a world look.
const CHALLENGES: Array[Dictionary] = [
	{"name": "The Mirror Lanterns", "theme": "ruins", "difficulty": 3,
		"goal": "Bend the beam through the old ruins and light every gate."},
	{"name": "Firefly Relay", "theme": "forest", "difficulty": 2,
		"goal": "Guide the light across the glade before you run out of light."},
	{"name": "Prism Steps", "theme": "crystal", "difficulty": 3,
		"goal": "Turn the cavern mirrors in the right order to raise the bridge."},
	{"name": "Cloud Hopper", "theme": "sky", "difficulty": 2,
		"goal": "Light the sky gates and cross the bridge of light."},
	{"name": "Starless Maze", "theme": "night", "difficulty": 4,
		"goal": "Find the beam's path through the dark and open the portal."},
]
const CHALLENGE_REWARD_COINS := 150
const CHALLENGE_REWARD_ITEM := "beam_lantern"

## Lumi's skins. "how" is shown when an item can't be bought.
## cur: "coin", "crystal" or "free" (earned, see how).
const SKINS: Array[Dictionary] = [
	{"id": "skin_explorer", "name": "Explorer Blue", "suit": Color(0.498, 0.651, 0.910), "dark": Color(0.200, 0.259, 0.478), "pack": Color(0.243, 0.310, 0.561),
		"cur": "free", "price": 0, "how": "Included"},
	{"id": "skin_moss", "name": "Moss Ranger", "suit": Color(0.420, 0.831, 0.604), "dark": Color(0.184, 0.420, 0.306), "pack": Color(0.239, 0.561, 0.416),
		"cur": "coin", "price": 1200, "how": "Free on day 6 of daily gifts"},
	{"id": "skin_starlight", "name": "Starlight Cloak", "suit": Color(0.725, 0.655, 1.000), "dark": Color(0.294, 0.227, 0.541), "pack": Color(0.416, 0.333, 0.722),
		"cur": "crystal", "price": 80, "tag": "NEW"},
	{"id": "skin_ember", "name": "Ember Scout", "suit": Color(0.949, 0.635, 0.404), "dark": Color(0.541, 0.290, 0.165), "pack": Color(0.659, 0.341, 0.184),
		"cur": "free", "price": 0, "how": "Restore Whispering Forest"},
	{"id": "skin_petal", "name": "Petal Pink", "suit": Color(0.949, 0.604, 0.784), "dark": Color(0.541, 0.247, 0.404), "pack": Color(0.659, 0.314, 0.514),
		"cur": "coin", "price": 900},
	{"id": "skin_sun", "name": "Sunbeam", "suit": Color(1.000, 0.827, 0.431), "dark": Color(0.604, 0.416, 0.094), "pack": Color(0.725, 0.514, 0.165),
		"cur": "coin", "price": 1500},
	{"id": "skin_midnight", "name": "Midnight", "suit": Color(0.290, 0.306, 0.478), "dark": Color(0.118, 0.125, 0.220), "pack": Color(0.173, 0.184, 0.333),
		"cur": "crystal", "price": 120},
]

## Colours for the beam of light.
const BEAMS: Array[Dictionary] = [
	{"id": "beam_sun", "name": "Sunlight", "core": Color(1.000, 0.949, 0.780), "glow": Color(1.000, 0.820, 0.400), "cur": "free", "price": 0, "how": "Included"},
	{"id": "beam_lantern", "name": "Lantern Glow", "core": Color(1.000, 0.890, 0.749), "glow": Color(1.000, 0.624, 0.263),
		"cur": "free", "price": 0, "how": "Finish a Daily Challenge"},
	{"id": "beam_aqua", "name": "Aqua Glow", "core": Color(0.902, 1.000, 0.984), "glow": Color(0.388, 0.902, 0.886), "cur": "coin", "price": 800},
	{"id": "beam_aurora", "name": "Aurora Ribbon", "core": Color(0.941, 0.922, 1.000), "glow": Color(0.725, 0.655, 1.000), "cur": "crystal", "price": 70},
	{"id": "beam_petal", "name": "Petal Drift", "core": Color(1.000, 0.902, 0.953), "glow": Color(0.949, 0.604, 0.784), "cur": "coin", "price": 800},
	{"id": "beam_emerald", "name": "Emerald", "core": Color(0.910, 1.000, 0.941), "glow": Color(0.290, 0.871, 0.502), "cur": "coin", "price": 1000},
]

## Ranks shown on Profile and Stats (by total stars).
const RANKS: Array[Dictionary] = [
	{"name": "Spark", "stars": 0}, {"name": "Glimmer", "stars": 5}, {"name": "Light Seeker", "stars": 12},
	{"name": "Grove Guardian", "stars": 25}, {"name": "Beam Bender", "stars": 45}, {"name": "Prism Keeper", "stars": 80},
	{"name": "Sky Warden", "stars": 130}, {"name": "Dawnbringer", "stars": 200},
]

## Ad pacing. Forced ads (interstitials) show between levels only:
##  - never once "Remove Ads" is bought;
##  - none in the first FREE_LEVELS levels of World 1 (new players);
##  - at most one per LEVELS_BETWEEN_ADS finished levels,
##  - and at least MIN_SECONDS_BETWEEN_ADS apart;
##  - a rewarded video the player chose to watch counts as an ad and resets both.
## Rewarded videos are always the player's choice and are never limited.
const LEVELS_BETWEEN_ADS := 3
const MIN_SECONDS_BETWEEN_ADS := 180
const FREE_LEVELS := 6

var onboarding_done := false
var player_name := "Explorer"
var player_level := 1
var coins := 100
var crystals := 10
var hints := 1
var current_world := 1          # where "Continue" takes you
var current_level := 1
var level_stars := {}           # "world:level" -> 1..3
var level_marks := {}           # "world:level" -> bits: 1 = met the move goal, 2 = found the shard
var reward_day := 0             # index into DAILY_REWARDS of the next gift
var last_reward_date := ""
var challenge_done_date := ""
var challenge_streak := 0
var owned_cosmetics: PackedStringArray = []
var music_on := true
var sfx_on := true
var vibe_on := true
var quality := "High"            # "Low", "Medium" or "High"
var quality_auto := true         # lowered automatically on slow phones until set in Settings
var lumi_skin := "skin_explorer"
var beam_color := "beam_sun"
var no_ads := false              # bought "Remove Ads"
var granted_tokens: PackedStringArray = []   # purchase tokens already rewarded
var player_id := ""
var play_days := {}              # "YYYY-MM-DD" -> {"levels": n, "stars": n}
var crystals_woken := 0
var levels_since_ad := 0
var _last_ad_msec := -1000000000   # this session only
var video_coins_date := ""
var video_coins_used := 0

## Screen-to-screen hand-off (not saved).
var selected_world := 1         # which world the level map shows
var play_world := 1             # the level the game scene loads
var play_level := 1
var play_mode := "level"        # "level" or "challenge"
var shop_focus := ""            # set before opening the Shop to land on a section ("coins", "no_ads"); not saved
var best_times := {}            # "world:level" -> seconds


func _ready() -> void:
	load_game()
	_phone_default_quality()   # also covers a first install, which has no save yet
	apply_render_settings.call_deferred()
	if player_id == "":
		# A short random ID for support requests (no personal data).
		var chars := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		for i in 8:
			player_id += chars[rng.randi_range(0, chars.length() - 1)]
			if i == 3:
				player_id += "-"
		save_game()


# --- Worlds & levels ----------------------------------------------------------

func world_info(index := current_world) -> Dictionary:
	return WORLDS[clampi(index - 1, 0, WORLDS.size() - 1)]


## Level names come from the puzzle data (tools/level_tool.py), so the level
## map, the game and the results screen always agree.
func level_name(world: int, level: int) -> String:
	return String(LevelData.get_level(world, level)["name"])


func stars_for(world: int, level: int) -> int:
	return int(level_stars.get("%d:%d" % [world, level], 0))


func is_level_done(world: int, level: int) -> bool:
	return stars_for(world, level) > 0


func is_level_unlocked(world: int, level: int) -> bool:
	if not is_world_unlocked(world):
		return false
	return level == 1 or is_level_done(world, level - 1)


func total_stars() -> int:
	var s := 0
	for v in level_stars.values():
		s += int(v)
	return s


func world_stars(world: int) -> int:
	var s := 0
	for l in range(1, int(world_info(world)["levels"]) + 1):
		s += stars_for(world, l)
	return s


func world_max_stars(world: int) -> int:
	return int(world_info(world)["levels"]) * 3


func world_done_count(world: int) -> int:
	var n := 0
	for l in range(1, int(world_info(world)["levels"]) + 1):
		if is_level_done(world, l):
			n += 1
	return n


func world_progress(world := current_world) -> float:
	return float(world_done_count(world)) / float(world_info(world)["levels"]) * 100.0


func is_world_restored(world: int) -> bool:
	return world_done_count(world) == int(world_info(world)["levels"])


func is_world_unlocked(world: int) -> bool:
	var need := int(world_info(world)["unlock"])
	if need == -1:
		for w in range(1, world):
			if not is_world_restored(w):
				return false
		return true
	return total_stars() >= need


func unlock_text(world: int) -> String:
	var need := int(world_info(world)["unlock"])
	if need == -1:
		return "Restore all 4 worlds to enter"
	return "Earn %d stars to unlock (%d/%d)" % [need, mini(total_stars(), need), need]


## First unfinished level of a world (or its last level if all are done).
func next_level_in(world: int) -> int:
	var count := int(world_info(world)["levels"])
	for l in range(1, count + 1):
		if not is_level_done(world, l):
			return l
	return count


## Records a level result (keeps the best star count) and moves "Continue" on.
func complete_level(world: int, level: int, stars: int) -> Dictionary:
	var key := "%d:%d" % [world, level]
	var before := stars_for(world, level)
	var newly_unlocked := []
	var unlocked_before := []
	for w in range(1, WORLDS.size() + 1):
		unlocked_before.append(is_world_unlocked(w))
	level_stars[key] = maxi(before, clampi(stars, 1, 3))
	coins += 40 + stars * 20
	for w in range(1, WORLDS.size() + 1):
		if is_world_unlocked(w) and not unlocked_before[w - 1]:
			newly_unlocked.append(w)
	current_world = world
	current_level = next_level_in(world)
	if is_world_restored(world) and world < WORLDS.size() and is_world_unlocked(world + 1):
		current_world = world + 1
		current_level = next_level_in(world + 1)
	player_level = rank_index() + 1
	var day := _day_log()
	day["levels"] = int(day.get("levels", 0)) + 1
	day["stars"] = int(day.get("stars", 0)) + maxi(0, int(level_stars[key]) - before)
	var gifts: Array[String] = []
	if world == 1 and is_world_restored(1) and not owns("skin_ember"):
		_own("skin_ember")
		gifts.append("skin_ember")
	save_game()
	changed.emit()
	return {"best": int(level_stars[key]) > before, "unlocked_worlds": newly_unlocked, "gifts": gifts}


## Records a finished light puzzle. The move goal and the shard are kept
## separately, so they can be earned on different attempts; stars = 1 + each.
## Returns complete_level's result plus "stars" (the level's new total).
func complete_run(world: int, level: int, goal_met: bool, shard: bool) -> Dictionary:
	var key := "%d:%d" % [world, level]
	var marks := int(level_marks.get(key, 0)) | (1 if goal_met else 0) | (2 if shard else 0)
	level_marks[key] = marks
	var stars := 1 + (marks & 1) + ((marks >> 1) & 1)
	var result := complete_level(world, level, stars)
	result["stars"] = stars
	result["marks"] = marks
	return result


func level_mark(world: int, level: int) -> int:
	return int(level_marks.get("%d:%d" % [world, level], 0))


## The level after (world, level), or {} when that was the last one.
func level_after(world: int, level: int) -> Dictionary:
	if level < int(world_info(world)["levels"]):
		return {"world": world, "level": level + 1}
	if world < WORLDS.size() and is_world_unlocked(world + 1):
		return {"world": world + 1, "level": 1}
	return {}


func best_time(world: int, level: int) -> float:
	return float(best_times.get("%d:%d" % [world, level], 0.0))


## Saves the time if it's a new best. Returns true when it is.
func record_time(world: int, level: int, seconds: float) -> bool:
	var key := "%d:%d" % [world, level]
	var old := float(best_times.get(key, 0.0))
	if old > 0.0 and seconds >= old:
		return false
	best_times[key] = seconds
	save_game()
	return true


func start_level(world: int, level: int) -> void:
	play_mode = "level"
	play_world = world
	play_level = level


func start_challenge() -> void:
	play_mode = "challenge"


## The puzzle for today's challenge: a World 1 layout picked by date, mirrored,
## with a tighter light budget.
func challenge_level() -> Dictionary:
	# One of the harder World 1 puzzles (never a tutorial), mirrored left-right.
	# Mirroring keeps the same move goal: the level tool checks that.
	var day := int(Time.get_unix_time_from_system() / 86400.0)
	var pool: Array = LevelData.WORLD_1.filter(func(l: Dictionary) -> bool: return String(l["tutorial"]) == "")
	var base: Dictionary = (pool[(day * 5 + 3) % pool.size()] as Dictionary).duplicate(true)
	base["rows"] = LevelData.mirror_rows(base["rows"])
	# The exit's front flips with the layout.
	base["exit"] = {"E": "W", "W": "E"}.get(String(base.get("exit", "S")), String(base.get("exit", "S")))
	base["name"] = todays_challenge()["name"]
	return base


func spend_coins(amount: int) -> bool:
	if coins < amount:
		return false
	coins -= amount
	save_game()
	changed.emit()
	return true


func use_free_hint() -> bool:
	if hints <= 0:
		return false
	hints -= 1
	save_game()
	changed.emit()
	return true


# --- Daily login reward ----------------------------------------------------------

func can_claim_daily() -> bool:
	return last_reward_date != _today()


func next_reward() -> Dictionary:
	return DAILY_REWARDS[reward_day]


## Grants today's gift. Returns the reward, or an empty Dictionary if already claimed.
func claim_daily() -> Dictionary:
	if not can_claim_daily():
		return {}
	var r := DAILY_REWARDS[reward_day]
	match String(r["kind"]):
		"coins":
			coins += int(r["amount"])
		"crystals":
			crystals += int(r["amount"])
		"hints":
			hints += int(r["amount"])
		"cosmetic":
			_own(String(r["id"]))
		"chest":
			coins += int(r["coins"])
			crystals += int(r["crystals"])
	last_reward_date = _today()
	reward_day = (reward_day + 1) % DAILY_REWARDS.size()
	save_game()
	changed.emit()
	return r


# --- Daily challenge --------------------------------------------------------------

func todays_challenge() -> Dictionary:
	var day := int(Time.get_unix_time_from_system() / 86400.0)
	return CHALLENGES[day % CHALLENGES.size()]


func challenge_done_today() -> bool:
	return challenge_done_date == _today()


func complete_challenge() -> void:
	if challenge_done_today():
		return
	challenge_streak = challenge_streak + 1 if challenge_done_date == _yesterday() else 1
	challenge_done_date = _today()
	coins += CHALLENGE_REWARD_COINS
	_own(CHALLENGE_REWARD_ITEM)
	save_game()
	changed.emit()


func seconds_until_tomorrow() -> int:
	var t := Time.get_time_dict_from_system()
	return 86400 - (int(t["hour"]) * 3600 + int(t["minute"]) * 60 + int(t["second"]))


# --- Settings -------------------------------------------------------------------

func set_audio(music: bool, sfx: bool) -> void:
	music_on = music
	sfx_on = sfx
	save_game()
	Sound.apply_settings()


func set_vibration(on: bool) -> void:
	vibe_on = on
	save_game()


## From Settings: the player's choice, so automatic adjusting stops.
func set_quality(q: String) -> void:
	quality = q
	quality_auto = false
	apply_render_settings()
	save_game()
	changed.emit()


## Screen-wide settings that follow graphics quality: anti-aliasing on High
## only, and on Low the 3D is drawn at 80% resolution (the UI stays sharp).
## Phones start on Medium (no soft shadows or anti-aliasing): High was slow
## on many mid-range phones. A quality picked in Settings is always kept.
func _phone_default_quality() -> void:
	if quality_auto and quality == "High" and (OS.get_name() == "Android" or OS.get_name() == "iOS"):
		quality = "Medium"


func apply_render_settings() -> void:
	var root := get_tree().root
	root.msaa_3d = Viewport.MSAA_2X if quality == "High" else Viewport.MSAA_DISABLED
	root.scaling_3d_scale = 0.8 if quality == "Low" else 1.0


# Automatic quality: if the game runs slowly for a few seconds in a row, step
# down one level (High → Medium → Low). Only while the player hasn't chosen.
var _perf_clock := 0.0
var _slow_seconds := 0
var _perf_grace := 3.0


func _process(delta: float) -> void:
	if not quality_auto or quality == "Low":
		return
	if _perf_grace > 0.0:
		_perf_grace -= delta   # ignore loading hitches right after start
		return
	_perf_clock += delta
	if _perf_clock < 1.0:
		return
	_perf_clock = 0.0
	var fps := Engine.get_frames_per_second()
	var floor_fps := 42.0 if quality == "High" else 30.0
	_slow_seconds = _slow_seconds + 1 if fps < floor_fps else 0
	if _slow_seconds >= 4:
		_slow_seconds = 0
		_perf_grace = 4.0
		quality = "Medium" if quality == "High" else "Low"
		apply_render_settings()
		save_game()
		changed.emit()
		Analytics.log_event("quality_auto_lowered", {"to": quality, "fps": int(fps)})


# --- Wallet, cosmetics and rewards -------------------------------------------------

func add_coins(amount: int) -> void:
	coins += amount
	save_game()
	changed.emit()


func add_crystals(amount: int) -> void:
	crystals += amount
	save_game()
	changed.emit()


func spend_crystals(amount: int) -> bool:
	if crystals < amount:
		return false
	crystals -= amount
	save_game()
	changed.emit()
	return true


## Gives a daily-gift style reward again (for "double it with a video").
## Cosmetics can't be doubled. Returns false if nothing was given.
func grant_reward(r: Dictionary) -> bool:
	match String(r.get("kind", "")):
		"coins":
			coins += int(r["amount"])
		"crystals":
			crystals += int(r["amount"])
		"hints":
			hints += int(r["amount"])
		"chest":
			coins += int(r["coins"])
			crystals += int(r["crystals"])
		_:
			return false
	save_game()
	changed.emit()
	return true


func owns(item: String) -> bool:
	return item == "skin_explorer" or item == "beam_sun" or owned_cosmetics.has(item)


static func find_item(item: String) -> Dictionary:
	for list in [SKINS, BEAMS]:
		for it in list:
			if String(it["id"]) == item:
				return it
	return {}


## Buys a skin or light colour with coins or crystals. Returns true on success.
func buy_item(item: String) -> bool:
	var it := find_item(item)
	if it.is_empty() or owns(item):
		return false
	var price := int(it["price"])
	match String(it["cur"]):
		"coin":
			if not spend_coins(price):
				return false
		"crystal":
			if not spend_crystals(price):
				return false
		_:
			return false
	_own(item)
	equip(item)
	return true


func equip(item: String) -> void:
	if not owns(item):
		return
	if item.begins_with("skin_"):
		lumi_skin = item
	elif item.begins_with("beam_"):
		beam_color = item
	save_game()
	changed.emit()


func is_equipped(item: String) -> bool:
	return item == lumi_skin or item == beam_color


func skin() -> Dictionary:
	var it := find_item(lumi_skin)
	return it if not it.is_empty() else SKINS[0]


func beam() -> Dictionary:
	var it := find_item(beam_color)
	return it if not it.is_empty() else BEAMS[0]


const VIDEO_COINS := 50
const VIDEO_COINS_PER_DAY := 3


## Free coins from a video in the Shop: a few per day.
func video_coins_left() -> int:
	if video_coins_date != _today():
		return VIDEO_COINS_PER_DAY
	return maxi(0, VIDEO_COINS_PER_DAY - video_coins_used)


func claim_video_coins() -> void:
	if video_coins_date != _today():
		video_coins_date = _today()
		video_coins_used = 0
	video_coins_used += 1
	add_coins(VIDEO_COINS)


func set_no_ads(on: bool) -> void:
	no_ads = on
	save_game()
	changed.emit()


## Counts a finished level toward the next interstitial. Returns true when
## one is due (never with Remove Ads, never in World 1's first levels).
func ad_due_after_level(world: int, level: int) -> bool:
	if no_ads or (world == 1 and level <= FREE_LEVELS):
		return false
	levels_since_ad += 1
	var waited := (Time.get_ticks_msec() - _last_ad_msec) / 1000.0
	return levels_since_ad >= LEVELS_BETWEEN_ADS and waited >= MIN_SECONDS_BETWEEN_ADS


## Called by Ads whenever a full-screen ad actually showed (forced or a
## rewarded video the player watched), so the next forced ad waits again.
func note_ad_shown() -> void:
	levels_since_ad = 0
	_last_ad_msec = Time.get_ticks_msec()
	save_game()


# --- Profile & stats --------------------------------------------------------------

func rank_index() -> int:
	var stars := total_stars()
	var idx := 0
	for i in RANKS.size():
		if stars >= int(RANKS[i]["stars"]):
			idx = i
	return idx


func rank_name() -> String:
	return String(RANKS[rank_index()]["name"])


func levels_done_total() -> int:
	var n := 0
	for w in range(1, WORLDS.size() + 1):
		n += world_done_count(w)
	return n


func levels_total() -> int:
	var n := 0
	for w in WORLDS:
		n += int(w["levels"])
	return n


func worlds_restored() -> int:
	var n := 0
	for w in range(1, WORLDS.size() + 1):
		if is_world_restored(w):
			n += 1
	return n


func count_crystal_woken() -> void:
	crystals_woken += 1


## Days in a row (ending today or yesterday) with at least one finished level.
func play_streak() -> int:
	var streak := 0
	var t := int(Time.get_unix_time_from_system())
	if not play_days.has(_date_of(t)):
		t -= 86400
	while play_days.has(_date_of(t)):
		streak += 1
		t -= 86400
	return streak


## Stars earned on each of the last 7 days (oldest first): [{"day": "Mon", "stars": n}].
func week_stars() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var names := ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
	var now := int(Time.get_unix_time_from_system())
	for i in range(6, -1, -1):
		var t := now - i * 86400
		var d: Dictionary = play_days.get(_date_of(t), {})
		var bias := int(Time.get_time_zone_from_system().get("bias", 0))
		var wd := int(Time.get_datetime_dict_from_unix_time(t + bias * 60)["weekday"])
		out.append({"day": names[wd], "stars": int(d.get("stars", 0))})
	return out


## The fastest level so far: {"world", "level", "seconds"} or {}.
func best_time_overall() -> Dictionary:
	var best := {}
	for key in best_times:
		var secs := float(best_times[key])
		if best.is_empty() or secs < float(best["seconds"]):
			var parts := String(key).split(":")
			best = {"world": int(parts[0]), "level": int(parts[1]), "seconds": secs}
	return best


## Achievements: [{"name", "desc", "icon", "cur", "max"}].
func achievements() -> Array[Dictionary]:
	return [
		{"name": "First Light", "desc": "Finish your first level", "icon": "lumi_face", "cur": mini(levels_done_total(), 1), "max": 1},
		{"name": "Gate Lighter", "desc": "Light 25 gates", "icon": "gate", "cur": mini(crystals_woken, 25), "max": 25},
		{"name": "Forest Explorer", "desc": "Restore Whispering Forest", "icon": "worlds", "cur": world_done_count(1), "max": int(WORLDS[0]["levels"])},
		{"name": "Star Gazer", "desc": "Earn 30 stars", "icon": "star", "cur": mini(total_stars(), 30), "max": 30},
		{"name": "Coin Hunter", "desc": "Find 10 hidden coins", "icon": "coin", "cur": mini(_shards_found(), 10), "max": 10},
		{"name": "Daily Devotee", "desc": "Finish 7 Daily Challenges in a row", "icon": "calendar", "cur": mini(challenge_streak, 7), "max": 7},
		{"name": "Master Restorer", "desc": "Restore all 5 worlds", "icon": "gift", "cur": worlds_restored(), "max": WORLDS.size()},
	]


func _shards_found() -> int:
	var n := 0
	for k in level_marks:
		if int(level_marks[k]) & 2:
			n += 1
	return n


func set_player_name(n: String) -> void:
	var clean := n.strip_edges().substr(0, 16)
	if clean == "":
		return
	player_name = clean
	save_game()
	changed.emit()


func _day_log() -> Dictionary:
	var key := _today()
	if not play_days.has(key):
		play_days[key] = {}
		# Keep about two months of history.
		if play_days.size() > 62:
			var keys := play_days.keys()
			keys.sort()
			play_days.erase(keys[0])
	return play_days[key]


## The local calendar date of a moment (same days as _today()).
func _date_of(unix: int) -> String:
	var bias := int(Time.get_time_zone_from_system().get("bias", 0))
	return Time.get_date_string_from_unix_time(unix + bias * 60)


# --- Reset ------------------------------------------------------------------------

func reset_progress() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	onboarding_done = false
	player_name = "Explorer"
	player_level = 1
	coins = 100
	crystals = 10
	hints = 1
	current_world = 1
	current_level = 1
	level_stars = {}
	level_marks = {}
	best_times = {}
	reward_day = 0
	last_reward_date = ""
	challenge_done_date = ""
	challenge_streak = 0
	play_days = {}
	crystals_woken = 0
	# Purchases are kept: Remove Ads, and skins and light colours.
	save_game()
	changed.emit()


func complete_onboarding() -> void:
	onboarding_done = true
	save_game()
	changed.emit()


# --- Save / load ------------------------------------------------------------------

func save_game() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", SAVE_VERSION)
	cfg.set_value("player", "onboarding_done", onboarding_done)
	cfg.set_value("player", "name", player_name)
	cfg.set_value("player", "level", player_level)
	cfg.set_value("wallet", "coins", coins)
	cfg.set_value("wallet", "crystals", crystals)
	cfg.set_value("wallet", "hints", hints)
	cfg.set_value("progress", "world", current_world)
	cfg.set_value("progress", "level", current_level)
	cfg.set_value("progress", "stars", level_stars)
	cfg.set_value("progress", "marks", level_marks)
	cfg.set_value("daily", "day", reward_day)
	cfg.set_value("daily", "last", last_reward_date)
	cfg.set_value("challenge", "done", challenge_done_date)
	cfg.set_value("challenge", "streak", challenge_streak)
	cfg.set_value("cosmetics", "owned", owned_cosmetics)
	cfg.set_value("progress", "times", best_times)
	cfg.set_value("settings", "music", music_on)
	cfg.set_value("settings", "sfx", sfx_on)
	cfg.set_value("settings", "vibe", vibe_on)
	cfg.set_value("settings", "quality", quality)
	cfg.set_value("settings", "quality_auto", quality_auto)
	cfg.set_value("cosmetics", "skin", lumi_skin)
	cfg.set_value("cosmetics", "beam", beam_color)
	cfg.set_value("store", "no_ads", no_ads)
	cfg.set_value("store", "tokens", granted_tokens)
	cfg.set_value("player", "id", player_id)
	cfg.set_value("stats", "days", play_days)
	cfg.set_value("stats", "crystals_woken", crystals_woken)
	cfg.set_value("ads", "since", levels_since_ad)
	cfg.set_value("ads", "video_coins_date", video_coins_date)
	cfg.set_value("ads", "video_coins_used", video_coins_used)
	var err := cfg.save(SAVE_PATH)
	if err != OK:
		push_warning("GLOWMEND: could not save progress (error %d)" % err)


func load_game() -> void:
	var cfg := ConfigFile.new()
	# Saves from before the rename (when the game was called LUMORA) still load.
	var path := SAVE_PATH if FileAccess.file_exists(SAVE_PATH) else OLD_SAVE_PATH
	if cfg.load(path) != OK:
		return
	onboarding_done = cfg.get_value("player", "onboarding_done", false)
	player_name = cfg.get_value("player", "name", player_name)
	player_level = cfg.get_value("player", "level", player_level)
	coins = cfg.get_value("wallet", "coins", coins)
	crystals = cfg.get_value("wallet", "crystals", crystals)
	hints = cfg.get_value("wallet", "hints", hints)
	current_world = cfg.get_value("progress", "world", current_world)
	current_level = cfg.get_value("progress", "level", current_level)
	var stars: Variant = cfg.get_value("progress", "stars", {})
	level_stars = stars if stars is Dictionary else {}
	var marks: Variant = cfg.get_value("progress", "marks", {})
	level_marks = marks if marks is Dictionary else {}
	reward_day = clampi(cfg.get_value("daily", "day", 0), 0, DAILY_REWARDS.size() - 1)
	last_reward_date = cfg.get_value("daily", "last", "")
	challenge_done_date = cfg.get_value("challenge", "done", "")
	challenge_streak = cfg.get_value("challenge", "streak", 0)
	owned_cosmetics = cfg.get_value("cosmetics", "owned", PackedStringArray())
	var times: Variant = cfg.get_value("progress", "times", {})
	best_times = times if times is Dictionary else {}
	music_on = cfg.get_value("settings", "music", true)
	sfx_on = cfg.get_value("settings", "sfx", true)
	vibe_on = cfg.get_value("settings", "vibe", true)
	quality = cfg.get_value("settings", "quality", "High")
	quality_auto = cfg.get_value("settings", "quality_auto", true)
	lumi_skin = cfg.get_value("cosmetics", "skin", "skin_explorer")
	beam_color = cfg.get_value("cosmetics", "beam", "beam_sun")
	no_ads = cfg.get_value("store", "no_ads", false)
	granted_tokens = cfg.get_value("store", "tokens", PackedStringArray())
	player_id = cfg.get_value("player", "id", "")
	var days: Variant = cfg.get_value("stats", "days", {})
	play_days = days if days is Dictionary else {}
	crystals_woken = cfg.get_value("stats", "crystals_woken", 0)
	levels_since_ad = cfg.get_value("ads", "since", 0)
	video_coins_date = cfg.get_value("ads", "video_coins_date", "")
	video_coins_used = cfg.get_value("ads", "video_coins_used", 0)


func _own(item: String) -> void:
	if not owned_cosmetics.has(item):
		owned_cosmetics.append(item)


func _today() -> String:
	return Time.get_date_string_from_system()


func _yesterday() -> String:
	return Time.get_date_string_from_unix_time(int(Time.get_unix_time_from_system()) - 86400)


# --- Debug helpers (debug builds only) ------------------------------------------------
##   F9  wipe the save and replay the first launch
##   F8  finish the next level with 2–3 stars (to test maps and unlocks)
##   F7  pretend a day has passed (daily reward + challenge become available)

func _unhandled_input(event: InputEvent) -> void:
	if not OS.is_debug_build():
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_F9:
			reset_progress()
			Router.go("res://scenes/boot/splash.tscn")
		KEY_F8:
			var w := current_world
			var l := current_level
			var r := complete_level(w, l, randi_range(2, 3))
			Toast.say("Debug: finished %s" % level_name(w, l), "cyan")
			var unlocked: Array = r["unlocked_worlds"]
			if not unlocked.is_empty():
				Toast.say("Debug: unlocked %s" % world_info(int(unlocked[0]))["name"], "gold")
		KEY_F7:
			last_reward_date = ""
			challenge_done_date = ""
			save_game()
			changed.emit()
			Toast.say("Debug: it's a new day", "lavender")
