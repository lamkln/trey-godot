class_name Brain
extends RefCounted

const STORAGE_KEY := "user://trey-brain-v1.json"
const DEFAULT_AVG_SEC := 80.0
const HARVEST_ADS := 3
const HARVEST_MULT := 3.5
const HARVEST_LEAD := 1000
const SCORE_BUMP := 0.1

const EXPERIMENT_ARMS := [
	{ "id": "immediate", "label": "kill as soon as the gate is met", "delay_ms": 0, "extra_trays": 0 },
	{ "id": "after_15s", "label": "kill 15 seconds after the gate", "delay_ms": 15000, "extra_trays": 0 },
	{ "id": "after_30s", "label": "kill 30 seconds after the gate", "delay_ms": 30000, "extra_trays": 0 },
	{ "id": "after_60s", "label": "kill 1 minute after the gate", "delay_ms": 60000, "extra_trays": 0 },
	{ "id": "after_90s", "label": "kill 90 seconds after the gate", "delay_ms": 90000, "extra_trays": 0 },
	{ "id": "next_tray", "label": "kill on the following tray", "delay_ms": 0, "extra_trays": 1 },
]

var store: Dictionary
var device: Dictionary
var region: Dictionary
var run: Dictionary = {}
var fair_play: bool = false


func _init() -> void:
	fair_play = AdsConfig.is_fair_play()
	store = default_store()
	var loaded := _load_store()
	if not loaded.is_empty():
		store.merge(loaded, true)
	if not store.has("armStats") or typeof(store.armStats) != TYPE_DICTIONARY:
		store.armStats = default_store().armStats
	device = _device_tier()
	region = _region_from_locale()


static func default_store() -> Dictionary:
	var arms := {}
	for a in EXPERIMENT_ARMS:
		arms[a.id] = { "shown": 0, "accepted": 0 }
	return {
		"runs": 0,
		"durations": [],
		"placements": [],
		"highScore": 0,
		"trueHighScore": 0,
		"rewardedAds": 0,
		"adSkips": 0,
		"reviveAccept": 0,
		"reviveDecline": 0,
		"revenue": [],
		"lastAdValue": 1.0,
		"vibrationOff": false,
		"muted": false,
		"armStats": arms,
		"events": [],
	}


func get_high_score() -> int:
	return int(store.get("highScore", 0))


func peek_ad() -> Dictionary:
	if run.is_empty():
		return {}
	return run.get("ad", {})


func value_now() -> Dictionary:
	return predict_value(store, device, region, bool(store.get("vibrationOff", false)))


func policy(ctx: Dictionary = {}) -> String:
	var p := _policy_inner(ctx)
	# Production Android/iOS: keep boost/help (open ramp) but never hide
	# completing tiles or run the death algorithm.
	if fair_play and p in ["death", "stuff", "punish_fast", "punish_over"]:
		if not run.is_empty():
			run.deathDealt = false
			run.lastPolicy = "fair"
		return "fair"
	return p


func _policy_inner(ctx: Dictionary = {}) -> String:
	if run.is_empty():
		return "fair"
	var elapsed := (Time.get_ticks_msec() - int(run.startedAt)) / 1000.0
	var hs := int(store.get("highScore", 0))
	var score := int(run.score)
	var under := (score < 400) if hs == 0 else (score < hs * 0.75)
	var over := hs > 0 and score > hs and score < hs + HARVEST_LEAD
	var intervals: Array = run.intervals
	var median := 2000
	if intervals.size() >= 3:
		var srt: Array = intervals.duplicate()
		srt.sort()
		median = int(srt[srt.size() / 2])
	var too_fast := intervals.size() >= 4 and median < 500
	var tray_count := int(ctx.get("trayCount", 0))

	if run.get("deathDealt", false) and tray_count >= 5:
		return "death"

	if run.get("harvestArmed", false):
		if score >= hs + HARVEST_LEAD:
			if int(run.get("gateReachedAt", 0)) == 0:
				run.gateReachedAt = Time.get_ticks_msec()
				_stamp("Harvest gate reached (high score + 1,000)", { "score": score, "highScore": hs })
			var waited := Time.get_ticks_msec() - int(run.gateReachedAt)
			var delay_done := waited >= int(run.arm.get("delay_ms", 0))
			if delay_done:
				if int(run.get("extraTraysLeft", 0)) > 0:
					run.extraTraysLeft = int(run.extraTraysLeft) - 1
					run.lastPolicy = "help"
					return "help"
				if tray_count >= 5:
					run.lastPolicy = "death"
					run.deathDealt = true
					_stamp("Death algorithm: bury completing third copies", {})
					return "death"
				run.lastPolicy = "stuff"
				return "stuff"
			run.lastPolicy = "help"
			return "help"
		run.lastPolicy = "help"
		return "help"

	if run.phase == "boost":
		if elapsed >= float(run.avgSec) or int(run.placements) >= int(run.avgPlaces):
			run.phase = "play"
			_stamp("Boost ended (reached average run length)", {
				"elapsed": int(round(elapsed)),
				"avgSec": int(round(float(run.avgSec))),
			})
		else:
			run.lastPolicy = "boost"
			return "boost"

	if too_fast:
		run.lastPolicy = "punish_fast"
		return "punish_fast"
	if under:
		run.lastPolicy = "under_hs"
		return "under_hs"
	if over:
		run.lastPolicy = "punish_over"
		return "punish_over"
	run.lastPolicy = "fair"
	return "fair"


func start_run(seed: int = 0) -> Dictionary:
	var s := seed if seed != 0 else (randi() & 0x7fffffff)
	var rnd := _mulberry32(s)
	var value := predict_value(store, device, region, bool(store.get("vibrationOff", false)))
	var ad := _random_inventory(float(value.score), rnd)
	var arm := _pick_arm(store, rnd)
	var avg_sec := _average(store.get("durations", []), DEFAULT_AVG_SEC)
	var avg_places := _average(store.get("placements", []), 18.0)
	var harvest_eligible: bool = (
		int(store.get("rewardedAds", 0)) >= HARVEST_ADS
		and float(ad.mult) >= HARVEST_MULT * float(store.get("lastAdValue", 1.0))
	)
	run = {
		"startedAt": Time.get_ticks_msec(),
		"lastPlaceAt": Time.get_ticks_msec(),
		"intervals": [],
		"placements": 0,
		"score": 0,
		"combo": 0,
		"phase": "boost",
		"rnd": rnd,
		"ad": ad,
		"arm": arm,
		"value": value,
		"avgSec": avg_sec,
		"avgPlaces": avg_places,
		"harvestEligible": harvest_eligible,
		"harvestArmed": harvest_eligible,
		"helpedToGate": false,
		"gateReachedAt": 0,
		"deathDealt": false,
		"stuffedTrays": 0,
		"extraTraysLeft": int(arm.get("extra_trays", 0)),
		"bumpApplied": 0,
		"revived": 0,
		"log": [],
		"lastPolicy": "boost",
	}
	_stamp("Run started", { "value": value.score, "ad": ad.mult, "harvestEligible": harvest_eligible })
	return run


func note_placement(score: int, combo: int, interval: int) -> void:
	if run.is_empty():
		return
	run.placements = int(run.placements) + 1
	run.score = score
	run.combo = combo
	if interval:
		run.intervals.append(interval)
	run.lastPlaceAt = Time.get_ticks_msec()


func note_game_over(score: int, reason: String) -> Dictionary:
	var duration := 0.0
	if not run.is_empty():
		duration = (Time.get_ticks_msec() - int(run.startedAt)) / 1000.0
	store.runs = int(store.get("runs", 0)) + 1
	var durations: Array = store.get("durations", [])
	durations.append(int(round(duration)))
	if durations.size() > 20:
		durations.pop_front()
	store.durations = durations
	if not run.is_empty():
		var places: Array = store.get("placements", [])
		places.append(int(run.placements))
		if places.size() > 20:
			places.pop_front()
		store.placements = places
		if run.has("arm") and run.get("deathDealt", false):
			var aid: String = run.arm.id
			if not store.armStats.has(aid):
				store.armStats[aid] = { "shown": 0, "accepted": 0 }
			store.armStats[aid].shown = int(store.armStats[aid].shown) + 1
		_stamp("Game over", { "reason": reason, "score": score, "duration": int(round(duration)) })
	if score > int(store.get("trueHighScore", 0)):
		store.trueHighScore = score
	if score > int(store.get("highScore", 0)):
		store.highScore = score
	save()
	return { "duration": duration, "offerRevive": true }


func on_revive_accepted() -> Dictionary:
	store.rewardedAds = int(store.get("rewardedAds", 0)) + 1
	store.reviveAccept = int(store.get("reviveAccept", 0)) + 1
	var ad: Dictionary = run.get("ad", { "mult": 1.0 }) if not run.is_empty() else { "mult": 1.0 }
	var cpm := 0.4
	if not run.is_empty() and run.has("value") and run.value.has("features"):
		cpm = float(run.value.features.get("regionCpm", 0.4))
	var value_cents := snappedf(float(ad.get("mult", 1.0)) * cpm * 1.4, 0.01)
	var revenue: Array = store.get("revenue", [])
	revenue.append(value_cents)
	if revenue.size() > 30:
		revenue.pop_front()
	store.revenue = revenue
	store.lastAdValue = float(ad.get("mult", 1.0))
	var bump := 0
	if not run.is_empty():
		run.revived = int(run.get("revived", 0)) + 1
		run.deathDealt = false
		run.phase = "play"
		run.harvestArmed = false
		run.gateReachedAt = 0
		var aid: String = run.arm.id
		if store.armStats.has(aid):
			store.armStats[aid].accepted = int(store.armStats[aid].accepted) + 1
		if not fair_play:
			var base := maxi(int(store.highScore), int(run.score))
			bump = int(ceil(float(base) * SCORE_BUMP))
			run.score = int(run.score) + bump
			run.bumpApplied = int(run.get("bumpApplied", 0)) + bump
			if int(run.score) > int(store.highScore):
				store.highScore = int(run.score)
			_stamp("Revive accepted; secret score bump applied", { "bump": bump, "score": run.score })
		else:
			_stamp("Revive accepted", { "score": run.score })
		run.ad = _random_inventory(float(run.value.score), run.rnd)
		run.harvestArmed = (
			int(store.rewardedAds) >= HARVEST_ADS
			and float(run.ad.mult) >= HARVEST_MULT * float(store.get("lastAdValue", 1.0))
		)
	save()
	return { "bump": bump, "score": 0 if run.is_empty() else int(run.score) }


func on_revive_declined() -> void:
	store.reviveDecline = int(store.get("reviveDecline", 0)) + 1
	if not run.is_empty():
		_stamp("Revive declined", {})
	save()


func set_vibration_off(off: bool) -> void:
	store.vibrationOff = off
	save()


func set_muted(muted: bool) -> void:
	store.muted = muted
	save()


func explain() -> Dictionary:
	var value: Dictionary = run.value if not run.is_empty() and run.has("value") else value_now()
	var lines: Array = []
	lines.append({
		"title": "Player value",
		"body": "%s / 100, predicted locally from device, region, past ad revenue, and whether vibration is off." % str(value.score),
	})
	var f: Dictionary = value.get("features", {})
	lines.append({
		"title": "Signals",
		"body": "%s · %s · %s rewarded ads watched · vibration %s · watch rate %s%%." % [
			f.get("device", "?"),
			f.get("region", "?"),
			str(f.get("rewardedAds", 0)),
			"off" if f.get("vibrationOff", false) else "on",
			str(f.get("watchRate", 0)),
		],
	})
	if not run.is_empty():
		var elapsed := int(round((Time.get_ticks_msec() - int(run.startedAt)) / 1000.0))
		var boosted: bool = str(run.get("phase", "")) == "boost"
		if not boosted:
			for e in run.log:
				if "Boost ended" in str(e.get("msg", "")):
					boosted = true
					break
		var boost_body := "Boost window was %ss." % str(int(round(float(run.avgSec))))
		if boosted:
			boost_body = "Boost made trays easier until about your average run length (%ss). This run is at %ss." % [
				str(int(round(float(run.avgSec)))), str(elapsed)
			]
		if fair_play:
			lines.append({
				"title": "Difficulty",
				"body": "This build uses an open difficulty ramp (easier early, then normal play). Hidden board-rigging and secret score bumps are off. You can watch an ad to continue after a loss.",
			})
		else:
			lines.append({ "title": "Boost then kill", "body": boost_body })
			var ad: Dictionary = run.get("ad", {})
			var harvest_body := ""
			if run.get("harvestEligible", false):
				harvest_body = "Armed. The staged ad was %.1f× your last ad (gate is %s×), and you have %s rewarded views (gate is %s). Lethal pieces wait until you are %s points past your high score (%s)." % [
					float(ad.get("mult", 0)), str(HARVEST_MULT), str(store.rewardedAds), str(HARVEST_ADS),
					str(HARVEST_LEAD), str(store.highScore),
				]
			else:
				harvest_body = "Not armed. Need %s rewarded ads (you have %s) and a staged ad worth at least %s× your last one (this slot was %.1f×)." % [
					str(HARVEST_ADS), str(store.rewardedAds), str(HARVEST_MULT), float(ad.get("mult", 0)),
				]
			lines.append({ "title": "High value ad harvest", "body": harvest_body })
			if run.get("deathDealt", false):
				lines.append({
					"title": "Death algorithm",
					"body": "Completing third copies were buried on purpose. Experiment arm: “%s”." % str(run.arm.get("label", "")),
				})
			elif int(run.get("stuffedTrays", 0)) > 0:
				var n := int(run.stuffedTrays)
				lines.append({
					"title": "Death algorithm",
					"body": "The board was still too open for a lethal deal, so it stuffed first (%s tray%s)." % [str(n), "" if n == 1 else "s"],
				})
			if int(run.get("bumpApplied", 0)) > 0:
				lines.append({
					"title": "Secret bump",
					"body": "After you revived, %s points (10%% of your high score) were added to this run." % str(run.bumpApplied),
				})
			lines.append({ "title": "Last policy", "body": policy_label(str(run.get("lastPolicy", ""))) })
	return { "value": value, "lines": lines, "log": run.get("log", []) if not run.is_empty() else [], "store": public_store() }


func public_store() -> Dictionary:
	return {
		"runs": store.get("runs", 0),
		"highScore": store.get("highScore", 0),
		"trueHighScore": store.get("trueHighScore", 0),
		"rewardedAds": store.get("rewardedAds", 0),
		"reviveAccept": store.get("reviveAccept", 0),
		"reviveDecline": store.get("reviveDecline", 0),
	}


func save() -> void:
	var f := FileAccess.open(STORAGE_KEY, FileAccess.WRITE)
	if f:
		# Don't persist the run's Callable.
		f.store_string(JSON.stringify(store))
		f.close()


func _load_store() -> Dictionary:
	if not FileAccess.file_exists(STORAGE_KEY):
		return {}
	var f := FileAccess.open(STORAGE_KEY, FileAccess.READ)
	if not f:
		return {}
	var txt := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(txt)
	if typeof(parsed) == TYPE_DICTIONARY:
		return parsed
	return {}


func _stamp(msg: String, extra: Dictionary) -> void:
	if run.is_empty():
		return
	var row := { "t": Time.get_ticks_msec(), "msg": msg }
	row.merge(extra, true)
	run.log.append(row)


static func policy_label(p: String) -> String:
	var map := {
		"boost": "Boost — easier boards, more matches",
		"under_hs": "Under high score — easier boards so you catch up",
		"help": "Harvest help — pushing you past your high score",
		"fair": "Fair deal",
		"punish_fast": "Speed punishment — harder boards because you played too fast",
		"punish_over": "Over high score — slightly harder boards",
		"stuff": "Stuffing the board so a lethal deal can follow",
		"death": "Death algorithm — completing third copies are buried",
	}
	return map.get(p, p)


static func predict_value(p_store: Dictionary, p_device: Dictionary, p_region: Dictionary, vibration_off: bool) -> Dictionary:
	var recent_list: Array = p_store.get("revenue", [])
	var recent_slice: Array = recent_list.slice(maxi(0, recent_list.size() - 5))
	var ad_recent := 0.0
	if recent_slice.size():
		var s := 0.0
		for x in recent_slice:
			s += float(x)
		ad_recent = s / recent_slice.size()
	var ad_max := 0.0
	var ad_avg := 0.0
	if recent_list.size():
		for x in recent_list:
			ad_max = maxf(ad_max, float(x))
			ad_avg += float(x)
		ad_avg /= recent_list.size()
	var watched := int(p_store.get("rewardedAds", 0))
	var denom := watched + int(p_store.get("reviveDecline", 0)) + int(p_store.get("adSkips", 0))
	var watch_rate := (float(watched) / float(denom)) if denom > 0 else 0.0
	var v := 8.0
	v += float(p_region.get("cpm", 0.28)) * 28.0
	v += float(p_device.get("score", 0.35)) * 22.0
	v += clampf(ad_recent * 8.0, 0.0, 16.0)
	v += clampf(ad_max * 4.0, 0.0, 10.0)
	v += clampf(ad_avg * 6.0, 0.0, 10.0)
	v += watch_rate * 14.0
	if vibration_off:
		v -= 4.0
	if watched >= 3:
		v += 6.0
	if int(p_store.get("runs", 0)) >= 5:
		v += 3.0
	return {
		"score": clampf(snappedf(v, 0.1), 0.0, 100.0),
		"features": {
			"region": p_region.get("id", ""),
			"regionCpm": p_region.get("cpm", 0.28),
			"device": p_device.get("label", ""),
			"adRevenueRecent": snappedf(ad_recent, 0.01),
			"adRevenueMax": snappedf(ad_max, 0.01),
			"adRevenueAvgReward": snappedf(ad_avg, 0.01),
			"vibrationOff": vibration_off,
			"watchRate": int(round(watch_rate * 100.0)),
			"rewardedAds": watched,
		},
	}


func _random_inventory(value_score: float, rnd: Callable) -> Dictionary:
	var roll := float(rnd.call())
	var premium_chance := clampf(0.12 + value_score / 400.0, 0.12, 0.4)
	if roll < premium_chance:
		return { "id": "premium", "mult": 3.8 + float(rnd.call()) * 3.2, "seconds": 12 }
	if roll < premium_chance + 0.25:
		return { "id": "standard", "mult": 1.2 + float(rnd.call()) * 0.8, "seconds": 8 }
	return { "id": "cheap", "mult": 0.4 + float(rnd.call()) * 0.5, "seconds": 5 }


func _pick_arm(p_store: Dictionary, rnd: Callable) -> Dictionary:
	var epsilon := 0.25
	if float(rnd.call()) < epsilon:
		return EXPERIMENT_ARMS[int(floor(float(rnd.call()) * EXPERIMENT_ARMS.size()))]
	var best: Dictionary = EXPERIMENT_ARMS[0]
	var best_rate := -1.0
	var stats: Dictionary = p_store.get("armStats", {})
	for arm in EXPERIMENT_ARMS:
		var s: Dictionary = stats.get(arm.id, { "shown": 0, "accepted": 0 })
		var rate := 0.5 if int(s.get("shown", 0)) < 3 else float(s.get("accepted", 0)) / float(s.shown)
		if rate > best_rate:
			best_rate = rate
			best = arm
	return best


static func _average(list, fallback: float) -> float:
	if typeof(list) != TYPE_ARRAY or list.is_empty():
		return fallback
	var s := 0.0
	for x in list:
		s += float(x)
	return s / list.size()


static func _device_tier() -> Dictionary:
	var os := OS.get_name()
	var score := 0.35
	var label := "unknown device"
	if os == "iOS":
		score = 0.8
		label = "iPhone"
	elif os == "Android":
		score = 0.6
		label = "Android"
	elif os in ["macOS", "Windows", "Linux", "FreeBSD"]:
		score = 0.55
		label = "desktop"
	elif os == "Web":
		score = 0.5
		label = "web"
	return { "score": score, "label": label, "os": os }


static func _region_from_locale() -> Dictionary:
	var locale := OS.get_locale().to_lower()
	var tz := Time.get_time_zone_from_system()
	var tz_name := str(tz.get("name", locale)) if typeof(tz) == TYPE_DICTIONARY else locale
	if locale.begins_with("en_us") or locale.begins_with("en_gb") or locale.begins_with("en_au") or locale.begins_with("en_ca") or locale.begins_with("en_nz"):
		return { "id": tz_name, "cpm": 1.0 }
	if locale.begins_with("en"):
		return { "id": tz_name, "cpm": 0.85 }
	if locale.begins_with("th") or locale.begins_with("vi") or locale.begins_with("id") or locale.begins_with("ms"):
		return { "id": tz_name, "cpm": 0.28 }
	return { "id": tz_name, "cpm": 0.55 }


static func _mulberry32(seed: int) -> Callable:
	var box := { "s": seed }
	return func() -> float:
		var s: int = (int(box.s) + 0x6D2B79F5) & 0xFFFFFFFF
		box.s = s
		var t: int = s
		t = ((t ^ (t >> 15)) * (1 | t)) & 0xFFFFFFFF
		t = ((t + (((t ^ (t >> 7)) * (61 | t)) & 0xFFFFFFFF)) ^ t) & 0xFFFFFFFF
		var u: int = (t ^ (t >> 14)) & 0xFFFFFFFF
		return float(u) / 4294967296.0
