class_name Player
extends WNode
## The axol. Runs on the floor, flies while a finger is held on the fly side (Player.swift).

enum Pose { NONE, RUNNING, FLYING, FALLING, DEAD }

const GHOST_DEATH_PLUNGE_AT := 1.05
const HALF_HEIGHT := 38.0

var velocity_y := 0.0
var invulnerable_until := 0.0
var is_ghost := false
var in_ghost_death := false
var has_ball := true:
	set(value):
		if value != has_ball:
			has_ball = value
			_refresh_pose()

var _pose := Pose.NONE
var spr: Flipbook
var _held_ball: Sprite2D
var _ghost_glow: Sprite2D
var _blink: Tween
## Space (the bonus stage): lighter gravity, a floor in mid-air and a bubble helmet.
var gravity_scale := 1.0
var space_floor := -INF
var _helmet: Sprite2D


func _init() -> void:
	set_z(10)
	spr = Flipbook.new()
	add_child(spr)
	_held_ball = Sprite2D.new()
	_held_ball.texture = Art.tex("ball")
	_held_ball.position = T.v(26, -8)
	_held_ball.z_index = 1
	add_child(_held_ball)
	_ghost_glow = Art.sprite(Art.tex("ringGlow"), true)
	_ghost_glow.scale = Vector2(0.75, 0.75)
	_ghost_glow.rotation = -PI / 2
	_ghost_glow.modulate.a = 0.55
	_ghost_glow.z_index = -1
	_ghost_glow.visible = false
	add_child(_ghost_glow)
	_set_pose(Pose.RUNNING)


func floor_level(realm: int) -> float:
	return T.floor_of(realm) + HALF_HEIGHT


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


## After death the skull pops up, spins and drops to the floor.
func step_dead(dt: float, realm: int) -> void:
	if in_ghost_death:
		return
	velocity_y += T.GRAVITY * dt
	y += velocity_y * dt
	if y <= floor_level(realm):
		y = floor_level(realm)
		velocity_y = 0
	else:
		zrot += 5 * dt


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
	elif not on and _helmet != null:
		var h := _helmet
		_helmet = null
		var tw := h.create_tween()
		tw.tween_property(h, "position", h.position + Vector2(18, -60), 0.45).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(h, "rotation", 1.2, 0.45)
		tw.parallel().tween_property(h, "modulate:a", 0.0, 0.45)
		tw.tween_callback(h.queue_free)


func set_ghost(ghost: bool) -> void:
	if ghost == is_ghost:
		return
	is_ghost = ghost
	_ghost_glow.visible = ghost
	spr.modulate = Color(0.55, 0.85, 1).lerp(Color.WHITE, 0.55) if ghost else Color.WHITE
	_refresh_pose()


func die() -> void:
	_stop_blink()
	_ghost_glow.visible = false
	spr.modulate = Color.WHITE
	_set_pose(Pose.DEAD)
	velocity_y = 650


## The final death in Xibalba: the winged ghost flutters up, hangs, then plunges straight down.
func die_as_ghost() -> void:
	_stop_blink()
	in_ghost_death = true
	_pose = Pose.DEAD
	_held_ball.visible = false
	zrot = 0
	velocity_y = 0
	spr.play(Art.frames("ghostFly", 5), 0.035)
	var start_y := position.y
	var tw := create_tween()
	tw.tween_property(self, "position:y", start_y - 150, 0.85).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_interval(GHOST_DEATH_PLUNGE_AT - 0.85 - 0.1)
	tw.tween_callback(func():
		spr.stop()
		spr.texture = Art.tex("ghostFly03"))
	tw.tween_property(self, "position:y", start_y - 150 + 1500, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(self, "scale:y", scale.y * 1.25, 0.25)
	tw.parallel().tween_property(self, "modulate:a", 0.0, 0.2).set_delay(0.4)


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


func _set_pose(pose: int) -> void:
	if pose == _pose:
		return
	_pose = pose
	var uses_ball_art := pose == Pose.RUNNING and has_ball and not is_ghost
	_held_ball.visible = has_ball and not uses_ball_art and pose != Pose.DEAD
	match pose:
		Pose.RUNNING:
			var name_prefix := "axolRunBall" if uses_ball_art else ("ghostRun" if is_ghost else "axolRun")
			spr.play(Art.frames(name_prefix, 8), 0.06)
		Pose.FLYING:
			spr.play(Art.frames("ghostFly" if is_ghost else "axolFly", 5), 0.05)
		Pose.FALLING:
			spr.play(Art.frames("ghostFly" if is_ghost else "axolFly", 5), 0.11)
		Pose.DEAD:
			spr.stop()
			spr.texture = Art.tex("axolSkull")
