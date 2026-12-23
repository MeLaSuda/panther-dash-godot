class_name Weather
extends RefCounted
## Now and then a storm rolls over the sky world (Weather.swift): the sky darkens, rain streaks past, and
## lightning forks behind the jungle with a flash and thunder. Atmosphere only. Never in Xibalba.

const FALL_SPEED := 1150.0

var world: Node2D
var overlay: Node2D  # screen space, origin top-left
var rain: CPUParticles2D
var gloom: Sprite2D
var dim: Sprite2D
var flash: Sprite2D
var storm_clouds: Array[Sprite2D] = []
var mist: Sprite2D
var cloud_bank: Sprite2D
var flight_mist: Sprite2D
var flight_clouds_allowed := true
var storm_drift := 0.0
var intensity := 0.0
var storm_left := 0.0
var calm_left := randf_range(25, 45)
var bolt_clock := 0.0
var was_above := true
var _flash_tween: Tween

var storminess: float:
	get: return intensity


func _init(w: Node2D, o: Node2D) -> void:
	world = w
	overlay = o
	gloom = Art.rect(Color(0.16, 0.18, 0.26), 8, 8)
	gloom.z_index = T.z(-96)
	gloom.modulate.a = 0
	world.add_child(gloom)
	# A dense low ceiling of illustrative clouds, visible even when Axel is on the path.
	for i in 18:
		var cloud := Art.sprite(Art.tex("cloud%02d" % (i % 8 + 1)))
		cloud.z_index = T.z(-93)
		cloud.modulate = Color(0.24, 0.29, 0.38, 0.0)
		world.add_child(cloud)
		storm_clouds.append(cloud)
	cloud_bank = _cloud_layer(false, -94.5)
	flight_mist = _cloud_layer(true, 12.0)
	mist = Art.rect(Color.WHITE, 8, 8)
	mist.z_index = T.z(-54)
	var mist_material := ShaderMaterial.new()
	mist_material.shader = preload("res://shaders/storm_mist.gdshader")
	mist.material = mist_material
	world.add_child(mist)
	dim = Art.rect(Color(0.1, 0.12, 0.2), 8, 8)
	dim.centered = false
	dim.modulate.a = 0
	dim.z_index = 2
	overlay.add_child(dim)
	flash = Art.rect(Color.WHITE, 8, 8)
	flash.centered = false
	flash.material = Art.add_material
	flash.modulate.a = 0
	flash.z_index = 3
	overlay.add_child(flash)
	rain = CPUParticles2D.new()
	rain.texture = Art.tex("rainDrop")
	rain.emitting = false
	rain.amount = 240
	rain.lifetime = 0.7
	rain.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	rain.spread = 0
	rain.gravity = Vector2.ZERO
	rain.particle_flag_align_y = true
	rain.scale_amount_min = 0.5
	rain.scale_amount_max = 1.5
	rain.color = Color(1, 1, 1, 0.45)
	rain.z_index = 1
	overlay.add_child(rain)


func _cloud_layer(foreground: bool, depth: float) -> Sprite2D:
	var layer := Art.rect(Color.WHITE, 8, 8)
	layer.z_index = T.z(depth)
	var shader := ShaderMaterial.new()
	shader.shader = preload("res://shaders/storm_cloud_bank.gdshader")
	shader.set_shader_parameter("foreground", foreground)
	layer.material = shader
	world.add_child(layer)
	return layer


## Forces a storm to start now (used by the screenshot run).
func force_storm() -> void:
	calm_left = 0


func update(dt: float, view: Vector2, cam: Vector2, active: bool, above: bool, run_speed: float) -> void:
	storm_drift += dt * 30.0
	if active:
		if storm_left > 0:
			storm_left -= dt
		else:
			calm_left -= dt
			if calm_left <= 0:
				storm_left = T.STORM_LENGTH
				calm_left = T.STORM_EVERY * randf_range(0.7, 1.3)
				bolt_clock = randf_range(3, 5)
	if not above:
		if was_above:
			intensity = 0
			storm_left = 0
			rain.emitting = false
		was_above = false
		_apply(view, cam, run_speed)
		return
	was_above = true
	var target := 1.0 if active and storm_left > 0 else 0.0
	var step := dt / (3.0 if target > intensity else 4.0)
	intensity = minf(target, intensity + step) if target > intensity else maxf(target, intensity - step)
	_apply(view, cam, run_speed)
	if active and storm_left > 2 and intensity > 0.6:
		bolt_clock -= dt
		if bolt_clock <= 0:
			bolt_clock = T.LIGHTNING_EVERY * randf_range(0.6, 1.4)
			_strike(view, cam)


func _apply(view: Vector2, cam: Vector2, run_speed: float) -> void:
	var w := view.x
	var h := view.y
	gloom.scale = Vector2((w + 40) / 4.0, (h + 40) / 4.0)
	gloom.position = T.v(cam.x, cam.y)
	gloom.modulate.a = 0.68 * intensity
	var cloud_width := maxf(w / 3.7, 280.0)
	for i in storm_clouds.size():
		var cloud := storm_clouds[i]
		var row := floorf(float(i) / 6.0)
		var x := fposmod(float(i) * cloud_width * 0.80 - storm_drift, w + cloud_width * 2.0) - w / 2.0 - cloud_width
		cloud.scale = Vector2(cloud_width * 1.8 / cloud.texture.get_width(), (245.0 + 40.0 * sin(i * 2.3)) / cloud.texture.get_height())
		cloud.position = T.v(cam.x + x, cam.y + h * 0.46 - row * 140.0 - 28.0 * sin(i * 1.8))
		cloud.modulate.a = intensity * (0.72 + 0.24 * sin(float(i)))
	for layer in [cloud_bank, flight_mist]:
		layer.visible = flight_clouds_allowed and cam.y > 0.0 and (intensity > 0.0 or cam.y + h / 2.0 > 560.0)
		layer.position = T.v(cam.x, cam.y)
		layer.scale = Vector2((w + 60.0) / 4.0, (h + 60.0) / 4.0)
		var material := layer.material as ShaderMaterial
		material.set_shader_parameter("storm", intensity)
		material.set_shader_parameter("drift", storm_drift * (1.8 if layer == flight_mist else 0.7))
	mist.position = T.v(cam.x, cam.y - h * 0.24)
	mist.scale = Vector2((w + 60.0) / 4.0, h * 0.62 / 4.0)
	(mist.material as ShaderMaterial).set_shader_parameter("density", intensity)
	(mist.material as ShaderMaterial).set_shader_parameter("drift", storm_drift / 230.0 + cam.x / 900.0)
	dim.scale = view / 4.0
	dim.modulate.a = 0.16 * intensity
	flash.scale = view / 4.0
	# On screen the rain slants back toward you: you're running into it.
	var drift := -run_speed * 0.45
	var lifetime := (h + 160) / FALL_SPEED
	rain.lifetime = lifetime
	rain.direction = Vector2(drift, FALL_SPEED).normalized()
	var speed := T.hyp(FALL_SPEED, drift)
	rain.initial_velocity_min = speed - 120
	rain.initial_velocity_max = speed + 120
	rain.position = Vector2(w / 2 - drift * lifetime * 0.5, -60)
	rain.emission_rect_extents = Vector2(w * 0.75, 1)
	rain.emitting = intensity > 0.05
	rain.modulate.a = clampf(intensity * T.RAIN_AMOUNT, 0, 1)
	Sfx.set_rain(intensity * minf(T.RAIN_AMOUNT, 1.2))


## A forked bolt in the distant sky, a double flicker of light, then thunder after a beat.
func _strike(view: Vector2, cam: Vector2) -> void:
	var w := view.x
	var h := view.y
	var x := cam.x + randf_range(-0.4, 0.45) * w
	var top := cam.y + h / 2 + 20
	var bottom := maxf(cam.y - h / 2, T.GROUND_Y + 160)
	if top - bottom > 140:
		var bolt := Node2D.new()
		bolt.z_index = T.z(-93.5)
		world.add_child(bolt)
		var main := _jagged(Vector2(x, top), top - bottom, 30, 0)
		_strokes(main, bolt, 1)
		for i in randi_range(1, 2):
			if main.size() <= 4:
				break
			var start: Vector2 = main[randi_range(1, main.size() / 2)]
			var branch := _jagged(start, randf_range(60, 140), 26, 18 if randf() < 0.5 else -18)
			_strokes(branch, bolt, 0.55)
		var tw := bolt.create_tween()
		tw.tween_interval(0.05)
		tw.tween_property(bolt, "modulate:a", 0.15, 0.03)
		tw.tween_property(bolt, "modulate:a", 1.0, 0.03)
		tw.tween_interval(0.06)
		tw.tween_property(bolt, "modulate:a", 0.0, 0.25)
		tw.tween_callback(bolt.queue_free)
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
	flash.modulate.a = 0
	_flash_tween = flash.create_tween()
	_flash_tween.tween_property(flash, "modulate:a", 0.45, 0.03)
	_flash_tween.tween_property(flash, "modulate:a", 0.05, 0.07)
	_flash_tween.tween_property(flash, "modulate:a", 0.3, 0.03)
	_flash_tween.tween_property(flash, "modulate:a", 0.0, 0.35)
	var near := randf() < 0.5
	var delay := randf_range(0.2, 0.5) if near else randf_range(0.7, 1.4)
	var t := world.create_tween()
	t.tween_interval(delay)
	t.tween_callback(func():
		Sfx.play("thunder" if near else "thunderfar")
		Save.buzz(40 if near else 20))


## Points (world, y up) of a jagged line going down from `start`.
func _jagged(start: Vector2, length: float, wander: float, lean: float) -> Array:
	var pts := [start]
	var px := start.x
	var py := start.y
	var end_y := start.y - length
	# Plain floats here: Vector2 holds 32-bit floats, so comparing its y to a 64-bit end never settles.
	for i in 200:
		if py <= end_y:
			break
		px += lean + randf_range(-wander, wander)
		py = maxf(end_y, py - randf_range(22, 48))
		pts.append(Vector2(px, py))
	return pts


## A wide soft glow under a thin bright core.
func _strokes(pts: Array, node: Node2D, width: float) -> void:
	var packed := PackedVector2Array()
	for p in pts:
		packed.append(T.v(p.x, p.y))
	var glow_line := Line2D.new()
	glow_line.points = packed
	glow_line.width = 10 * width
	glow_line.default_color = Color(0.7, 0.78, 1, 0.45)
	glow_line.joint_mode = Line2D.LINE_JOINT_ROUND
	glow_line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	glow_line.end_cap_mode = Line2D.LINE_CAP_ROUND
	glow_line.material = Art.add_material
	node.add_child(glow_line)
	var core := Line2D.new()
	core.points = packed
	core.width = 2.6 * width
	core.default_color = Color.WHITE
	core.joint_mode = Line2D.LINE_JOINT_ROUND
	core.z_index = 1
	node.add_child(core)
