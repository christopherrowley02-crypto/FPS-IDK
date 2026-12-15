class_name LocalInputProvider
extends InputProvider
## Feeds a PlayerBody from the local player's devices.

var _collector: LocalInputCollector


func _init(collector: LocalInputCollector) -> void:
	_collector = collector


func input_for_tick(tick: int) -> PlayerInput:
	return _collector.build_command(tick)
