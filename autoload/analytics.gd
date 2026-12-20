extends Node
## Analytics facade. Game code only ever calls:
##     Analytics.log_event("level_start", {"world": 1, "level": 4})
##
## Backend: Firebase Analytics through the "godotx_firebase" plugin
## (https://github.com/godot-x/firebase). If the plugin is not installed, or
## you are in the editor, events are printed to the Output panel instead,
## so the game never depends on Firebase to run.
##
## Events logged so far (keep names snake_case, max 40 chars):
##   app_open {first_run}             onboarding_step {step}
##   onboarding_skip {step}           onboarding_complete
##   home_view                        play_pressed {world, level}
##   daily_reward_claim {day, reward} nav_pressed {target}
##   ad_rewarded_shown {placement}    ad_rewarded_earned {placement}

const CORE_SINGLETON := "GodotxFirebaseCore"
const ANALYTICS_SINGLETON := "GodotxFirebaseAnalytics"
const MAX_QUEUE := 100

var _backend: Object = null
var _queue: Array[Dictionary] = []


func _ready() -> void:
	if not ServiceConfig.ANALYTICS_ENABLED:
		return
	if Engine.has_singleton(CORE_SINGLETON) and Engine.has_singleton(ANALYTICS_SINGLETON):
		var core := Engine.get_singleton(CORE_SINGLETON)
		core.connect("core_initialized", _on_core_initialized)
		core.call("initialize")


func is_connected_to_firebase() -> bool:
	return _backend != null


func log_event(event_name: String, params: Dictionary = {}) -> void:
	if not ServiceConfig.ANALYTICS_ENABLED:
		return
	var clean := _clean(params)
	if OS.is_debug_build() and ServiceConfig.LOG_EVENTS_IN_DEBUG:
		print("[analytics] ", event_name, " ", clean)
	if _backend:
		_backend.call("log_event", event_name, clean)
	elif _queue.size() < MAX_QUEUE:
		_queue.append({"name": event_name, "params": clean})


func _on_core_initialized(success: bool) -> void:
	if not success:
		push_warning("GLOWMEND analytics: Firebase Core failed to start; events stay local.")
		return
	var analytics := Engine.get_singleton(ANALYTICS_SINGLETON)
	analytics.connect("analytics_initialized", _on_analytics_initialized.bind(analytics))
	analytics.call("initialize")


func _on_analytics_initialized(success: bool, analytics: Object) -> void:
	if not success:
		push_warning("GLOWMEND analytics: Firebase Analytics failed to start.")
		return
	_backend = analytics
	for e in _queue:
		_backend.call("log_event", e["name"], e["params"])
	_queue.clear()


## Firebase accepts strings and numbers. Anything else becomes a string.
func _clean(params: Dictionary) -> Dictionary:
	var out := {}
	for k in params:
		var v: Variant = params[k]
		if v is int or v is float or v is String:
			out[str(k)] = v
		else:
			out[str(k)] = str(v)
	return out
