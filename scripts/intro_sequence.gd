class_name IntroSequence
extends Node2D
## The title scene becomes the opening chase without a cut.

const ARRIVAL_SECONDS := 1.36
const DOOR_OPEN_START := 1.52
const DOOR_CRACK_END := 1.73
const DOOR_RESUME := 1.82
const DOOR_OPEN_END := 2.15
const LADDER_READY := 2.60
const DESCENT_START := 2.67
const DESCENT_END := 4.10
const LADDER_RETRACT_SECONDS := 0.34
const ALIEN_HEIGHT := 104.0
const CAT_APPROACH_DISTANCE := 51.0
const ALIEN_LIT := Color(1.30, 1.30, 1.30)
const REACH_SECONDS := 0.28
const PICKUP_SECONDS := 1.25
const RUN_OUT_SECONDS := 0.42
const SKID_SECONDS := 0.27
const STARE_SECONDS := 0.36
const STARTLE_SECONDS := 0.27
const GRAB_SECONDS := 0.36
const HOLD_SECONDS := 0.15
const FIRST_STRIDE_SECONDS := 0.12
const ENTRY_TIME := 1.65
const ESCAPE_SPEED := 200.0
const HOME_ZOOM := 1.5
const PICKUP_ZOOM := 1.45
const CAMERA_FOLLOW := 0.0
const PULLBACK_TIME := 1.65

var elapsed := 0.0
var camera_x := 0.0
var zoom := 1.0
var complete := false
var house_right := 0.0
var player: Player
var black_white: bool
var continuing_search: bool
var screen_width: float
var door_x: float
var cat_x: float
var home_camera_x: float
var ground_y: float
var basket: Sprite2D
var sleeping_cat: Sprite2D
var basket_rim: Sprite2D
var ship: IntroSaucer
var ship_x: float
var ladder_time := LADDER_READY
var descent_end := DESCENT_END
var reach_time: float
var return_time: float
var ascend_end: float
var depart_time: float
var dawn_time: float
var night_amount := 1.0
var fur: Array[Node2D] = []
var house_ball: Sprite2D
var watch_x: float
var ball_ground: Vector2
var axel_pose := ""
var alien: Sprite2D
var alien_veil: ShaderMaterial
var sneak_frames: Array = []
var carry_frames: Array = []
var crouch_frames: Array = []
var ladder_frames: Array = []
var ladder_carry_frames: Array = []
var pickup_frames: Array = []
var reach_frames: Array = []
var sleep_marks: Array[Node2D] = []
var idle_time := 0.0

var entry_time: float
var escape_speed: float
var home_zoom: float
var pickup_zoom: float
var camera_follow: float
var pullback_time: float
var pickup_time: float
var emerge_time: float
var brake_time: float
var stare_time: float
var startle_time: float
var grab_time: float
var hold_time: float
var chase_time: float
var duration: float


func _init(actor: Player, width: float, camera_lead: float, use_black_white: bool, resume_search := false) -> void:
	player = actor
	black_white = use_black_white
	continuing_search = resume_search
	screen_width = width
	door_x = player.x
	cat_x = door_x + clampf(width * 0.24, 240.0, 340.0)
	home_camera_x = door_x + camera_lead
	camera_x = home_camera_x
	ground_y = -T.floor_of(T.ABOVE)
	player.visible = false
	player.has_ball = false
	player.y = player.floor_level(T.ABOVE)
	_configure_timing()

	var house := _sprite("intro/axel-house", 8)
	house.position = Vector2(door_x - 12, ground_y - house.texture.get_height() / 2.0)
	house_right = house.position.x + house.texture.get_width() / 2.0
	var ball_x := cat_x - 74.0
	watch_x = ball_x - 28.0
	ball_ground = Vector2(ball_x, ground_y - 15.0)
	house_ball = _sprite("ball", 11)
	house_ball.position = ball_ground
	basket = _sprite("intro/basket-empty", 9)
	basket.offset.y = -basket.texture.get_height() / 2.0
	basket.position = Vector2(cat_x, ground_y)
	if continuing_search:
		house_ball.hide()
		night_amount = 0.0
		return

	# The woven basket stays at a fixed size and position for the whole film.
	# The sleeping cat can breathe without changing the shape of the prop.
	sleeping_cat = _sprite("intro/cutscene-sleeping-tuxedo" if black_white else "intro/cutscene-sleeping-tabby", 10)
	sleeping_cat.position = Vector2(cat_x, ground_y - 32.0)
	sleeping_cat.modulate = Color(1.30, 1.30, 1.30)

	ship = IntroSaucer.new()
	add_child(ship)
	add_child(ship.smoke)
	ship.hide()
	_make_sleep_marks()
	# Draw the woven front wall over the reaching hands and the lower part of the cat.
	var empty_basket := basket.texture
	basket_rim = Sprite2D.new()
	basket_rim.texture = empty_basket
	basket_rim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	basket_rim.position = Vector2(cat_x, ground_y - empty_basket.get_height() / 2.0)
	basket_rim.z_index = T.z(17)
	var front_material := ShaderMaterial.new()
	front_material.shader = preload("res://shaders/intro_basket_front.gdshader")
	basket_rim.material = front_material
	basket_rim.show()
	add_child(basket_rim)
	_make_alien()
	alien.hide()
	idle(0.0)


func _configure_timing() -> void:
	entry_time = ENTRY_TIME
	escape_speed = ESCAPE_SPEED
	home_zoom = HOME_ZOOM
	pickup_zoom = PICKUP_ZOOM
	camera_follow = CAMERA_FOLLOW
	pullback_time = PULLBACK_TIME
	home_camera_x = door_x + screen_width / (2.0 * home_zoom)
	camera_x = home_camera_x
	# Keep part of the UFO outside the shot while its hatch, ladder and reactor are visible.
	ship_x = maxf(home_camera_x + screen_width / (2.0 * home_zoom) - 48.0, cat_x + 290.0)
	reach_time = descent_end + entry_time
	pickup_time = reach_time + REACH_SECONDS + PICKUP_SECONDS
	return_time = pickup_time + maxf(1.35, (ship_x + IntroSaucer.LADDER_FOOT_X - cat_x - CAT_APPROACH_DISTANCE) / escape_speed)
	ascend_end = return_time + 1.48
	depart_time = ascend_end + LADDER_RETRACT_SECONDS + 0.36
	dawn_time = depart_time + 0.76
	emerge_time = dawn_time + 0.85
	brake_time = emerge_time + RUN_OUT_SECONDS
	stare_time = brake_time + SKID_SECONDS
	startle_time = stare_time + STARE_SECONDS
	grab_time = startle_time + STARTLE_SECONDS
	hold_time = grab_time + GRAB_SECONDS
	chase_time = hold_time + HOLD_SECONDS
	duration = chase_time + pullback_time
	zoom = home_zoom


func _sprite(asset: String, depth: float) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = Art.tex(asset)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.z_index = T.z(depth)
	add_child(sprite)
	return sprite


func _make_sleep_marks() -> void:
	# Small stepped Zs drift away from the sleeping cat.
	for i in 2:
		var mark := Node2D.new()
		mark.z_index = T.z(13)
		for pixel in [Vector2(0, 0), Vector2(1, 0), Vector2(2, 0), Vector2(1, 1), Vector2(0, 2), Vector2(1, 2), Vector2(2, 2)]:
			var block := Art.rect(Color("fff1bd"), 3, 3)
			block.position = pixel * 3
			mark.add_child(block)
		add_child(mark)
		sleep_marks.append(mark)


func idle(dt: float) -> void:
	if continuing_search:
		return
	idle_time += dt
	sleeping_cat.scale = Vector2.ONE if elapsed >= reach_time else Vector2(1.0, 1.0 + 0.025 * sin(idle_time * TAU / 2.4))
	for i in sleep_marks.size():
		var mark := sleep_marks[i]
		var phase := fposmod(idle_time / 2.2 + i * 0.5, 1.0)
		mark.position = Vector2(cat_x + 14 + phase * 25, ground_y - 48 - phase * 30).round()
		mark.scale = Vector2.ONE * (1.0 + phase * 0.35)
		mark.modulate.a = sin(phase * PI) * 0.85


func begin() -> void:
	_configure_timing()
	if continuing_search:
		player.visible = true
		player.has_ball = true
		player.resume_intro_run()
		duration = maxf(pullback_time, (cat_x - door_x + 120.0) / T.START_SPEED)
		_dust_burst(door_x + 20.0, 7, -1.0)
		return
	sleeping_cat.scale = Vector2.ONE
	ship.show()
	_update_ship()
	_update_alien()


func _make_alien() -> void:
	for i in range(1, 5):
		sneak_frames.append(Art.tex("intro/alien-sneak-%d" % i))
	var coat_suffix := "-tuxedo" if black_white else ""
	for i in range(1, 5):
		carry_frames.append(Art.tex("intro/alien-sneak-carry-%d%s" % [i, coat_suffix]))
	for i in range(1, 4):
		crouch_frames.append(Art.tex("intro/alien-crouch-%d" % i))
	for i in range(1, 5):
		ladder_frames.append(Art.tex("intro/alien-ladder-%d" % i))
		ladder_carry_frames.append(Art.tex("intro/alien-ladder-carry-%d%s" % [i, coat_suffix]))
	for i in range(1, 4):
		reach_frames.append(Art.tex("intro/alien-basket-reach-%d" % i))
	for i in range(1, 5):
		pickup_frames.append(Art.tex("intro/pickup-revised-%d%s" % [i, coat_suffix]))
	alien = Sprite2D.new()
	alien.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	alien_veil = ShaderMaterial.new()
	alien_veil.shader = preload("res://shaders/intro_alien_veil.gdshader")
	alien.material = alien_veil
	alien.z_index = T.z(16)
	add_child(alien)


func step(dt: float, camera_lead: float) -> bool:
	if continuing_search:
		elapsed = minf(elapsed + dt, duration)
		player.x = door_x + T.START_SPEED * elapsed
		_jump_basket()
		var pullback := smoothstep(0.0, 1.0, elapsed / duration)
		camera_x = lerpf(home_camera_x, player.x + camera_lead, pullback)
		zoom = lerpf(home_zoom, 1.0, pullback)
		complete = elapsed >= duration
		return complete

	var before := elapsed
	elapsed = minf(elapsed + dt, duration)
	_update_ship(dt)
	_update_alien()
	_update_axel()
	night_amount = 1.0 - smoothstep(0.0, 1.0, _progress(dawn_time, emerge_time))
	if elapsed < reach_time:
		idle(dt)
	if _crossed(before, ARRIVAL_SECONDS):
		Sfx.play("charge", 0.4)
	if _crossed(before, DOOR_OPEN_START):
		Sfx.play("charge", 0.6)
	if _crossed(before, DOOR_CRACK_END) or _crossed(before, DOOR_RESUME):
		Sfx.play("click", 0.45)
	if _crossed(before, DOOR_OPEN_END):
		Sfx.play("click", 0.7)
	if _crossed(before, depart_time):
		Sfx.play("rise", 0.7)
	if _crossed(before, reach_time + REACH_SECONDS + PICKUP_SECONDS * 0.25):
		_dust_burst(cat_x + 10.0, 15, 0.0)
	if _crossed(before, pickup_time):
		_dust_burst(cat_x + 45.0, 12, -1.0)
	# Spawn each tuft at the cat's actual moving position, only as it passes.
	for progress in [0.16, 0.46, 0.76]:
		if _crossed(before, lerpf(pickup_time, return_time, progress)):
			_drop_fur(alien.position + Vector2(20.0, -57.0))
	if _crossed(before, emerge_time):
		_dust_burst(door_x + 20.0, 7, -1.0)
	if _crossed(before, brake_time):
		_dust_burst(watch_x - 40.0, 19, 1.0)
	if _crossed(before, grab_time):
		_dust_burst(watch_x, 7, 0.0)
	if _crossed(before, chase_time):
		_dust_burst(watch_x - 15.0, 12, -1.0)

	var pickup_focus := lerpf(home_camera_x, cat_x + screen_width * 0.14, camera_follow * 0.30)
	var pull_back := smoothstep(0.0, 1.0, _progress(chase_time, duration))
	if elapsed < emerge_time:
		camera_x = lerpf(home_camera_x, pickup_focus, smoothstep(0.0, 1.0, _progress(descent_end, reach_time)))
	else:
		camera_x = lerpf(pickup_focus, player.x + camera_lead, pull_back)
	zoom = lerpf(home_zoom, pickup_zoom, smoothstep(0.0, 1.0, _progress(descent_end, reach_time)))
	zoom = lerpf(zoom, 1.0, pull_back)
	complete = elapsed >= duration
	return complete


func _update_axel() -> void:
	if elapsed < emerge_time:
		return
	player.visible = true
	player.y = player.floor_level(T.ABOVE)
	if elapsed < brake_time:
		player.x = lerpf(door_x, watch_x - 40.0, _progress(emerge_time, brake_time))
	elif elapsed < stare_time:
		var skid := _progress(brake_time, stare_time)
		player.x = lerpf(watch_x - 40.0, watch_x, 1.0 - pow(1.0 - skid, 2.0))
		_set_axel_pose("axel-skid")
	elif elapsed < startle_time:
		player.x = watch_x
		_set_axel_pose("axel-stare")
	elif elapsed < grab_time:
		player.y += sin(_progress(startle_time, grab_time) * PI) * 13.0
		_set_axel_pose("axel-startle")
	elif elapsed < hold_time:
		_set_axel_pose("axel-reach-ball")
		var lift := smoothstep(0.0, 1.0, _progress(grab_time + 0.14, hold_time))
		house_ball.position = ball_ground.lerp(player.position + Vector2(26.0, 4.0), lift)
	else:
		if house_ball.visible:
			house_ball.hide()
			player.has_ball = true
		if elapsed < chase_time:
			_set_axel_pose("axel-hold-ball")
		else:
			player.x = watch_x + T.START_SPEED * (elapsed - chase_time)
			if player.x < cat_x - 95.0 and elapsed < chase_time + FIRST_STRIDE_SECONDS:
				_set_axel_pose("axel-chase")
			else:
				_jump_basket()


## The same hop clears the basket during the full opening and keep searching.
func _jump_basket() -> void:
	var start := cat_x - 95.0
	var finish := cat_x + 95.0
	if player.x >= start and player.x <= finish:
		var progress := clampf((player.x - start) / (finish - start), 0.0, 1.0)
		player.y = player.floor_level(T.ABOVE) + sin(progress * PI) * 92.0
		_set_axel_pose("jump")
	else:
		player.y = player.floor_level(T.ABOVE)
		_set_axel_pose("run")


func _set_axel_pose(pose: String) -> void:
	if pose == axel_pose:
		return
	axel_pose = pose
	if pose == "run":
		player._set_pose(Player.Pose.RUNNING)
		player.resume_intro_run()
	elif pose == "jump":
		player._set_pose(Player.Pose.FLYING)
		player.spr.position = Vector2.ZERO
	else:
		player.show_intro_pose(pose)


func _crossed(before: float, at: float) -> bool:
	return before < at and elapsed >= at


func _dust_burst(x: float, count: int, direction: float) -> void:
	for i in count:
		var side := randf_range(3.0, 7.0)
		var color := Color("c4a16d").lerp(Color("e4d7a5"), randf())
		color.a = randf_range(0.55, 0.85)
		var particle := Art.rect(color, side, side)
		particle.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		particle.z_index = T.z(14)
		particle.position = Vector2(x + randf_range(-15.0, 15.0), ground_y - randf_range(1.0, 7.0))
		add_child(particle)
		var drift := Vector2(direction * randf_range(18.0, 55.0) + randf_range(-29.0, 29.0), -randf_range(9.0, 33.0))
		var lifetime := randf_range(0.25, 0.55)
		var tween := particle.create_tween().set_parallel()
		tween.tween_property(particle, "position", particle.position + drift, lifetime).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(particle, "scale", particle.scale * 1.45, lifetime)
		tween.tween_property(particle, "modulate:a", 0.0, lifetime)
		tween.chain().tween_callback(particle.queue_free)


## The alien can still be ahead when the camera hands control to the player.
func continue_escape(_dt: float, view_left: float, _view_right: float) -> bool:
	return house_right < view_left - 80.0 and cat_x < view_left - 100.0


func _update_ship(dt := 0.0) -> void:
	var arrival := 1.0 - pow(1.0 - _progress(0.0, ARRIVAL_SECONDS), 3.0)
	var hover_y := ground_y - IntroSaucer.HOVER_HEIGHT
	var hover := sin(elapsed * 3.2) * 1.4 * smoothstep(0.0, 1.0, arrival)
	ship.position = Vector2(ship_x, lerpf(hover_y - 455.0, hover_y + hover, arrival))
	var retract := 1.0 - smoothstep(0.0, 1.0, _progress(ascend_end, ascend_end + LADDER_RETRACT_SECONDS))
	var ladder_amount := _progress(DOOR_OPEN_END, ladder_time) * retract
	var closing := 1.0 - smoothstep(0.0, 1.0, _progress(ascend_end + LADDER_RETRACT_SECONDS, depart_time))
	var crack := 0.24 * smoothstep(0.0, 1.0, _progress(DOOR_OPEN_START, DOOR_CRACK_END))
	var opening := 0.76 * smoothstep(0.0, 1.0, _progress(DOOR_RESUME, DOOR_OPEN_END))
	var hatch_amount := (crack + opening) * closing
	var power := lerpf(0.98, 0.72, arrival)
	var hatch_steam := 0.0
	if elapsed >= DOOR_OPEN_START and elapsed < ladder_time + 0.10:
		hatch_steam = 0.5
	if elapsed >= depart_time:
		var departure := _progress(depart_time, dawn_time)
		var acceleration := pow(departure, 2.5)
		ship.position.x += 120.0 * acceleration
		ship.position.y -= 560.0 * acceleration
		power = lerpf(0.70, 1.0, smoothstep(0.0, 0.40, departure))
	ship.visible = elapsed < dawn_time
	ship.animate(dt, elapsed, hatch_amount, ladder_amount, power, hatch_steam, ground_y)


func _drop_fur(origin: Vector2) -> void:
	var tuft := Node2D.new()
	tuft.position = origin
	tuft.z_index = T.z(9.5)
	var landing := Vector2(origin.x - randf_range(12.0, 30.0), ground_y - 3.0)
	for j in 5:
		var strand := Art.rect(Color("b4aaa0") if not black_white else Color("f6f1db"), 3, 5)
		strand.position = Vector2(j * 3, randf_range(-4.0, 2.0))
		tuft.add_child(strand)
	add_child(tuft)
	var fall := tuft.create_tween()
	fall.tween_property(tuft, "position", origin + Vector2(-14, -8), 0.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	fall.parallel().tween_property(tuft, "rotation", -0.5, 0.15)
	fall.tween_property(tuft, "position", landing, 0.40).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.parallel().tween_property(tuft, "rotation", 0.15, 0.40)
	fur.append(tuft)


func _progress(start_time: float, end_time: float) -> float:
	return clampf((elapsed - start_time) / (end_time - start_time), 0.0, 1.0)


func _update_alien() -> void:
	var approach := Vector2(cat_x + CAT_APPROACH_DISTANCE, ground_y)
	var hatch := ship.position + IntroSaucer.HATCH_FOOT
	var ladder_bottom := Vector2(hatch.x, ground_y - 2.0)
	var pickup_started := elapsed >= reach_time
	sleeping_cat.visible = elapsed < reach_time + REACH_SECONDS + PICKUP_SECONDS * 0.25
	if pickup_started:
		for mark in sleep_marks:
			mark.hide()
	alien.visible = elapsed >= DOOR_OPEN_END and elapsed < ascend_end
	# Identical light throughout the abduction. It sits behind the figure
	# while the alien descends, then in front when the cat is carried inside.
	ship.entry_light.z_index = T.z(17 if elapsed >= return_time else 15.7)
	if not alien.visible:
		return
	alien.modulate = ALIEN_LIT
	alien.rotation = 0.0
	var climbing := elapsed < descent_end or elapsed >= return_time
	alien_veil.set_shader_parameter("clip_at_hatch", climbing)
	alien_veil.set_shader_parameter("hatch_only", elapsed < DESCENT_START)
	var world_hatch := PackedVector2Array()
	for point in ship.hatch_points:
		world_hatch.append(ship.position + point)
	alien_veil.set_shader_parameter("hatch_contour", world_hatch)
	alien_veil.set_shader_parameter("veil", 0.0)
	alien_veil.set_shader_parameter("backlight", 0.0)
	alien_veil.set_shader_parameter("basket_occlusion", elapsed >= reach_time and elapsed < pickup_time)
	alien_veil.set_shader_parameter("basket_center", Vector2(cat_x, ground_y))
	alien_veil.set_shader_parameter("basket_half_width", basket.texture.get_width() / 2.0 + 2.0)

	if elapsed < DESCENT_START:
		var peek := _progress(DOOR_OPEN_END, DESCENT_START)
		_alien_frame(crouch_frames[0], false)
		alien.position = hatch + Vector2(sin(peek * PI) * -4.0, 61.0)
		alien_veil.set_shader_parameter("backlight", 0.75)
		alien_veil.set_shader_parameter("veil", 0.25)
	elif elapsed < descent_end:
		var progress := _progress(DESCENT_START, descent_end)
		_climb_alien(hatch + Vector2(0, 34), ladder_bottom, progress, ladder_frames, true)
		alien_veil.set_shader_parameter("backlight", 0.75 * (1.0 - smoothstep(0.0, 0.55, progress)))
	elif elapsed < reach_time:
		var steps := maxi(1, ceili(absf(ladder_bottom.x - approach.x) / 30.0))
		_step_alien(ladder_bottom, approach, _progress(descent_end, reach_time), steps, sneak_frames, false)
	elif elapsed < reach_time + REACH_SECONDS:
		var reach := _progress(reach_time, reach_time + REACH_SECONDS)
		_alien_frame(reach_frames[mini(reach_frames.size() - 1, int(reach * reach_frames.size()))], false)
		alien.position = approach
	elif elapsed < pickup_time:
		# Each cel contains the alien and the cat together. The original basket
		# stays underneath at the same position; its rim occludes the lower body.
		var lift := _progress(reach_time + REACH_SECONDS, pickup_time)
		var frame := mini(pickup_frames.size() - 1, int(lift * pickup_frames.size()))
		_pickup_frame(pickup_frames[frame], approach)
	elif elapsed < return_time:
		var steps := maxi(1, ceili(absf(ladder_bottom.x - approach.x) / 30.0))
		_step_alien(approach, ladder_bottom, _progress(pickup_time, return_time), steps, carry_frames, true)
	else:
		var ascend := _progress(return_time, ascend_end)
		# The opaque actor moves into the stationary white curtain at the sill.
		_climb_alien(ladder_bottom, hatch - Vector2(0, 2), ascend, ladder_carry_frames, false)
		alien_veil.set_shader_parameter("backlight", smoothstep(0.40, 1.0, ascend) * 0.65)


func _pickup_frame(texture: Texture2D, approach: Vector2) -> void:
	alien.texture = texture
	alien.scale = Vector2.ONE
	alien.offset = texture.get_size() * 0.5 - Vector2(116, 122)
	alien.position = approach
	alien.flip_h = false


## A full-sized rear-facing climber follows the ladder's rungs and disappears
## through its actual hatch polygon. The sprite never shrinks or moves above the hull.
func _climb_alien(start: Vector2, finish: Vector2, progress: float, frames: Array, descending: bool) -> void:
	var steps := IntroSaucer.STEP_COUNT
	var stride := progress * steps
	var fraction := fposmod(stride, 1.0)
	var travelled := clampf((floorf(stride) + smoothstep(0.0, 1.0, fraction)) / steps, 0.0, 1.0)
	var frame := int(stride * 2.0) % frames.size()
	if descending:
		frame = frames.size() - 1 - frame
	_alien_frame(frames[frame], false)
	alien.position = start.lerp(finish, travelled)


## Ease within every footfall and align the animation frames to the travelled
## steps, including the individual treads rather than sliding down a ramp.
func _step_alien(start: Vector2, finish: Vector2, progress: float, steps: int, frames: Array, facing_right: bool) -> void:
	var stride := progress * steps
	var fraction := fposmod(stride, 1.0)
	# A slight stride pulse keeps the feet lively without repeated stop-start movement.
	var travelled := clampf(progress - sin(stride * TAU) * 0.13 / (TAU * steps), 0.0, 1.0)
	var frame_index := int(stride * 2.0) % frames.size()
	_alien_frame(frames[frame_index], facing_right)
	alien.position = start.lerp(finish, travelled)
	alien.position.y -= sin(fraction * PI) * 1.8


func _alien_frame(texture: Texture2D, facing_right: bool) -> void:
	alien.texture = texture
	alien.scale = Vector2.ONE * (ALIEN_HEIGHT / texture.get_height())
	alien.offset = Vector2(0, -texture.get_height() / 2.0)
	alien.position.y = ground_y
	alien.flip_h = facing_right
