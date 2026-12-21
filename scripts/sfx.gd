class_name Sfx
extends RefCounted
## Процедурні звуки (поки немає справжніх): дзвін парування, глухий блок, удар по тілу, постріл.

const RATE := 22050
static var cache := {}


static func get_stream(kind: String) -> AudioStreamWAV:
	if cache.has(kind):
		return cache[kind]
	var s: AudioStreamWAV
	match kind:
		"deflect":
			s = _metal([1850.0, 2730.0, 4110.0, 5600.0], 0.55, 7.0, 0.25)
		"block":
			s = _metal([620.0, 1240.0, 1900.0], 0.25, 14.0, 0.5)
		"hit":
			s = _thud(0.18, 140.0, 0.8)
		"broken":
			s = _metal([300.0, 455.0, 910.0], 0.9, 3.5, 0.3)
		"shot":
			s = _thud(0.45, 70.0, 1.0)
		"deathblow":
			s = _thud(0.35, 90.0, 0.6)
		_:
			s = _thud(0.1, 200.0, 0.5)
	cache[kind] = s
	return s


static func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	return w


## Металевий дзвін: кілька негармонійних частот + короткий шумовий удар.
static func _metal(freqs: Array, dur: float, decay: float, noise: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		for k in freqs.size():
			v += sin(TAU * freqs[k] * t) * exp(-t * decay * (1.0 + k * 0.6)) / (k + 1.0)
		v += randf_range(-1.0, 1.0) * noise * exp(-t * 60.0)
		out[i] = v * 0.5
	return _wav(out)


## Глухий удар: низька частота, що падає, + шум.
static func _thud(dur: float, freq: float, noise: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		phase += TAU * freq * (1.0 - t / dur * 0.6) / RATE
		var env := exp(-t * 18.0)
		out[i] = (sin(phase) * 0.8 + randf_range(-1.0, 1.0) * noise * exp(-t * 35.0)) * env * 0.7
	return _wav(out)
