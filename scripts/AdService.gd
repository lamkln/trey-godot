extends Node

## AdMob rewarded + interstitial wrapper (Android). No-ops elsewhere.
## Rewarded: Watch to continue. Interstitial: between runs, frequency-capped.

var _rewarded: RewardedAd
var _interstitial: InterstitialAd
var _loading_rewarded := false
var _loading_interstitial := false
var _initialized := false
var _last_interstitial_at_ms := 0
var _runs_since_interstitial := 999
var _just_rewarded := false
var _reward_cb: Callable = Callable()
var _interstitial_cb: Callable = Callable()
var _earned_this_show := false

var _rewarded_fs := FullScreenContentCallback.new()
var _interstitial_fs := FullScreenContentCallback.new()
var _reward_listener := OnUserEarnedRewardListener.new()


func _ready() -> void:
	if OS.get_name() != "Android":
		return
	_rewarded_fs.on_ad_dismissed_full_screen_content = func() -> void:
		_finish_rewarded()
	_rewarded_fs.on_ad_failed_to_show_full_screen_content = func(_err: AdError) -> void:
		_earned_this_show = false
		_finish_rewarded()
	_reward_listener.on_user_earned_reward = func(_item: RewardedItem) -> void:
		_earned_this_show = true
	_interstitial_fs.on_ad_dismissed_full_screen_content = func() -> void:
		_finish_interstitial()
	_interstitial_fs.on_ad_failed_to_show_full_screen_content = func(_err: AdError) -> void:
		_finish_interstitial()
	MobileAds.initialize()
	_initialized = true
	_load_rewarded()
	_load_interstitial()


func is_live() -> bool:
	return OS.get_name() == "Android" and _initialized


func _load_rewarded() -> void:
	if not is_live() or _loading_rewarded:
		return
	if _rewarded:
		_rewarded.destroy()
		_rewarded = null
	_loading_rewarded = true
	var cb := RewardedAdLoadCallback.new()
	cb.on_ad_failed_to_load = func(_err: LoadAdError) -> void:
		_loading_rewarded = false
		push_warning("Trey: rewarded ad failed to load")
	cb.on_ad_loaded = func(ad: RewardedAd) -> void:
		_loading_rewarded = false
		_rewarded = ad
		_rewarded.full_screen_content_callback = _rewarded_fs
	RewardedAdLoader.new().load(AdsConfig.rewarded_unit_id(), AdRequest.new(), cb)


func _load_interstitial() -> void:
	if not is_live() or _loading_interstitial:
		return
	if _interstitial:
		_interstitial.destroy()
		_interstitial = null
	_loading_interstitial = true
	var cb := InterstitialAdLoadCallback.new()
	cb.on_ad_failed_to_load = func(_err: LoadAdError) -> void:
		_loading_interstitial = false
		push_warning("Trey: interstitial ad failed to load")
	cb.on_ad_loaded = func(ad: InterstitialAd) -> void:
		_loading_interstitial = false
		_interstitial = ad
		_interstitial.full_screen_content_callback = _interstitial_fs
	InterstitialAdLoader.new().load(AdsConfig.interstitial_unit_id(), AdRequest.new(), cb)


func show_rewarded(cb: Callable) -> void:
	## cb(earned: bool)
	if not is_live():
		cb.call(false)
		return
	if _rewarded == null:
		_load_rewarded()
		cb.call(false)
		return
	_reward_cb = cb
	_earned_this_show = false
	_rewarded.show(_reward_listener)


func _finish_rewarded() -> void:
	var earned := _earned_this_show
	_earned_this_show = false
	if earned:
		_just_rewarded = true
	if _rewarded:
		_rewarded.destroy()
		_rewarded = null
	var cb := _reward_cb
	_reward_cb = Callable()
	_load_rewarded()
	if cb.is_valid():
		cb.call(earned)


func can_show_interstitial() -> bool:
	if not is_live() or _interstitial == null:
		return false
	if _just_rewarded:
		return false
	if _runs_since_interstitial < AdsConfig.INTERSTITIAL_MIN_RUNS_BETWEEN:
		return false
	var now := Time.get_ticks_msec()
	if _last_interstitial_at_ms > 0:
		var waited := (now - _last_interstitial_at_ms) / 1000.0
		if waited < float(AdsConfig.INTERSTITIAL_MIN_INTERVAL_SEC):
			return false
	return true


func maybe_show_interstitial(cb: Callable) -> void:
	## Called on natural breaks only. Always invokes cb when the ad is done
	## or skipped because of the cap / a missing fill.
	_runs_since_interstitial += 1
	if not can_show_interstitial():
		_just_rewarded = false
		if cb.is_valid():
			cb.call()
		return
	_just_rewarded = false
	_interstitial_cb = cb
	_interstitial.show()


func _finish_interstitial() -> void:
	_last_interstitial_at_ms = Time.get_ticks_msec()
	_runs_since_interstitial = 0
	if _interstitial:
		_interstitial.destroy()
		_interstitial = null
	var cb := _interstitial_cb
	_interstitial_cb = Callable()
	_load_interstitial()
	if cb.is_valid():
		cb.call()
