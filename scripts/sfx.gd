class_name Sfx
extends RefCounted

## Procedural sound effects, generated once in code (no audio files needed).
## get_stream(name) returns a cached AudioStreamWAV. Names: step, land, jump,
## whoosh (looping, glide), engine (looping, car), shot, hit, slash, hurt,
## buy (shop coin), smash (wall breaks), repair (ratchet), ram (heavy thud), splash (swimming), click (menus).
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
		"shot":
			samples = _shot(rng)
		"hit":
			samples = _hit(rng)
		"slash":
			samples = _slash(rng)
		"hurt":
			samples = _hurt(rng)
		"buy":
			samples = _buy(rng)
		"smash":
			samples = _smash(rng)
		"repair":
			samples = _repair(rng)
		"ram":
			samples = _ram(rng)
		"splash":
			samples = _splash(rng)
		"click":
			samples = _click(rng)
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
	return out


static func _saw(cycles: float) -> float:
	return 2.0 * (cycles - floorf(cycles)) - 1.0


static func _shot(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# Magic bolt: a falling chirp with a little sparkle.
	var n := int(0.12 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		phase += TAU * (900.0 - 600.0 * (t / 0.12)) / RATE
		out[i] = (sin(phase) * 0.5 + (rng.randf() * 2.0 - 1.0) * 0.1) * exp(-t * 18.0)
	return out


static func _hit(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# Short thump on impact.
	var n := int(0.1 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	var a := _lp_alpha(1200.0)
	for i in n:
		var t := float(i) / RATE
		lp += (rng.randf() * 2.0 - 1.0 - lp) * a
		out[i] = (lp + sin(TAU * 160.0 * t) * 0.5) * exp(-t * 35.0)
	return out


static func _slash(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# Blade swoosh: noise whose brightness rises through the swing.
	var n := int(0.18 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		lp += (rng.randf() * 2.0 - 1.0 - lp) * _lp_alpha(400.0 + 2500.0 * (t / 0.18))
		out[i] = lp * sin(PI * t / 0.18) * 0.8
	return out


static func _hurt(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# Low falling square tone when the hero takes damage.
	var n := int(0.25 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		phase += TAU * (220.0 - 110.0 * (t / 0.25)) / RATE
		var sq := 1.0 if sin(phase) > 0.0 else -1.0
		out[i] = sq * 0.25 * exp(-t * 8.0)
	return out


## Plays a positional one-shot sound. parent must be in the tree; the player frees itself when done.
static func _buy(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# Two bright coin pings, a fifth apart.
	var n := int(0.22 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var f := 988.0 if t < 0.08 else 1319.0
		var local := t if t < 0.08 else t - 0.08
		out[i] = sin(TAU * f * t) * exp(-local * 22.0) * 0.4
	return out


static func _smash(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# Low crunch: noise through a falling filter, then a short thump.
	var n := int(0.4 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var a := _lp_alpha(2200.0 * exp(-t * 6.0) + 120.0)
		lp += ((rng.randf() * 2.0 - 1.0) - lp) * a
		out[i] = lp * exp(-t * 7.0) * 0.8 + sin(TAU * 60.0 * t) * exp(-t * 14.0) * 0.5
	return out


static func _repair(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# Ratchet: a run of short clicks, each a little louder.
	var n := int(0.5 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var tick := fposmod(t, 0.075)
		out[i] = (rng.randf() * 2.0 - 1.0) * exp(-tick * 160.0) * 0.35 * (1.0 + t * 0.6)
	return out


static func _ram(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# Heavy thud with a rising engine growl.
	var n := int(0.35 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var a := _lp_alpha(500.0)
		lp += ((rng.randf() * 2.0 - 1.0) - lp) * a
		out[i] = lp * exp(-t * 9.0) * 0.7 + sin(TAU * (70.0 + 90.0 * t) * t) * exp(-t * 5.0) * 0.4
	return out


static func _splash(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# Soft water noise that rises then fades.
	var n := int(0.3 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var a := _lp_alpha(900.0 + 2000.0 * t / 0.3)
		lp += ((rng.randf() * 2.0 - 1.0) - lp) * a
		out[i] = lp * sin(PI * t / 0.3) * 0.5
	return out


static func _click(_rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(0.03 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		out[i] = sin(TAU * 1500.0 * t) * exp(-t * 180.0) * 0.3
	return out


## Plays a menu or HUD sound without a position (not 3D).
static func play_ui(parent: Node, sound_name: String) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = get_stream(sound_name)
	p.bus = "SFX"
	parent.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


static func play_at(parent: Node, sound_name: String, pos: Vector3, pitch_var: float = 0.08, volume_db: float = 0.0) -> void:
	var p := AudioStreamPlayer3D.new()
	p.stream = get_stream(sound_name)
	p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	p.volume_db = volume_db
	p.bus = "SFX"
	p.unit_size = 6.0
	p.max_distance = 40.0
	parent.add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()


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
