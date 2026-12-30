# Glowmend — Setup Guide

From a fresh Mac to GLOWMEND on an Android phone, with AdMob and Firebase Analytics.
Do the steps in order. Steps 1–2 are enough to see the game on your Mac.

> Versions change. Where this guide says "check the docs", the linked official page wins.

---

## 1. Install Godot and run the game on your Mac

1. Download **Godot 4.7.x, macOS, standard (not .NET)** from https://godotengine.org/download/macos
   The Firebase plugin in step 5 needs **4.7 or newer**, so don't use an older Godot.
2. Unzip and drag **Godot.app** into **Applications**. The first time, right-click it → **Open** (macOS asks once).
3. In the Project Manager click **Import**, pick `project.godot` in your `Lumora` folder, then **Import & Edit**.
   The first import takes a minute while Godot processes the fonts and icons.
4. Press **F5** (or ▶ top-right). A phone-sized window opens.

**What you should see**

- **First launch:** Splash (logo, Lumi on the island, loading bar) → "Tap to begin" → 3 onboarding slides (swipe or Continue) → **Start Adventure** → Home.
- **Later launches:** Splash → Home automatically.
- **Home → Worlds:** drag the 3D map; only the forest is awake at first. **Home → PLAY / Continue:** the level map with Lumi on level 1.
- **Rewards:** claim today's gift; on day 7 the chest bursts open.
- **Tap Lumi** anywhere to hear her.
- **Debug keys:** F9 wipe the save, F8 finish the next level (to fill the maps and unlock worlds), F7 pretend a day has passed.

**Try other phone shapes:** Project → Project Settings → Display → Window → set *Window Width/Height Override* (e.g. 360×800 or 412×915) and run again. Layout and camera adapt; the base design size stays 390×844.

**If something errors:** open the **Debugger** panel (bottom), copy the red lines and send them to me. I wrote this project without running Godot, so the first run is the real test.

---

## 2. Project tour (what to edit where)

| You want to… | Edit |
|---|---|
| Change colours | `ui/palette.gd` (tokens from the design system) |
| Change button / panel styles, fonts | `autoload/ui_theme.gd` |
| Change splash / onboarding / home | `scenes/<screen>/<screen>.gd` |
| Change onboarding text | `SLIDES` at the top of `scenes/onboarding/onboarding.gd` |
| Change daily rewards, starting coins, worlds | `autoload/game_state.gd` |
| Put in ad IDs, turn SDKs on/off | `config/service_config.gd` |
| Log a new analytics event | call `Analytics.log_event("name", {...})` anywhere |
| Play a sound / Lumi line | `Sound.play("star")`, `Sound.lumi("cheer")`, `Sound.music("home")` |
| Change world unlocks, level names, challenges | `WORLDS`, `FOREST_LEVEL_NAMES`, `CHALLENGES` in `autoload/game_state.gd` |
| Design or edit puzzles | `tools/level_tool.py`, then run `python3 tools/level_tool.py` (it refuses unsolvable levels) |

Save file location on Mac: `~/Library/Application Support/Godot/app_userdata/Glowmend/glowmend_save.cfg`.

---

## 3. Android set-up (debug build on your phone)

### 3.1 Tools (one time)

1. **Java 17** (Godot's Android export requires OpenJDK 17):
   ```bash
   brew install --cask temurin@17
   ```
   No Homebrew? Download "Temurin 17 (LTS) for macOS" from https://adoptium.net.
2. **Android SDK**: install **Android Studio** (https://developer.android.com/studio), open it once, then
   **Settings → Languages & Frameworks → Android SDK** and install the components Godot lists on
   https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html
   (Platform-Tools, Build-Tools, an Android platform, Command-line Tools, and the NDK/CMake versions named there).
3. **Point Godot at them**: Editor → Editor Settings → Export → Android
   - *Java SDK Path*: `/Library/Java/JavaVirtualMachines/temurin-17.jdk/Contents/Home`
   - *Android SDK Path*: `/Users/<you>/Library/Android/sdk`
   Godot creates a **debug keystore** for you.
4. **Export templates**: Editor → Manage Export Templates → **Download and Install**.

### 3.2 Your package name

The package name is **`com.terniqsystem.glowmend`** (set in both Android presets).
**It can never change after the first upload**, and AdMob and Play Console use the same one.

### 3.3 Run on your phone

1. On the phone: Settings → About phone → tap *Build number* 7 times → Developer options → turn on **USB debugging**.
2. Plug in the phone, accept the "Allow USB debugging" prompt.
3. In Godot, click the **Android icon** next to ▶ (Remote Deploy). The game installs and starts.
   Or: Project → Export → Android → **Export Project** → `build/glowmend-debug.apk`, then
   `~/Library/Android/sdk/platform-tools/adb install -r ~/Desktop/Glowmend/build/glowmend-debug.apk`.

**Haptics:** the puzzles buzz gently when a mirror turns or a crystal wakes. That needs the
**Vibrate** permission: Project → Export → Android → Permissions → tick **Vibrate**
(already ticked in the included `export_presets.cfg`). Without it the game still runs, just without buzzes.

### 3.4 Release build for Google Play (.aab)

There are two Android presets:

| Preset | Makes | Use it for |
|---|---|---|
| **Android** | `build/glowmend-debug.apk` | Testing on your phone. Always shows Google's test ads; the Shop grants test purchases. |
| **Android Play Store (AAB)** | `build/glowmend-release.aab` | Uploading to Google Play. Real ads, real Google Play purchases. |

1. **Create an upload key** once, and back it up somewhere safe (losing it means you can't update the app without asking Google to reset it):
   ```bash
   keytool -genkeypair -v -keystore ~/keys/glowmend-upload.keystore -alias glowmend \
     -keyalg RSA -keysize 2048 -validity 10000
   ```
2. Project → Export → **Android Play Store (AAB)** → *Keystore*: set **Release** to `~/keys/glowmend-upload.keystore`, **Release User** to `glowmend`, and **Release Password** to the password you chose. (Godot keeps passwords in `.godot/export_credentials.cfg`, which git ignores.)
3. Click **Export Project**, untick **Export With Debug**, save as `build/glowmend-release.aab`.
4. For every later upload, raise *Version → Code* by 1 (2, 3, …) and set *Version → Name* (1.0.1 …) in **both** presets and in Project Settings → Application → Config → Version (the number shown in Settings).
5. The Android build template targets API 36, which Google Play requires for new apps.

In Play Console:

- Opt in to **Play App Signing** (default for new apps) and upload the `.aab` to **Internal testing** first.
- **App content → Privacy policy:** `https://claude.ai/artifact/VXVpbw7yKv5dZgGsv876Ji#privacy-policy` (the page must be shared publicly first).
- **App content → Ads:** Yes, the app contains ads.
- **App content → Target audience:** choose honestly. If you include children under 13, the app must follow the Families policy (the game already requests child-directed, G-rated ads).
- **Data safety:** the game itself stores progress only on the phone and has no analytics. The AdMob SDK collects *device or other IDs* (advertising ID), *approximate location* (from IP), *app interactions* and *crash logs / diagnostics*, shared with Google for advertising and fraud prevention, encrypted in transit. Google Play Billing handles purchases (*purchase history*). No data can be deleted on request through you beyond Reset Progress, because none is stored on your side.
- **Monetize → In-app products:** create the six products from section 4b with exactly those IDs, then test them from the Internal testing track.

---

## 4. AdMob (rewarded videos and between-level ads)

> **Already installed:** the AdMob plugin by Poing Studios (v5.1.0) is in `addons/admob`, with its
> Android library for Godot 4.7.2 in `addons/admob/android/bin`, and it is enabled in
> `project.godot`. You only need your IDs (steps 1–2 and 6 below) and the App ID setting:
> **Project → Project Settings → General → Admob → General → Android → App Id**.
> If you update Godot, reinstall the library: Project → Tools → AdMob Manager → Android → Download & Install.

The code is ready in `autoload/ads.gd`. The game calls `Ads.show_rewarded("hint")` and gets
`rewarded_finished(placement, earned)`. Ads are always optional: the game never blocks on them.
Until the plugin is installed, nothing is shown on phones; in the editor a fake "video" is
simulated so you can test reward flows (`SIMULATE_ADS_ON_DESKTOP`).

1. **AdMob account**: https://admob.google.com → *Apps → Add app → Android*.
   Copy the **App ID** (looks like `ca-app-pub-1234567890123456~1234567890`).
2. *Ad units → Add ad unit* twice:
   - **Rewarded**, named `glowmend_rewarded`. One unit covers every optional video: hints, +8 light
     when you run out, doubling level coins and daily gifts, and free Shop coins.
   - **Interstitial**, named `glowmend_between_levels`. Shown at most once every 3 finished levels
     and at least 3 minutes apart (never in the first 6 levels).
     Buying **Remove Ads** turns these off for good.
   Copy both **ad unit IDs** (`ca-app-pub-…/…`).
3. **Install the plugin** in Godot: **AssetLib** tab (top) → search **"AdMob"** by *Poing Studios* → Download → Install.
   Then Project → Project Settings → **Plugins** → enable it.
   If it can't fetch the Android libraries: Project → Tools → **AdMob Manager → Android → Download & Install**.
4. Project → Project Settings → General → **Admob → General**: tick *Android → Enabled* and paste your **App ID**.
   (Already set: `ca-app-pub-3102383147900860~8118862156`.)
5. Project → **Install Android Build Template**, and in the Android preset turn on **Use Gradle Build**.
6. Open `config/service_config.gd` and paste your IDs into `ANDROID_REWARDED_UNIT` and
   `ANDROID_INTERSTITIAL_UNIT`.
   Keep `USE_TEST_ADS := true` while developing. Flip it to `false` only for the release build.
7. **Check the plugin API.** `ads.gd` uses the class names from the Poing docs
   (`MobileAds`, `RewardedAdLoader`, `RewardedAdLoadCallback`, `OnUserEarnedRewardListener`,
   `InterstitialAdLoader`, `InterstitialAdLoadCallback`, `FullScreenContentCallback`, `AdRequest`). If a future plugin version renames something,
   that file is the only place to update: https://poingstudios.github.io/godot-admob-plugin/stable/ad_formats/rewarded/

### Children, families and consent (read this)

GLOWMEND appeals to children, so decide your **target age group** in Play Console early:

- If children are in your audience, Google Play's **Families policy** applies. Ads must be
  child-directed: `TAG_FOR_CHILD_DIRECTED_TREATMENT := true` in `service_config.gd` (the default)
  asks AdMob for that. In AdMob also set **Blocking controls → max ad content rating: G**.
- For players in the EU/UK you need a consent message. In AdMob go to **Privacy & messaging →
  GDPR** and create one; the Poing plugin includes Google's User Messaging Platform to show it
  before ads load. Hooking this up is on the list for the build that adds the Hint screen.
- I'm not a lawyer: confirm your setup against Google's Families policy and COPPA / GDPR rules for your markets.

## 4b. Payments: Remove Ads and coin packs (Google Play Billing, PKR)

> **Already installed:** the official GodotGooglePlayBilling plugin (v3.3.0) is in
> `addons/GodotGooglePlayBilling` and enabled. Skip step 1 below.

Real-money items are sold through **Google Play Billing**. On Android that is the only payment
route Google allows for in-app items; players pay with **Google Pay**, a card, or mobile balance
where Google Play offers it in Pakistan. The code is ready in `autoload/billing.gd`. On your Mac,
buying in the Shop grants the item straight away so you can test (`SIMULATE_PURCHASES_ON_DESKTOP`).

**Products** (IDs must match exactly):

| Product ID | Type | Suggested PKR price | Gives |
|---|---|---|---|
| `glowmend_no_ads` | One-time (non-consumable) | Rs 899 | No between-level ads, forever |
| `glowmend_starter` | One-time (non-consumable) | Rs 1,299 | Remove Ads + 2,000 coins + 50 crystals |
| `glowmend_coins_1000` | Consumable | Rs 299 | 1,000 coins |
| `glowmend_coins_5500` | Consumable | Rs 999 | 5,500 coins |
| `glowmend_coins_12000` | Consumable | Rs 1,899 | 12,000 coins |
| `glowmend_crystals_100` | Consumable | Rs 599 | 100 crystals |

1. **Plugin**: install the official **GodotGooglePlayBilling** plugin (Godot 4.2+) following its
   GitHub page, enable it in Project Settings → Plugins, and keep **Use Gradle Build** on.
   Docs: https://docs.godotengine.org/en/stable/tutorials/platform/android/android_in_app_purchases.html
2. **Play Console** (needs a payments profile): your app → **Monetize → Products → In-app products**
   → create each product above. Set the price in **PKR** for Pakistan (Play converts for other
   countries; you can override any). Activate each product.
3. **Testing**: upload a build to the **Internal testing** track, add your Gmail under
   **Settings → License testing**, install from the testing link, then buy: you won't be charged.
4. **Prices in the game** come from Google Play (`Billing.price(id)`), so players see their local
   price. The PKR values in `billing.gd` only show before the store answers.
5. One-time items are **acknowledged** and coin packs are **consumed** automatically; each purchase
   token is granted once. **Restore Purchases** (Shop and Settings) brings back Remove Ads on a new phone.
6. If the plugin renames a signal or method, `billing.gd` is the only file to change.

## 4c. Where the game saves progress

Everything is saved on the phone in one file, `user://glowmend_save.cfg` (a Godot ConfigFile),
written after every finished level, purchase and setting change:

- **Android**: the app's private storage, `/data/data/<your.package.name>/files/glowmend_save.cfg`.
  Only the game can read it; uninstalling the app or "Clear storage" deletes it.
- **Your Mac (editor)**: `~/Library/Application Support/Godot/app_userdata/Glowmend/glowmend_save.cfg`.
  Delete it (or press F9 in the game) to start fresh.

It holds stars, the move-goal and shard marks per level, best times, coins, crystals, hints, daily
gift and challenge streaks, owned and equipped skins and light colours, Remove Ads, settings and
the play history for Stats. Nothing goes to a server. Remove Ads is also recorded by Google Play,
so Restore Purchases works even if the file is lost. Cloud saves (Google Play Games Saved Games)
can be added later if you want progress to follow players to a new phone.

---

## 5. Firebase Analytics

The code is ready in `autoload/analytics.gd`. Every event already logged prints in Godot's
Output panel (`[analytics] home_view {}`), so you can see them before Firebase is connected.

1. https://console.firebase.google.com → **Add project** (keep Google Analytics on).
2. **Add app → Android**, enter the **same package name** as step 3.2, register, then download
   **`google-services.json`** and put it in the root of the `Lumora` folder (next to `project.godot`).
3. **Plugin**: download the latest release of https://github.com/godot-x/firebase and copy its
   `addons/godotx_firebase` folder into `Lumora/addons/`. Then Project Settings → **Plugins** → enable **Godotx Firebase**.
4. Android preset: **Use Gradle Build** on, enable **Firebase Core** and **Analytics**, and set the
   **Firebase / Android config file** to `res://google-services.json` (exact option names: see the plugin's README).
5. **Check it works**: run on the phone, then on your Mac
   ```bash
   adb shell setprop debug.firebase.analytics.app <your.package.name>
   ```
   Open Firebase → Analytics → **DebugView**; events appear within seconds.

**Events logged so far:** `app_open`, `onboarding_step`, `onboarding_skip`, `onboarding_complete`,
`home_view`, `play_pressed`, `daily_reward_claim`, `nav_pressed`, `ad_rewarded_shown`, `ad_rewarded_earned`.

If you'd rather not use Firebase yet, set `ANALYTICS_ENABLED := false` in `service_config.gd`.

---

## 6. Sound

Everything in `assets/audio/` is generated by `tools/sound_synth.py` (original synthesis, no samples), so you own it.

- **Change a sound:** edit its function in the script and run `python3 tools/sound_synth.py` (needs `pip install numpy scipy soundfile`), or simply drop a professional `.ogg` with the **same file name** into `assets/audio/`.
- **Volumes:** music sits on the "Music" bus and everything else on "SFX". `GameState.set_audio(music_on, sfx_on)` mutes them and is saved; the Settings screen will use it.
- **Lumi's voice** is a small wordless "bloop" voice with moods: happy, curious, surprised, cheer, tired, plus three pokes for when she's tapped.

## 7. Swapping placeholders for Blender models

Lumi, the islands and orbs are built from primitives in `world3d/`. When the Blender models are ready:

1. In Blender: keep it low-poly, apply transforms, 1 unit = 1 metre, Lumi about 1.5 m tall, facing **-Y** in Blender (Godot's +Z, towards the camera).
   Export **glTF 2.0 (.glb)** with *Apply Modifiers* on. Put emissive materials on eyes, crystals and orbs (they glow via the bloom).
2. Drop the `.glb` into `assets/models/` (Godot imports it automatically).
3. In `world3d/lumi.gd`, replace the body of `_build()` with `add_child(load("res://assets/models/lumi.glb").instantiate())`.
   For expressions, name the eye meshes `EyeL` / `EyeR` and the arms `ArmL` / `ArmR` in Blender, and point `_eyes`, `_arm_l`, `_arm_r` at them; or use Blender shape keys / an AnimationPlayer.
4. Same idea for `floating_island.gd` (one `.glb` per world theme).

Fonts are Fredoka and Nunito under the SIL Open Font License (`assets/fonts/OFL-*.txt`), fine for commercial games.
