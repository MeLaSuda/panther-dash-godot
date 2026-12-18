class_name Game
extends Node2D
## The whole game (GameScene.swift): a tall sky world above, the Xibalba cave below, a running/flying axol,
## and the ball. Rapid fire: every tap fires a ball at your finger. Bouncy ball: one ball you throw and catch.
## Get hit above and you fall into Xibalba as a ghost; shoot the ball through enough stone rings to rise
## again. Get hit down there, or let your soul run out, and the run is over.

enum State { READY, RUNNING, FALLING, RISING, DEAD }

## Set before reloading the scene to skip the home screen ("PLAY AGAIN").
static var start_immediately := false

var world: Node2D
var camera: Camera2D
var overlay: Node2D
var player: Player
var ball: Ball
var background: Background
var weather: Weather
var lords: XibalbaLords
var generator: LevelGenerator
var hud: HUD
var menus: Menus

var view := Vector2(1386, 640)
var cam := Vector2.ZERO  # camera centre, y up
var state := State.READY
var realm := T.ABOVE
var now := 0.0
var dead_time := 0.0
var run_speed := T.START_SPEED
var start_x := 0.0
var is_game_paused := false
var rapid_fire := true

var score := 0
var rally := 0
var shots: Array = []
var combo := 0
var combo_time_left := 0.0
var ball_in_flight := false
var recharge_left := 0.0

var trips := 0
var soul := 1.0
var rings_scored := 0
var rings_needed := T.RINGS_TO_RISE

var fly_touches := {}
var key_fly := false

var speed_tier := 0
var days_completed := 0
var heartbeat_clock := 0.0
var rush_time_left := 0.0
var rush_factor := 1.0
var rush_streaks: CPUParticles2D
var eclipse_time_left := 0.0
var eclipse_due := -1.0
var bonus: BonusStage = null
var space: SpaceLayer = null
var space_launch := false  # Axol is blasting up into space
const SPACE_GRAVITY := 0.45
var bonus_due := -1.0  # seconds until the bonus stage starts (after a completed day)

var bird_countdown := 10.0
var bird_warning_left := 0.0
var bird_locked_y := NAN
var bird_offsets: Array = [0.0]
var last_pop_haptic := 0.0

var tutorial_step := -1
var tutorial_progress := 0.0
var tutorial_taps := 0

# Automated play for CI: --autoplay plays by itself; --shots=DIR also saves screenshots along the way.
var autoplay := false
var showcase := false  # --showcase: a scripted ~3 minute tour of every feature (for videos)
var bonus_test := false  # --bonus-test: a bonus stage a few seconds into the run
var shots_dir := ""
## --marketing=DIR: stages the App Store scenes and saves them, without tap ripples or the test-build label.
var marketing_dir := ""
var _mk_clock := 0.0
var _mk_done := {}
var _mk_pending: Array = []  # [game time, Callable]


## Runs `action` after `delay` seconds of game time (timers run on real time, which differs while rendering).
func _mk_later(delay: float, action: Callable) -> void:
	_mk_pending.append([_mk_clock + delay, action])
var auto_clock := 0.0
var auto_fire_clock := 0.0
var auto_target_y := 300.0
var auto_events_done := {}
var quit_at := 0.0


# MARK: Derived values

var base_multiplier: int:
	get:
		var steps := combo / T.HITS_PER_COMBO_STEP if rapid_fire else rally
		return mini(1 + steps, T.MAX_MULTIPLIER)

var multiplier: int:
	get: return base_multiplier * (2 if is_eclipse else 1)

var metres: int:
	get: return maxi(0, int((player.x - start_x) / 64.0))

var difficulty: float:
	get: return minf(1.0, float(metres) / T.FULL_DIFFICULTY_METRES)

var view_left: float:
	get: return cam.x - view.x / 2

var view_right: float:
	get: return cam.x + view.x / 2

var camera_lead: float:
	get: return view.x * (0.5 - T.PLAYER_SCREEN_X)

var scroll_speed: float:
	get: return run_speed * rush_factor

var is_rushing: bool:
	get: return rush_time_left > 0

var is_eclipse: bool:
	get: return eclipse_time_left > 0

var thrusting: bool:
	get: return not fly_touches.is_empty() or key_fly

var soul_seconds: float:
	get: return maxf(T.SOUL_SECONDS_MIN, T.SOUL_SECONDS - T.SOUL_SECONDS_PER_TRIP * (trips - 1))


# MARK: Setup

func _ready() -> void:
	randomize()
	_parse_args()
	view = get_viewport_rect().size
	world = Node2D.new()
	add_child(world)
	camera = Camera2D.new()
	world.add_child(camera)
	camera.make_current()

	var overlay_layer := CanvasLayer.new()
	overlay_layer.layer = 1
	add_child(overlay_layer)
	overlay = Node2D.new()
	overlay_layer.add_child(overlay)
	var hud_layer := CanvasLayer.new()
	hud_layer.layer = 2
	add_child(hud_layer)
	hud = HUD.new()
	hud_layer.add_child(hud)
	var menu_layer := CanvasLayer.new()
	menu_layer.layer = 3
	menu_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(menu_layer)
	menus = Menus.new()
	menus.game = self
	menu_layer.add_child(menus)

	background = Background.new(world)
	weather = Weather.new(world, overlay)
	lords = XibalbaLords.new(world)
	generator = LevelGenerator.new(world)
	player = Player.new()
	player.x = 0
	player.y = player.floor_level(T.ABOVE)
	world.add_child(player)
	ball = Ball.new()
	ball.visible = false
	world.add_child(ball)

	_layout()
	get_viewport().size_changed.connect(_layout)
	Sfx.play_music("sky")

	if start_immediately or (autoplay and shots_dir == "" and marketing_dir == "" and not showcase):
		start_immediately = false
		start_run()
	else:
		menus.show_title(Save.best_score, Save.best_day)
	cam = Vector2(player.x + camera_lead, view.y / 2)
	background.update(cam, view, 0)
	_apply_camera()


func _parse_args() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--autoplay":
			autoplay = true
		elif arg.begins_with("--marketing="):
			marketing_dir = arg.substr(12)
			autoplay = true
		elif arg.begins_with("--shots="):
			shots_dir = arg.substr(8)
			autoplay = true
		elif arg == "--spanish":
			Save.language = "es"
		elif arg == "--english":
			Save.language = "en"
		elif arg == "--bonus-test":
			bonus_test = true
		elif arg == "--showcase":
			showcase = true
			autoplay = true
		elif arg == "--bouncy":
			Save.rapid_fire = false
		elif arg == "--rapid":
			Save.rapid_fire = true
		elif arg.begins_with("--quit-at="):
			quit_at = float(arg.substr(10))
	if autoplay:
		Save.tutorial_done = true
		T.walker_from_metres = 60.0
		T.flyer_from_metres = 120.0
		if quit_at <= 0:
			quit_at = 80.0


func _layout() -> void:
	view = get_viewport_rect().size
	hud.layout(view)
	menus.layout(view)


func _apply_camera() -> void:
	camera.position = Vector2(cam.x, -cam.y)


# MARK: Game loop

func _process(delta: float) -> void:
	if is_game_paused:
		return
	var dt := minf(delta, 1.0 / 30.0)
	now += dt
	match state:
		State.READY:
			player.x += T.START_SPEED * 0.6 * dt
			player.step(dt, false, realm)
		State.RUNNING:
			_update_running(dt)
		State.FALLING:
			_update_falling(dt)
		State.RISING:
			_update_rising(dt)
		State.DEAD:
			dead_time += dt
			player.step_dead(dt, realm)

	_update_camera(dt)
	var phase := background.update(cam, view, dt)
	if phase != "" and state != State.DEAD:
		_time_of_day_changed(phase)
	weather.update(dt, view, cam, state == State.RUNNING and realm == T.ABOVE and T.WEATHER_ON and tutorial_step < 0 and not is_eclipse and bonus == null and bonus_due < 0,
		realm == T.ABOVE and cam.y > -view.y / 2, scroll_speed)
	background.storminess = weather.storminess
	# Only while actually in the cave: not while rising back up through the floor.
	var in_cave := realm == T.UNDERWORLD and state != State.RISING and cam.y - view.y / 2 < -40
	lords.update(dt, cam, view, player.point(), soul if realm == T.UNDERWORLD else 1.0, in_cave)
	hud.update_altimeter(player.y, ball.y if ball_in_flight and realm == T.ABOVE else NAN, cam.y)
	_apply_camera()
	if autoplay:
		_autoplay(dt)


func _update_running(dt: float) -> void:
	run_speed = T.START_SPEED + (T.MAX_SPEED - T.START_SPEED) * difficulty
	_announce_speed_tier()
	player.x += scroll_speed * dt
	player.step(dt, thrusting or space_launch, realm)
	_update_space(dt)
	_update_rush(dt)
	_update_eclipse(dt)
	_update_bonus(dt)
	_update_ball(dt)
	_update_shots(dt)
	_update_combo(dt)
	_update_tutorial(dt)
	if realm == T.ABOVE:
		if tutorial_step < 0 and not is_rushing and bonus == null:
			_update_birds(dt)
	else:
		_update_soul(dt)
	_update_entities(dt)
	generator.update(view_left, view_right, difficulty)
	if state == State.RUNNING:
		_check_collisions()
	if state == State.RUNNING:
		_check_shots()
	hud.set_stats(metres, score, multiplier, "COMBO" if rapid_fire else "RALLY")
	if rapid_fire:
		if not ball_in_flight:
			player.has_ball = true
		hud.set_ball(true, NAN)
	else:
		hud.set_ball(player.has_ball, NAN if player.has_ball or ball_in_flight else recharge_left)


func _update_camera(dt: float) -> void:
	var low: float
	var high: float
	if state == State.FALLING or state == State.RISING:
		low = T.camera_min(T.UNDERWORLD)
		high = T.camera_max(T.ABOVE)
	else:
		low = T.camera_min(realm)
		high = T.camera_max(realm)
	if space != null and not space.leaving and not space_launch:
		low = high  # in space the camera holds still at the top of the sky
	var target_y := clampf(player.y + 40, low, high)
	if state != State.DEAD:
		cam.x = player.x + camera_lead
	var follow := T.CAMERA_FOLLOW * (1.8 if state == State.FALLING or state == State.RISING else 1.0)
	cam.y += (target_y - cam.y) * minf(1, follow * dt)


# MARK: Moving between worlds

func _fall_to_underworld() -> void:
	Sfx.play("fall")
	Sfx.play_music("xibalba")
	Save.buzz(60)
	state = State.FALLING
	trips += 1
	rally = 0
	combo = 0
	_pop_all_shots()
	ball_in_flight = false
	ball.visible = false
	player.has_ball = true
	player.set_ghost(true)
	player.velocity_y = 420
	bird_warning_left = 0
	bird_locked_y = NAN
	hud.set_warnings([])
	hud.set_ball_arrow(NAN)
	generator.clear()
	_explode(player.point())


func _update_falling(dt: float) -> void:
	player.x += run_speed * 0.7 * dt
	var before := player.y
	player.free_fall(dt)
	if player.y < T.GROUND_Y and before >= T.GROUND_Y:
		_dust(Vector2(player.x, 0))
	if player.y <= player.ceiling_level(T.UNDERWORLD) - 20:
		realm = T.UNDERWORLD
		state = State.RUNNING
		player.velocity_y = maxf(player.velocity_y, -250)
		soul = 1
		rings_scored = 0
		rings_needed = mini(T.RINGS_TO_RISE + trips - 1, T.MAX_RINGS_TO_RISE)
		generator.start(view_right + 250, T.UNDERWORLD)
		hud.show_underworld(rings_needed)
		hud.show_banner(L.t("XIBALBA"), L.t("Throw the ball through %d rings to rise again", [rings_needed]))


func _rise_to_surface() -> void:
	Sfx.play("rise")
	Sfx.play_music("sky")
	Save.buzz(40)
	state = State.RISING
	_pop_all_shots()
	ball_in_flight = false
	ball.visible = false
	player.has_ball = true
	player.velocity_y = 1300
	generator.clear()
	hud.hide_underworld()
	hud.show_banner(L.t("YOU ROSE AGAIN!"), L.t("Ballgame won"), 1.6)
	_ring_burst(player.point())


func _update_rising(dt: float) -> void:
	player.x += run_speed * dt
	var before := player.y
	player.y += player.velocity_y * dt
	if player.y >= 0 and before < 0:
		_dust(Vector2(player.x, 20))
	if player.y >= T.GROUND_Y + 260:
		realm = T.ABOVE
		state = State.RUNNING
		player.set_ghost(false)
		player.velocity_y = 250
		player.invulnerable_until = now + T.INVULNERABLE_TIME
		player.blink(T.INVULNERABLE_TIME)
		generator.start(view_right + 350, T.ABOVE)
		bird_countdown = 8
		# A new day dawned while Axol was in Xibalba: the bonus stage follows straight after the rise.
		if bonus_due >= 0:
			bonus_due = minf(bonus_due, 1.8)


func _update_soul(dt: float) -> void:
	soul -= dt / soul_seconds
	hud.set_soul(soul)
	if soul < 0.3:
		heartbeat_clock -= dt
		if heartbeat_clock <= 0:
			heartbeat_clock = 0.5 + 0.6 * (soul / 0.3)
			Save.buzz(25)
	if soul <= 0:
		_die("Your soul faded")


# MARK: Ball (bouncy-ball mode)

func _hand() -> Vector2:
	return Vector2(player.x + 26, player.y - 4)


func _throw_ball(target: Vector2) -> void:
	if state != State.RUNNING or not player.has_ball or ball_in_flight:
		return
	var d := target - player.point()
	if d.length() <= 1:
		return
	d = d.normalized()
	if d.x < 0.35:
		d = Vector2(0.35, d.y).normalized()
	ball.launch(_hand(), Vector2(scroll_speed + d.x * T.THROW_SPEED, d.y * T.THROW_SPEED + player.velocity_y * 0.3))
	Sfx.play("shot")
	ball_in_flight = true
	player.has_ball = false
	Save.buzz(8)


func _update_ball(dt: float) -> void:
	if ball_in_flight:
		var back := player.x - 12
		var box := Rect2(back, cam.y - view.y / 2, view_right - back, view.y)
		if ball.step(dt, realm, scroll_speed, box, player.point()):
			ball.air_time = maxf(ball.air_time, T.RETURN_AFTER)
		var distance := ball.point().distance_to(player.point())
		if ball.air_time > T.CATCH_DELAY and distance < T.CATCH_RADIUS:
			_catch_ball()
		elif ball.x < view_left - 20 or ball.x > view_right + 600:
			_lose_ball()
	elif not player.has_ball:
		recharge_left -= dt
		if recharge_left <= 0:
			player.has_ball = true
	if ball_in_flight and ball.y > cam.y + view.y / 2 + ball.radius:
		hud.set_ball_arrow(ball.x - cam.x)
	else:
		hud.set_ball_arrow(NAN)


func _catch_ball() -> void:
	Sfx.play("catch")
	ball_in_flight = false
	ball.visible = false
	player.has_ball = true
	rally += 1
	score += T.CATCH_POINTS * multiplier
	_pop_text(L.t("CATCH ×%d", [multiplier]) if multiplier > 1 else L.t("CATCH"), player.point(), Color.WHITE)
	Save.buzz(8)


func _lose_ball() -> void:
	ball_in_flight = false
	ball.visible = false
	if rally > 0:
		_pop_text(L.t("rally lost"), Vector2(player.x + 40, player.y + 50), Color(0.85, 0.85, 0.85))
	rally = 0
	recharge_left = T.BALL_RECHARGE


# MARK: Rapid fire

func _fire_shot(target: Vector2, tap_point: Vector2) -> void:
	if state != State.RUNNING:
		return
	var hand := _hand()
	var d := target - hand
	if d.length() <= 1:
		return
	d = d.normalized()
	if d.x < 0.2:  # never fire backwards
		d = Vector2(0.2, (-1.0 if d.y < 0 else 1.0) * sqrt(1 - 0.04))
	var speed := T.SHOT_SPEED_FACTOR * scroll_speed
	var v := Vector2(scroll_speed + d.x * speed, d.y * speed)
	if shots.size() >= T.MAX_SHOTS:
		(shots[0] as Shot).pop()
	var shot := Shot.new(hand, v, d, randf_range(T.SHOT_LIFE_MIN, T.SHOT_LIFE_MAX))
	world.add_child(shot)
	shots.append(shot)
	_muzzle_flash(hand, atan2(d.y, d.x))
	if marketing_dir == "":
		_tap_ripple(tap_point)
	Save.buzz(5)


func _update_shots(dt: float) -> void:
	if shots.is_empty():
		return
	for s in shots:
		var shot: Shot = s
		if not shot.is_live:
			continue
		shot.step(dt)
		var off_screen := shot.x > view_right + 80 or shot.x < view_left - 80
		var out_of_realm := shot.y < T.floor_of(realm) or shot.y > T.ceiling_of(realm)
		if shot.life_left <= 0 or off_screen or out_of_realm:
			shot.pop()
	_prune_shots()


func _prune_shots() -> void:
	var kept := []
	for s in shots:
		if is_instance_valid(s) and s.is_live:
			kept.append(s)
	shots = kept


func _check_shots() -> void:
	for s in shots:
		var shot: Shot = s
		if not shot.is_live:
			continue
		for e in generator.entities:
			if not is_instance_valid(e):
				continue
			var entity: Entity = e
			if not entity.is_live:
				continue
			if _shot_hits(shot, entity):
				shot.pop()
				break
		if bonus != null and shot.is_live:
			var w := bonus.hit(shot.point(), shot.radius, cam)
			if not is_nan(w.x):
				shot.pop()
				_bonus_hit(w)
		if state != State.RUNNING:
			return
	_prune_shots()


## Handles a shot touching an entity. Returns true if the shot is used up.
func _shot_hits(shot: Shot, entity: Entity) -> bool:
	var p := shot.point()
	match entity.kind:
		Entity.Kind.SERPENT:
			var index := entity.part_index(p, shot.radius)
			if index < 0:
				return false
			if index == 0:
				_smash(entity)
			else:
				_dust(p)
			return true
		Entity.Kind.MINE, Entity.Kind.BIRD, Entity.Kind.STALACTITE, Entity.Kind.SKULL:
			if not entity.touches(p, shot.radius):
				return false
			_smash(entity)
			return true
		Entity.Kind.QUETZAL:
			if not entity.touches(p, shot.radius):
				return false
			_catch_quetzal(entity)
			return true
		Entity.Kind.WALKER, Entity.Kind.FLYER:
			if not entity.touches(p, shot.radius) or now < entity.hurt_until:
				return false
			_hit_alien(entity)
			return true
		Entity.Kind.LASER:
			if not entity.touches(p, shot.radius):
				return false
			_fizzle(entity)
			return true
		Entity.Kind.MAIZE, Entity.Kind.WISP:
			if entity.touches(p, shot.radius):
				_collect(entity)
			return false
		Entity.Kind.HOOP, Entity.Kind.RING:
			var crossed := shot.previous.x < entity.x and shot.x >= entity.x
			if crossed and absf(shot.y - entity.y) < entity.radius:
				if entity.kind == Entity.Kind.HOOP:
					_score_hoop(entity)
				else:
					_score_ring(entity)
			return false
	return false


func _pop_all_shots() -> void:
	for s in shots:
		if is_instance_valid(s):
			s.pop()
	shots = []


func _register_hit() -> void:
	if not rapid_fire:
		return
	combo += 1
	combo_time_left = T.COMBO_WINDOW


func _update_combo(dt: float) -> void:
	if combo <= 0:
		return
	combo_time_left -= dt
	if combo_time_left <= 0:
		combo = 0


func _muzzle_flash(p: Vector2, angle: float) -> void:
	var f := Art.sprite(Art.tex("ringGlow"), true)
	f.position = T.v(p.x, p.y)
	f.rotation = -(angle - PI / 2)
	f.scale = Vector2(0.3, 0.3)
	f.z_index = T.z(12)
	world.add_child(f)
	var tw := f.create_tween().set_parallel()
	tw.tween_property(f, "scale", Vector2(0.45, 0.45), 0.09)
	tw.tween_property(f, "modulate:a", 0.0, 0.09)
	tw.chain().tween_callback(f.queue_free)


## A quick ring where your finger touched, so every tap visibly registers. `p` is a screen point.
func _tap_ripple(p: Vector2) -> void:
	var ring := Line2D.new()
	var pts := PackedVector2Array()
	for i in 25:
		var a := TAU * i / 24.0
		pts.append(Vector2(cos(a), sin(a)) * 14.0)
	ring.points = pts
	ring.width = 3
	ring.default_color = Color.WHITE
	ring.position = p
	ring.z_index = 10
	overlay.add_child(ring)
	var tw := ring.create_tween().set_parallel()
	tw.tween_property(ring, "scale", Vector2(2.2, 2.2), 0.25)
	tw.tween_property(ring, "modulate:a", 0.0, 0.25)
	tw.chain().tween_callback(ring.queue_free)


# MARK: Robot birds (above only)

func _update_birds(dt: float) -> void:
	if bird_warning_left > 0:
		bird_warning_left -= dt
		if bird_warning_left < 0.35 and is_nan(bird_locked_y):
			bird_locked_y = player.y
		var yy := player.y if is_nan(bird_locked_y) else bird_locked_y
		var ys := []
		for o in bird_offsets:
			ys.append(clampf(yy + o, T.floor_of(realm) + 50, T.ceiling_of(realm) - 50))
		var screen_ys := []
		for v in ys:
			screen_ys.append(v - cam.y)
		hud.set_warnings(screen_ys)
		if bird_warning_left <= 0:
			for i in ys.size():
				var b := Entity.bird()
				b.velocity.x = -(380 + 260 * difficulty)
				generator.add(b, view_right + 120 + i * 90, ys[i])
			hud.set_warnings([])
			bird_locked_y = NAN
			bird_countdown = randf_range(5, 10) * (1 - 0.55 * difficulty) / T.BIRD_RATE
	else:
		bird_countdown -= dt
		if bird_countdown <= 0:
			bird_warning_left = T.BIRD_WARNING_TIME
			Sfx.play("warning")
			Save.buzz(20)
			bird_offsets = _volley_offsets()


func _volley_offsets() -> Array:
	var count := 1
	if difficulty > 0.35 and randf() < 0.5:
		count += 1
	if difficulty > 0.7 and randf() < 0.5:
		count += 1
	match count:
		1: return [0.0]
		2: return [0.0, (150.0 if randf() < 0.5 else -150.0)]
	return [-160.0, 0.0, 160.0]


func _announce_speed_tier() -> void:
	var tier := mini(5, int(difficulty * 5))
	if tier <= speed_tier:
		return
	speed_tier = tier
	hud.show_banner(L.t("FASTER!"), L.t("Speed level %d", [tier + 1]), 0.8)
	Sfx.play("faster")
	Save.buzz(25)


# MARK: Entity behaviour

func _update_entities(dt: float) -> void:
	for e in generator.entities:
		if not is_instance_valid(e):
			continue
		var entity: Entity = e
		if not entity.is_live:
			continue
		match entity.kind:
			Entity.Kind.BIRD:
				entity.x += entity.velocity.x * dt
			Entity.Kind.SERPENT:
				entity.timer += dt
				entity.x += entity.velocity.x * dt
				_layout_serpent(entity)
			Entity.Kind.SKULL:
				_update_bat(entity, dt)
			Entity.Kind.WISP:
				entity.timer += dt
				entity.y = entity.base_y + sin(entity.timer * 3 + entity.phase) * 8
			Entity.Kind.STALACTITE:
				_update_stalactite(entity, dt)
			Entity.Kind.QUETZAL:
				entity.timer += dt
				if entity.x > view_right + 20:
					entity.base_y = clampf(player.y + entity.phase * 110, T.floor_of(realm) + 90, T.ceiling_of(realm) - 90)
				entity.x -= 170 * dt
				entity.y = entity.base_y + sin(entity.timer * 3.4) * 26
			Entity.Kind.MINE:
				if entity.bob > 0 or entity.velocity.x != 0:
					entity.timer += dt
					entity.x += entity.velocity.x * dt
					if entity.bob > 0:
						entity.y = entity.base_y + sin(entity.timer * entity.bob_speed + entity.phase) * entity.bob
			Entity.Kind.WALKER:
				_update_walker(entity, dt)
			Entity.Kind.FLYER:
				_update_flyer(entity, dt)
			Entity.Kind.LASER:
				_update_laser(entity, dt)


## Waves the serpent's parts as a travelling wave so it slithers through the cave.
func _layout_serpent(serpent: Entity) -> void:
	var spacing := T.SERPENT_SPACING
	var max_wave := (T.ceiling_of(realm) - T.floor_of(realm)) / 2 - 60
	var amplitude := minf(T.SERPENT_WAVE, max_wave)
	var t := serpent.timer * T.SERPENT_WAVE_SPEED + serpent.phase
	var wave_per_part := 0.42
	for i in serpent.parts.size():
		var part: Node2D = serpent.parts[i]
		var px := 0.0 if i == 0 else 58.0 + (i - 1) * spacing
		var py := amplitude * sin(t - wave_per_part * i)
		part.position = T.v(px, py)
		var ahead := amplitude * sin(t - wave_per_part * (i - 1))
		var tilt := -atan((ahead - py) / spacing)
		part.rotation = -(tilt * 0.8 if i == 0 else tilt)


## Shakes when you get close, then drops and shatters on the cave floor.
func _update_stalactite(e: Entity, dt: float) -> void:
	if not e.is_triggered:
		if e.x - player.x < T.STALACTITE_TRIGGER_DISTANCE:
			e.is_triggered = true
			Sfx.play("crack")
			e.timer = 0.3
			var tw := e.spr.create_tween().set_loops(5)
			tw.tween_property(e.spr, "position:x", 3.0, 0.03)
			tw.tween_property(e.spr, "position:x", 0.0, 0.03)
		return
	if e.timer > 0:
		e.timer -= dt
		return
	e.velocity.y -= 2200 * dt
	e.y += e.velocity.y * dt
	if e.hit_center().y <= T.floor_of(realm) + 10:
		e.is_live = false
		_crumble(Vector2(e.x, T.floor_of(realm) + 14), true)
		var tw := e.create_tween().set_parallel()
		tw.tween_property(e, "modulate:a", 0.0, 0.1)
		tw.tween_property(e, "scale:y", 0.3, 0.1)
		tw.chain().tween_callback(e.queue_free)


## A demon bat flutters along. When it gets close (and no other bat is mid-swoop) it gives a clear tell:
## its eyes flare, it screeches and it hangs in front of Axol, bobbing up and down for about a second
## (keeping pace, so it stays on screen). Then it locks onto Axol's height and dives (no homing during
## the dive, so moving always dodges it) and climbs away.
const BAT_TELL := 1.0

func _update_bat(bat: Entity, dt: float) -> void:
	bat.timer += dt
	match bat.swoop_stage:
		0:
			bat.x += bat.velocity.x * dt
			bat.y = bat.base_y + sin(bat.timer * 2.6 + bat.phase) * 18
			var ahead := bat.x - player.x
			var on_screen := view.x * (1.0 - T.PLAYER_SCREEN_X) - 70
			if bat.can_swoop and ahead < minf(760, on_screen) and ahead > 380 and not _bat_swooping():
				bat.swoop_stage = 1
				bat.swoop_duration = BAT_TELL
				bat.hover_left = BAT_TELL
				bat.swoop_from = bat.y
				var g := bat.eye_glow
				var tw := g.create_tween()
				tw.tween_property(g, "modulate:a", 1.0, 0.1)
				tw.parallel().tween_property(g, "scale", Vector2(2.4, 2.4), 0.12)
				tw.tween_property(g, "scale", Vector2(1.7, 1.7), 0.25)
				Sfx.play("screech")
				Save.buzz(15)
		1:
			# The tell: keep pace just ahead of Axol and bob up and down twice, wings beating.
			bat.hover_left -= dt
			bat.x += scroll_speed * 0.6 * dt
			var k := 1.0 - maxf(0, bat.hover_left) / bat.swoop_duration
			bat.y = bat.swoop_from + 22 * sin(k * PI / 2) + 16 * sin(k * TAU * 2)
			if bat.hover_left <= 0:
				bat.swoop_stage = 2
				bat.swoop_from = bat.y
				bat.swoop_to = clampf(player.y, T.floor_of(realm) + 50, T.ceiling_of(realm) - 50)
				var closing := scroll_speed + absf(bat.velocity.x - 240)
				bat.swoop_duration = clampf((bat.x - player.x - 20) / closing, 0.35, 0.8)
				bat.hover_left = bat.swoop_duration
				bat.flap(true)
		2:
			bat.hover_left -= dt
			var k := 1.0 - maxf(0, bat.hover_left) / bat.swoop_duration
			var eased := k * k * (3 - 2 * k)
			bat.x += (bat.velocity.x - 240) * dt
			bat.y = bat.swoop_from + (bat.swoop_to - bat.swoop_from) * eased
			bat.zrot = (0.3 if bat.swoop_to < bat.swoop_from else -0.3) * sin(k * PI)
			if bat.hover_left <= 0:
				bat.swoop_stage = 3
				bat.eye_glow.create_tween().tween_property(bat.eye_glow, "modulate:a", 0.0, 0.4)
				bat.flap(false)
		_:
			bat.x += (bat.velocity.x - 140) * dt
			bat.y += (bat.base_y - bat.y) * minf(1, dt * 1.6)
			bat.zrot *= 0.9


func _bat_swooping() -> bool:
	for e in generator.entities:
		if is_instance_valid(e) and e.is_live and e.kind == Entity.Kind.SKULL and (e.swoop_stage == 1 or e.swoop_stage == 2):
			return true
	return false


# MARK: Quetzal rush

func _catch_quetzal(q: Entity) -> void:
	q.is_live = false
	var tw := q.create_tween().set_parallel()
	tw.tween_property(q, "position", q.position + Vector2(260, -200), 0.6)
	tw.tween_property(q, "modulate:a", 0.0, 0.6)
	tw.chain().tween_callback(q.queue_free)
	_popcorn_burst(q.point(), 10, 1.4)
	score += T.QUETZAL_POINTS * multiplier
	_pop_text("+%d" % (T.QUETZAL_POINTS * multiplier), Vector2(q.x, q.y + 40), Color(0.4, 1, 0.85))
	var was_rushing := is_rushing
	rush_time_left = T.RUSH_DURATION
	if not was_rushing:
		hud.show_banner(L.t("QUETZAL RUSH!"), L.t("Corn, corn and more corn"), 1.6)
		_start_rush_streaks()
	Sfx.play("powerup")
	Save.buzz(40)


func _update_rush(dt: float) -> void:
	generator.allow_quetzal = not is_rushing and tutorial_step < 0
	generator.bonus_mode = is_rushing
	if is_rushing:
		rush_time_left -= dt
		if rush_time_left <= 0:
			_end_rush()
	var target := T.RUSH_SPEED if is_rushing else 1.0
	rush_factor += (target - rush_factor) * minf(1, dt * 3)
	if not is_rushing:
		return
	for e in generator.entities:
		if not is_instance_valid(e):
			continue
		var entity: Entity = e
		if not entity.is_live or entity.kind != Entity.Kind.MAIZE:
			continue
		var dx := player.x - entity.x
		var dy := player.y - entity.y
		var d := T.hyp(dx, dy)
		if d < 260 and d > 1:
			var pull := minf(dt * 1100 / d, 1)
			entity.x += dx * pull
			entity.y += dy * pull


func _end_rush() -> void:
	rush_time_left = 0
	player.invulnerable_until = now + 1.2
	player.blink(1.2)
	if rush_streaks:
		rush_streaks.emitting = false
		var s := rush_streaks
		rush_streaks = null
		get_tree().create_timer(1.0).timeout.connect(s.queue_free)


func _start_rush_streaks() -> void:
	if rush_streaks:
		rush_streaks.queue_free()
	var s := CPUParticles2D.new()
	s.texture = Art.tex("rainDrop")
	s.color = Color(0.45, 1, 0.9, 0.55)
	s.material = Art.add_material
	s.amount = 40
	s.lifetime = 0.45
	s.direction = Vector2.LEFT
	s.spread = 0
	s.gravity = Vector2.ZERO
	s.initial_velocity_min = 2100
	s.initial_velocity_max = 3100
	s.particle_flag_align_y = true
	s.scale_amount_min = 0.9
	s.scale_amount_max = 1.9
	s.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	s.emission_rect_extents = Vector2(1, view.y / 2)
	s.position = Vector2(view.x + 40, view.y / 2)
	s.z_index = 5
	overlay.add_child(s)
	rush_streaks = s


# MARK: Aliens

func _can_shoot(a: Entity) -> bool:
	return a.x < view_right - 90 and a.x > player.x + 240 and absf(a.y - cam.y) < view.y / 2 - 30


var _burst_extra: int:
	get:
		if difficulty < 0.4:
			return 0
		return mini(T.LASER_BURST, 1 + int((difficulty - 0.4) / 0.3))


## Runs an alien's gun: cooldown, a visible charge-up, then a laser or a quick burst. True while busy.
func _update_gun(a: Entity, dt: float, idle: String, lit: String, speed: float, laser_scale: float) -> bool:
	var glow := a.charge_glow
	if a.charge_left > 0 or a.burst_left > 0:
		_steer_aim(a, dt)
	else:
		a.aim *= maxf(0, 1 - dt * 4)
	if a.kind == Entity.Kind.WALKER:
		a.gun_node.rotation = a.aim
	if a.burst_left > 0:
		a.cooldown -= dt
		if a.cooldown <= 0:
			_fire_laser(a, speed, laser_scale)
			a.burst_left -= 1
			a.cooldown = 0.16 if a.burst_left > 0 else 1.3
			if a.burst_left == 0:
				a.gun_sprite.texture = Art.tex(idle)
				glow.modulate.a = 0
		return true
	if a.charge_left > 0:
		a.charge_left -= dt
		var progress := 1.0 - maxf(a.charge_left, 0) / T.LASER_CHARGE
		a.gun_sprite.texture = Art.tex(lit if int(a.charge_left / 0.08) % 2 == 0 else idle)
		glow.modulate.a = minf(1, 0.2 + progress)
		glow.scale = Vector2.ONE * (0.3 + 0.9 * progress)
		if a.charge_left <= 0:
			_fire_laser(a, speed, laser_scale)
			a.shots_left -= 1
			a.burst_left = _burst_extra
			if a.burst_left > 0:
				a.cooldown = 0.16
				return true
			a.gun_sprite.texture = Art.tex(idle)
			glow.modulate.a = 0
			a.cooldown = 1.2
			return false
		return true
	a.cooldown -= dt
	if a.cooldown <= 0 and a.shots_left > 0 and _can_shoot(a):
		a.charge_left = T.LASER_CHARGE
		Sfx.play("charge")
		return true
	return false


func _steer_aim(a: Entity, dt: float) -> void:
	var m := a.gun_point(a.muzzle)
	var dx := m.x - player.x
	var dy := player.y - m.y
	var want := clampf(atan2(dy, maxf(dx, 1)), -a.aim_limit, a.aim_limit)
	var turn := dt * 2.5
	a.aim += clampf(want - a.aim, -turn, turn)


func _fire_laser(a: Entity, speed: float, s: float) -> void:
	var m := a.gun_point(a.muzzle)
	var direction := Vector2(-cos(a.aim), sin(a.aim))
	var l := Entity.laser(direction, s)
	l.velocity = Vector2(direction.x * speed + scroll_speed, direction.y * speed)
	generator.add(l, m.x, m.y)
	_muzzle_flash(m, atan2(direction.y, direction.x))
	Sfx.play("laser")


func _update_walker(w: Entity, dt: float) -> void:
	var charging := _update_gun(w, dt, "alienWalk", "alienWalkFire", T.LASER_SPEED, 1.1)
	if charging:
		w.leg_front.rotation *= 0.8
		w.leg_back.rotation *= 0.8
		w.y = w.base_y
		return
	w.timer += dt
	w.x += w.velocity.x * dt
	var stride := w.timer * 6 + w.phase
	w.leg_front.rotation = -sin(stride) * 0.3
	w.leg_back.rotation = sin(stride) * 0.3
	w.y = w.base_y + absf(cos(stride)) * 4


func _update_flyer(f: Entity, dt: float) -> void:
	f.timer += dt
	if f.hover_left < 0:
		f.x += f.velocity.x * dt
		f.y += f.velocity.y * dt
		if f.x > view_right + 200 or f.y > cam.y + view.y:
			f.is_live = false
			f.queue_free()
		return
	var wave := 70 * sin(f.timer * 1.2 + f.phase)
	var want_y := clampf(player.y + wave, T.floor_of(realm) + 90, T.ceiling_of(realm) - 90)
	if not f.is_triggered:
		if f.x > view_right + 20:
			f.y = want_y
			f.base_y = want_y
		if f.x < view_left + view.x * 0.82:
			f.is_triggered = true
			f.hover_left = T.FLYER_HOVER
			f.cooldown = 0.25
		return
	f.x += scroll_speed * dt
	var pull := clampf((want_y - f.base_y) * 1.5, -150, 150)
	f.base_y += pull * dt
	f.y = f.base_y + sin(f.timer * 3.2) * 10
	var charging := _update_gun(f, dt, "alienFly", "alienFlyFire", T.LASER_SPEED * 1.25, 0.77)
	# the whole flyer tilts to aim, with a gentle rock on top
	f.zrot = -f.aim + 0.06 * sin(f.timer * 3.4)
	f.hover_left -= dt
	var done_shooting := f.shots_left <= 0 and f.cooldown <= 0.6
	if (f.hover_left <= 0 or done_shooting) and not charging:
		f.hover_left = -1
		f.velocity = Vector2(scroll_speed + 380, 260)
		f.charge_glow.modulate.a = 0


func _update_laser(l: Entity, dt: float) -> void:
	l.x += l.velocity.x * dt
	l.y += l.velocity.y * dt
	if l.y < T.floor_of(realm) + 4:
		_fizzle(l)
	elif l.x < view_left - 60 or l.x > view_right + 60 or l.y > T.ceiling_of(realm) + 40:
		l.is_live = false
		l.queue_free()


func _check_alien(a: Entity) -> void:
	if ball_in_flight and a.touches(ball.point(), ball.radius):
		if now < a.hurt_until:
			return
		ball.reflect(a.hit_center(), a.radius, scroll_speed)
		_hit_alien(a)
	elif a.touches(player.point(), T.PLAYER_RADIUS):
		if is_rushing:
			_smash(a)
		else:
			_hurt_player()


func _check_laser(l: Entity) -> void:
	if ball_in_flight and l.touches(ball.point(), ball.radius):
		_fizzle(l)
	elif l.touches(player.point(), T.PLAYER_RADIUS):
		_fizzle(l)
		_hurt_player()


## A walker takes two hits: the first cracks it, flashes it white and cancels its charge.
func _hit_alien(a: Entity) -> void:
	a.health -= 1
	if a.health > 0:
		a.hurt_until = now + 0.25
		a.charge_left = 0
		a.burst_left = 0
		a.cooldown = maxf(a.cooldown, 0.7)
		a.gun_sprite.texture = Art.tex("alienWalk" if a.kind == Entity.Kind.WALKER else "alienFly")
		a.charge_glow.modulate.a = 0
		a.gun_sprite.modulate = Color(4, 4, 4)
		a.gun_sprite.create_tween().tween_property(a.gun_sprite, "modulate", Color.WHITE, 0.2)
		a.x += 18
		Sfx.play("crack")
		_register_hit()
		_pop_text(L.t("CRACK!"), Vector2(a.x, a.y + 80), Color.WHITE)
		Save.buzz(10)
		return
	_smash(a)


## Green blast, and the cracked dome tumbles to the ground.
func _wreck(a: Entity) -> void:
	var c := a.hit_center()
	var boom := Flipbook.burst(Art.frames("alienBoom", 9), 0.04)
	boom.position = T.v(c.x, c.y)
	boom.z_index = T.z(20)
	boom.scale = Vector2(1.1, 1.1)
	boom.material = Art.add_material
	world.add_child(boom)
	var dome := Sprite2D.new()
	dome.texture = Art.tex("alienCrashed")
	dome.position = T.v(c.x, c.y)
	dome.scale = Vector2.ONE * a.scale.x * 0.75
	dome.z_index = a.z_index
	world.add_child(dome)
	var drop := maxf(c.y - (T.floor_of(realm) + 45), 0)
	var duration := 0.25 + drop / 900.0
	var tw := dome.create_tween()
	tw.tween_property(dome, "position", dome.position + Vector2(60, drop), duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(dome, "rotation", 0.8, duration)
	tw.tween_interval(0.6)
	tw.tween_property(dome, "modulate:a", 0.0, 0.3)
	tw.tween_callback(dome.queue_free)
	a.queue_free()


func _fizzle(l: Entity) -> void:
	l.is_live = false
	var tw := l.create_tween().set_parallel()
	tw.tween_property(l, "modulate:a", 0.0, 0.1)
	tw.tween_property(l, "scale", l.scale * 0.2, 0.1)
	tw.chain().tween_callback(l.queue_free)
	var c := l.hit_center()
	var spark := Art.sprite(Art.tex("laserGlow"), true)
	spark.position = T.v(c.x, c.y)
	spark.z_index = T.z(12)
	spark.scale = Vector2(0.4, 0.4)
	world.add_child(spark)
	var st := spark.create_tween().set_parallel()
	st.tween_property(spark, "scale", Vector2(1.1, 1.1), 0.15)
	st.tween_property(spark, "modulate:a", 0.0, 0.15)
	st.chain().tween_callback(spark.queue_free)


# MARK: Collisions

func _check_collisions() -> void:
	for e in generator.entities:
		if not is_instance_valid(e):
			continue
		var entity: Entity = e
		if not entity.is_live:
			continue
		if entity.kind == Entity.Kind.SERPENT:
			_check_serpent(entity)
		elif entity.is_alien:
			_check_alien(entity)
		elif entity.kind == Entity.Kind.LASER:
			_check_laser(entity)
		elif entity.is_hazard:
			if ball_in_flight and entity.touches(ball.point(), ball.radius):
				ball.reflect(entity.hit_center(), entity.radius, scroll_speed)
				_smash(entity)
			elif entity.touches(player.point(), T.PLAYER_RADIUS):
				if is_rushing:
					_smash(entity)
				else:
					_hurt_player()
		else:
			match entity.kind:
				Entity.Kind.MAIZE, Entity.Kind.WISP:
					var by_player := entity.touches(player.point(), T.PLAYER_RADIUS)
					var by_ball := ball_in_flight and entity.touches(ball.point(), ball.radius)
					if by_player or by_ball:
						_collect(entity)
				Entity.Kind.QUETZAL:
					var by_player := entity.touches(player.point(), T.PLAYER_RADIUS)
					var by_ball := ball_in_flight and entity.touches(ball.point(), ball.radius)
					if by_player or by_ball:
						_catch_quetzal(entity)
				Entity.Kind.HOOP, Entity.Kind.RING:
					if ball_in_flight:
						var crossed := ball.previous.x < entity.x and ball.x >= entity.x
						if crossed and absf(ball.y - entity.y) < entity.radius:
							if entity.kind == Entity.Kind.HOOP:
								_score_hoop(entity)
							else:
								_score_ring(entity)
		if state != State.RUNNING:
			return


func _check_serpent(s: Entity) -> void:
	var index := s.part_index(ball.point(), ball.radius) if ball_in_flight else -1
	if index >= 0:
		ball.reflect(s.part_center(index), float(s.part_radii[index]), scroll_speed)
		if index == 0:
			_smash(s)
		else:
			Save.buzz(6)
	elif s.touches(player.point(), T.PLAYER_RADIUS):
		_hurt_player()


func _smash(e: Entity) -> void:
	Sfx.play("alienboom" if e.is_alien else "smash")
	e.is_live = false
	_register_hit()
	var points := e.smash_points * multiplier
	var at := e.point()
	if e.is_alien:
		_wreck(e)
	elif e.kind == Entity.Kind.STALACTITE:
		var ft := e.create_tween()
		ft.tween_property(e, "modulate:a", 0.0, 0.08)
		ft.tween_callback(e.queue_free)
		_crumble(e.hit_center(), false)
	elif e.parts.is_empty():
		var tw := e.create_tween().set_parallel()
		tw.tween_property(e, "modulate:a", 0.0, 0.15)
		tw.tween_property(e, "scale", e.scale * 1.4, 0.15)
		tw.chain().tween_callback(e.queue_free)
		_explode(e.hit_center())
	else:
		var n := e.parts.size()
		for i in n:
			_explode(e.part_center(i), 0.6 if i == 0 else 0.3, 0.04 * i)
		var tw := e.create_tween()
		tw.tween_interval(0.04 * n)
		tw.tween_property(e, "modulate:a", 0.0, 0.15)
		tw.tween_callback(e.queue_free)
	score += points
	_pop_text("+%d" % points, at, Color(1, 0.85, 0.2))
	Save.buzz(15)


func _collect(e: Entity) -> void:
	e.is_live = false
	if e.kind == Entity.Kind.MAIZE:
		_pop_maize(e)
	else:
		var tw := e.create_tween().set_parallel()
		tw.tween_property(e, "position:y", e.position.y - 30, 0.2)
		tw.tween_property(e, "modulate:a", 0.0, 0.2)
		tw.chain().tween_callback(e.queue_free)
	if e.kind == Entity.Kind.WISP:
		Sfx.play("wisp")
		score += T.WISP_POINTS * multiplier
		soul = minf(1, soul + T.SOUL_PER_WISP)
		hud.set_soul(soul)
	else:
		score += T.MAIZE_POINTS * multiplier
		var pattern := generator.maize_collected(e)
		if not pattern.is_empty():
			var bonus: int = T.PERFECT_BONUS_PER_MAIZE * int(pattern[1]) * multiplier
			score += bonus
			var title := L.t("PERFECT") if pattern[0] == "BLOCK" else L.t("PERFECT %s", [L.t(String(pattern[0]))])
			_pop_text("%s! +%d" % [title, bonus], Vector2(player.x + 60, player.y + 70), Color(1, 0.88, 0.3))
			_popcorn_burst(e.point(), 14, 1.8)
			Save.buzz(15)


# MARK: Popcorn

func _pop_maize(m: Entity) -> void:
	Sfx.pop()
	var base := m.scale
	var tw := m.create_tween()
	tw.tween_property(m, "scale", Vector2(base.x * 1.5, base.y * 0.6), 0.04)
	tw.tween_property(m, "scale", Vector2(base.x * 1.2, base.y * 1.44), 0.05)
	tw.tween_property(m, "scale", Vector2(0.01, 0.01), 0.06)
	tw.parallel().tween_property(m, "modulate:a", 0.0, 0.06)
	tw.tween_callback(m.queue_free)
	var flash := Sprite2D.new()
	flash.texture = Art.tex("popFlash")
	flash.position = m.position
	flash.z_index = T.z(13)
	flash.scale = Vector2(0.26, 0.26)
	flash.rotation = randf_range(0, PI / 4)
	world.add_child(flash)
	var ft := flash.create_tween().set_parallel()
	ft.tween_property(flash, "scale", Vector2(0.95, 0.95), 0.1)
	ft.tween_property(flash, "modulate:a", 0.0, 0.12)
	ft.chain().tween_callback(flash.queue_free)
	_popcorn_burst(m.point(), randi_range(3, 5), 1)
	if now - last_pop_haptic > 0.05:
		last_pop_haptic = now
		Save.buzz(4)


func _popcorn_burst(p: Vector2, pieces: int, spread: float) -> void:
	for i in pieces:
		var piece := Sprite2D.new()
		piece.texture = Art.tex("popcorn%02d" % randi_range(1, 3))
		piece.position = T.v(p.x, p.y)
		piece.z_index = T.z(13)
		var s := randf_range(0.47, 0.8)
		piece.scale = Vector2(s, s)
		piece.rotation = randf_range(0, TAU)
		world.add_child(piece)
		var dx := randf_range(-40, 70) * spread + scroll_speed * 0.25
		var up := randf_range(40, 95) * spread
		var fall := randf_range(120, 220)
		var start := piece.position
		var mid := start + Vector2(dx * 0.45, -up)
		var end := mid + Vector2(dx * 0.55, up + fall)
		var tw := piece.create_tween()
		tw.tween_property(piece, "position", mid, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(piece, "position", end, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(piece, "modulate:a", 0.0, 0.27).set_delay(0.23)
		tw.tween_callback(piece.queue_free)
		piece.create_tween().tween_property(piece, "rotation", piece.rotation + randf_range(-7, 7), 0.72)


func _score_hoop(e: Entity) -> void:
	Sfx.play("hoop")
	e.is_live = false
	_register_hit()
	var points := T.HOOP_POINTS * multiplier
	score += points
	_pop_text(L.t("HOOP! +%d", [points]), Vector2(e.x, e.y + 60), Color(0.5, 0.9, 1))
	var tw := e.create_tween()
	tw.tween_property(e, "scale", e.scale * 1.3, 0.1)
	tw.tween_property(e, "scale", e.scale, 0.15)
	_light_glow(e)
	Save.buzz(8)


func _light_glow(e: Entity) -> void:
	if e.glow == null:
		return
	var g := e.glow
	var pulse = g.get_meta("pulse", null)
	if pulse is Tween and pulse.is_valid():
		pulse.kill()
	g.modulate.a = 1
	var tw := g.create_tween().set_parallel()
	tw.tween_property(g, "scale", Vector2(1.6, 1.6), 0.5)
	tw.tween_property(g, "modulate:a", 0.6, 0.4).set_delay(0.3)


func _score_ring(e: Entity) -> void:
	Sfx.play("ring")
	e.is_live = false
	_register_hit()
	rings_scored += 1
	var points := T.RING_POINTS * multiplier
	score += points
	hud.set_rings_scored(rings_scored)
	_pop_text(L.t("RING %d/%d  +%d", [rings_scored, rings_needed, points]), Vector2(e.x, e.y + 100), Color(0.45, 1, 0.85))
	_light_glow(e)
	e.spr.modulate = Color(0.5, 1, 0.9).lerp(Color.WHITE, 0.5)
	Save.buzz(8)
	if rings_scored >= rings_needed:
		_rise_to_surface()


# MARK: Day cycle and eclipse

func _time_of_day_changed(phase: String) -> void:
	if phase == "dawn":
		days_completed += 1
		var day_points := T.DAY_BONUS * days_completed
		score += day_points
		var sign_info := MayaDays.sign_for(days_completed + 1)
		hud.show_banner(L.t("DAY %d · %s", [days_completed + 1, String(sign_info[0]).to_upper()]),
			L.t("%s. You survived a whole day!  +%d", [L.t(String(sign_info[1])), day_points]), 2.2)
		Sfx.play("day")
		Save.buzz(30)
		if T.BONUS_STAGE_ON and tutorial_step < 0 and bonus == null:
			bonus_due = 2.6
	hud.set_day(days_completed + 1, Background.DISPLAY[phase])
	if phase == "midday" and days_completed + 1 >= T.ECLIPSE_FROM_DAY and tutorial_step < 0 and randf() < T.ECLIPSE_CHANCE:
		eclipse_due = 4.0


func _update_eclipse(dt: float) -> void:
	if eclipse_due >= 0:
		eclipse_due -= dt
		if eclipse_due < 0:
			if realm == T.ABOVE and weather.storminess < 0.1 and bonus == null:
				_start_eclipse()
	if not is_eclipse:
		background.eclipse = 0
		return
	eclipse_time_left -= dt
	var elapsed := T.ECLIPSE_SECONDS - eclipse_time_left
	var ramp := clampf(minf(elapsed / 2.5, maxf(0, eclipse_time_left) / 2.5), 0, 1)
	background.eclipse = ramp * ramp * (3 - 2 * ramp)
	if eclipse_time_left <= 0:
		eclipse_time_left = 0
		background.eclipse = 0
		hud.show_banner(L.t("THE SUN RETURNS"), "", 1.2)


func _start_eclipse() -> void:
	eclipse_time_left = T.ECLIPSE_SECONDS
	hud.show_banner(L.t("ECLIPSE!"), L.t("The sun is devoured: everything scores double"), 2.2)
	Sfx.play("warning")
	Save.buzz(40)


# MARK: Bonus stage

func _update_bonus(dt: float) -> void:
	if bonus == null:
		if bonus_due < 0:
			return
		# Wait until Axol is in the open sky and nothing else special is going on.
		if realm != T.ABOVE or is_rushing or is_eclipse:
			return
		bonus_due -= dt
		if bonus_due < 0:
			_start_bonus()
		return
	bonus.update(dt, cam, player.point())
	for e in bonus.events:
		if e == "tell":
			Sfx.play("charge")
			Save.buzz(10)
	bonus.events.clear()
	if bonus.crashed:
		_bonus_crash()
	elif bonus.finished:
		_end_bonus()


func _start_bonus() -> void:
	generator.clear()
	bonus = BonusStage.new(world)
	bonus.clock = -3.6  # the waves start once Axol has reached space
	# Lift-off: helmet on, and up he goes while the sky turns to space around him.
	space = SpaceLayer.new()
	world.add_child(space)
	space_launch = true
	player.set_helmet(true)
	player.gravity_scale = SPACE_GRAVITY
	hud.show_banner(L.t("BONUS STAGE"), L.t("Shoot them all for a PERFECT!"), 2.4)
	Sfx.play("rise")
	Save.buzz(30)


func _space_floor() -> float:
	return T.camera_max(T.ABOVE) - 150  # 150 px below the middle of the screen


func _update_space(dt: float) -> void:
	if space == null:
		return
	if space_launch:
		player.velocity_y = maxf(player.velocity_y, 1100)
		if player.y >= _space_floor() + 160:
			space_launch = false
			player.velocity_y = 200
			player.space_floor = _space_floor()
	space.update(dt, cam, view)
	if space.is_gone():
		space.queue_free()
		space = null


func _bonus_hit(w: Vector2) -> void:
	var boom := Flipbook.burst(Art.frames("alienBoom", 9), 0.035)
	boom.position = T.v(w.x, w.y)
	boom.z_index = T.z(20)
	boom.scale = Vector2(0.6, 0.6)
	boom.material = Art.add_material
	world.add_child(boom)
	score += BonusStage.POINTS
	_register_hit()
	_pop_text("+%d" % BonusStage.POINTS, Vector2(w.x, w.y + 50), Color(0.5, 1, 0.6))
	Sfx.play("alienboom")
	Save.buzz(8)


## A diver got Axol: a bang, a knock, and the stage is over - he falls back to Earth.
func _bonus_crash() -> void:
	var w := bonus.crash_at
	var boom := Flipbook.burst(Art.frames("alienBoom", 9), 0.035)
	boom.position = T.v(w.x, w.y)
	boom.z_index = T.z(20)
	boom.scale = Vector2(0.8, 0.8)
	boom.material = Art.add_material
	world.add_child(boom)
	Sfx.play("smash")
	Save.buzz(60)
	player.velocity_y = 260
	var tw := player.create_tween()
	tw.tween_property(player, "modulate", Color(1, 0.4, 0.4), 0.08)
	tw.tween_property(player, "modulate", Color.WHITE, 0.4)
	_end_bonus(true)


func _end_bonus(crashed := false) -> void:
	var hits := bonus.hits
	bonus.clear()
	bonus = null
	generator.next_x = view_right + 400
	# Back down to Earth.
	if space != null:
		space.leave()
	space_launch = false
	player.space_floor = -INF
	player.gravity_scale = 1.0
	player.set_helmet(false)
	if hits == BonusStage.TOTAL:
		score += BonusStage.PERFECT_BONUS
		hud.show_banner(L.t("PERFECT!"), L.t("All %d hit!  +%d bonus", [hits, BonusStage.PERFECT_BONUS]), 2.6)
		Sfx.play("day")
		Save.buzz(50)
	else:
		var why := L.t("An alien got you! Back to Earth") if crashed else ""
		hud.show_banner(L.t("HITS %d/%d  +%d", [hits, BonusStage.TOTAL, hits * BonusStage.POINTS]), why, 2.4 if crashed else 2.0)
		Sfx.play("click")


# MARK: Damage and death

func _hurt_player() -> void:
	if state != State.RUNNING or now < player.invulnerable_until or is_rushing:
		return
	combo = 0
	if realm == T.ABOVE:
		_fall_to_underworld()
	else:
		_die("Taken by Xibalba")


func _die(reason: String) -> void:
	if state == State.DEAD:
		return
	background.stop_clock()
	_pop_all_shots()
	state = State.DEAD
	dead_time = 0
	fly_touches.clear()
	key_fly = false
	ball_in_flight = false
	ball.visible = false
	var ghost_death := player.is_ghost
	if ghost_death:
		player.die_as_ghost()
		var t := create_tween()
		t.tween_interval(Player.GHOST_DEATH_PLUNGE_AT)
		t.tween_callback(func():
			Sfx.play("fall")
			Save.buzz(60))
	else:
		player.die()
		_explode(player.point())
		Save.buzz(60)
	var best := Save.best_score
	var is_new_best := score > best
	if is_new_best:
		Save.best_score = score
	var day := days_completed + 1
	if day > Save.best_day:
		Save.best_day = day
	hud.set_warnings([])
	hud.clear_for_game_over()
	menus.set_pause_button(false)
	var final_score := score
	var distance := metres
	Sfx.play("gameover")
	var tw := create_tween()
	tw.tween_interval(1.9 if ghost_death else 0.9)
	tw.tween_callback(func():
		menus.show_game_over("NEW BEST!" if is_new_best else "GAME OVER", reason, final_score, distance, day, maxi(best, final_score))
		if is_new_best:
			Sfx.play("newbest"))


# MARK: Effects

func _explode(p: Vector2, s := 0.6, delay := 0.0) -> void:
	var boom := Flipbook.new()
	boom.texture = Art.tex("boom01")
	boom.position = T.v(p.x, p.y)
	boom.scale = Vector2(s, s)
	boom.z_index = T.z(20)
	boom.visible = delay <= 0
	boom.finished.connect(boom.queue_free)
	world.add_child(boom)
	if delay > 0:
		var tw := boom.create_tween()
		tw.tween_interval(delay)
		tw.tween_callback(func():
			boom.visible = true
			boom.play(Art.frames("boom", 8), 0.035, false))
	else:
		boom.play(Art.frames("boom", 8), 0.035, false)


func _dust(p: Vector2) -> void:
	var puff := Flipbook.burst(Art.frames("boom", 8), 0.03)
	puff.position = T.v(p.x, p.y)
	puff.scale = Vector2(0.5, 0.5)
	puff.z_index = T.z(20)
	puff.modulate = Color(0.45, 0.3, 0.2).lerp(Color.WHITE, 0.2)
	world.add_child(puff)


func _ring_burst(p: Vector2) -> void:
	var g := Art.sprite(Art.tex("ringGlow"), true)
	g.position = T.v(p.x, p.y)
	g.rotation = -PI / 2
	g.z_index = T.z(19)
	world.add_child(g)
	var tw := g.create_tween().set_parallel()
	tw.tween_property(g, "scale", Vector2(4, 4), 0.6)
	tw.tween_property(g, "modulate:a", 0.0, 0.6)
	tw.chain().tween_callback(g.queue_free)


## The Maya colours a stalactite's spirit escapes in when it crumbles.
const SPIRIT_COLORS := [Color(0.25, 0.95, 0.85), Color(0.35, 0.9, 0.4), Color(1, 0.8, 0.25),
	Color(0.95, 0.3, 0.75), Color(0.55, 0.45, 1)]


## A stalactite breaking: stone shards tumble away and glowing Maya-coloured motes drift up, like a spirit
## escaping the rock. `p` is y-up.
func _crumble(p: Vector2, on_ground: bool) -> void:
	Sfx.play("land" if on_ground else "smash")
	Save.buzz(20 if on_ground else 30)
	var fl := T.floor_of(realm) + 6
	for i in 6:
		var shard := Sprite2D.new()
		shard.texture = Art.tex("stoneShard%02d" % randi_range(1, 4))
		var sy := p.y + randf_range(-10, 20)
		shard.position = T.v(p.x + randf_range(-14, 14), sy)
		shard.z_index = T.z(13)
		var sc := randf_range(0.55, 1)
		shard.scale = Vector2(sc, sc)
		shard.rotation = randf_range(0, TAU)
		world.add_child(shard)
		var dx := randf_range(-110, 110) + scroll_speed * 0.15
		var up := randf_range(30, 90) if on_ground else randf_range(40, 130)
		var drop := maxf(fl - sy - up, -260)
		var start := shard.position
		var peak := start + Vector2(dx * 0.4, -up)
		var land := peak + Vector2(dx * 0.6, -drop)
		var tw := shard.create_tween()
		tw.tween_property(shard, "position", peak, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(shard, "position", land, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_interval(0.15)
		tw.tween_property(shard, "modulate:a", 0.0, 0.25)
		tw.tween_callback(shard.queue_free)
		shard.create_tween().tween_property(shard, "rotation", shard.rotation + randf_range(-9, 9), 0.55)
	var flash := Art.glow(Art.tex("spiritMote"), SPIRIT_COLORS.pick_random())
	flash.position = T.v(p.x, p.y)
	flash.z_index = T.z(14)
	flash.scale = Vector2(1.2, 1.2)
	world.add_child(flash)
	var ftw := flash.create_tween().set_parallel()
	ftw.tween_property(flash, "scale", Vector2(3.4, 3.4), 0.35)
	ftw.tween_property(flash, "modulate:a", 0.0, 0.35)
	ftw.chain().tween_callback(flash.queue_free)
	for i in 16:
		var mote := Art.glow(Art.tex("spiritMote"), SPIRIT_COLORS[i % SPIRIT_COLORS.size()])
		mote.position = T.v(p.x + randf_range(-24, 24), p.y + randf_range(-6, 16))
		mote.z_index = T.z(14)
		var ms := randf_range(0.25, 0.6)
		mote.scale = Vector2(ms, ms)
		mote.modulate.a = 0
		world.add_child(mote)
		var duration := randf_range(0.9, 1.5)
		var target := mote.position + Vector2(randf_range(-70, 70) + scroll_speed * 0.2, -randf_range(70, 190))
		var mt := mote.create_tween()
		mt.tween_interval(randf_range(0, 0.12))
		mt.tween_property(mote, "modulate:a", 0.95, 0.12)
		mt.parallel().tween_property(mote, "position", target, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		mt.parallel().tween_property(mote, "scale", mote.scale * 1.6, duration)
		mt.parallel().tween_property(mote, "rotation", randf_range(-3, 3), duration)
		mt.parallel().tween_property(mote, "modulate:a", 0.0, duration * 0.5).set_delay(0.12 + duration * 0.4)
		mt.tween_callback(mote.queue_free)


func _pop_text(text: String, p: Vector2, color: Color) -> void:
	var l := Art.label(text, 24, color)
	l.z_index = T.z(50)
	world.add_child(l)
	Art.place_label(l, T.v(p.x, p.y))
	var tw := l.create_tween().set_parallel()
	tw.tween_property(l, "position:y", l.position.y - 70, 0.8)
	tw.tween_property(l, "modulate:a", 0.0, 0.4).set_delay(0.4)
	tw.chain().tween_callback(l.queue_free)


# MARK: Input

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_touch_began(event.index, event.position)
		else:
			fly_touches.erase(event.index)
	elif event is InputEventKey and not event.echo:
		if event.keycode in [KEY_SPACE, KEY_W, KEY_UP]:
			key_fly = event.pressed and state != State.DEAD and not is_game_paused
			if event.pressed and state == State.READY and not menus.is_blocking:
				start_run()
		elif event.pressed and event.keycode in [KEY_ESCAPE, KEY_P]:
			if is_game_paused:
				menu_resume()
			else:
				pause_game()


func _touch_began(index: int, p: Vector2) -> void:
	if menus.consumes(p) or is_game_paused:
		return
	if tutorial_step >= 0 and hud.is_on_skip(p):
		_finish_tutorial()
		return
	if state == State.READY:
		start_run()
	elif state == State.DEAD:
		return
	var fly_side := p.x > view.x / 2 if Save.swap_controls else p.x < view.x / 2
	var world_point := Vector2(cam.x - view.x / 2 + p.x, cam.y + view.y / 2 - p.y)
	# Left-handed, you aim on the left half, where Axol is; treat the tap as if it were on the right half,
	# so you aim by how high you tap and the ball always flies forward.
	if Save.swap_controls:
		world_point.x += view.x / 2
	if fly_side:
		fly_touches[index] = true
	else:
		if tutorial_step == 1:
			tutorial_taps += 1
			hud.pulse()
		if rapid_fire:
			_fire_shot(world_point, p)
		else:
			_throw_ball(world_point)


func start_run() -> void:
	rapid_fire = Save.rapid_fire
	state = State.RUNNING
	start_x = player.x
	run_speed = T.START_SPEED
	speed_tier = 0
	menus.hide_menu()
	menus.set_pause_button(true)
	hud.set_running(true)
	hud.set_day(1, "Dawn")
	if Save.tutorial_done:
		generator.start(player.x + T.FIRST_SPAWN_DISTANCE, T.ABOVE)
		background.start_clock()
	else:
		_start_tutorial()


# MARK: First-run tutorial

func _start_tutorial() -> void:
	tutorial_step = 0
	tutorial_progress = 0
	player.invulnerable_until = INF
	_show_tutorial_step()


func _show_tutorial_step() -> void:
	var swapped := Save.swap_controls
	var fly_side := L.side(not swapped)
	var fire_side := L.side(swapped)
	match tutorial_step:
		0:
			hud.show_tutorial(1, 3, L.t("HOLD THE %s SIDE TO FLY", [fly_side]), L.t("Let go to drop back down"), 1 if swapped else -1)
		1:
			hud.show_tutorial(2, 3, L.t("TAP THE %s SIDE TO FIRE", [fire_side]),
				L.t("Axol throws a ball wherever you tap") if rapid_fire else L.t("Throw the ball, then catch it again"), -1 if swapped else 1)
			var offsets := [70.0, -60.0]
			for i in offsets.size():
				var target := Entity.mine()
				var yy := clampf(player.y + offsets[i], T.floor_of(realm) + 80, T.ceiling_of(realm) - 80)
				generator.add(target, view_right + 60 + i * 160, yy)
		_:
			hud.show_tutorial(3, 3, L.t("DODGE HELMETS, POP MAIZE"), L.t("One hit sends you to the underworld"), 0)
			generator.start(player.x + 500, T.ABOVE)
	Sfx.play("click")


func _update_tutorial(dt: float) -> void:
	if tutorial_step < 0:
		return
	match tutorial_step:
		0:
			if thrusting:
				var before := tutorial_progress
				tutorial_progress += dt
				if int(before / 0.4) != int(tutorial_progress / 0.4):
					hud.pulse()
			if tutorial_progress >= 1.2:
				_advance_tutorial()
		1:
			if tutorial_taps >= 3:
				tutorial_progress += dt
				if tutorial_progress >= 0.6:
					_advance_tutorial()
		_:
			tutorial_progress += dt
			if tutorial_progress >= 6:
				_finish_tutorial()


func _advance_tutorial() -> void:
	tutorial_step += 1
	tutorial_progress = 0
	tutorial_taps = 0
	Save.buzz(10)
	_show_tutorial_step()


func _finish_tutorial() -> void:
	if tutorial_step < 0:
		return
	var skipped := tutorial_step < 2
	tutorial_step = -1
	Save.tutorial_done = true
	hud.hide_tutorial()
	if skipped:
		generator.start(player.x + T.FIRST_SPAWN_DISTANCE, T.ABOVE)
	player.invulnerable_until = now + 1
	start_x = player.x
	background.start_clock()
	# The other fire mode lives in Settings; point new players at it once.
	var tip := "Tip: try Bouncy Ball mode in Settings" if Save.rapid_fire else "Tip: try Rapid Fire mode in Settings"
	hud.show_banner(L.t("GO!"), L.t(tip), 2.2)
	Sfx.play("day")


# MARK: Pause and menus

func pause_game() -> void:
	if is_game_paused or not (state == State.RUNNING or state == State.FALLING or state == State.RISING):
		return
	is_game_paused = true
	get_tree().paused = true
	fly_touches.clear()
	key_fly = false
	Sfx.set_rain(0)
	menus.set_pause_button(false)
	menus.show_pause()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if not autoplay:
			pause_game()


func menu_pause() -> void:
	pause_game()


func menu_resume() -> void:
	is_game_paused = false
	get_tree().paused = false
	menus.hide_menu()
	menus.set_pause_button(true)


func menu_play() -> void:
	start_run()


func menu_restart() -> void:
	_restart(true)


func menu_home() -> void:
	_restart(false)


func menu_reset_best() -> void:
	Save.best_score = 0
	Save.best_day = 0


func _restart(playing: bool) -> void:
	start_immediately = playing
	get_tree().paused = false
	get_tree().reload_current_scene()


# MARK: Automated play (CI smoke test and screenshots)

var _auto_report := 0.0

func _autoplay(dt: float) -> void:
	if marketing_dir != "":
		_marketing(dt)
		return
	auto_clock += dt
	_auto_report -= dt
	if _auto_report <= 0:
		_auto_report = 1.0
		print("t=%.0f state=%d realm=%d x=%.0f y=%.0f cam=(%.0f,%.0f) ents=%d shots=%d nodes=%d" % [auto_clock, state, realm, player.x, player.y, cam.x, cam.y, generator.entities.size(), shots.size(), world.get_child_count()])
	if quit_at > 0 and auto_clock >= quit_at:
		print("AUTOPLAY DONE at %.1f s, score %d, %d m, state %d" % [auto_clock, score, metres, state])
		get_tree().quit(0)
		return
	if shots_dir != "" or showcase:
		# Screenshot run: start from the home screen, and stay alive except when a scripted beat says otherwise.
		if state == State.READY:
			_auto_event(1.5, func(): _shot("00_title"))
			_auto_event(2.5, func(): start_run())
			return
		if state == State.RUNNING:
			player.invulnerable_until = now + 0.5
			soul = maxf(soul, 0.6)
	if state == State.RUNNING:
		# Steer toward a target height, with an eye on the nearest hazard, and keep firing.
		if randf() < dt * 0.8:
			auto_target_y = randf_range(T.floor_of(realm) + 60, minf(T.ceiling_of(realm) - 60, cam.y + view.y / 2 - 60))
		key_fly = player.y < auto_target_y
		auto_fire_clock -= dt
		if auto_fire_clock <= 0:
			auto_fire_clock = 0.12 if not (bonus_test and bonus != null) else 0.5
			var target := Vector2(player.x + 400, player.y)
			var best_d := INF
			for e in generator.entities:
				if not is_instance_valid(e) or not e.is_live:
					continue
				if e.kind in [Entity.Kind.MAIZE, Entity.Kind.WISP]:
					continue
				var d: float = e.x - player.x
				if d > 60 and d < view.x * 0.7 and d < best_d:
					best_d = d
					target = e.point()
			if bonus != null:
				var bd := INF
				for a in bonus.aliens:
					if a.live and not a.gone and a.node != null and a.pos.x > -250 and a.pos.x < bd:
						bd = a.pos.x
						target = cam + a.pos + Vector2(60, 0)
			var screen := Vector2(target.x - cam.x + view.x / 2, cam.y + view.y / 2 - target.y)
			if rapid_fire:
				_fire_shot(target, screen)
			else:
				_throw_ball(target)
	if showcase:
		_showcase_beats()
		return
	if bonus_test:
		_auto_event(3.0, func(): bonus_due = 0.01)
		for t in [5.0, 6.5, 8.0, 9.5, 12.0, 14.0, 16.0, 18.0, 20.0]:
			_auto_event(t, func(): _shot("bonus_%04.1f" % t))
		return
	# Scripted beats so every part of the game runs at least once.
	_auto_event(3.0, func(): _shot("01_running"))
	_auto_event(9.0, func(): _hurt_player_forced())
	_auto_event(13.0, func(): _shot("02_xibalba"))
	_auto_event(14.6, func():
		if realm == T.UNDERWORLD:
			_crumble(Vector2(player.x + 300, T.floor_of(realm) + 14), true)
			_crumble(Vector2(player.x + 560, player.y + 60), false))
	_auto_event(15.0, func(): _shot("02b_crumble"))
	_auto_event(16.0, func(): _shot("03_xibalba_lords"))
	_auto_event(20.0, func():
		if realm == T.UNDERWORLD and state == State.RUNNING:
			_rise_to_surface())
	_auto_event(24.0, func(): weather.force_storm())
	_auto_event(31.0, func(): _shot("04_storm"))
	_auto_event(34.0, func():
		if state == State.RUNNING and realm == T.ABOVE:
			_start_eclipse())
	_auto_event(39.0, func(): _shot("05_eclipse"))
	_auto_event(45.0, func(): _shot("06_later"))
	_auto_event(52.0, func(): _shot("07_aliens"))
	_auto_event(58.0, func():
		var q := Entity.quetzal()
		generator.add(q, player.x + 200, player.y))
	_auto_event(59.0, func(): _shot("08_rush"))
	_auto_event(66.0, func():
		player.invulnerable_until = 0
		if state == State.RUNNING:
			if realm == T.ABOVE:
				_fall_to_underworld()
			else:
				_die("Taken by Xibalba"))
	_auto_event(70.0, func():
		if state == State.RUNNING:
			player.invulnerable_until = 0
			_die("Taken by Xibalba"))
	_auto_event(73.0, func(): _shot("09_game_over"))
	_auto_event(75.0, func(): menus.show_settings(func(): pass))
	_auto_event(76.0, func(): _shot("10_settings"))
	_auto_event(77.0, func(): menus.show_how_to_play(func(): pass))
	_auto_event(78.0, func(): _shot("11_how_to_play"))


## The showcase tour: every feature in about three minutes. The day changes by itself at ~103 s, which
## brings on the space bonus stage.
func _showcase_beats() -> void:
	_auto_event(24.0, func(): _hurt_player_forced())  # into Xibalba
	_auto_event(36.0, func():
		if realm == T.UNDERWORLD:
			_crumble(Vector2(player.x + 320, T.floor_of(realm) + 14), true)
			_crumble(Vector2(player.x + 600, player.y + 60), false))
	_auto_event(44.0, func():
		if realm == T.UNDERWORLD and state == State.RUNNING:
			_rise_to_surface())
	_auto_event(50.0, func(): weather.force_storm())
	_auto_event(64.0, func():
		if state == State.RUNNING and realm == T.ABOVE:
			_start_eclipse())
	_auto_event(78.0, func():
		var q := Entity.quetzal()
		generator.add(q, player.x + 200, player.y))
	_auto_event(140.0, func():
		rapid_fire = false  # show Bouncy Ball mode
		Save.rapid_fire = false)
	_auto_event(160.0, func(): _hurt_player_forced())
	_auto_event(166.0, func():
		if state == State.RUNNING:
			player.invulnerable_until = 0
			_die("Taken by Xibalba"))
	_auto_event(172.0, func(): menus.show_settings(func(): pass))
	_auto_event(176.0, func(): menus.show_how_to_play(func(): pass))


func _auto_event(at: float, action: Callable) -> void:
	if auto_clock >= at and not auto_events_done.has(at):
		auto_events_done[at] = true
		action.call()


func _hurt_player_forced() -> void:
	player.invulnerable_until = 0
	if state == State.RUNNING:
		_hurt_player()


func _shot(name_of_shot: String) -> void:
	print("AUTOPLAY %s: t=%.1f state=%d realm=%d score=%d metres=%d entities=%d" % [name_of_shot, auto_clock, state, realm, score, metres, generator.entities.size()])
	if shots_dir == "":
		return
	DirAccess.make_dir_recursive_absolute(shots_dir)
	var image := get_viewport().get_texture().get_image()
	if image:
		image.save_png("%s/%s.png" % [shots_dir, name_of_shot])


# MARK: App Store scenes (--marketing=DIR)

## Each beat runs once when the marketing clock passes its time.
func _mk(at: float, action: Callable) -> void:
	if _mk_clock >= at and not _mk_done.has(at):
		_mk_done[at] = true
		action.call()


func _mk_shot(name_of_shot: String) -> void:
	DirAccess.make_dir_recursive_absolute(marketing_dir)
	var image := get_viewport().get_texture().get_image()
	if image:
		image.save_png("%s/%s.png" % [marketing_dir, name_of_shot])
	print("MARKETING %s at %.1f player=(%.0f,%.0f) cam=(%.0f,%.0f)" % [name_of_shot, _mk_clock, player.x, player.y, cam.x, cam.y])
	for e in generator.entities:
		if is_instance_valid(e) and e.kind != Entity.Kind.MAIZE:
			print("   kind=%d dx=%.0f y=%.0f live=%s" % [e.kind, e.x - player.x, e.y, e.is_live])


## Clears the level and parks Axol at a height, ready to stage a scene.
func _mk_reset(height: float) -> void:
	for e in generator.entities:
		if is_instance_valid(e):
			e.queue_free()
	generator.entities = []
	generator.next_x = INF
	_pop_all_shots()
	player.y = height
	player.velocity_y = 0
	auto_target_y = height
	bird_warning_left = 0
	hud.set_warnings([])


func _mk_time(name_of_time: String) -> void:
	background.time_index = Background.TIMES.find(name_of_time)
	background.clock = 2.0
	background._crossfade(name_of_time)
	hud.set_day(days_completed + 1, Background.DISPLAY[name_of_time])


func _mk_word(text: String, x0: float, top_y: float) -> void:
	var pattern := MaizePatterns.word(text)
	for c in MaizePatterns.cells(pattern):
		generator.add(Entity.maize(), x0 + c.x * 34, top_y - c.y * 34)


func _mk_fire_at(targets: Array) -> void:
	for t in targets:
		var tp: Vector2 = t
		_fire_shot(tp, Vector2.ZERO)


func _marketing(dt: float) -> void:
	_mk_clock += dt
	var due := []
	for p in _mk_pending:
		if _mk_clock >= p[0]:
			due.append(p)
	for p in due:
		_mk_pending.erase(p)
		(p[1] as Callable).call()
	if state == State.READY:
		_mk(0.5, func():
			Save.tutorial_done = true
			start_run()
			background.stop_clock())
		return
	if state == State.RUNNING:
		player.invulnerable_until = now + 0.5
		key_fly = player.y < auto_target_y
		bird_countdown = 999
		if realm == T.UNDERWORLD:
			soul = maxf(soul, 0.4)

	_mk(2.0, func(): _mk_time("morning"))
	_scene(4.6, "1_jungle", 330.0, func(ax: Callable) -> Array:
		score = 1840
		combo = 6
		combo_time_left = 9
		_mk_word("OLE!", ax.call(60), 640)
		generator.add(Entity.mine(), ax.call(560), 280)
		generator.add(Entity.mine(), ax.call(1000), 560)
		generator.add(Entity.mine(), ax.call(1120), 250)
		generator.add(Entity.hoop(), ax.call(820), 330)
		for i in 3:
			generator.add(Entity.maize(), ax.call(880 + i * 50), 330)
		return [Vector2(ax.call(560), 280), Vector2(ax.call(820), 330)])

	_mk(5.6, func():
		_mk_reset(player.y)
		player.invulnerable_until = 0
		_fall_to_underworld())
	_scene(10.2, "2_xibalba", T.floor_of(T.UNDERWORLD) + 250, func(ax: Callable) -> Array:
		var fl := T.floor_of(T.UNDERWORLD)
		soul = 0.42
		rings_scored = 1
		hud.set_rings_scored(1)
		score = 2410
		generator.add(Entity.ring(), ax.call(560), fl + 300)
		generator.add(Entity.serpent(T.SERPENT_LENGTH), ax.call(900) + 72, fl + 260)
		for i in 4:
			generator.add(Entity.wisp(), ax.call(240 + i * 60), fl + 360 + sin(i * 1.3) * 30)
		generator.add(Entity.skull(), ax.call(590), fl + 420)
		generator.add(Entity.skull(), ax.call(1150), fl + 200)
		var crumble_x: float = ax.call(400)
		_mk_later(0.3, func(): _crumble(Vector2(crumble_x, fl + 14), true))
		return [Vector2(ax.call(560), fl + 300)])

	_mk(11.5, func():
		_mk_reset(player.y)
		_rise_to_surface())
	_mk(14.0, func():
		_mk_time("midday")
		_start_eclipse())
	_scene(18.4, "3_eclipse", 480.0, func(ax: Callable) -> Array:
		score = 4975
		combo = 9
		combo_time_left = 9
		_mk_word("WOW", ax.call(140), 760)
		generator.add(Entity.mine(), ax.call(760), 380)
		generator.add(Entity.mine(), ax.call(1040), 520)
		generator.add(Entity.mine(), ax.call(540), 300)
		for i in 5:
			generator.add(Entity.maize(), ax.call(240 + i * 50), 470)
		return [Vector2(ax.call(760), 380), Vector2(ax.call(540), 300)])

	_mk(20.0, func():
		eclipse_time_left = 0
		background.eclipse = 0
		_mk_time("twilight")
		weather.force_storm())
	_scene(28.0, "4_storm", 560.0, func(ax: Callable) -> Array:
		score = 6120
		generator.add(Entity.mine(), ax.call(700), 700)
		generator.add(Entity.mine(), ax.call(940), 420)
		for i in 8:
			generator.add(Entity.maize(), ax.call(300 + i * 55), 600 + sin(i * 0.8) * 80)
		_mk_later(0.4, func(): weather._strike(view, cam))
		_mk_later(0.52, func(): weather._strike(view, cam))
		return [Vector2(ax.call(700), 700)])

	_mk(30.0, func():
		weather.storm_left = 0
		weather.intensity = 0
		_mk_time("morning"))
	_scene(33.0, "5_rush", 500.0, func(ax: Callable) -> Array:
		score = 7350
		var q := Entity.quetzal()
		generator.add(q, player.x + 40, player.y)
		_catch_quetzal(q)
		generator.bonus_mode = true
		for i in 16:
			generator.add(Entity.maize(), ax.call(200 + i * 52), 520 + sin(i * 0.55) * 140)
		return [])

	_mk(39.0, func():
		rush_time_left = 0
		_end_rush()
		_mk_time("evening"))
	_scene(43.0, "6_aliens", 230.0, func(ax: Callable) -> Array:
		score = 9080
		var w := Entity.walker()
		w.shots_left = 3
		w.velocity.x = 0
		generator.add(w, ax.call(900), T.floor_of(T.ABOVE) + T.WALKER_FOOT_DEPTH * T.WALKER_SCALE - 2)
		var f := Entity.flyer()
		f.shots_left = 3
		f.cooldown = 0.1
		generator.add(f, ax.call(640), 420)
		generator.add(Entity.mine(), ax.call(380), 520)
		return [Vector2(ax.call(900), 140)])
	_mk(44.5, func(): get_tree().quit(0))


## Stages one App Store scene. At `at - 1.5` Axol heads for `height` and the level is cleared. At `at`,
## `build(ax)` places things, where ax(dx) is the world x that will be dx right of Axol when the picture is
## taken 0.6 s later; it returns the points to fire at.
func _scene(at: float, shot_name: String, height: float, build: Callable) -> void:
	_mk(at - 1.5, func():
		_mk_reset(player.y)
		auto_target_y = height)
	_mk(at, func():
		_mk_reset(height)
		var base := player.x + scroll_speed * 0.6
		var targets: Array = build.call(func(dx: float) -> float: return base + dx)
		# Hold the maize on its fullest frame so words read clearly in a still picture.
		for e in generator.entities:
			if is_instance_valid(e) and e.kind == Entity.Kind.MAIZE:
				(e.spr as Flipbook).stop()
				e.spr.texture = Art.tex("maize01")
		_mk_later(0.15, func(): _mk_fire_at(targets)))
	_mk(at + 0.6, func(): _mk_shot(shot_name))
