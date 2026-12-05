class_name Shot
extends WNode
## A rapid-fire ball: flies straight from Axol toward where you tapped and pops after a random lifetime.

var velocity := Vector2.ZERO
var life_left := 1.0
var is_live := true
var previous := Vector2.ZERO
var radius := 11.0 * T.BALL_SIZE


func _init(start: Vector2 = Vector2.ZERO, v: Vector2 = Vector2.ZERO, relative_direction: Vector2 = Vector2.RIGHT, life: float = 1.0) -> void:
	set_z(11)
	x = start.x
	y = start.y
	previous = start
	velocity = v
	life_left = life
	scale = Vector2(0.85 * T.BALL_SIZE, 0.85 * T.BALL_SIZE)
	# A short streak behind it, pointing back along its path on screen.
	var streak := Art.sprite(Art.tex("hoverTrail"), true)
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
	add_child(ball)


func step(dt: float) -> void:
	previous = point()
	x += velocity.x * dt
	y += velocity.y * dt
	life_left -= dt


func pop() -> void:
	if not is_live:
		return
	is_live = false
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "scale", Vector2(0.1, 0.1), 0.12)
	tw.tween_property(self, "modulate:a", 0.0, 0.12)
	tw.chain().tween_callback(queue_free)
