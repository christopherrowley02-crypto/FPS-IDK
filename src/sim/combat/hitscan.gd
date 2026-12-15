class_name Hitscan
extends RefCounted
## Server-side bullet traces (SPEC §4): a ray from the shooter's eye that stops at the
## first hit zone, passes through thin penetrable surfaces at reduced damage, and a
## check that the muzzle itself is not behind cover.

## Metadata key on a collider naming its surface (see CombatConfig.surfaces).
const SURFACE_META: StringName = &"surface"
## Distance a bullet re-enters past an exit point, metres.
const EXIT_NUDGE: float = 0.002
## The muzzle-to-target line may end this close to the target point without counting
## as blocked (the target surface itself), metres.
const MUZZLE_TOLERANCE: float = 0.05


## Everything along a ray from `origin` in unit direction `dir`, nearest first: the
## surfaces hit (marked passed_through if the bullet went on) and, last, the hit zone
## that stopped it, if any. `exclude` keeps the shooter's own body and zones out.
static func trace(space: PhysicsDirectSpaceState3D, origin: Vector3, dir: Vector3, max_range: float,
		exclude: Array[RID], cfg: CombatConfig) -> Array[TraceHit]:
	var hits: Array[TraceHit] = []
	var skip: Array[RID] = exclude.duplicate()
	var end: Vector3 = origin + dir * max_range
	var from: Vector3 = origin
	var multiplier: float = 1.0
	var passed: int = 0
	while true:
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, end,
				PhysicsLayers.WORLD | PhysicsLayers.HITBOXES, skip)
		query.collide_with_areas = true
		var result: Dictionary = space.intersect_ray(query)
		if result.is_empty():
			break
		var hit: TraceHit = TraceHit.new()
		hit.position = result["position"]
		hit.normal = result["normal"]
		hit.distance = origin.distance_to(hit.position)
		hit.damage_multiplier = multiplier
		hit.penetrated = passed
		hits.append(hit)
		var collider: Object = result["collider"]
		var box: Hitbox = collider as Hitbox
		if box != null:
			hit.hitbox = box
			break
		hit.surface = surface_of(collider, cfg)
		var surface: SurfaceConfig = cfg.surface(hit.surface)
		if surface == null or not surface.penetrable or passed >= cfg.max_penetrations:
			break
		var exit_point: Variant = _exit_point(space, hit.position, dir, surface.max_thickness, result["rid"])
		if exit_point == null:
			break
		hit.passed_through = true
		multiplier *= surface.damage_multiplier
		passed += 1
		skip.append(result["rid"])
		from = (exit_point as Vector3) + dir * EXIT_NUDGE
	return hits


## Where a bullet entering `collider_rid` at `entry` leaves it, if the piece is at most
## `max_thickness` thick; null otherwise.
static func _exit_point(space: PhysicsDirectSpaceState3D, entry: Vector3, dir: Vector3, max_thickness: float,
		collider_rid: RID) -> Variant:
	var probe_start: Vector3 = entry + dir * (max_thickness + EXIT_NUDGE)
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(probe_start, entry,
			PhysicsLayers.WORLD)
	var result: Dictionary = space.intersect_ray(query)
	# No hit: the probe started inside the piece, so it is thicker than allowed.
	# Another collider first: something sits right behind it; treat as solid.
	if result.is_empty() or result["rid"] != collider_rid:
		return null
	return result["position"]


static func surface_of(collider: Object, cfg: CombatConfig) -> StringName:
	if collider != null and collider.has_meta(SURFACE_META):
		return StringName(str(collider.get_meta(SURFACE_META)))
	return cfg.default_surface


## The ray result where cover blocks the muzzle; empty if the muzzle is clear. Checks the gun from the eye
## to the muzzle, then the line from the muzzle to `target_point` (where the eye ray
## first hit). Only level geometry blocks.
static func muzzle_block(space: PhysicsDirectSpaceState3D, eye: Vector3, muzzle: Vector3,
		target_point: Vector3) -> Dictionary:
	var to_muzzle: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(eye, muzzle, PhysicsLayers.WORLD)
	var blocked: Dictionary = space.intersect_ray(to_muzzle)
	if not blocked.is_empty():
		return blocked
	var span: float = muzzle.distance_to(target_point)
	if span <= MUZZLE_TOLERANCE:
		return {}
	var stop: Vector3 = muzzle.move_toward(target_point, span - MUZZLE_TOLERANCE)
	var to_target: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(muzzle, stop, PhysicsLayers.WORLD)
	return space.intersect_ray(to_target)
