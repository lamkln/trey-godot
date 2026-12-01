extends Node

## Procedural pops and rising clears. No audio files, no network.

var muted := false
var _player: AudioStreamPlayer

func _ready() -> void:
	_player = AudioStreamPlayer.new()
	_player.bus = "Master"
	add_child(_player)


func set_muted(v: bool) -> void:
	muted = v


func is_muted() -> bool:
	return muted


func place() -> void:
	_play(_tone(320, 0.06, -40, 0.11, 0.0))


func clear(combo: int = 1) -> void:
	var n := clampi(combo, 1, 8)
	var base := 420.0 + float(n - 1) * 70.0
	# Layered chord: root, major third, fifth, slightly staggered.
	_play(_mix([
		_tone(base, 0.14, 0, 0.10, 0.0),
		_tone(base * pow(2.0, 4.0 / 12.0), 0.14, 0, 0.09, 0.04),
		_tone(base * pow(2.0, 7.0 / 12.0), 0.14, 0, 0.08, 0.08),
	]))


func all_clear() -> void:
	_play(_mix([
		_tone(523, 0.16, 0, 0.10, 0.0),
		_tone(659, 0.16, 0, 0.10, 0.07),
		_tone(784, 0.16, 0, 0.10, 0.14),
		_tone(1046, 0.16, 0, 0.09, 0.21),
	]))


func dead() -> void:
	_play(_tone(200, 0.28, -120, 0.11, 0.0))


func tease() -> void:
	_play(_mix([
		_tone(440, 0.08, -30, 0.08, 0.0),
		_tone(330, 0.10, -40, 0.07, 0.08),
	]))


func combo(n: int = 2) -> void:
	var freq := 520.0 + float(mini(n, 8)) * 80.0
	_play(_tone(freq, 0.12, 120, 0.09, 0.0))


func _play(stream: AudioStreamWAV) -> void:
	if muted or stream == null:
		return
	# Overlapping sounds: spawn a short-lived player.
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.finished.connect(p.queue_free)
	add_child(p)
	p.play()


func _tone(freq: float, dur: float, slide: float, gain: float, at: float) -> AudioStreamWAV:
	return _mix([_tone_raw(freq, dur, slide, gain, at)])


func _tone_raw(freq: float, dur: float, slide: float, gain: float, at: float) -> Dictionary:
	return { "freq": freq, "dur": dur, "slide": slide, "gain": gain, "at": at }


func _mix(tones: Array) -> AudioStreamWAV:
	var rate := 22050
	var end_t := 0.0
	for t in tones:
		end_t = maxf(end_t, float(t.at) + float(t.dur) + 0.02)
	var n := int(ceil(end_t * rate)) + 8
	var samples := PackedByteArray()
	samples.resize(n * 2)
	for i in range(n):
		var time := float(i) / float(rate)
		var acc := 0.0
		for t in tones:
			var t0 := float(t.at)
			var t1 := t0 + float(t.dur)
			if time < t0 or time > t1:
				continue
			var u := (time - t0) / float(t.dur)
			var f := float(t.freq)
			if t.slide != 0:
				f = f + float(t.slide) * u
			var env := 1.0
			var attack := 0.012 / maxf(0.02, float(t.dur))
			if u < attack:
				env = u / attack
			else:
				env = 1.0 - (u - attack) / maxf(0.001, 1.0 - attack)
			env = clampf(env, 0.0, 1.0)
			# Soft triangle-ish wave.
			var phase := fmod(f * (time - t0), 1.0)
			var tri := 4.0 * absf(phase - 0.5) - 1.0
			acc += tri * float(t.gain) * env
		var v := int(clampf(acc, -1.0, 1.0) * 32000.0)
		samples[i * 2] = v & 0xFF
		samples[i * 2 + 1] = (v >> 8) & 0xFF
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.stereo = false
	stream.data = samples
	return stream
