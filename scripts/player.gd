class_name Player
extends WNode
## The axol. Runs on the floor, flies while a finger is held on the fly side (Player.swift).

enum Pose { NONE, RUNNING, FLYING, FALLING, DEAD, RECOVERING, EQUIPPING }

const HALF_HEIGHT := 38.0

var velocity_y := 0.0
var invulnerable_until := 0.0
var is_ghost := false
var has_ball := true:
	set(value):
		if value != has_ball:
			has_ball = value
			_refresh_pose()

var _pose := Pose.NONE
var spr: Flipbook
var _held_ball: Sprite2D
var _blink: Tween
## Space (the bonus stage): lighter gravity, a floor in mid-air and a bubble helmet.
var gravity_scale := 1.0
var space_floor := -INF
var _helmet: Sprite2D
var soul_dust: CPUParticles2D
var ghost_material: ShaderMaterial
var soul_emission_points: Dictionary = {}


func _init() -> void:
	set_z(10)
	spr = Flipbook.new()
	spr.texture_changed.connect(_refresh_soul_emission)
	add_child(spr)
	_held_ball = Sprite2D.new()
	_held_ball.texture = Art.tex("ball")
	_held_ball.position = T.v(26, -8)
	_held_ball.z_index = 1
	add_child(_held_ball)
	_set_pose(Pose.RUNNING)


func floor_level(realm: int) -> float:
	return T.floor_of(realm) + HALF_HEIGHT


## A held hand-drawn pose used only by the opening animation.
func show_intro_pose(asset: String) -> void:
	spr.stop()
	spr.texture = Art.tex("intro/" + asset)
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func resume_intro_run() -> void:
	spr.position = Vector2.ZERO
	_refresh_pose()


func ceiling_level(realm: int) -> float:
	return T.ceiling_of(realm) - HALF_HEIGHT


func step(dt: float, thrusting: bool, realm: int) -> void:
	velocity_y += (T.GRAVITY * gravity_scale + (T.THRUST if thrusting else 0.0)) * dt
	velocity_y = clampf(velocity_y, T.MAX_FALL, T.MAX_RISE)
	y += velocity_y * dt
	var grounded := false
	if y <= floor_level(realm):
		y = floor_level(realm)
		velocity_y = maxf(0, velocity_y)
		grounded = true
	if y >= ceiling_level(realm):
		y = ceiling_level(realm)
		velocity_y = minf(0, velocity_y)
	if y < space_floor:
		y = space_floor
		velocity_y = maxf(0, velocity_y) * 0.5
	if grounded and not thrusting:
		_set_pose(Pose.RUNNING)
	else:
		_set_pose(Pose.FLYING if thrusting else Pose.FALLING)


## Gravity with nothing to stop it: dropping through the floor into the underworld.
func free_fall(dt: float) -> void:
	velocity_y = maxf(velocity_y + T.GRAVITY * dt, T.MAX_FALL)
	y += velocity_y * dt
	_set_pose(Pose.FALLING)
	spr.stop()
	spr.texture = Art.tex("ghostFly02" if is_ghost else "axolFly02")


func begin_ghost_fall(ceiling_world_y: float) -> void:
	spr.position = Vector2.ZERO
	spr.show()
	_pose = Pose.NONE
	set_ghost(true)
	ghost_material.set_shader_parameter("clip_to_ceiling", true)
	ghost_material.set_shader_parameter("ceiling_y", ceiling_world_y - 4.0)
	y = T.GROUND_Y - HALF_HEIGHT - 4.0
	velocity_y = -140.0
	free_fall(0.0)
	_held_ball.hide()


## The ghost lands, sits up, gets to its feet, and resumes the run.
func recover_from_fall() -> Tween:
	ghost_material.set_shader_parameter("clip_to_ceiling", false)
	spr.material = ghost_material
	_set_pose(Pose.RECOVERING)
	var tw := create_tween()
	for i in range(1, 5):
		var texture := Art.tex("death/ghost-recover-%d" % i)
		tw.tween_callback(func():
			spr.texture = texture
			spr.position.y = HALF_HEIGHT - texture.get_height() / 2.0)
		tw.tween_interval([0.22, 0.21, 0.20, 0.15][i - 1])
	tw.tween_callback(func():
		spr.position = Vector2.ZERO
		_set_pose(Pose.RUNNING))
	return tw


func stand_in_underworld() -> void:
	spr.stop()
	spr.texture = Art.tex("death/ghost-recover-4")
	spr.position.y = HALF_HEIGHT - spr.texture.get_height() / 2.0


## A dedicated full-body ghost cel for the victory dance.
func show_victory_pose(frame: int) -> void:
	spr.material = ghost_material
	spr.stop()
	spr.texture = Art.tex("death/ghost-cheer-%d" % frame)
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.position.y = HALF_HEIGHT - spr.texture.get_height() / 2.0
	_held_ball.hide()


## Plant the feet, take the actual helmet in both hands and settle it over Axel's head.
func equip_helmet(from_world: Vector2) -> Tween:
	_set_pose(Pose.EQUIPPING)
	spr.position = Vector2.ZERO
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_held_ball.hide()
	_helmet = Sprite2D.new()
	_helmet.texture = Art.tex("spaceHelmet")
	_helmet.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_helmet.z_index = 2
	add_child(_helmet)
	_helmet.global_position = from_world
	var equip := create_tween()
	spr.texture = Art.tex("intro/axel-helmet-1")
	equip.tween_interval(0.10)
	equip.tween_callback(func(): spr.texture = Art.tex("intro/axel-helmet-2"))
	equip.tween_property(_helmet, "position", Vector2(29, 9), 0.19).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	equip.parallel().tween_property(_helmet, "scale", Vector2(0.78, 0.78), 0.19)
	equip.tween_callback(func(): spr.texture = Art.tex("intro/axel-helmet-3"))
	equip.tween_property(_helmet, "position", Vector2(32, -4), 0.16).set_trans(Tween.TRANS_SINE)
	equip.tween_callback(func(): spr.texture = Art.tex("intro/axel-helmet-4"))
	equip.tween_property(_helmet, "position", Vector2(22, -35), 0.18).set_trans(Tween.TRANS_SINE)
	equip.tween_callback(func(): spr.texture = Art.tex("intro/axel-helmet-5"))
	equip.tween_property(_helmet, "position", T.v(13, 21), 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	equip.parallel().tween_property(_helmet, "scale", Vector2.ONE, 0.16)
	equip.tween_callback(func(): spr.texture = Art.tex("intro/axel-helmet-6"))
	equip.tween_interval(0.20)
	equip.tween_callback(func(): _set_pose(Pose.RUNNING))
	return equip


func set_helmet(on: bool) -> void:
	if on and _helmet == null:
		_helmet = Sprite2D.new()
		_helmet.texture = Art.tex("spaceHelmet")
		_helmet.position = T.v(13, 21)
		_helmet.z_index = 2
		_helmet.scale = Vector2(0.2, 0.2)
		add_child(_helmet)
		var tw := _helmet.create_tween()
		tw.tween_property(_helmet, "scale", Vector2(1.15, 1.15), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(_helmet, "scale", Vector2.ONE, 0.12)
		_refresh_pose()
	elif not on and _helmet != null:
		var h := _helmet
		_helmet = null
		var tw := h.create_tween()
		tw.tween_property(h, "position", h.position + Vector2(18, -60), 0.45).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(h, "rotation", 1.2, 0.45)
		tw.parallel().tween_property(h, "modulate:a", 0.0, 0.45)
		h.show()
		tw.tween_callback(h.queue_free)
		_refresh_pose()


func set_soul_level(level: float) -> void:
	if not is_ghost:
		return
	var strength := clampf(level, 0.0, 1.0)
	ghost_material.set_shader_parameter("soul_level", strength)
	if soul_dust == null:
		soul_dust = CPUParticles2D.new()
		soul_dust.amount = 44
		soul_dust.lifetime = 0.65
		soul_dust.direction = Vector2.UP
		soul_dust.spread = 180.0
		soul_dust.gravity = Vector2(0, -18)
		soul_dust.initial_velocity_min = 12.0
		soul_dust.initial_velocity_max = 53.0
		soul_dust.scale_amount_min = 0.25
		soul_dust.scale_amount_max = 0.50
		soul_dust.texture = Art.white
		soul_dust.local_coords = false
		soul_dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_POINTS
		var fade := Gradient.new()
		fade.set_color(0, Color("a8f3ff"))
		fade.set_color(1, Color(0.4, 0.8, 1.0, 0.0))
		soul_dust.color_ramp = fade
		soul_dust.z_index = 1
		soul_dust.emitting = false
		add_child(soul_dust)
		_refresh_soul_emission()
	soul_dust.position = spr.position + spr.offset
	soul_dust.emitting = strength < 0.99
	soul_dust.color = Color(0.65, 0.95, 1.0, 0.25 + (1.0 - strength) * 0.75)


## Sample the actual opaque pixels of each animation cel, giving every part of
## the head, costume, wings and limbs the same chance to shed a spirit mote.
func _refresh_soul_emission() -> void:
	if not is_ghost or soul_dust == null or spr.texture == null:
		return
	var texture := spr.texture
	if not soul_emission_points.has(texture):
		var points := PackedVector2Array()
		var source := texture.get_image()
		if source.is_compressed():
			source.decompress()
		var center := Vector2(source.get_size()) / 2.0
		for row in range(1, source.get_height(), 3):
			for column in range(1, source.get_width(), 3):
				if source.get_pixel(column, row).a > 0.5:
					points.append(Vector2(column, row) - center)
		soul_emission_points[texture] = points
	soul_dust.emission_points = soul_emission_points[texture]


func set_ghost(ghost: bool) -> void:
	if ghost == is_ghost:
		return
	is_ghost = ghost
	if ghost:
		var fire := ShaderMaterial.new()
		fire.shader = preload("res://shaders/spirit_ball.gdshader")
		_held_ball.material = fire
		ghost_material = ShaderMaterial.new()
		ghost_material.shader = preload("res://shaders/ghost_soul.gdshader")
		spr.material = ghost_material
	else:
		if is_instance_valid(soul_dust):
			soul_dust.emitting = false
		_held_ball.material = Art.pixel_material
		spr.material = Art.pixel_material
	spr.modulate = Color.WHITE
	_refresh_pose()


## A protected hit staggers Axel backwards and then releases him to normal play.
func corn_knockback(realm: int) -> Tween:
	var start_x := x
	var start_y := y
	var floor := floor_level(realm)
	velocity_y = 0.0
	_set_pose(Pose.RECOVERING)
	spr.texture = Art.tex("death/surface-knock-1")
	spr.position.y = HALF_HEIGHT - spr.texture.get_height() / 2.0
	_held_ball.hide()
	var impact := create_tween()
	impact.tween_property(self, "x", start_x - 72.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	impact.parallel().tween_property(self, "y", maxf(start_y, floor) + 52.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	impact.tween_callback(func():
		spr.texture = Art.tex("death/surface-knock-2")
		spr.position.y = HALF_HEIGHT - spr.texture.get_height() / 2.0)
	var landing_time := clampf(sqrt(2.0 * (maxf(start_y, floor) + 52.0 - floor) / absf(T.GRAVITY)), 0.24, 0.95)
	impact.tween_property(self, "y", floor, landing_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	# Sit on the path for two beats, shake off the impact, and get back up.
	var order := [1, 2, 3, 2, 3, 2, 4, 5, 6]
	var durations := [0.20, 0.65, 0.16, 0.16, 0.16, 0.52, 0.23, 0.23, 0.18]
	for i in order.size():
		var frame := Art.tex("death/corn-recover-%d" % order[i])
		impact.tween_callback(func():
			spr.texture = frame
			spr.position.y = HALF_HEIGHT + 4.0 - frame.get_height() / 2.0)
		impact.tween_interval(durations[i])
	impact.tween_callback(func():
		spr.position = Vector2.ZERO
		_set_pose(Pose.RUNNING))
	return impact


## Shared knockback, collapse and burial. Surface Axol is still in colour.
func collapse_into_ground(realm: int, on_collapse: Callable) -> Tween:
	if is_instance_valid(soul_dust):
		soul_dust.emitting = false
	_stop_blink()
	_set_pose(Pose.DEAD)
	zrot = 0
	velocity_y = 0
	spr.position = Vector2.ZERO
	spr.rotation = 0.0
	spr.scale = Vector2.ONE
	spr.modulate = Color.WHITE
	var prefix := "death/surface-" if realm == T.ABOVE else "death/"
	var knocked := [Art.tex(prefix + "knock-1"), Art.tex(prefix + "knock-2")]
	var landing := Art.tex(prefix + "land")
	var prone := Art.tex(prefix + "prone")
	var floor_y := -T.floor_of(realm) + (9.0 if realm == T.UNDERWORLD else 0.0)
	var landing_x := position.x - 104.0
	var landing_pos := Vector2(landing_x, floor_y - landing.get_height() / 2.0)
	var peak := Vector2(position.x - 48.0, minf(position.y - 36.0, landing_pos.y - 40.0))
	var fall_duration := clampf(sqrt(2.0 * (landing_pos.y - peak.y) / absf(T.GRAVITY)), 0.25, 1.35 if realm == T.ABOVE else 0.85)
	var clipping := ShaderMaterial.new()
	clipping.shader = preload("res://shaders/death_pose.gdshader")
	clipping.set_shader_parameter("ground_y", floor_y + 2.0)
	spr.material = clipping
	spr.play(knocked, 0.10)
	clipping.set_shader_parameter("flash_amount", 1.0)
	var flash := create_tween()
	flash.tween_interval(0.075)
	flash.tween_callback(func(): clipping.set_shader_parameter("flash_amount", 0.0))
	flash.tween_interval(0.075)
	flash.tween_callback(func(): clipping.set_shader_parameter("flash_amount", 1.0))
	flash.tween_interval(0.075)
	flash.tween_callback(func(): clipping.set_shader_parameter("flash_amount", 0.0))

	var fissure := GraveFissure.new()
	fissure.position = Vector2(landing_x, floor_y + 2.0)
	fissure.z_index = T.z(9.5)
	fissure.opening = 0.0
	fissure.hide()
	get_parent().add_child(fissure)

	var tw := create_tween()
	tw.tween_property(self, "position", peak, 0.19).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "position", landing_pos, fall_duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		spr.stop()
		spr.texture = landing
		on_collapse.call())
	tw.tween_interval(0.14)
	tw.tween_callback(func():
		spr.texture = prone
		position.y = floor_y - prone.get_height() / 2.0)
	tw.tween_interval(0.20)
	tw.tween_callback(fissure.show)
	tw.tween_property(fissure, "opening", 1.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func(): clipping.set_shader_parameter("clip_to_ground", true))
	tw.tween_property(self, "position:y", floor_y + prone.get_height() / 2.0 + 5.0, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(spr.hide)
	tw.tween_property(fissure, "opening", 0.0, 0.23).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(fissure.queue_free)
	tw.tween_interval(0.07)
	return tw


## Final defeat continues the shared burial with a grounded monument.
func die(realm: int, on_collapse: Callable, on_land: Callable) -> Tween:
	var tw := collapse_into_ground(realm, on_collapse)
	var stone := Art.tex("axolDeathTombstone")
	var floor_y := -T.floor_of(realm) + (9.0 if realm == T.UNDERWORLD else 0.0)
	var stone_y := floor_y - stone.get_height() / 2.0
	tw.tween_callback(func():
		spr.texture = stone
		position.y = floor_y + stone.get_height() / 2.0
		spr.show())
	tw.tween_property(self, "position:y", stone_y - 19.0, 0.31).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "position:y", stone_y, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		spr.material = Art.pixel_material
		on_land.call())
	tw.tween_property(spr, "position:x", -4.0, 0.05)
	tw.tween_property(spr, "position:x", 4.0, 0.07)
	tw.tween_property(spr, "position:x", -2.0, 0.07)
	tw.tween_property(spr, "position:x", 0.0, 0.07)
	return tw


func blink(duration: float) -> void:
	_stop_blink()
	var count := maxi(1, int(duration / 0.16))
	_blink = create_tween().set_loops(count)
	_blink.tween_property(self, "modulate:a", 0.25, 0.08)
	_blink.tween_property(self, "modulate:a", 1.0, 0.08)


func _stop_blink() -> void:
	if _blink and _blink.is_valid():
		_blink.kill()
	modulate.a = 1.0


func _refresh_pose() -> void:
	if _pose == Pose.NONE or spr == null:
		return
	var current := _pose
	_pose = Pose.NONE
	_set_pose(current)


func flying_frames() -> Array:
	if _helmet != null and not is_ghost:
		return Art.frames("axolSpaceFly", 5)
	return Art.frames("ghostFly" if is_ghost else "axolFly", 5)


func _set_pose(pose: int) -> void:
	if pose == _pose:
		return
	_pose = pose
	if is_instance_valid(_helmet):
		_helmet.visible = pose not in [Pose.FLYING, Pose.FALLING]
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var uses_ball_art := pose == Pose.RUNNING and has_ball and not is_ghost
	_held_ball.visible = has_ball and not uses_ball_art and pose not in [Pose.DEAD, Pose.RECOVERING, Pose.EQUIPPING]
	match pose:
		Pose.RUNNING:
			var name_prefix := "axolRunBall" if uses_ball_art else ("ghostRun" if is_ghost else "axolRun")
			spr.play(Art.frames(name_prefix, 8), 0.06)
		Pose.FLYING:
			spr.play(flying_frames(), 0.05)
		Pose.FALLING:
			spr.play(flying_frames(), 0.11)
		Pose.DEAD:
			spr.stop()
		Pose.RECOVERING, Pose.EQUIPPING:
			spr.stop()
