class_name WNode
extends Node2D
## A node placed in the game world using the iOS version's coordinates: y points up, and rotation is
## counter-clockwise. `x`, `y` and `zrot` read and write the Godot transform underneath.

var x: float:
	get: return position.x
	set(value): position.x = value

var y: float:
	get: return -position.y
	set(value): position.y = -value

var zrot: float:
	get: return -rotation
	set(value): rotation = -value

var alpha: float:
	get: return modulate.a
	set(value): modulate.a = value


func set_z(value: float) -> void:
	z_index = T.z(value)


func point() -> Vector2:
	return Vector2(x, y)
