class_name CombatAudioConfig
extends Resource
## Shared gunfight sounds and mix. Each weapon's own sounds are in its WeaponVisuals.
## Values in res://data/presentation/combat_audio.tres.

## The reverb tail layered under every close shot, and the far layer heard from
## shooters beyond distant_from.
@export var shot_tail: AudioStream
@export var distant_shot: AudioStream
## Hit confirmation: body, headshot and kill cues, and damage taken.
@export var hit_marker: AudioStream
@export var hit_head: AudioStream
@export var hit_kill: AudioStream
@export var damage_taken: AudioStream
## Bringing the weapon up to the eye, and lowering it.
@export var ads_in: AudioStream
@export var ads_out: AudioStream

@export_group("Mix (dB)")
@export var shot_volume_db: float = 0.0
@export var tail_volume_db: float = 0.0
@export var mech_volume_db: float = 0.0
@export var hit_volume_db: float = 0.0
@export var hurt_volume_db: float = 0.0
@export var ads_volume_db: float = 0.0

@export_group("Variation and voices")
## Random pitch spread of shots (1.05 = up to 5% up or down).
@export var shot_pitch_variation: float = 1.0
## Voices per sound: how many plays of it can overlap.
@export var polyphony: int = 1

@export_group("Other shooters (3D)")
@export var remote_voices: int = 0
@export var remote_unit_size: float = 0.0
## Close layer fades out and the distant layer in between these distances (metres).
@export var distant_from: float = 0.0
@export var distant_full: float = 0.0
