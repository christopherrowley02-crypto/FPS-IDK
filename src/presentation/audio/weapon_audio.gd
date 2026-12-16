class_name WeaponAudio
extends Node
## Gunfight sounds. The local player hears its own weapon in stereo: the shot with a
## tail, magazine out and in, the bolt, raises and dry fire, aiming in and out; the hit cue (body,
## headshot or kill) on the tick a hit is confirmed, and a cue when it is hurt. Other
## watched shooters are heard in 3D at their muzzle, close and distant layers blended
## by distance, so a player can tell where fire comes from.

@export var config: CombatAudioConfig
@export var view_model_config: ViewModelConfig

## Voices of one sound, used in turn so overlapping plays each keep their own pitch.
class Voices:
	var players: Array[AudioStreamPlayer] = []
	var next: int = 0


## The last sound started, for tests.
var last_played: AudioStream

var _voices: Dictionary[AudioStream, Voices] = {}
var _combat: PlayerCombat
var _bolt_left: float = -1.0
var _prev_aim: float = 0.0
## +1 while the aim last went up, -1 while it last went down.
var _aim_dir: int = 0
var _bolt_sound: AudioStream
var _remote: Array[AudioStreamPlayer3D] = []
var _next_remote: int = 0


func _ready() -> void:
	for i: int in config.remote_voices * 2:
		var v: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		v.name = "Remote%d" % i
		v.unit_size = config.remote_unit_size
		add_child(v)
		_remote.append(v)


## Sounds for the local player's weapons and health.
func attach(combat: PlayerCombat, health: Health) -> void:
	_combat = combat
	combat.shot_fired.connect(_on_shot)
	combat.dry_fired.connect(_on_dry_fire)
	combat.reload_started.connect(_on_reload_started)
	combat.magazine_inserted.connect(_on_magazine_inserted)
	combat.weapon_changed.connect(_on_weapon_changed)
	combat.swap_started.connect(func(_slot: int) -> void: _bolt_left = -1.0)
	combat.hit_confirmed.connect(_on_hit)
	health.damaged.connect(func(_info: DamageInfo) -> void: _play(config.damage_taken, config.hurt_volume_db))


## Hears another shooter's shots in 3D.
func watch_remote(combat: PlayerCombat) -> void:
	combat.shot_fired.connect(_on_remote_shot)


## True if `stream` is playing on the local (stereo) players.
func is_playing(stream: AudioStream) -> bool:
	if not _voices.has(stream):
		return false
	for p: AudioStreamPlayer in _voices[stream].players:
		if p.playing:
			return true
	return false


func _process(delta: float) -> void:
	advance(delta)


## Runs the delayed sounds (the bolt) `delta` seconds on, and starts the aim-in or
## aim-out sound when the weapon starts coming up or going down.
func advance(delta: float) -> void:
	if _combat != null:
		var aim: float = _combat.state.aim
		if aim > _prev_aim and _aim_dir <= 0:
			_aim_dir = 1
			_play(config.ads_in, config.ads_volume_db)
		elif aim < _prev_aim and _aim_dir >= 0:
			_aim_dir = -1
			_play(config.ads_out, config.ads_volume_db)
		_prev_aim = aim
	if _bolt_left >= 0.0:
		_bolt_left -= delta
		if _bolt_left < 0.0:
			_play(_bolt_sound, config.mech_volume_db)


func _on_shot(shot: ShotResult) -> void:
	var v: WeaponVisuals = view_model_config.visuals_for(shot.weapon_id)
	if v == null:
		return
	_play(v.shot_sound, config.shot_volume_db, config.shot_pitch_variation)
	_play(config.shot_tail, config.tail_volume_db, config.shot_pitch_variation)
	if v.bolt_sound != null:
		_bolt_sound = v.bolt_sound
		_bolt_left = v.bolt_delay


func _on_dry_fire() -> void:
	var v: WeaponVisuals = _visuals()
	if v != null:
		_play(v.dry_fire_sound, config.mech_volume_db)


func _on_reload_started(_empty: bool) -> void:
	var v: WeaponVisuals = _visuals()
	if v != null:
		_play(v.mag_out_sound, config.mech_volume_db)


func _on_magazine_inserted() -> void:
	var v: WeaponVisuals = _visuals()
	if v != null:
		_play(v.mag_in_sound, config.mech_volume_db)


func _on_weapon_changed(_slot: int) -> void:
	var v: WeaponVisuals = _visuals()
	if v != null:
		_play(v.raise_sound, config.mech_volume_db)


func _on_hit(info: DamageInfo) -> void:
	var cue: AudioStream = config.hit_marker
	if info.killed:
		cue = config.hit_kill
	elif info.zone == HitZone.HEAD:
		cue = config.hit_head
	_play(cue, config.hit_volume_db)


func _on_remote_shot(shot: ShotResult) -> void:
	var v: WeaponVisuals = view_model_config.visuals_for(shot.weapon_id)
	if v == null or _remote.is_empty():
		return
	var listener: Camera3D = get_viewport().get_camera_3d()
	var distance: float = listener.global_position.distance_to(shot.muzzle) if listener != null else 0.0
	var far: float = clampf(inverse_lerp(config.distant_from, config.distant_full, distance), 0.0, 1.0)
	_play_3d(v.shot_sound, shot.muzzle, config.shot_volume_db + linear_to_db(maxf(1.0 - far, 0.001)))
	_play_3d(config.distant_shot, shot.muzzle, config.shot_volume_db + linear_to_db(maxf(far, 0.001)))
	last_played = v.shot_sound


func _play_3d(stream: AudioStream, pos: Vector3, volume_db: float) -> void:
	if stream == null:
		return
	var voice: AudioStreamPlayer3D = _remote[_next_remote]
	_next_remote = (_next_remote + 1) % _remote.size()
	voice.stream = stream
	voice.volume_db = volume_db
	voice.global_position = pos
	voice.play()


func _play(stream: AudioStream, volume_db: float, pitch_variation: float = 1.0) -> void:
	if stream == null:
		return
	var voices: Voices = _voices.get(stream, null) as Voices
	if voices == null:
		voices = Voices.new()
		for i: int in maxi(config.polyphony, 1):
			var player: AudioStreamPlayer = AudioStreamPlayer.new()
			player.name = "Sound%d_%d" % [_voices.size(), i]
			player.stream = stream
			add_child(player)
			voices.players.append(player)
		_voices[stream] = voices
	var voice: AudioStreamPlayer = voices.players[voices.next]
	voices.next = (voices.next + 1) % voices.players.size()
	voice.volume_db = volume_db
	voice.pitch_scale = randf_range(1.0 / pitch_variation, pitch_variation) if pitch_variation > 1.0 else 1.0
	voice.play()
	last_played = stream


func _visuals() -> WeaponVisuals:
	var w: WeaponConfig = _combat.weapon()
	return view_model_config.visuals_for(w.id) if w != null else null
