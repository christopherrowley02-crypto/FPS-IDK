class_name PhysicsLayers
extends RefCounted
## Collision layer bits, named in project.godot [layer_names].

## Level geometry: blocks movement and bullets.
const WORLD: int = 1 << 0
## Player movement bodies.
const PLAYERS: int = 1 << 1
## Hit zones (Area3D): only bullets query them; nothing collides with them.
const HITBOXES: int = 1 << 2
