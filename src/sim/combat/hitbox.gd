class_name Hitbox
extends Area3D
## One hit zone of a soldier or target. Bullets find it with a ray query; it monitors
## nothing and nothing collides with it.

@export var zone: StringName = HitZone.TORSO
@export var health: Health


func _init() -> void:
	monitoring = false
	monitorable = false
	collision_layer = PhysicsLayers.HITBOXES
	collision_mask = 0
