extends SceneTree
## Generates the placeholder movement sounds (CC0, made here; see docs/ASSETS.md).
## Run: godot --headless --path . -s res://tools/gen_placeholder_audio.gd
## Deterministic: the same seed always writes the same file.

const RATE: int = 22050
const OUT_DIR: String = "res://assets/audio/placeholder/"


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	_save(_slide(), "slide.wav")
	quit()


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
