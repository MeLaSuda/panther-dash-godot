class_name IntroSaucer
extends Node2D
## Hovering saucer with a sliding hull panel and deployable rope ladder.

const HOVER_HEIGHT := 211.0
const HATCH_FOOT := Vector2(-100, 13)
const LADDER_FOOT_X := -100.0
const STEP_COUNT := 7
const REACTOR_CENTER := Vector2(0, 81)
const HULL_SCALE := 700.0 / 600.0
const HULL_ORIGIN := Vector2(-350.0, 105.0 - 316.0 * HULL_SCALE)
# Trace the complete slanted panel and its rounded left edge from the reference.
const HATCH_SOURCE := [Vector2(112, 165), Vector2(161, 153), Vector2(233, 152), Vector2(240, 156), Vector2(253, 189), Vector2(266, 229), Vector2(235, 234), Vector2(175, 240), Vector2(143, 211), Vector2(123, 184)]

var stairs: Node2D
var stair_treads: Array[Node2D] = []
var ladder_ropes: Array[Line2D] = []
var door: Polygon2D
var hatch_opening: Polygon2D
var hatch_glow: Polygon2D
var hatch_points := PackedVector2Array()
var door_halo: Sprite2D
var reactor_glow: Sprite2D
var hover_column: Sprite2D
var entry_light: Sprite2D
var reactor_sparks: CPUParticles2D
var engine_arc: Line2D
var smoke := ExhaustSmoke.new()
var steam_clock := 0.0


func _init() -> void:
	z_index = T.z(14)
	# The original large UFO artwork from Marco's Unity project.
	var hull := Art.sprite(Art.tex("intro/ufo-revised"))
	hull.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hull.centered = false
	hull.scale = Vector2.ONE * HULL_SCALE
	hull.position = HULL_ORIGIN
	add_child(hull)

	for point in HATCH_SOURCE:
		hatch_points.append(HULL_ORIGIN + point * HULL_SCALE)
	var bounds := Rect2(hatch_points[0], Vector2.ZERO)
	for point in hatch_points:
		bounds = bounds.expand(point)
	var middle := bounds.get_center()
	# The aperture exactly follows the original plate seam; the closed hull stays untouched.
	hatch_opening = Polygon2D.new()
	hatch_opening.polygon = hatch_points
	hatch_opening.color = Color("242936")
	hatch_opening.antialiased = true
	hatch_opening.z_index = 1
	add_child(hatch_opening)
	hatch_glow = Polygon2D.new()
	var glow_bounds := bounds.grow(22.0)
	hatch_glow.polygon = PackedVector2Array([glow_bounds.position, Vector2(glow_bounds.end.x, glow_bounds.position.y), glow_bounds.end, Vector2(glow_bounds.position.x, glow_bounds.end.y)])
	hatch_glow.color = Color.WHITE
	var light_material := ShaderMaterial.new()
	light_material.shader = preload("res://shaders/intro_hatch_aperture.gdshader")
	light_material.set_shader_parameter("contour", hatch_points)
	hatch_glow.material = light_material
	hatch_glow.z_index = 2
	add_child(hatch_glow)

	# A diffuse halo softens the light at the real opening; no hard-edged fan.
	door_halo = _make_light(Vector2(255, 170), middle, false)
	door_halo.z_index = 2

	# The moving hatch uses the original metal texture and rivets rather than a separate door graphic.
	door = Polygon2D.new()
	door.texture = hull.texture
	door.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	door.uv = PackedVector2Array(HATCH_SOURCE)
	door.z_index = 3
	add_child(door)

	stairs = Node2D.new()
	stairs.position = HATCH_FOOT
	stairs.z_index = 4
	var stride := Vector2(0, (HOVER_HEIGHT - HATCH_FOOT.y) / STEP_COUNT)
	for side in [-1.0, 1.0]:
		var rope := Line2D.new()
		rope.width = 4.0
		rope.default_color = Color("d5b17b")
		rope.antialiased = false
		rope.position.x = side * 22.0
		stairs.add_child(rope)
		ladder_ropes.append(rope)
	for i in STEP_COUNT:
		var tread := Node2D.new()
		tread.position = stride * (i + 1)
		stairs.add_child(tread)
		_block(tread, Color("503927"), Vector2.ZERO, Vector2(48, 8))
		_block(tread, Color("b78955"), Vector2(0, -2), Vector2(42, 4))
		for side in [-1.0, 1.0]:
			_block(tread, Color("e4c28d"), Vector2(side * 22.0, 0), Vector2(6, 8))
		stair_treads.append(tread)
	add_child(stairs)
	set_stairs(0.0, HOVER_HEIGHT - HATCH_FOOT.y)

	# The white reactor is centred on the original dark oval beneath the hull.
	# Its halo and short downward column fade softly before their quad boundaries.
	reactor_glow = _make_light(Vector2(370, 68), REACTOR_CENTER, false)
	(reactor_glow.material as ShaderMaterial).set_shader_parameter("reactor", true)
	reactor_glow.z_index = 2
	hover_column = _make_light(Vector2(310, 120), REACTOR_CENTER + Vector2(0, 60), true)
	hover_column.z_index = 1
	# A stationary white light curtain in front of the hatch, composited over
	# the returning climber. It belongs to the ship and never fades the actor.
	entry_light = Art.rect(Color.WHITE, bounds.size.x, bounds.size.y)
	entry_light.position = middle
	var entry_material := ShaderMaterial.new()
	entry_material.shader = preload("res://shaders/intro_entry_curtain.gdshader")
	var uv_contour := PackedVector2Array()
	for point in hatch_points:
		uv_contour.append((point - bounds.position) / bounds.size)
	entry_material.set_shader_parameter("contour", uv_contour)
	entry_light.material = entry_material
	entry_light.z_as_relative = false
	entry_light.z_index = T.z(17)
	entry_light.hide()
	add_child(entry_light)

	reactor_sparks = CPUParticles2D.new()
	reactor_sparks.position = REACTOR_CENTER + Vector2(0, 10)
	reactor_sparks.amount = 28
	reactor_sparks.lifetime = 0.48
	reactor_sparks.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	reactor_sparks.emission_rect_extents = Vector2(132, 8)
	reactor_sparks.direction = Vector2.DOWN
	reactor_sparks.spread = 65.0
	reactor_sparks.gravity = Vector2(0, 80)
	reactor_sparks.initial_velocity_min = 25.0
	reactor_sparks.initial_velocity_max = 145.0
	reactor_sparks.scale_amount_min = 0.40
	reactor_sparks.scale_amount_max = 1.0
	reactor_sparks.texture = Art.white
	reactor_sparks.color = Color("bdf8ff")
	reactor_sparks.z_index = 3
	reactor_sparks.local_coords = false
	reactor_sparks.emitting = false
	add_child(reactor_sparks)
	engine_arc = Line2D.new()
	engine_arc.width = 2.0
	engine_arc.default_color = Color("a5edff")
	engine_arc.z_index = 3
	engine_arc.hide()
	add_child(engine_arc)
	set_hatch(0.0)
	smoke.z_index = T.z(15)


func _make_light(dimensions: Vector2, at: Vector2, column: bool) -> Sprite2D:
	var glow := Art.rect(Color.WHITE, dimensions.x, dimensions.y)
	glow.position = at
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/intro_hover_glow.gdshader")
	material.set_shader_parameter("column", column)
	glow.material = material
	add_child(glow)
	return glow


func animate(dt: float, elapsed: float, door_amount: float, ladder_amount: float, power: float, hatch_steam: float, floor_y: float) -> void:
	set_hatch(door_amount)
	entry_light.visible = door_amount > 0.05
	entry_light.modulate.a = smoothstep(0.05, 0.36, door_amount)
	var ladder_length := maxf(0.0, floor_y - position.y - HATCH_FOOT.y - 2.0)
	set_stairs(ladder_amount, ladder_length)
	(door_halo.material as ShaderMaterial).set_shader_parameter("strength", door_amount * 0.60)
	for light in [reactor_glow, hover_column]:
		var material := light.material as ShaderMaterial
		material.set_shader_parameter("strength", minf(1.0, power * 1.8) if light == reactor_glow else power * 0.46)
		material.set_shader_parameter("time", elapsed)
	# Keep the halo anchored to the aperture and vary only the length of its soft plume.
	var column_length := clampf(floor_y - position.y - REACTOR_CENTER.y, 0.0, 155.0)
	hover_column.scale.y = maxf(1.0, column_length) / hover_column.texture.get_height()
	hover_column.position.y = REACTOR_CENTER.y + column_length * 0.5

	reactor_sparks.emitting = power > 0.40
	engine_arc.visible = power > 0.40 and fposmod(elapsed * 4.1, 1.0) < 0.23
	if engine_arc.visible:
		var x := sin(elapsed * 7.3) * 112.0
		var point := REACTOR_CENTER + Vector2(x, 13)
		engine_arc.points = PackedVector2Array([point, point + Vector2(7, 9), point + Vector2(1, 14), point + Vector2(12, 24), point + Vector2(7, 30)])

	smoke.advance(dt)
	steam_clock += dt
	if steam_clock < 0.08:
		return
	steam_clock = 0.0
	if power > 0.38 and floor_y - position.y - REACTOR_CENTER.y < 240.0:
		for i in maxi(1, roundi(power * 3.0)):
			var dust_at := Vector2(position.x + randf_range(-100, 100), floor_y - 4)
			var direction := signf(dust_at.x - position.x)
			smoke.emit(dust_at, Vector2(direction * randf_range(70, 160), randf_range(-38, -7)), true, power * 0.55)
	if hatch_steam > 0.05 and door_amount > 0.05:
		var vent := position + HATCH_FOOT + Vector2(randf_range(-28, 28), 2)
		smoke.emit(vent, Vector2(randf_range(-60, -25), randf_range(8, 28)), false, hatch_steam * 0.45)


# The plate slides sideways along its rail, clipped to the opening as it retracts.
func set_hatch(amount: float) -> void:
	var opened := clampf(amount, 0.0, 1.0)
	hatch_opening.visible = opened > 0.001
	hatch_glow.visible = hatch_opening.visible
	hatch_glow.modulate.a = smoothstep(0.0, 0.36, opened)
	var slide := Vector2(158.0, -16.0) * opened
	var translated := PackedVector2Array()
	for point in hatch_points:
		translated.append(point + slide)
	var visible_parts := Geometry2D.intersect_polygons(translated, hatch_points)
	door.visible = hatch_opening.visible and not visible_parts.is_empty()
	if door.visible:
		var shape: PackedVector2Array = visible_parts[0]
		var uv := PackedVector2Array()
		for point in shape:
			uv.append((point - slide - HULL_ORIGIN) / HULL_SCALE)
		door.polygon = shape
		door.uv = uv


func set_stairs(amount: float, full_length: float) -> void:
	stairs.visible = amount > 0.01
	var extension := smoothstep(0.0, 1.0, amount)
	var length := full_length * extension
	for rope in ladder_ropes:
		rope.points = PackedVector2Array([Vector2.ZERO, Vector2(0, roundf(length))])
	for i in stair_treads.size():
		var tread := stair_treads[i]
		tread.position.y = roundf(full_length * (i + 1) / STEP_COUNT)
		tread.visible = tread.position.y <= length + 0.5


func _block(parent: Node2D, color: Color, at: Vector2, dimensions: Vector2) -> void:
	var sprite := Art.rect(color, dimensions.x, dimensions.y)
	sprite.position = at.round()
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	parent.add_child(sprite)


## World-space pixel clouds remain on the ground even as the ship climbs.
class ExhaustSmoke extends Node2D:
	class Puff extends RefCounted:
		var origin: Vector2
		var velocity: Vector2
		var lifetime: float
		var age := 0.0
		var size: float
		var color: Color

	var puffs: Array[Puff] = []

	func emit(origin: Vector2, velocity: Vector2, dust: bool, density: float) -> void:
		var puff := Puff.new()
		puff.origin = origin
		puff.velocity = velocity
		puff.lifetime = randf_range(0.65, 1.35) if dust else randf_range(0.45, 0.95)
		puff.size = randf_range(11, 24) * lerpf(0.8, 1.35, density)
		puff.color = Color("d5b78b").lerp(Color("857d80"), randf() * 0.5) if dust else Color("e6f4f3").lerp(Color("829dab"), randf() * 0.65)
		puffs.append(puff)

	func advance(dt: float) -> void:
		for i in range(puffs.size() - 1, -1, -1):
			var puff := puffs[i]
			puff.age += dt
			if puff.age >= puff.lifetime:
				puffs.remove_at(i)
		queue_redraw()

	func _draw() -> void:
		for puff in puffs:
			var t := puff.age / puff.lifetime
			var drift := puff.velocity * puff.lifetime * (t - t * t * 0.35)
			var at := (puff.origin + drift).round()
			var radius := maxf(2.0, roundf(puff.size * (0.32 + t * 0.45)))
			var shade := puff.color
			shade.a = minf(t * 12.0, 1.0) * pow(1.0 - t, 0.7) * 0.26
			draw_circle(at, radius, shade)
			draw_circle(at + Vector2(-radius * 0.55, radius * 0.15).round(), radius * 0.66, shade)
			draw_circle(at + Vector2(radius * 0.6, radius * 0.2).round(), radius * 0.65, shade)
			draw_circle(at + Vector2(0, -radius * 0.36).round(), radius * 0.65, shade.lightened(0.17))
