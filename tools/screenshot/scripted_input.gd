class_name ScriptedInput
extends InputProvider
## Fixed input for screenshots: the same buttons, move and view every tick, plus
## buttons pressed on the first tick only.

var input: PlayerInput = PlayerInput.new()
var first_tick_buttons: int = 0
var _ticks: int = 0


func input_for_tick(_tick: int) -> PlayerInput:
	var cmd: PlayerInput = input.copy()
	if _ticks == 0:
		cmd.buttons |= first_tick_buttons
	_ticks += 1
	return cmd
