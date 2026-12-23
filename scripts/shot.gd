class_name Shot
extends WNode
## A rapid-fire ball: flies straight from Axol toward where you tapped and pops after a random lifetime.

var velocity := Vector2.ZERO
var life_left := 1.0
var is_live := true
var previous := Vector2.ZERO
var radius := 11.0 * T.BALL_SIZE
var streak: Sprite2D


func _init(start: Vector2 = Vector2.ZERO, v: Vector2 = Vector2.ZERO, relative_direction: Vector2 = Vector2.RIGHT, life: float = 1.0, spirit := false) -> void:
	set_z(11)
	x = start.x
	y = start.y
	previous = start
	velocity = v
	life_left = life
	scale = Vector2(0.85 * T.BALL_SIZE, 0.85 * T.BALL_SIZE)
	# A short streak behind it, pointing back along its path on screen.
	streak = Art.sprite(Art.tex("hoverTrail"), true)
	streak.centered = false
	var ts := streak.texture.get_size()
	streak.offset = Vector2(-ts.x, -ts.y / 2.0)
	streak.rotation = -atan2(relative_direction.y, relative_direction.x)
	streak.modulate.a = 0.8
	streak.scale = Vector2(1.2, 1)
	streak.z_index = -1
	add_child(streak)
	var ball := Sprite2D.new()
	ball.texture = Art.tex("ball")
	if spirit:
		var fire := ShaderMaterial.new()
		fire.shader = preload("res://shaders/spirit_ball.gdshader")
		ball.material = fire
		var blue_trail := ShaderMaterial.new()
		blue_trail.shader = preload("res://shaders/tint_add.gdshader")
		blue_trail.set_shader_parameter("tint", Color(0.20, 0.75, 1.0))
		streak.material = blue_trail
		streak.modulate.a = 0.95
		streak.scale = Vector2(1.6, 1.0)
	add_child(ball)


func step(dt: float) -> void:
	previous = point()
	x += velocity.x * dt
	y += velocity.y * dt
	life_left -= dt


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
	streak.rotation = -atan2(velocity.y, velocity.x)


func pop() -> void:
	if not is_live:
		return
	is_live = false
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "scale", Vector2(0.1, 0.1), 0.12)
	tw.tween_property(self, "modulate:a", 0.0, 0.12)
	tw.chain().tween_callback(queue_free)
