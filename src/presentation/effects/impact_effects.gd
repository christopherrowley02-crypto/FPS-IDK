class_name ImpactEffects
extends Node3D
## Shot effects for every watched shooter, all pooled: bullet holes and tracers are
## one MultiMesh each (one draw call). Each impact fires a few one-shot bursts (a
## glint, dust that blooms, chips off concrete and wood, sparks off metal; a body hit sprays out
## of the far side with falling drops and a thud). Other shooters' muzzle flashes are
## a few quads, impact sounds a few 3D voices. Reads ShotResults; never touches the
## simulation.

@export var config: EffectsConfig

## A few emitters of one ParticleBurst, used in turn.
class BurstPool:
	var burst: ParticleBurst
	var emitters: Array[CPUParticles3D] = []
	var next: int = 0
	## Bursts fired so far and the colour of the last one, for tests.
	var fired: int = 0
	var last_color: Color = Color(0, 0, 0, 0)

	## Fires along `direction` at `pos`, tinted `color`, `size` times the usual size.
	func fire(pos: Vector3, direction: Vector3, color: Color, size: float = 1.0) -> void:
		if emitters.is_empty() or direction.length_squared() < 1e-8:
			return
		var p: CPUParticles3D = emitters[next]
		next = (next + 1) % emitters.size()
		var d: Vector3 = direction.normalized()
		var up: Vector3 = Vector3.RIGHT if absf(d.y) > 0.99 else Vector3.UP
		p.global_transform = Transform3D(Basis.looking_at(-d, up), pos)
		p.color = color
		p.scale_amount_min = size
		p.scale_amount_max = size
		p.restart()
		fired += 1
		last_color = color

## Where the local player's tracers start (the first-person muzzle), or null.
var view_model: ViewModel
## Live counts, for tests and the debug overlay.
var hole_count: int = 0
var tracer_count: int = 0
var last_puff_color: Color = Color.WHITE
var last_sound: AudioStream
## Burst pools, for tests: dust, debris, sparks, impact_flash, body_mist, body_drops.
var bursts: Dictionary[StringName, BurstPool] = {}

var _holes: MultiMesh
## Copy of the hole placements (the renderer's buffer is write-only in practice).
var _hole_transforms: Array[Transform3D] = []
var _next_hole: int = 0
var _tracers: MultiMesh
var _tracer_list: Array[Dictionary] = []
var _flashes: Array[MeshInstance3D] = []
var _flash_left: PackedFloat32Array = PackedFloat32Array()
var _next_flash: int = 0
var _voices: Array[AudioStreamPlayer3D] = []
var _next_voice: int = 0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	top_level = true
	global_transform = Transform3D.IDENTITY
	_holes = _multimesh(EffectMeshes.hole_quad(), config.max_holes, "BulletHoles")
	_hole_transforms.resize(maxi(config.max_holes, 0))
	_tracers = _multimesh(EffectMeshes.tracer_box(), config.max_tracers, "Tracers")
	for i: int in config.max_tracers:
		_tracers.set_instance_color(i, config.tracer_color)
	for id: StringName in [&"dust", &"debris", &"sparks", &"impact_flash", &"body_mist", &"body_drops"]:
		var pool: BurstPool = BurstPool.new()
		pool.burst = config.get(id) as ParticleBurst
		if pool.burst != null:
			for i: int in pool.burst.pool:
				var p: CPUParticles3D = pool.burst.build("%s%d" % [id, i])
				add_child(p)
				pool.emitters.append(p)
		bursts[id] = pool
	var flash_mesh: QuadMesh = EffectMeshes.flash_quad()
	for i: int in config.flash_pool:
		var f: MeshInstance3D = MeshInstance3D.new()
		f.name = "Flash%d" % i
		f.mesh = flash_mesh
		f.visible = false
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		f.scale = Vector3.ONE * config.flash_size
		add_child(f)
		_flashes.append(f)
		_flash_left.append(0.0)
	for i: int in config.impact_voices:
		var v: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		v.name = "Impact%d" % i
		v.volume_db = config.impact_volume_db
		v.unit_size = config.impact_unit_size
		add_child(v)
		_voices.append(v)


## Shows effects for `combat`'s shots. `local`: the first-person player (tracers from
## the view model's muzzle, no world flash).
func watch(combat: PlayerCombat, local: bool) -> void:
	combat.shot_fired.connect(_on_shot.bind(local))


## Placement of bullet hole `index` (in the order they were made, until reused).
func hole_transform(index: int) -> Transform3D:
	return _hole_transforms[index]


## Removes every hole and tracer (level reset).
func clear() -> void:
	hole_count = 0
	_next_hole = 0
	_holes.visible_instance_count = 0
	_tracer_list.clear()
	tracer_count = 0
	_tracers.visible_instance_count = 0


func _process(delta: float) -> void:
	advance(delta)


## Moves tracers and expires flashes by `delta` seconds.
func advance(delta: float) -> void:
	var kept: Array[Dictionary] = []
	for t: Dictionary in _tracer_list:
		t["age"] = float(t["age"]) + delta
		if _tracer_tail(t) < float(t["length"]):
			kept.append(t)
	_tracer_list = kept
	for i: int in _tracer_list.size():
		_tracers.set_instance_transform(i, _tracer_transform(_tracer_list[i]))
	tracer_count = _tracer_list.size()
	_tracers.visible_instance_count = tracer_count
	for i: int in _flashes.size():
		_flash_left[i] -= delta
		_flashes[i].visible = _flash_left[i] > 0.0


func _on_shot(shot: ShotResult, local: bool) -> void:
	var start: Vector3 = view_model.muzzle_position() if local and view_model != null else shot.muzzle
	if not local:
		_flash(shot.muzzle)
	var every: int = maxi(config.tracer_every, 1)
	var index: int = shot.request.index if shot.request != null else 0
	if index % every == 0 and start.distance_to(shot.end_point) >= config.tracer_min_distance:
		_add_tracer(start, shot.end_point)
	for hit: TraceHit in shot.hits:
		if hit.hitbox != null:
			_body_hit(hit, shot.direction)
			continue
		var style: ImpactStyle = config.style_for(hit.surface)
		if style.leaves_hole:
			_add_hole(hit.position, hit.normal, style.hole_color)
		_puff(hit.position, hit.normal, style)
		var glint: BurstPool = bursts[&"impact_flash"]
		glint.fire(hit.position + hit.normal * config.hole_lift * 4.0, hit.normal, glint.burst.color)
		if style.debris:
			bursts[&"debris"].fire(hit.position, hit.normal, style.debris_color)
		if style.sparks:
			var sparks: BurstPool = bursts[&"sparks"]
			var bounce: Vector3 = shot.direction.bounce(hit.normal)
			sparks.fire(hit.position, hit.normal + bounce, sparks.burst.color)
		_play(style.sound, hit.position)


## A bullet into a body: a puff back towards the shooter, a spray and drops out of
## the far side (bigger for headshots) and a thud.
func _body_hit(hit: TraceHit, direction: Vector3) -> void:
	var style: ImpactStyle = config.flesh_style
	_puff(hit.position, -direction, style)
	var size: float = config.head_burst_scale if hit.hitbox.zone == HitZone.HEAD else 1.0
	bursts[&"body_mist"].fire(hit.position, direction, style.puff_color, size)
	bursts[&"body_drops"].fire(hit.position, direction, style.puff_color, size)
	_play(style.sound, hit.position)


func _add_hole(pos: Vector3, normal: Vector3, color: Color) -> void:
	if config.max_holes <= 0:
		return
	var up: Vector3 = Vector3.RIGHT if absf(normal.y) > 0.99 else Vector3.UP
	var basis: Basis = Basis.looking_at(-normal, up) * Basis(Vector3.BACK, randf() * TAU)
	basis = basis.scaled_local(Vector3.ONE * config.hole_size * randf_range(0.85, 1.15))
	var placed: Transform3D = Transform3D(basis, pos + normal * config.hole_lift)
	_holes.set_instance_transform(_next_hole, placed)
	_hole_transforms[_next_hole] = placed
	_holes.set_instance_color(_next_hole, color)
	_next_hole = (_next_hole + 1) % config.max_holes
	hole_count = mini(hole_count + 1, config.max_holes)
	_holes.visible_instance_count = hole_count


func _add_tracer(from: Vector3, to: Vector3) -> void:
	if config.max_tracers <= 0:
		return
	if _tracer_list.size() >= config.max_tracers:
		_tracer_list.pop_front()
	_tracer_list.append({"from": from, "dir": from.direction_to(to), "length": from.distance_to(to), "age": 0.0})
	var i: int = _tracer_list.size() - 1
	_tracers.set_instance_transform(i, _tracer_transform(_tracer_list[i]))
	tracer_count = _tracer_list.size()
	_tracers.visible_instance_count = tracer_count


func _tracer_tail(t: Dictionary) -> float:
	return float(t["age"]) * config.tracer_speed - config.tracer_length


func _tracer_transform(t: Dictionary) -> Transform3D:
	var total: float = float(t["length"])
	var head: float = minf(float(t["age"]) * config.tracer_speed + config.tracer_length * 0.5, total)
	var tail: float = clampf(_tracer_tail(t), 0.0, head)
	var dir: Vector3 = t["dir"]
	var from: Vector3 = t["from"]
	var up: Vector3 = Vector3.RIGHT if absf(dir.y) > 0.99 else Vector3.UP
	var basis: Basis = Basis.looking_at(dir, up).scaled_local(Vector3(config.tracer_width, config.tracer_width,
			maxf(head - tail, 0.001)))
	return Transform3D(basis, from + dir * (head + tail) * 0.5)


func _puff(pos: Vector3, normal: Vector3, style: ImpactStyle) -> void:
	if style == null:
		return
	bursts[&"dust"].fire(pos, normal, style.puff_color)
	last_puff_color = style.puff_color


func _flash(pos: Vector3) -> void:
	if _flashes.is_empty():
		return
	var f: MeshInstance3D = _flashes[_next_flash]
	_flash_left[_next_flash] = config.flash_time
	_next_flash = (_next_flash + 1) % _flashes.size()
	f.global_position = pos
	f.visible = true


func _play(stream: AudioStream, pos: Vector3) -> void:
	if stream == null or _voices.is_empty():
		return
	var v: AudioStreamPlayer3D = _voices[_next_voice]
	_next_voice = (_next_voice + 1) % _voices.size()
	v.stream = stream
	v.global_position = pos
	v.play()
	last_sound = stream


func _multimesh(mesh: Mesh, count: int, node_name: String) -> MultiMesh:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = maxi(count, 0)
	mm.visible_instance_count = 0
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.name = node_name
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return mm
