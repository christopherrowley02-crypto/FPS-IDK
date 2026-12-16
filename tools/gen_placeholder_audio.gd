extends SceneTree
## Generates the placeholder movement, weapon and feedback sounds (CC0, made here;
## see docs/ASSETS.md and docs/ASSETS_NEEDED.md).
## Run: godot --headless --path . -s res://tools/gen_placeholder_audio.gd
## Deterministic: the same seed always writes the same file.

const RATE: int = 22050
const OUT_DIR: String = "res://assets/audio/placeholder/"


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	_save(_slide(), "slide.wav")
	_save(_shot(95.0, 0.16, 0.55, 3.2, 11), "shot_mk4.wav")
	_save(_shot(125.0, 0.12, 0.45, 4.0, 12), "shot_h5.wav")
	_save(_shot(62.0, 0.3, 0.75, 2.2, 13), "shot_r700.wav")
	_save(_tail(1.3, 0.05, 21), "shot_tail.wav")
	_save(_tail(0.7, 0.02, 22, 0.9), "shot_distant.wav")
	_save(_clicks([0.0, 0.07], [2600.0, 1500.0], 0.25, 31), "mag_out.wav")
	_save(_clicks([0.0, 0.03], [900.0, 3200.0], 0.22, 32), "mag_in.wav")
	_save(_clicks([0.0, 0.11, 0.24, 0.33], [1800.0, 1200.0, 1400.0, 2400.0], 0.45, 33, 0.25), "bolt.wav")
	_save(_clicks([0.0], [3000.0], 0.08, 34), "dry_fire.wav")
	_save(_rustle(0.28, 41), "weapon_raise.wav")
	_save(_ping([2100.0], 0.05, 0.9, 51), "hit_marker.wav")
	_save(_ping([1760.0, 2640.0, 4100.0], 0.32, 0.8, 52), "hit_head.wav")
	_save(_kill(53), "hit_kill.wav")
	_save(_shot(70.0, 0.2, 0.2, 1.5, 61), "damage_taken.wav")
	_save(_impact(0.12, 0.25, 0.0, 71), "impact_concrete.wav")
	_save(_impact(0.16, 0.06, 0.0, 72), "impact_wood.wav")
	_save(_impact(0.3, 0.3, 3100.0, 73), "impact_metal.wav")
	_save(_thud(74), "impact_flesh.wav")
	_save(_aim(0.2, 0.11, 2300.0, 0.7, 81), "ads_in.wav")
	_save(_aim(0.16, -1.0, 0.0, 0.5, 82), "ads_out.wav")
	quit()


## A gunshot's close layer: a noise crack over a falling low thump. `crack` sets how
## bright the noise is, `decay` how fast it all dies away.
func _shot(thump_hz: float, length: float, crack: float, decay: float, seed_value: int) -> PackedFloat32Array:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var n: int = int(RATE * length * 2.0)
	var out: PackedFloat32Array = []
	out.resize(n)
	var low: float = 0.0
	var phase: float = 0.0
	for i: int in n:
		var t: float = float(i) / RATE
		var white: float = rng.randf_range(-1.0, 1.0)
		low += (white - low) * crack
		var noise_env: float = exp(-t * 60.0 / decay)
		var hz: float = thump_hz * (1.0 + 1.5 * exp(-t * 40.0))
		phase += TAU * hz / RATE
		var thump: float = sin(phase) * exp(-t * 18.0 / decay)
		out[i] = tanh((low * noise_env * 1.6 + thump * 0.9) * clampf(t / 0.0008, 0.0, 1.0)) * 0.95
	return out


## A reverberant tail: dark noise with a slow fade. `delay` silences its start.
func _tail(length: float, delay: float, seed_value: int, darkness: float = 0.8) -> PackedFloat32Array:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var n: int = int(RATE * length)
	var out: PackedFloat32Array = []
	out.resize(n)
	var low: float = 0.0
	var lower: float = 0.0
	for i: int in n:
		var t: float = float(i) / RATE
		low += (rng.randf_range(-1.0, 1.0) - low) * (1.0 - darkness)
		lower += (low - lower) * 0.2
		var env: float = clampf((t - delay) / 0.03, 0.0, 1.0) * pow(1.0 - t / length, 2.5)
		out[i] = lower * env * 3.0
	return out


## Short mechanical clicks at `times`, each a ringing tone at `tones` plus grit.
func _clicks(times: Array, tones: Array, length: float, seed_value: int, scrape: float = 0.0) -> PackedFloat32Array:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var n: int = int(RATE * length)
	var out: PackedFloat32Array = []
	out.resize(n)
	for i: int in n:
		var t: float = float(i) / RATE
		var v: float = rng.randf_range(-1.0, 1.0) * scrape * 0.15 * sin(PI * t / length)
		for k: int in times.size():
			var dt: float = t - float(times[k])
			if dt >= 0.0:
				var env: float = exp(-dt * 90.0)
				v += (sin(TAU * float(tones[k]) * dt) * 0.6 + rng.randf_range(-1.0, 1.0) * 0.5) * env
		out[i] = clampf(v * 0.8, -1.0, 1.0)
	return out


## Cloth and metal brushing: soft band noise swelling and fading.
func _rustle(length: float, seed_value: int) -> PackedFloat32Array:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var n: int = int(RATE * length)
	var out: PackedFloat32Array = []
	out.resize(n)
	var low: float = 0.0
	var band: float = 0.0
	for i: int in n:
		var t: float = float(i) / RATE
		low += (rng.randf_range(-1.0, 1.0) - low) * 0.3
		band += (low - band) * 0.04
		out[i] = (low - band) * sin(PI * t / length) * 1.4
	return out


## Bell-like tones that ring out over `length`.
func _ping(tones: Array, length: float, level: float, seed_value: int) -> PackedFloat32Array:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var n: int = int(RATE * length)
	var out: PackedFloat32Array = []
	out.resize(n)
	for i: int in n:
		var t: float = float(i) / RATE
		var v: float = 0.0
		for k: int in tones.size():
			v += sin(TAU * float(tones[k]) * t) / (k + 1.0)
		var click: float = rng.randf_range(-1.0, 1.0) * exp(-t * 400.0) * 0.4
		out[i] = (v * exp(-t * 6.0 / length) + click) * level * 0.6
	return out


## Kill confirm: a low thump under a falling two-note chime.
func _kill(seed_value: int) -> PackedFloat32Array:
	var thump: PackedFloat32Array = _shot(80.0, 0.2, 0.1, 1.2, seed_value)
	var length: float = 0.42
	var n: int = int(RATE * length)
	var out: PackedFloat32Array = []
	out.resize(n)
	for i: int in n:
		var t: float = float(i) / RATE
		var note: float = 1320.0 if t < 0.12 else 990.0
		var local: float = t if t < 0.12 else t - 0.12
		var chime: float = (sin(TAU * note * t) + 0.4 * sin(TAU * note * 2.0 * t)) * exp(-local * 9.0) * 0.5
		out[i] = tanh(chime + (thump[i] * 0.7 if i < thump.size() else 0.0)) * 0.9
	return out


## A bullet hitting a surface: a noise crack (`grit` sets the dust), with an optional
## ring for metal.
func _impact(length: float, grit: float, ring_hz: float, seed_value: int) -> PackedFloat32Array:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var n: int = int(RATE * length)
	var out: PackedFloat32Array = []
	out.resize(n)
	var low: float = 0.0
	for i: int in n:
		var t: float = float(i) / RATE
		low += (rng.randf_range(-1.0, 1.0) - low) * (0.15 + grit)
		var v: float = low * exp(-t * 35.0) * 1.5
		if ring_hz > 0.0:
			v += sin(TAU * ring_hz * t) * exp(-t * 14.0) * 0.35
		else:
			v += sin(TAU * 140.0 * t) * exp(-t * 40.0) * 0.6
		out[i] = tanh(v) * 0.9
	return out


## A bullet into a body: a dull low thump with a soft, muffled slap.
func _thud(seed_value: int) -> PackedFloat32Array:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var n: int = int(RATE * 0.16)
	var out: PackedFloat32Array = []
	out.resize(n)
	var low: float = 0.0
	for i: int in n:
		var t: float = float(i) / RATE
		low += (rng.randf_range(-1.0, 1.0) - low) * 0.08
		var thump: float = sin(TAU * (95.0 - 40.0 * t / 0.16) * t) * exp(-t * 28.0)
		out[i] = tanh((thump * 1.3 + low * exp(-t * 60.0) * 2.5) * 1.2) * 0.9
	return out


## Bringing a weapon up to the eye: a quick cloth-and-metal brush and, at `click_at`
## seconds (negative: none), the click of it seating at `tone` Hz.
func _aim(length: float, click_at: float, tone: float, level: float, seed_value: int) -> PackedFloat32Array:
	var out: PackedFloat32Array = _rustle(length, seed_value)
	if click_at >= 0.0:
		var click: PackedFloat32Array = _clicks([click_at], [tone], length, seed_value + 100)
		for i: int in out.size():
			out[i] = clampf(out[i] * 0.8 + click[i] * 0.45, -1.0, 1.0)
	for i: int in out.size():
		out[i] *= level
	return out


## A cloth-on-concrete scrape: band-limited noise with a fast attack, a slow fade and
## a falling brightness, 0.6 s.
func _slide() -> PackedFloat32Array:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 20261215
	var n: int = int(RATE * 0.6)
	var out: PackedFloat32Array = []
	out.resize(n)
	var low: float = 0.0
	var band: float = 0.0
	for i: int in n:
		var t: float = float(i) / RATE
		var white: float = rng.randf_range(-1.0, 1.0)
		var brightness: float = lerpf(0.35, 0.08, t / 0.6)
		low += (white - low) * brightness
		band += (low - band) * 0.05
		var grit: float = (low - band) * (1.0 + 0.4 * sin(TAU * 31.0 * t + rng.randf() * 0.3))
		var attack: float = clampf(t / 0.02, 0.0, 1.0)
		var fade: float = pow(1.0 - clampf(t / 0.6, 0.0, 1.0), 1.6)
		out[i] = grit * attack * fade * 1.8
	return out


func _save(samples: PackedFloat32Array, file: String) -> void:
	var data: PackedByteArray = []
	data.resize(samples.size() * 2)
	for i: int in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	var path: String = OUT_DIR + file
	var err: Error = wav.save_to_wav(path)
	print("%s: %s" % [path, error_string(err)])
