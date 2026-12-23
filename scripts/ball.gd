class_name Ball
extends WNode
## The thrown ball in bouncy-ball mode: a super bouncy rubber ball, Breakout-style (Ball.swift).
## Velocities are in world space; bounces and the speed cap work relative to the screen, which scrolls
## at the run speed.

var velocity := Vector2.ZERO
var air_time := 0.0
var previous := Vector2.ZERO
var radius := T.BALL_RADIUS
var picture: Sprite2D
var trail: Sprite2D
var spirit := false


func _init() -> void:
	picture = Sprite2D.new()
	picture.texture = Art.tex("ball")
	add_child(picture)
	trail = Art.glow(Art.tex("hoverTrail"), Color(0.20, 0.75, 1.0))
	trail.centered = false
	trail.offset = Vector2(-trail.texture.get_width(), -trail.texture.get_height() / 2.0)
	trail.modulate.a = 0.92
	trail.scale = Vector2(1.7, 1.1)
	trail.z_index = -1
	trail.hide()
	add_child(trail)
	set_z(11)


func set_spirit(enabled: bool) -> void:
	spirit = enabled
	trail.visible = enabled
	if enabled:
		var fire := ShaderMaterial.new()
		fire.shader = preload("res://shaders/spirit_ball.gdshader")
		picture.material = fire
		rotation = 0.0
	else:
		picture.material = Art.pixel_material


func launch(start: Vector2, v: Vector2) -> void:
	x = start.x
	y = start.y
	previous = start
	velocity = v
	air_time = 0
	alpha = 1
	visible = true
	scale = Vector2(T.BALL_SIZE, T.BALL_SIZE)


## Returns true if the ball bounced off the left edge this frame (it got past you).
## `view` is (left, bottom, right, top) in world units.
func step(dt: float, realm: int, run_speed: float, view: Rect2, home: Vector2) -> bool:
	var hit_left := false
	previous = point()
	air_time += dt
	velocity.y -= T.BALL_GRAVITY * dt
	_steer_home(dt, run_speed, home)
	_cap_speed(run_speed)
	x += velocity.x * dt
	y += velocity.y * dt

	var view_bottom := view.position.y
	var view_top := view.position.y + view.size.y
	var view_left := view.position.x
	var view_right := view.position.x + view.size.x
	var fl := maxf(T.floor_of(realm), view_bottom) + radius
	if y < fl:
		y = fl
		velocity.y = maxf(absf(velocity.y) * T.BOUNCE, T.MIN_FLOOR_BOUNCE)
	var ce := minf(T.ceiling_of(realm), view_top) - radius
	if y > ce:
		y = ce
		velocity.y = -absf(velocity.y) * T.BOUNCE
	var rel := velocity.x - run_speed
	if T.WALL_BOUNCE > 0 and x > view_right - radius and rel > 0:
		x = view_right - radius
		velocity.x = run_speed - rel * T.WALL_BOUNCE
	elif x < view_left + radius and rel < 0:
		x = view_left + radius
		velocity.x = run_speed - rel * maxf(T.WALL_BOUNCE, 0.8)
		hit_left = true
	if spirit:
		trail.rotation = -atan2(velocity.y, velocity.x - run_speed)
	else:
		zrot -= (velocity.x - run_speed) * dt / (radius * 2)
	return hit_left


## Bounce off a round target centred at `center`, relative to the scrolling screen.
func reflect(center: Vector2, target_radius: float, run_speed: float) -> void:
	var nx := x - center.x
	var ny := y - center.y
	var d := T.hyp(nx, ny)
	if d < 0.001:
		return
	nx /= d
	ny /= d
	var rx := velocity.x - run_speed
	var ry := velocity.y
	var dot := rx * nx + ry * ny
	if dot < 0:
		rx = (rx - 2 * dot * nx) * T.HIT_BOUNCE
		ry = (ry - 2 * dot * ny) * T.HIT_BOUNCE
	velocity = Vector2(run_speed + rx, ry)
	var gap := target_radius + radius + 1
	x = center.x + nx * gap
	y = center.y + ny * gap


## Sweep back to the impact point and reflect off the solid edge of the ring.
func bounce_ring(center: Vector2, fraction: float) -> void:
	var contact := previous.lerp(point(), fraction)
	var normal := (contact - center).normalized()
	if normal.length_squared() < 0.01:
		normal = -velocity.normalized()
	if velocity.dot(normal) >= 0.0:
		return
	velocity = velocity.bounce(normal)
	contact += normal * 1.5
	x = contact.x
	y = contact.y
	previous = contact
	trail.rotation = -atan2(velocity.y, velocity.x)


func _steer_home(dt: float, run_speed: float, home: Vector2) -> void:
	if air_time <= T.RETURN_AFTER:
		return
	var dx := home.x - x
	var dy := home.y - y
	var d := maxf(T.hyp(dx, dy), 1)
	var overdue := air_time > T.MAX_AIR_TIME
	var speed := T.RETURN_SPEED * (1.4 if overdue else 1.0)
	var desired := Vector2(run_speed + dx / d * speed, dy / d * speed)
	var strength := maxf(T.HOMING, 4) * 4 if overdue else T.HOMING
	var blend := minf(1, strength * dt)
	velocity += (desired - velocity) * blend


func _cap_speed(run_speed: float) -> void:
	var rx := velocity.x - run_speed
	var speed := T.hyp(rx, velocity.y)
	if speed <= T.MAX_BALL_SPEED:
		return
	var k := T.MAX_BALL_SPEED / speed
	velocity = Vector2(run_speed + rx * k, velocity.y * k)
