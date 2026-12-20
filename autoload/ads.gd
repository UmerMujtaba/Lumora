extends Node
## AdMob facade. Game code only calls:
##     if Ads.is_rewarded_ready(): Ads.show_rewarded("hint")
## and listens to `rewarded_finished(placement, earned)`, and
##     Ads.show_interstitial("between_levels")
## between levels (it does nothing once "Remove Ads" is bought).
##
## Backend: "AdMob" plugin by Poing Studios (Godot AssetLib / Asset Store),
## v5.x. It is looked up at runtime by class name, so this file compiles and
## the game runs even before the plugin is installed. Check the call names
## below against the plugin version you install:
## https://poingstudios.github.io/godot-admob-plugin/stable/ad_formats/rewarded/
##
## Ads are ALWAYS optional in GLOWMEND: never gate progress on a video.

signal rewarded_loaded
signal rewarded_finished(placement: String, earned: bool)
signal interstitial_closed

const RETRY_SECONDS := 30.0

var _available := false
var _rewarded: Object = null
var _loading := false
var _earned := false
var _placement := ""
var _interstitial: Object = null
var _inter_loading := false


func _ready() -> void:
	# Wait one frame so plugin autoloads (added after ours) exist.
	_init_backend.call_deferred()


func is_available() -> bool:
	return _available


func is_rewarded_ready() -> bool:
	if _available:
		return _rewarded != null
	return _simulating()


## Shows a rewarded video. Returns false if nothing could be shown.
func show_rewarded(placement: String) -> bool:
	_placement = placement
	_earned = false
	if not _available:
		if _simulating():
			Analytics.log_event("ad_rewarded_shown", {"placement": placement, "simulated": 1})
			get_tree().create_timer(0.6).timeout.connect(_finish.bind(true))
			return true
		return false
	if _rewarded == null:
		load_rewarded()
		return false

	var screen_cb := _new("FullScreenContentCallback")
	if screen_cb:
		screen_cb.set("on_ad_dismissed_full_screen_content", func() -> void:
			_finish(_earned))
		screen_cb.set("on_ad_failed_to_show_full_screen_content", func(_err: Variant) -> void:
			_finish(false))
		_rewarded.set("full_screen_content_callback", screen_cb)

	var listener := _new("OnUserEarnedRewardListener")
	if listener == null:
		return false
	listener.set("on_user_earned_reward", func(_item: Variant) -> void:
		_earned = true)
	Analytics.log_event("ad_rewarded_shown", {"placement": placement})
	_rewarded.call("show", listener)
	return true


## Shows a full-screen ad between levels if one is loaded and the player has
## not bought Remove Ads. Returns true if one is showing; wait for
## `interstitial_closed` before moving on.
func show_interstitial(placement: String) -> bool:
	if GameState.no_ads:
		return false
	if not _available:
		return false   # nothing to simulate: the game just carries on
	if _interstitial == null:
		load_interstitial()
		return false
	var screen_cb := _new("FullScreenContentCallback")
	if screen_cb:
		screen_cb.set("on_ad_dismissed_full_screen_content", _interstitial_done)
		screen_cb.set("on_ad_failed_to_show_full_screen_content", func(_err: Variant) -> void:
			_interstitial_done())
		_interstitial.set("full_screen_content_callback", screen_cb)
	Analytics.log_event("ad_interstitial_shown", {"placement": placement})
	GameState.note_ad_shown()
	_interstitial.call("show")
	return true


func load_interstitial() -> void:
	if not _available or GameState.no_ads or _inter_loading or _interstitial != null:
		return
	var callback := _new("InterstitialAdLoadCallback")
	var loader := _new("InterstitialAdLoader")
	var request := _new("AdRequest")
	if callback == null or loader == null or request == null:
		return
	_inter_loading = true
	callback.set("on_ad_loaded", func(ad: Object) -> void:
		_inter_loading = false
		_interstitial = ad)
	callback.set("on_ad_failed_to_load", func(err: Variant) -> void:
		_inter_loading = false
		push_warning("GLOWMEND ads: interstitial failed to load: %s" % str(err))
		get_tree().create_timer(RETRY_SECONDS).timeout.connect(load_interstitial))
	var ios := OS.get_name() == "iOS"
	var unit := ServiceConfig.IOS_INTERSTITIAL_UNIT if ios else ServiceConfig.ANDROID_INTERSTITIAL_UNIT
	if ServiceConfig.USE_TEST_ADS:
		unit = ServiceConfig.IOS_INTERSTITIAL_TEST if ios else ServiceConfig.ANDROID_INTERSTITIAL_TEST
	loader.call("load", unit, request, callback)


func _interstitial_done() -> void:
	if _interstitial and _interstitial.has_method("destroy"):
		_interstitial.call("destroy")
	_interstitial = null
	interstitial_closed.emit()
	load_interstitial()


func load_rewarded() -> void:
	if not _available or _loading or _rewarded != null:
		return
	var callback := _new("RewardedAdLoadCallback")
	var loader := _new("RewardedAdLoader")
	var request := _new("AdRequest")
	if callback == null or loader == null or request == null:
		push_warning("GLOWMEND ads: AdMob plugin classes not found; check the plugin version.")
		return
	_loading = true
	callback.set("on_ad_loaded", func(ad: Object) -> void:
		_loading = false
		_rewarded = ad
		rewarded_loaded.emit())
	callback.set("on_ad_failed_to_load", func(err: Variant) -> void:
		_loading = false
		push_warning("GLOWMEND ads: rewarded failed to load: %s" % str(err))
		get_tree().create_timer(RETRY_SECONDS).timeout.connect(load_rewarded))
	loader.call("load", _rewarded_unit_id(), request, callback)


# --- Internals ----------------------------------------------------------------

func _init_backend() -> void:
	if not ServiceConfig.ADS_ENABLED:
		return
	if not (OS.get_name() == "Android" or OS.get_name() == "iOS"):
		return
	var mobile_ads := _find("MobileAds")
	if mobile_ads == null:
		push_warning("GLOWMEND ads: AdMob plugin not installed; rewarded videos disabled.")
		return
	_apply_child_directed(mobile_ads)
	mobile_ads.call("initialize")
	_available = true
	load_rewarded()
	load_interstitial()


func _apply_child_directed(mobile_ads: Object) -> void:
	if not ServiceConfig.TAG_FOR_CHILD_DIRECTED_TREATMENT:
		return
	# Poing plugin: RequestConfiguration.TAG_FOR_CHILD_DIRECTED_TREATMENT_TRUE == 1
	var cfg := _new("RequestConfiguration")
	if cfg and mobile_ads.has_method("set_request_configuration"):
		cfg.set("tag_for_child_directed_treatment", 1)
		cfg.set("max_ad_content_rating", "G")   # family-friendly ads only
		mobile_ads.call("set_request_configuration", cfg)


func _finish(earned: bool) -> void:
	if earned:
		Analytics.log_event("ad_rewarded_earned", {"placement": _placement})
		GameState.note_ad_shown()
	rewarded_finished.emit(_placement, earned)
	if _rewarded and _rewarded.has_method("destroy"):
		_rewarded.call("destroy")
	_rewarded = null
	load_rewarded()


func _simulating() -> bool:
	return ServiceConfig.SIMULATE_ADS_ON_DESKTOP and OS.is_debug_build() \
		and not (OS.get_name() == "Android" or OS.get_name() == "iOS")


func _rewarded_unit_id() -> String:
	var ios := OS.get_name() == "iOS"
	if ServiceConfig.USE_TEST_ADS:
		return ServiceConfig.IOS_REWARDED_TEST if ios else ServiceConfig.ANDROID_REWARDED_TEST
	return ServiceConfig.IOS_REWARDED_UNIT if ios else ServiceConfig.ANDROID_REWARDED_UNIT


## Finds a plugin API by name: an autoload node, or a global class_name script.
func _find(type_name: String) -> Object:
	var node := get_tree().root.get_node_or_null(type_name)
	if node:
		return node
	for c in ProjectSettings.get_global_class_list():
		if String(c["class"]) == type_name:
			return load(String(c["path"]))
	return null


func _new(type_name: String) -> Object:
	var found := _find(type_name)
	if found is Script:
		return (found as Script).new()
	return null
