class_name MovementAudio
extends Node
## Movement sounds for the local player: the slide scrape starts with the slide and
## fades out when it ends.

@export var slide_stream: AudioStream
## Seconds the slide sound takes to fade out when the slide ends.
@export var fade_out_time: float = 0.0

var _slide: AudioStreamPlayer
var _fade: Tween


func _ready() -> void:
	_slide = AudioStreamPlayer.new()
	_slide.name = "Slide"
	_slide.stream = slide_stream
	_slide.bus = &"Master"
	add_child(_slide)


func attach(body: PlayerBody) -> void:
	body.slide_started.connect(_on_slide_started)
	body.slide_ended.connect(func(_cancelled: bool) -> void: _stop_slide())


func is_slide_playing() -> bool:
	return _slide.playing


func _on_slide_started() -> void:
	if _fade != null:
		_fade.kill()
	_slide.volume_db = 0.0
	_slide.play()


func _stop_slide() -> void:
	if not _slide.playing:
		return
	_fade = create_tween()
	_fade.tween_property(_slide, ^"volume_db", -40.0, fade_out_time)
	_fade.tween_callback(_slide.stop)
