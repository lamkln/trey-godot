class_name AdsConfig
extends Object

## The only file to edit when you have real AdMob IDs.
## Until then, official Google TEST units are used (safe for development;
## replace before a Play Store release that serves live ads).

const USE_TEST_ADS := true

const TEST_APP_ID := "ca-app-pub-3940256099942544~3347511713"
const TEST_REWARDED_UNIT_ID := "ca-app-pub-3940256099942544/5224354917"
const TEST_INTERSTITIAL_UNIT_ID := "ca-app-pub-3940256099942544/1033173712"

## Fill these from your AdMob / Play Console app, then set USE_TEST_ADS to false.
const APP_ID := ""
const REWARDED_UNIT_ID := ""
const INTERSTITIAL_UNIT_ID := ""

## Interstitial frequency cap. Shown only on natural breaks
## (End run / back to menu), never immediately after a rewarded continue.
const INTERSTITIAL_MIN_INTERVAL_SEC := 90
const INTERSTITIAL_MIN_RUNS_BETWEEN := 1

const PRIVACY_POLICY_URL := "https://lamkln.github.io/trey-godot/privacy.html"

## Hidden rigging (death bury + secret 10% score bump) is OFF on Android/iOS.
## The web / desktop demo may keep the harvest loop.
static func is_fair_play() -> bool:
	var os := OS.get_name()
	return os == "Android" or os == "iOS"


static func app_id() -> String:
	if USE_TEST_ADS or APP_ID.strip_edges() == "":
		return TEST_APP_ID
	return APP_ID


static func rewarded_unit_id() -> String:
	if USE_TEST_ADS or REWARDED_UNIT_ID.strip_edges() == "":
		return TEST_REWARDED_UNIT_ID
	return REWARDED_UNIT_ID


static func interstitial_unit_id() -> String:
	if USE_TEST_ADS or INTERSTITIAL_UNIT_ID.strip_edges() == "":
		return TEST_INTERSTITIAL_UNIT_ID
	return INTERSTITIAL_UNIT_ID
