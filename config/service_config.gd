class_name ServiceConfig
extends RefCounted
## One place for SDK switches and IDs. See docs/SETUP_GUIDE.md.
##
## The AdMob *App ID* is NOT set here: the AdMob plugin asks for it in
## Project Settings > Admob after you install it. Only ad *unit* IDs live here.

# --- Ads (AdMob via the Poing Studios plugin) -----------------------------
const ADS_ENABLED := true
## Debug builds (what you install with adb / one-click deploy) always use
## Google's test ads, so you can never click your own live ads by mistake.
## The release build (the .aab for Google Play) uses your real ad units below.
## Set true only to force test ads in a release build too.
const USE_TEST_ADS := false
## In the editor / on desktop there is no AdMob. When true, Ads.show_rewarded()
## pretends a video was watched so you can test reward flows.
const SIMULATE_ADS_ON_DESKTOP := true

const ANDROID_REWARDED_TEST := "ca-app-pub-3940256099942544/5224354917"
const IOS_REWARDED_TEST := "ca-app-pub-3940256099942544/1712485313"

const ANDROID_INTERSTITIAL_TEST := "ca-app-pub-3940256099942544/1033173712"
const IOS_INTERSTITIAL_TEST := "ca-app-pub-3940256099942544/4411468910"

## TODO: paste your own ad unit IDs from the AdMob console
## (Apps → GLOWMEND → Ad units). One rewarded and one interstitial unit.
const ANDROID_REWARDED_UNIT := "ca-app-pub-3102383147900860/9575589067"
const IOS_REWARDED_UNIT := "ca-app-pub-XXXXXXXXXXXXXXXX/NNNNNNNNNN"
const ANDROID_INTERSTITIAL_UNIT := "ca-app-pub-3102383147900860/9048975456"
const IOS_INTERSTITIAL_UNIT := "ca-app-pub-XXXXXXXXXXXXXXXX/NNNNNNNNNN"

## GLOWMEND is meant to be friendly to children. If any of your audience is
## under 13 you must treat requests as child-directed (Google Play Families
## policy). Leave true unless your store listing targets adults only.
const TAG_FOR_CHILD_DIRECTED_TREATMENT := true

# --- In-app purchases (Google Play Billing) ---------------------------------
const BILLING_ENABLED := true
## In the editor / on desktop there is no Google Play. When true, buying in
## the Shop asks "Test purchase?" and then grants the item, so you can test.
const SIMULATE_PURCHASES_ON_DESKTOP := true
## The debug APK you install with adb can't buy from Google Play until the
## products exist in Play Console and the game is installed from a Play
## testing track. Until then, debug builds grant the item as a test so you can
## try the Shop. Release builds (the one you upload) never do this.
const TEST_PURCHASES_IN_DEBUG_APK := true

# --- Links shown in Settings ----------------------------------------------------
## Google Play requires a public privacy policy link for apps with ads or
## purchases; use PRIVACY_URL in Play Console → App content → Privacy policy.
const SUPPORT_EMAIL := "terniqsystems@yahoo.com"
const PRIVACY_URL := "https://claude.ai/artifact/VXVpbw7yKv5dZgGsv876Ji#privacy-policy"
const TERMS_URL := "https://claude.ai/artifact/VXVpbw7yKv5dZgGsv876Ji#terms-of-use"

# --- Analytics (Firebase via the godotx_firebase plugin) ------------------
const ANALYTICS_ENABLED := true
## Print every analytics event to the Output panel in debug builds.
const LOG_EVENTS_IN_DEBUG := true
