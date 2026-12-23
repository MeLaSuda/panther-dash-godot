class_name GraveFissure
extends Node2D
## A fixed, jagged opening that widens from the centre. Also used upside down in the cave roof.

var opening := 0.0:
	set(value):
		opening = value
		queue_redraw()

func _draw() -> void:
	if opening <= 0.001:
		return
	var rim := PackedVector2Array([Vector2(-65, -1), Vector2(-49, -10), Vector2(-23, -8), Vector2(-10, -14), Vector2(16, -11), Vector2(36, -13), Vector2(66, -4), Vector2(56, 7), Vector2(25, 13), Vector2(2, 10), Vector2(-30, 14), Vector2(-54, 7)])
	var hole := PackedVector2Array([Vector2(-57, -1), Vector2(-41, -6), Vector2(-22, -5), Vector2(-9, -10), Vector2(15, -7), Vector2(34, -9), Vector2(57, -2), Vector2(48, 4), Vector2(25, 9), Vector2(1, 6), Vector2(-29, 10), Vector2(-48, 4)])
	var mask := PackedVector2Array()
	for i in 32:
		var angle := TAU * i / 32.0
		mask.append(Vector2(cos(angle) * 78.0 * opening, sin(angle) * 24.0 * sqrt(opening)))
	for piece in Geometry2D.intersect_polygons(rim, mask):
		draw_colored_polygon(piece, Color("594232"))
	for piece in Geometry2D.intersect_polygons(hole, mask):
		draw_colored_polygon(piece, Color("100c0b"))
	if opening > 0.82:
		var crack := smoothstep(0.82, 1.0, opening)
		for side in [-1.0, 1.0]:
			var root := Vector2(side * 57.0, -1.0)
			var tip := root + Vector2(side * 36.0, -4.0 if side < 0 else 4.0) * crack
			draw_polyline(PackedVector2Array([root, root.lerp(tip, 0.55) + Vector2(0, -3), tip]), Color("241912"), 2.0)
