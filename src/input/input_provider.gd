@abstract
class_name InputProvider
extends RefCounted
## Supplies one PlayerInput per simulation tick: local devices, the network queue,
## a bot or a test script. PlayerBody only ever sees this interface.


@abstract func input_for_tick(tick: int) -> PlayerInput
