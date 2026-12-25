class_name Sfx
extends RefCounted

## Procedural sound effects, generated once in code (no audio files needed).
## get_stream(name) returns a cached AudioStreamWAV. Names: step, land, jump,
## whoosh (looping, glide), engine (looping, car).
## These are placeholder timbres; they are meant to be tuned by ear on a device.

const RATE := 22050

static var _cache := {}


static func get_stream(sound_name: String) -> AudioStreamWAV:
	if not _cache.has(sound_name):
		_cache[sound_name] = _build(sound_name)
	return _cache[sound_name]


static func _build(sound_name: String) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = sound_name.hash()
	var samples: PackedFloat32Array
	var loops := false
	match sound_name:
		"step":
			samples = _step(rng)
		"land":
			samples = _land(rng)
		"jump":
			samples = _jump(rng)
		"whoosh":
			samples = _whoosh(rng)
			loops = true
		"engine":
			samples = _engine(rng)
			loops = true
		_:
			samples = PackedFloat32Array([0.0])
	return _to_wav(samples, loops)


# One-pole low-pass coefficient for a cutoff frequency.
static func _lp_alpha(cutoff: float) -> float:
	return 1.0 - exp(-TAU * cutoff / float(RATE))


static func _step(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# Short gravel tap: low-passed noise with a fast decay.
	var n := int(0.09 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	var a := _lp_alpha(700.0)
	for i in n:
		var t := float(i) / RATE
		lp += (rng.randf() * 2.0 - 1.0 - lp) * a
		out[i] = lp * exp(-t * 55.0) * 0.8
	return out


static func _land(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# Heavy thud: a falling sine plus a dusty noise crack.
	var n := int(0.4 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	var a := _lp_alpha(450.0)
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var f := 95.0 - 50.0 * minf(t / 0.3, 1.0)
		phase += TAU * f / RATE
		lp += (rng.randf() * 2.0 - 1.0 - lp) * a
		out[i] = sin(phase) * exp(-t * 11.0) * 0.9 + lp * exp(-t * 22.0) * 0.6
	return out


static func _jump(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# Quick rising push of air.
	var n := int(0.2 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	var lp := 0.0
	var a := _lp_alpha(2500.0)
	for i in n:
		var t := float(i) / RATE
		var f := 180.0 + 240.0 * (t / 0.2)
		phase += TAU * f / RATE
		lp += (rng.randf() * 2.0 - 1.0 - lp) * a
		var env := minf(t / 0.01, 1.0) * exp(-t * 14.0)
		out[i] = (sin(phase) * 0.3 + lp * 0.35) * env
	return out


static func _whoosh(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# Air rushing past, looped. The window fades both ends to avoid clicks.
	var n := int(1.5 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var cutoff := 500.0 + 900.0 * (0.5 + 0.5 * sin(TAU * t / 1.5))
		lp += (rng.randf() * 2.0 - 1.0 - lp) * _lp_alpha(cutoff)
		var window := sin(PI * float(i) / float(n))
		out[i] = lp * window * 0.6
	return out


static func _engine(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# Four-stroke style buzz: saw harmonics at whole cycles so the loop is seamless.
	var n := int(0.5 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	var a := _lp_alpha(320.0)
	for i in n:
		var p := float(i) / float(n)  # 0..1 over the loop
		var s1 := _saw(p * 28.0)     # 56 Hz
		var s2 := _saw(p * 56.0)     # 112 Hz
		var s3 := _saw(p * 84.0)     # 168 Hz
		lp += (rng.randf() * 2.0 - 1.0 - lp) * a
		out[i] = s1 * 0.22 + s2 * 0.12 + s3 * 0.06 + lp * 0.08


static func _saw(cycles: float) -> float:
	return 2.0 * (cycles - floorf(cycles)) - 1.0


static func _to_wav(samples: PackedFloat32Array, loops: bool) -> AudioStreamWAV:
	var n := samples.size()
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var v := clampi(int(samples[i] * 32767.0), -32768, 32767)
		data.encode_s16(i * 2, v)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	if loops:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = n
	return wav
