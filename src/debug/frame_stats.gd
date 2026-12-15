class_name FrameStats
extends RefCounted
## Rolling window of frame times in milliseconds. Pure data, no engine state,
## so it is unit-tested directly.

var _samples: PackedFloat64Array = []
var _capacity: int = 0
var _count: int = 0
var _head: int = 0


func _init(capacity: int = 120) -> void:
	assert(capacity > 0, "FrameStats capacity must be positive")
	_capacity = capacity
	_samples.resize(capacity)


func push(frame_ms: float) -> void:
	_samples[_head] = frame_ms
	_head = (_head + 1) % _capacity
	_count = mini(_count + 1, _capacity)


func clear() -> void:
	_count = 0
	_head = 0


func count() -> int:
	return _count


func capacity() -> int:
	return _capacity


func average_ms() -> float:
	if _count == 0:
		return 0.0
	var total: float = 0.0
	for i: int in _count:
		total += _samples[i]
	return total / _count


func max_ms() -> float:
	var worst: float = 0.0
	for i: int in _count:
		worst = maxf(worst, _samples[i])
	return worst


## Frame time at percentile `p` in [0, 1] (nearest-rank). 0.99 gives the 99th
## percentile, i.e. the frame time that only 1% of frames exceed.
func percentile_ms(p: float) -> float:
	if _count == 0:
		return 0.0
	var sorted: PackedFloat64Array = _samples.slice(0, _count)
	sorted.sort()
	var rank: int = clampi(ceili(clampf(p, 0.0, 1.0) * _count) - 1, 0, _count - 1)
	return sorted[rank]


## Average FPS over the window.
func average_fps() -> float:
	var avg: float = average_ms()
	return 0.0 if avg <= 0.0 else 1000.0 / avg


## "1% low" FPS: the FPS implied by the 99th-percentile frame time.
func one_percent_low_fps() -> float:
	var p99: float = percentile_ms(0.99)
	return 0.0 if p99 <= 0.0 else 1000.0 / p99
