extends Node2D
## Soft, tapered beams, winding spirit ribbons and sparks drawn into the portal.

var age := 0.0
var height := 450.0
var power := 0.0
var fading := false
var surface_burst := false

var rays: Sprite2D
var ray_material: ShaderMaterial


func _init() -> void:
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	additive.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = additive
	z_index = T.z(8)

	rays = Art.rect(Color.WHITE, 360.0, height)
	ray_material = ShaderMaterial.new()
	ray_material.shader = preload("res://shaders/resurrection_rays.gdshader")
	rays.material = ray_material
	rays.z_index = -1
	add_child(rays)


func _process(dt: float) -> void:
	age += dt
	if surface_burst:
		power = smoothstep(0.0, 0.12, age) * (1.0 - smoothstep(0.24, 1.05, age))
		if age >= 1.05:
			queue_free()
	elif fading:
		power = move_toward(power, 0.0, dt * 2.7)
		if power <= 0.0:
			queue_free()
	else:
		power = move_toward(power, 1.0, dt * 2.4)
	_update_beams()
	queue_redraw()


func finish() -> void:
	fading = true


func _reveal() -> float:
	return smoothstep(0.0, 0.34 if not surface_burst else 0.30, age)


func _update_beams() -> void:
	var span := 360.0 if not surface_burst else 430.0
	rays.scale = Vector2(span, height) / rays.texture.get_size()
	rays.position = Vector2(0, height * 0.5)
	ray_material.set_shader_parameter("reveal", _reveal())
	ray_material.set_shader_parameter("power", power)
	ray_material.set_shader_parameter("age", age)
	ray_material.set_shader_parameter("surface_burst", surface_burst)


func _draw() -> void:
	if power <= 0.001:
		return
	var length := height * _reveal()
	# Ribbons are built in narrow segments with a decreasing width and opacity.
	# Each has its own moving phase and dissolving end.
	for ribbon in 3:
		_draw_ribbon(ribbon, length)
	_draw_sparks(length)
	if surface_burst:
		_draw_surface_burst()


func _draw_ribbon(ribbon: int, length: float) -> void:
	var reach := length * (0.78 + 0.1 * sin(age * 3.0 + ribbon * 2.2))
	var speed := -8.0 if surface_burst else 10.0
	for i in 48:
		var t0 := float(i) / 48.0
		var t1 := float(i + 1) / 48.0
		var a := _ribbon_point(ribbon, t0, reach, speed)
		var b := _ribbon_point(ribbon, t1, reach, speed)
		var width := (6.0 if ribbon == 0 else 3.5) * sin(t0 * PI) * (1.0 - 0.45 * t0)
		var alpha := power * sin(t0 * PI) * (0.50 if ribbon == 0 else 0.24)
		_draw_taper(a, b, width, width * 0.65, Color(0.28, 1.0, 0.72, alpha * 0.42))
		_draw_taper(a, b, width * 0.35, width * 0.27, Color(0.79, 1.0, 0.92, alpha))


func _ribbon_point(ribbon: int, progress: float, length: float, speed: float) -> Vector2:
	var radius := lerpf(14.0, 84.0, progress) * (1.0 - 0.22 * ribbon)
	var x := sin(progress * TAU * (1.85 + ribbon * 0.28) + age * speed + ribbon * TAU / 3.0) * radius
	return Vector2(x, progress * length)


func _draw_taper(a: Vector2, b: Vector2, head_width: float, tail_width: float, color: Color) -> void:
	if a.distance_squared_to(b) < 0.01 or head_width <= 0.001 or color.a <= 0.001:
		return
	var normal := (b - a).normalized().orthogonal()
	var end_color := Color(color.r, color.g, color.b, color.a * 0.28)
	if tail_width <= 0.001:
		draw_polygon(PackedVector2Array([a - normal * head_width, a + normal * head_width, b]), PackedColorArray([color, color, Color(color.r, color.g, color.b, 0.0)]))
	else:
		var points := PackedVector2Array([a - normal * head_width, a + normal * head_width, b + normal * tail_width, b - normal * tail_width])
		draw_polygon(points, PackedColorArray([color, color, end_color, end_color]))


func _draw_sparks(length: float) -> void:
	for i in 72:
		var phase := fposmod(float(i) * 0.173 + age * (0.50 + float(i % 5) * 0.19), 1.0)
		var travel := phase if surface_burst else 1.0 - phase
		# The charge unfurls downward, then particles visibly spiral up into the opening.
		var y := travel * length * (0.76 + 0.20 * sin(i * 2.19))
		var radius := lerpf(14.0, 94.0, travel)
		var x := sin(float(i) * 4.37 + age * 5.2 + travel * TAU) * radius
		var at := Vector2(x, y).round()
		var brightness := sin(phase * PI) * power
		var tint := Color(0.97, 0.91, 0.54, brightness) if i % 7 == 0 else Color(0.62, 1.0, 0.86, brightness)
		var size := 1.0 + float(i % 3)
		draw_rect(Rect2(at - Vector2.ONE * size * 0.5, Vector2.ONE * size), tint)
		if i % 5 == 0:
			var tail := Vector2(sin(i * 1.8 + age * 4.0) * 7.0, (12.0 + size * 4.0) * (-1.0 if surface_burst else 1.0))
			_draw_taper(at, at + tail, size, 0.0, tint)
		if i % 11 == 0:
			var flare := size * 3.0
			_draw_taper(at, at + Vector2(flare, 0), 1.0, 0.0, tint)
			_draw_taper(at, at - Vector2(flare, 0), 1.0, 0.0, tint)
			_draw_taper(at, at + Vector2(0, flare), 1.0, 0.0, tint)
			_draw_taper(at, at - Vector2(0, flare), 1.0, 0.0, tint)


func _draw_surface_burst() -> void:
	for i in 24:
		var angle := PI * float(i) / 23.0
		var direction := Vector2(cos(angle), sin(angle))
		var distance := (28.0 + age * 225.0) * (0.72 + 0.28 * sin(i * 3.1))
		var at := (direction * distance).round()
		var alpha := power * (0.72 + 0.28 * sin(i * 2.8))
		var color := Color(0.98, 1.0, 0.85, alpha)
		_draw_taper(at, at - direction * (20.0 + 26.0 * power), 2.4 * power, 0.0, color)
