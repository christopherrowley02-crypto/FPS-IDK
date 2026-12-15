extends TestCase


func test_empty_window_reports_zero() -> void:
	var s: FrameStats = FrameStats.new(10)
	assert_eq(s.count(), 0)
	assert_eq(s.average_ms(), 0.0)
	assert_eq(s.average_fps(), 0.0)
	assert_eq(s.one_percent_low_fps(), 0.0)


func test_average_and_max() -> void:
	var s: FrameStats = FrameStats.new(10)
	for ms: float in [10.0, 20.0, 30.0]:
		s.push(ms)
	assert_near(s.average_ms(), 20.0, 1e-9)
	assert_near(s.max_ms(), 30.0, 1e-9)
	assert_near(s.average_fps(), 50.0, 1e-9)


func test_window_drops_oldest_samples() -> void:
	var s: FrameStats = FrameStats.new(4)
	for ms: float in [100.0, 1.0, 1.0, 1.0, 1.0]:
		s.push(ms)
	assert_eq(s.count(), 4)
	assert_near(s.max_ms(), 1.0, 1e-9, "the 100 ms sample must have rolled out")


func test_percentile_nearest_rank() -> void:
	var s: FrameStats = FrameStats.new(100)
	for i: int in range(1, 101):
		s.push(float(i))
	assert_near(s.percentile_ms(0.99), 99.0, 1e-9)
	assert_near(s.percentile_ms(0.5), 50.0, 1e-9)
	assert_near(s.percentile_ms(1.0), 100.0, 1e-9)
	assert_near(s.percentile_ms(0.0), 1.0, 1e-9)


func test_one_percent_low_reflects_hitches() -> void:
	var s: FrameStats = FrameStats.new(100)
	for i: int in 98:
		s.push(1000.0 / 60.0)
	s.push(50.0)
	s.push(50.0)
	# Two 50 ms hitches in 100 frames: the 99th percentile frame is a hitch.
	assert_near(s.one_percent_low_fps(), 20.0, 1e-6)
	assert_between(s.average_fps(), 55.0, 60.0)


func test_clear_resets() -> void:
	var s: FrameStats = FrameStats.new(8)
	s.push(5.0)
	s.clear()
	assert_eq(s.count(), 0)
	assert_eq(s.max_ms(), 0.0)
