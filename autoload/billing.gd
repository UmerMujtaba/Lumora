extends Node
## In-app purchases through Google Play Billing (the store pays with
## Google Pay, cards, carrier billing and the other methods Play offers in
## Pakistan). Game code only calls:
##     Billing.price("glowmend_no_ads")      # "Rs 899", localised by Google Play
##     Billing.buy("glowmend_no_ads")
##     Billing.restore()
## and listens to `purchase_finished(product_id, ok, message)`.
##
## Backend: the official GodotGooglePlayBilling plugin (Godot 4.2+), found at
## runtime by its class name BillingClient, so this file compiles and the game
## runs before the plugin is installed. See docs/SETUP_GUIDE.md, "Payments".
##
## Prices: set every product's price in PKR in Google Play Console. Google
## Play then shows each player the right local price; the PKR prices below
## are only shown on desktop or before the store has answered.

signal products_updated
signal purchase_finished(product_id: String, ok: bool, message: String)

## Product IDs must match Play Console → Monetize → In-app products.
const PRODUCTS := {
	"glowmend_no_ads": {"name": "Remove Ads", "kind": "unlock", "pkr": "Rs 899",
		"desc": "No more ads between levels. Bonus videos stay optional."},
	"glowmend_starter": {"name": "Explorer Pack", "kind": "unlock", "pkr": "Rs 1,299",
		"desc": "Remove Ads + 2,000 coins + 50 crystals", "coins": 2000, "crystals": 50, "tag": "BEST VALUE"},
	"glowmend_coins_1000": {"name": "1,000 coins", "kind": "consumable", "pkr": "Rs 299", "coins": 1000},
	"glowmend_coins_5500": {"name": "5,500 coins", "kind": "consumable", "pkr": "Rs 999", "coins": 5500, "tag": "+10%"},
	"glowmend_coins_12000": {"name": "12,000 coins", "kind": "consumable", "pkr": "Rs 1,899", "coins": 12000, "tag": "+20%"},
	"glowmend_crystals_100": {"name": "100 crystals", "kind": "consumable", "pkr": "Rs 599", "crystals": 100},
}

# Values of the Play Billing Library enums (BillingResponseCode, PurchaseState).
const RESPONSE_OK := 0
const RESPONSE_USER_CANCELED := 1
const STATE_PURCHASED := 1
const STATE_PENDING := 2

var _client: Object = null
var _ready_to_buy := false
var _prices := {}
var _known := {}      # product IDs Google Play has confirmed exist
var _restoring := false   # the player pressed Restore and is waiting for an answer


func _ready() -> void:
	_init_backend.call_deferred()


func is_available() -> bool:
	return _ready_to_buy or _simulating()


## The price to show: Google Play's localised price once known, else PKR.
func price(product_id: String) -> String:
	if _prices.has(product_id):
		return String(_prices[product_id])
	return String(PRODUCTS.get(product_id, {}).get("pkr", ""))


func owns_no_ads() -> bool:
	return GameState.no_ads


func buy(product_id: String) -> void:
	if not PRODUCTS.has(product_id):
		return
	if _simulating():
		# Desktop test: grant straight away so the flow can be tried.
		Analytics.log_event("purchase_simulated", {"product": product_id})
		_grant(product_id)
		purchase_finished.emit(product_id, true, "Test purchase complete")
		return
	if not _known.has(product_id) and _test_on_phone():
		# Debug APK on your phone, product not set up in Play Console yet: grant
		# it as a test so the Shop can be tried. Release builds never do this.
		_grant(product_id)
		purchase_finished.emit(product_id, true, "Test purchase (debug build): %s added" % PRODUCTS[product_id]["name"])
		return
	if not _ready_to_buy:
		purchase_finished.emit(product_id, false, "Google Play isn't reachable. Check your connection and that the Play Store app is signed in.")
		return
	if not _known.has(product_id):
		purchase_finished.emit(product_id, false, "This item isn't available from Google Play yet.")
		push_warning("GLOWMEND billing: Google Play returned no details for '%s'. Create and activate it in Play Console, and install the game from a Play testing track." % product_id)
		return
	Analytics.log_event("purchase_start", {"product": product_id})
	var result: Variant = _client.call("purchase", product_id)
	if result is Dictionary and int(result.get("response_code", RESPONSE_OK)) != RESPONSE_OK:
		var code := int(result.get("response_code", -99))
		push_warning("GLOWMEND billing: purchase failed, code %d: %s" % [code, result.get("debug_message", "")])
		purchase_finished.emit(product_id, false, _explain(code))


## Asks Google Play for things already bought (Remove Ads on a new phone).
func restore() -> void:
	if _simulating():
		purchase_finished.emit("", true, "Nothing to restore in test mode")
		return
	if not _ready_to_buy:
		purchase_finished.emit("", false, "The store isn't ready. Check your connection and try again.")
		return
	_restoring = true
	_client.call("query_purchases", _inapp_type())


# --- Backend --------------------------------------------------------------------------

func _init_backend() -> void:
	if not ServiceConfig.BILLING_ENABLED or OS.get_name() != "Android":
		return
	var cls := _find_class("BillingClient")
	if cls == null:
		push_warning("GLOWMEND billing: GodotGooglePlayBilling plugin not installed; the shop's real-money items are disabled.")
		return
	_client = cls.new()
	if _client is Node:
		add_child(_client as Node)
	_hook("connected", _on_connected)
	_hook("disconnected", func() -> void: _ready_to_buy = false)
	_hook("connect_error", func(code: int, msg: String) -> void:
		push_warning("GLOWMEND billing: connect error %d %s" % [code, msg]))
	_hook("query_product_details_response", _on_product_details)
	_hook("query_purchases_response", _on_purchases)
	# The docs name this signal two ways; connect whichever exists.
	_hook("on_purchase_updated", _on_purchases)
	_hook("on_purchases_updated", _on_purchases)
	_client.call("start_connection")


func _hook(sig: String, fn: Callable) -> void:
	if _client.has_signal(sig):
		_client.connect(sig, fn)


func _on_connected() -> void:
	_ready_to_buy = true
	_client.call("query_product_details", PackedStringArray(PRODUCTS.keys()), _inapp_type())
	_client.call("query_purchases", _inapp_type())


func _on_product_details(response: Dictionary) -> void:
	if int(response.get("response_code", -1)) != RESPONSE_OK:
		return
	for d in response.get("product_details", []):
		var details: Dictionary = d
		var id := String(details.get("product_id", ""))
		# Plugin 3.x: one-time products list their offers; the first is the base price.
		var formatted := ""
		var offers: Variant = details.get("one_time_purchase_offer_details_list", null)
		if offers is Array and not (offers as Array).is_empty() and offers[0] is Dictionary:
			formatted = String((offers[0] as Dictionary).get("formatted_price", ""))
		var offer: Variant = details.get("one_time_purchase_offer_details", {})
		if formatted == "" and offer is Dictionary:
			formatted = String((offer as Dictionary).get("formatted_price", ""))
		if formatted == "":
			formatted = String(details.get("formatted_price", details.get("price", "")))
		if id != "":
			_known[id] = true
		if id != "" and formatted != "":
			_prices[id] = formatted
	products_updated.emit()


func _on_purchases(response: Dictionary) -> void:
	var code := int(response.get("response_code", RESPONSE_OK))
	if code == RESPONSE_USER_CANCELED:
		purchase_finished.emit("", false, "Purchase cancelled")
		return
	if code != RESPONSE_OK:
		purchase_finished.emit("", false, "Google Play said no (code %d). Try again later." % code)
		return
	var found := false
	for p in response.get("purchases", []):
		if _handle(p as Dictionary):
			found = true
	if _restoring and not found:
		purchase_finished.emit("", true, "Nothing to restore on this Google account.")
	_restoring = false


## Returns true if the purchase is one of ours and is complete.
func _handle(p: Dictionary) -> bool:
	var token := String(p.get("purchase_token", ""))
	var ids: Array = p.get("product_ids", [])
	var state := int(p.get("purchase_state", 0))
	if state == STATE_PENDING:
		purchase_finished.emit(String(ids[0]) if not ids.is_empty() else "", false,
			"Payment pending. It will arrive once Google Play confirms it.")
		return false
	if state != STATE_PURCHASED:
		return false
	var ours := false
	for id in ids:
		var product := String(id)
		if not PRODUCTS.has(product):
			continue
		ours = true
		var consumable: bool = PRODUCTS[product]["kind"] == "consumable"
		# Grant each purchase once, even if Google Play reports it again.
		if not GameState.granted_tokens.has(token) or not consumable:
			_grant(product)
			if not GameState.granted_tokens.has(token):
				GameState.granted_tokens.append(token)
				GameState.save_game()
			purchase_finished.emit(product, true, "Thank you! %s added." % PRODUCTS[product]["name"])
		if consumable:
			_client.call("consume_purchase", token)
		elif not bool(p.get("is_acknowledged", false)):
			_client.call("acknowledge_purchase", token)
	return ours


func _grant(product: String) -> void:
	var info: Dictionary = PRODUCTS[product]
	if product == "glowmend_no_ads" or product == "glowmend_starter":
		GameState.set_no_ads(true)
	if PRODUCTS[product]["kind"] == "unlock" and product != "glowmend_starter":
		return
	# Coins and crystals (the starter pack gives them once: unlocks are only
	# granted again on restore, so guard with the saved token list above).
	if product == "glowmend_starter" and GameState.owns("starter_pack_given"):
		return
	if product == "glowmend_starter":
		GameState.owned_cosmetics.append("starter_pack_given")
	if info.has("coins"):
		GameState.add_coins(int(info["coins"]))
	if info.has("crystals"):
		GameState.add_crystals(int(info["crystals"]))
	Analytics.log_event("purchase_granted", {"product": product})


func _inapp_type() -> int:
	var cls := _find_class("BillingClient")
	if cls:
		var consts: Dictionary = cls.get_script_constant_map()
		var pt: Variant = consts.get("ProductType", {})
		if pt is Dictionary and (pt as Dictionary).has("INAPP"):
			return int(pt["INAPP"])
	return 0


## Debug build on a phone, before the products exist in Play Console.
func _test_on_phone() -> bool:
	return ServiceConfig.TEST_PURCHASES_IN_DEBUG_APK and OS.is_debug_build() and OS.get_name() == "Android"


## A friendly line for a Google Play billing response code.
func _explain(code: int) -> String:
	match code:
		1:
			return "Purchase cancelled"
		2, 12, -1, -3:
			return "Google Play isn't reachable right now. Check your connection and try again."
		3:
			return "Google Play billing isn't available on this phone or account."
		4:
			return "This item isn't available from Google Play yet."
		5:
			return "This item isn't set up in Google Play yet."
		7:
			return "You already own this. Try Restore Purchases."
	return "Google Play couldn't start the purchase (code %d)." % code


func _simulating() -> bool:
	return ServiceConfig.SIMULATE_PURCHASES_ON_DESKTOP and OS.is_debug_build() and OS.get_name() != "Android"


func _find_class(type_name: String) -> Script:
	for c in ProjectSettings.get_global_class_list():
		if String(c["class"]) == type_name:
			return load(String(c["path"])) as Script
	return null
