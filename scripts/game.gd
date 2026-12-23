class_name Game
extends Node2D
## The whole game (GameScene.swift): a tall sky world above, the Xibalba cave below, a running/flying axol,
## and the ball. Rapid fire: every tap fires a ball at your finger. Bouncy ball: one ball you throw and catch.
## Get hit above and you fall into Xibalba as a ghost; shoot the ball through enough stone rings to rise
## again. Get hit down there, or let your soul run out, and the run is over.

enum State { READY, RUNNING, FALLING, RISING, DEAD, INTRO, SURFACE_BURIAL, RECOVERING, CAVE_INSTRUCTION, HELMET_EQUIP, BALLGAME_WON, CORN_HIT }

const CAVE_ENTRY_APPROACH_Y := -80.0
const CAVE_ENTRY_RELEASE_Y := -150.0
const CAVE_ENTRY_CLEAR_Y := -340.0
const CAVE_ENTRY_OPEN_SECONDS := 0.36

## Set before reloading the scene to skip the home screen ("PLAY AGAIN").
static var start_immediately := false
static var continuing_search := false
static var missing_cat_black_white := false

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
var intro: IntroSequence
var abducted_black_white := false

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
var pause_sign: Background.SceneryAnnouncement
var pause_pose: Flipbook
var paused_grounded := false
var paused_walkers := {}
var pause_age := 0.0
var paused_ball_visible := false
var paused_ball_position := Vector2.ZERO
var paused_alien_offsets := {}


var score := 0
var corn := 0
var rally := 0
var shots: Array = []
var combo := 0
var combo_time_left := 0.0
var ball_in_flight := false
var recharge_left := 0.0

var trips := 0
var cave_entry_time := -1.0
var cave_ceiling_cleared := false
var surface_exit: GraveFissure
var rise_open_time := 0.0
const RESURRECTION_LIGHT := preload("res://scripts/resurrection_light.gd")
var resurrection_light: RESURRECTION_LIGHT
var return_grace_until := -1.0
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
var bonus_due := -1.0  # seconds until the day's helmet becomes available
var helmet_pickup: Entity
var helmet_launch_left := -1.0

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

	if not autoplay and not bonus_test:
		abducted_black_white = missing_cat_black_white if continuing_search else bool(Save.get_value("intro_next_black_white", false))
		intro = IntroSequence.new(player, view.x, camera_lead, abducted_black_white, continuing_search)
		world.add_child(intro)
		background.set_intro_night(intro.night_amount)
	continuing_search = false

	if start_immediately or (autoplay and shots_dir == "" and marketing_dir == "" and not showcase):
		start_immediately = false
		start_run()
	else:
		menus.show_title(Save.best_score, Save.best_day)
	cam = Vector2(player.x + camera_lead, view.y / 2)
	if intro != null:
		_update_camera(0.0)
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
			if intro != null:
				intro.idle(dt)
			else:
				player.x += T.START_SPEED * 0.6 * dt
				player.step(dt, false, realm)
		State.RUNNING:
			_update_running(dt)
		State.INTRO:
			var done := intro.step(dt, camera_lead)
			background.set_intro_night(intro.night_amount)
			if done:
				camera.zoom = Vector2.ONE
				_begin_running()
		State.FALLING:
			_update_falling(dt)
		State.SURFACE_BURIAL, State.RECOVERING, State.HELMET_EQUIP, State.BALLGAME_WON, State.CORN_HIT:
			pass # Player tweens drive the collapse and recovery poses.
		State.RISING:
			_update_rising(dt)
		State.DEAD:
			dead_time += dt

	_update_camera(dt)
	if intro != null and intro.complete and intro.continue_escape(dt, view_left, view_right):
		intro.queue_free()
		intro = null
	var phase := background.update(cam, view, dt, state in [State.READY, State.INTRO])
	if phase != "" and state != State.DEAD:
		_time_of_day_changed(phase)
	weather.flight_clouds_allowed = realm == T.ABOVE and space == null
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
	if return_grace_until >= 0.0 and (player.y <= player.floor_level(T.ABOVE) + 10.0 or now >= return_grace_until):
		_finish_surface_return()
	_update_rush(dt)
	_update_eclipse(dt)
	_update_bonus(dt)
	_update_ball(dt)
	_update_shots(dt)
	_update_combo(dt)
	_update_tutorial(dt)
	if realm == T.ABOVE:
		if tutorial_step < 0 and not is_rushing and bonus == null and return_grace_until < 0.0:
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
	if intro != null and state in [State.READY, State.INTRO]:
		camera.zoom = Vector2.ONE * intro.zoom
		cam = Vector2(intro.camera_x, view.y / (2.0 * intro.zoom))
		return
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
	var follow := T.CAMERA_FOLLOW * (1.8 if state in [State.FALLING, State.SURFACE_BURIAL] else 1.0)
	if state == State.RISING:
		follow = T.CAMERA_FOLLOW * 3.0
	cam.y += (target_y - cam.y) * minf(1, follow * dt)


# MARK: Moving between worlds

func _fall_to_underworld() -> void:
	if state != State.RUNNING:
		return
	Sfx.play("smash")
	Save.buzz(60)
	state = State.SURFACE_BURIAL
	hud.set_corn_visible(false)
	if helmet_launch_left >= 0.0:
		helmet_launch_left = -1.0
		bonus_due = 0.0
		player.set_helmet(false)
	helmet_pickup = null
	cave_entry_time = -1.0
	cave_ceiling_cleared = false
	trips += 1
	rally = 0
	combo = 0
	_pop_all_shots()
	ball_in_flight = false
	ball.visible = false
	player.has_ball = true
	player.set_ghost(false)
	fly_touches.clear()
	key_fly = false
	bird_warning_left = 0
	bird_locked_y = NAN
	hud.set_warnings([])
	hud.set_ball_arrow(NAN)
	generator.clear()
	var burial := player.collapse_into_ground(T.ABOVE, _collapse_dust)
	burial.finished.connect(func():
		Sfx.play("crack")
		Sfx.play("fall")
		Sfx.play_music("xibalba")
		state = State.FALLING
		player.begin_ghost_fall(Background.CAVE_ROOF_Y))


func _update_falling(dt: float) -> void:
	if cave_entry_time < 0.0:
		player.x += run_speed * 0.7 * dt
		player.free_fall(dt)
		if player.y <= CAVE_ENTRY_APPROACH_Y:
			player.y = CAVE_ENTRY_APPROACH_Y
			cave_entry_time = 0.0
			background.start_ceiling_opening(player.x)
			Sfx.play("crack")
			_ceiling_debris(player.x)
			_portal_exhaust(background.ceiling_fissure.position, Vector2.DOWN)
	elif cave_entry_time < CAVE_ENTRY_OPEN_SECONDS:
		# Coast toward the roof while it separates, then fall through the aperture.
		cave_entry_time = minf(cave_entry_time + dt, CAVE_ENTRY_OPEN_SECONDS)
		var progress := cave_entry_time / CAVE_ENTRY_OPEN_SECONDS
		player.y = lerpf(CAVE_ENTRY_APPROACH_Y, CAVE_ENTRY_RELEASE_Y, 1.0 - pow(1.0 - progress, 3.0))
		player.velocity_y = -300.0
		background.set_ceiling_opening(smoothstep(0.0, 1.0, progress))
	else:
		player.free_fall(dt)
		if player.y <= CAVE_ENTRY_CLEAR_Y:
			if not cave_ceiling_cleared:
				cave_ceiling_cleared = true
				_portal_exhaust(background.ceiling_fissure.position, Vector2.DOWN, true)
				background.close_ceiling_opening()
			player.x += run_speed * 0.7 * dt
	if player.y <= player.floor_level(T.UNDERWORLD):
		realm = T.UNDERWORLD
		state = State.RECOVERING
		fly_touches.clear()
		key_fly = false
		player.y = player.floor_level(realm)
		player.velocity_y = 0.0
		_dust(Vector2(player.x, T.floor_of(realm) + 4), 0.35)
		Sfx.play("land")
		var recovery := player.recover_from_fall()
		recovery.finished.connect(_begin_underworld_run)


func _ceiling_debris(at_x: float) -> void:
	# Loose pieces fall out of the moving rock edges as the passage opens.
	for side in [-1.0, 1.0]:
		_dust(Vector2(at_x + side * 52.0, -Background.CAVE_ROOF_Y - 10.0), 0.30)
		for i in 4:
			var shard := Art.sprite(Art.tex("stoneShard%02d" % (i + 1)))
			shard.position = T.v(at_x + side * randf_range(14.0, 65.0), randf_range(-Background.CAVE_ROOF_Y - 5.0, -Background.CAVE_ROOF_Y - 38.0))
			shard.scale = Vector2.ONE * randf_range(0.35, 0.60)
			shard.rotation = randf_range(0.0, TAU)
			shard.z_index = T.z(9.8)
			world.add_child(shard)
			var drift := Vector2(side * randf_range(45.0, 100.0), randf_range(150.0, 260.0))
			var tw := shard.create_tween().set_parallel()
			tw.tween_property(shard, "position", shard.position + drift, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_property(shard, "rotation", shard.rotation + side * 5.0, 0.55)
			tw.tween_property(shard, "modulate:a", 0.0, 0.20).set_delay(0.35)
			tw.chain().tween_callback(shard.queue_free)


## Smoke and hot cinders spill from the fissure as the roof opens and seals.
func _portal_exhaust(at: Vector2, direction: Vector2, closing := false) -> void:
	var smoke := CPUParticles2D.new()
	smoke.position = at + direction * 10.0
	smoke.z_index = T.z(19)
	smoke.emitting = false
	smoke.one_shot = true
	smoke.amount = 28 if closing else 44
	smoke.lifetime = 0.92
	smoke.explosiveness = 0.62
	# A small neutral stepped cloud, tinted by the particle gradient.
	var puff := Image.create(24, 24, false, Image.FORMAT_RGBA8)
	puff.fill(Color.TRANSPARENT)
	puff.fill_rect(Rect2i(3, 6, 18, 12), Color(0.82, 0.82, 0.82))
	puff.fill_rect(Rect2i(6, 3, 12, 18), Color(0.93, 0.93, 0.93))
	puff.fill_rect(Rect2i(6, 6, 15, 9), Color.WHITE)
	smoke.texture = ImageTexture.create_from_image(puff)
	smoke.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	smoke.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	smoke.emission_rect_extents = Vector2(59, 5)
	smoke.direction = direction
	smoke.spread = 58.0
	smoke.gravity = direction * 36.0
	smoke.initial_velocity_min = 42.0
	smoke.initial_velocity_max = 145.0
	smoke.scale_amount_min = 0.8
	smoke.scale_amount_max = 1.65
	var smoke_fade := Gradient.new()
	smoke_fade.colors = PackedColorArray([Color(0.65, 0.56, 0.50, 0.82), Color(0.52, 0.45, 0.40, 0.55), Color(0.4, 0.33, 0.29, 0.0)])
	smoke_fade.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	smoke.color_ramp = smoke_fade
	world.add_child(smoke)
	smoke.finished.connect(smoke.queue_free)
	smoke.emitting = true
	var embers := CPUParticles2D.new()
	embers.position = at + direction * 12.0
	embers.z_index = T.z(19.2)
	embers.emitting = false
	embers.one_shot = true
	embers.amount = 25 if closing else 36
	embers.lifetime = 0.58
	embers.explosiveness = 0.78
	embers.texture = Art.white
	embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	embers.emission_rect_extents = Vector2(56, 3)
	embers.direction = direction
	embers.spread = 48.0
	embers.gravity = Vector2(0, 115)
	embers.initial_velocity_min = 75.0
	embers.initial_velocity_max = 230.0
	embers.scale_amount_min = 0.8
	embers.scale_amount_max = 2.4
	var heat := Gradient.new()
	heat.colors = PackedColorArray([Color("fff0ab"), Color("ed7c34"), Color(0.55, 0.12, 0.03, 0.0)])
	heat.offsets = PackedFloat32Array([0.0, 0.36, 1.0])
	embers.color_ramp = heat
	world.add_child(embers)
	embers.finished.connect(embers.queue_free)
	embers.emitting = true
	var flame_frames: Array = []
	for i in range(1, 5):
		flame_frames.append(load("res://art/backgrounds/underworld-vents/small-fire-%d.png" % i))
	for i in 4:
		var flame := Flipbook.new()
		flame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		flame.position = at + Vector2(randf_range(-48, 48), 0)
		flame.rotation = direction.angle() + PI / 2.0 + randf_range(-0.45, 0.45)
		flame.scale = Vector2.ONE * randf_range(0.30, 0.51)
		flame.z_index = T.z(19.1)
		world.add_child(flame)
		flame.play(flame_frames, 0.075)
		var sputter := flame.create_tween().set_parallel()
		sputter.tween_property(flame, "position", flame.position + direction * randf_range(36, 82), 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		sputter.tween_property(flame, "modulate:a", 0.0, 0.22).set_delay(0.16)
		sputter.chain().tween_callback(flame.queue_free)


func _begin_underworld_run() -> void:
	background.clear_announcements()
	soul = 1
	rings_scored = 0
	rings_needed = mini(T.RINGS_TO_RISE + trips - 1, T.MAX_RINGS_TO_RISE)
	hud.show_underworld(rings_needed)
	player.set_soul_level(soul)
	background.announce(L.t("XIBALBA"), "", cam, view, T.UNDERWORLD, true)
	if not autoplay and not bonus_test and int(Save.get_value("xibalba_instructions_seen", 0)) < 2:
		state = State.CAVE_INSTRUCTION
		player.stand_in_underworld()
		menus.set_pause_button(false)
		menus.show_cave_instruction(_confirm_cave_instruction)
	else:
		_start_cave_running()
		hud.flash_ring_instructions()


func _confirm_cave_instruction() -> void:
	if state != State.CAVE_INSTRUCTION:
		return
	Save.set_value("xibalba_instructions_seen", int(Save.get_value("xibalba_instructions_seen", 0)) + 1)
	menus.hide_menu()
	_start_cave_running()


func _start_cave_running() -> void:
	state = State.RUNNING
	fly_touches.clear()
	key_fly = false
	player.resume_intro_run()
	menus.set_pause_button(true)
	generator.start(view_right + 250, T.UNDERWORLD)


func _begin_ballgame_won() -> void:
	state = State.BALLGAME_WON
	background.clear_announcements()
	hud.ring_instructions.hide()
	fly_touches.clear()
	key_fly = false
	_pop_all_shots()
	ball_in_flight = false
	ball.visible = false
	player.has_ball = true
	player.velocity_y = 0.0
	player._held_ball.hide()
	player.spr.stop()
	player.set_soul_level(1.0)
	var floor_y := player.floor_level(T.UNDERWORLD)
	var celebration := create_tween()
	# Land and stand before celebrating. The run stays frozen throughout.
	celebration.tween_property(player, "y", floor_y, 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	celebration.tween_callback(func():
		player.show_victory_pose(1)
		_dust(Vector2(player.x, T.floor_of(T.UNDERWORLD) + 4), 0.20))
	celebration.tween_interval(0.20)
	celebration.tween_callback(_show_ballgame_won)
	celebration.tween_callback(func(): player.show_victory_pose(2))
	celebration.tween_interval(0.14)
	celebration.tween_callback(func(): player.show_victory_pose(3))
	celebration.tween_property(player, "y", floor_y + 65.0, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	celebration.parallel().tween_callback(func(): player.show_victory_pose(4)).set_delay(0.12)
	celebration.tween_property(player, "y", floor_y, 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	celebration.tween_callback(func():
		player.show_victory_pose(5)
		_dust(Vector2(player.x, T.floor_of(T.UNDERWORLD) + 4), 0.20)
		Sfx.play("land"))
	celebration.tween_interval(0.14)
	celebration.tween_callback(func(): player.show_victory_pose(3))
	celebration.tween_property(player, "y", floor_y + 46.0, 0.21).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	celebration.parallel().tween_callback(func(): player.show_victory_pose(4)).set_delay(0.08)
	celebration.tween_property(player, "y", floor_y, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	celebration.tween_callback(func(): player.show_victory_pose(6))
	celebration.tween_interval(0.28)
	celebration.tween_callback(func():
		if state == State.BALLGAME_WON:
			player.resume_intro_run()
			_rise_to_surface())


func _show_ballgame_won() -> void:
	generator.clear()
	if L.spanish():
		hud.show_ballgame_won()
		return
	var monument := Art.sprite(Art.tex("ui-stone/ballgame-monument"))
	monument.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	monument.scale = Vector2.ONE * minf(view.x * 0.65 / monument.texture.get_width(), view.y * 0.60 / monument.texture.get_height())
	var height := monument.texture.get_height() * monument.scale.y
	var floor_y := T.floor_of(T.UNDERWORLD)
	var rest := T.v(cam.x, floor_y + height * 0.50 + 72.0)
	monument.position = rest + Vector2(0, height)
	monument.z_index = T.z(-51)
	world.add_child(monument)
	for offset in [-250.0, -110.0, 110.0, 250.0]:
		_dust(Vector2(cam.x + offset, floor_y + 36.0), 0.45)
	Sfx.play("crack")
	var reveal := monument.create_tween()
	reveal.tween_property(monument, "position", rest, 0.62).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	reveal.tween_interval(0.65)
	reveal.tween_property(monument, "modulate:a", 0.0, 0.28)
	reveal.tween_callback(monument.queue_free)


func _rise_to_surface() -> void:
	Sfx.play("rise")
	Sfx.play_music("sky")
	Save.buzz(40)
	state = State.RISING
	_pop_all_shots()
	ball_in_flight = false
	ball.visible = false
	player.has_ball = true
	player.velocity_y = 160.0
	player._set_pose(Player.Pose.FLYING)
	var clipping := ShaderMaterial.new()
	clipping.shader = preload("res://shaders/death_pose.gdshader")
	clipping.set_shader_parameter("clip_to_ceiling", true)
	clipping.set_shader_parameter("ground_y", Background.CAVE_ROOF_Y - 4.0)
	player.spr.material = clipping
	player._held_ball.hide()
	generator.clear()
	rise_open_time = 0.0
	background.start_ceiling_opening(player.x)
	_portal_exhaust(background.ceiling_fissure.position, Vector2.DOWN)
	resurrection_light = RESURRECTION_LIGHT.new()
	resurrection_light.position = background.ceiling_fissure.position
	resurrection_light.height = clampf(-player.y - Background.CAVE_ROOF_Y + 100.0, 150.0, 640.0)
	world.add_child(resurrection_light)
	surface_exit = GraveFissure.new()
	surface_exit.position = T.v(player.x, T.GROUND_Y - 2.0)
	surface_exit.z_index = T.z(9.5)
	world.add_child(surface_exit)
	hud.hide_underworld()
	_ring_burst(player.point())


func _update_rising(dt: float) -> void:
	if rise_open_time < 0.62:
		rise_open_time = minf(0.62, rise_open_time + dt)
		var opening := smoothstep(0.0, 0.42, rise_open_time)
		background.set_ceiling_opening(opening)
		surface_exit.opening = opening
		var charge := player.spr.material as ShaderMaterial
		charge.set_shader_parameter("flash_amount", 0.15 + 0.48 * opening * absf(sin(rise_open_time * 21.0)))
		return
	var before := player.y
	player.velocity_y = move_toward(player.velocity_y, 1500.0, dt * 2350.0)
	player.y += player.velocity_y * dt
	var energy := player.spr.material as ShaderMaterial
	energy.set_shader_parameter("flash_amount", 0.24 + 0.32 * absf(sin(now * 23.0)))
	# Keep Axel aligned with both openings and conceal the passage through solid earth.
	if before < -Background.CAVE_ROOF_Y + 45.0 and player.y >= -Background.CAVE_ROOF_Y + 45.0:
		_portal_exhaust(background.ceiling_fissure.position, Vector2.DOWN, true)
		background.close_ceiling_opening()
		if is_instance_valid(resurrection_light):
			resurrection_light.finish()
			resurrection_light = null
		var clipping: ShaderMaterial = player.spr.material
		clipping.set_shader_parameter("clip_to_ceiling", false)
		clipping.set_shader_parameter("clip_to_ground", true)
		clipping.set_shader_parameter("ground_y", -T.GROUND_Y + 2.0)
	if player.y >= T.GROUND_Y + 55.0:
		_portal_exhaust(surface_exit.position, Vector2.UP, true)
		var burst := RESURRECTION_LIGHT.new()
		burst.position = surface_exit.position
		burst.scale.y = -1.0
		burst.height = 310.0
		burst.surface_burst = true
		burst.age = 0.12
		burst.power = 1.0
		world.add_child(burst)
		_ring_burst(player.point())
		var close := surface_exit.create_tween()
		close.tween_property(surface_exit, "opening", 0.0, 0.32)
		close.tween_callback(surface_exit.queue_free)
		surface_exit = null
		player.spr.material = Art.pixel_material
		player.spr.show()
		realm = T.ABOVE
		state = State.RUNNING
		player.set_ghost(false)
		background.resurrection_title(camera, view)
		player.velocity_y = 420
		_begin_surface_return()
		_dust(Vector2(player.x, 20))
		if bonus_due >= 0:
			bonus_due = minf(bonus_due, 1.8)


func _begin_surface_return() -> void:
	generator.clear()
	return_grace_until = now + 7.0
	player.invulnerable_until = INF
	bird_warning_left = 0.0
	bird_locked_y = NAN


func _finish_surface_return() -> void:
	return_grace_until = -1.0
	player.invulnerable_until = now + 3.0
	player.blink(2.0)
	generator.start(player.x + view.x + scroll_speed * 3.0, T.ABOVE)
	bird_countdown = 8.0


func _update_soul(dt: float) -> void:
	if not Save.life_system:
		return
	soul -= dt / soul_seconds
	hud.set_soul(soul)
	player.set_soul_level(soul)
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
	ball.set_spirit(realm == T.UNDERWORLD)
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
	var shot := Shot.new(hand, v, d, randf_range(T.SHOT_LIFE_MIN, T.SHOT_LIFE_MAX), realm == T.UNDERWORLD)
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
			_smash(entity)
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
		Entity.Kind.RING:
			var impact := entity.ring_rim_impact(shot.previous, shot.point(), shot.radius)
			if impact.z >= 0.0:
				shot.bounce_ring(Vector2(impact.x, impact.y), impact.z)
				Sfx.play("crack")
				return false
			if entity.crosses_ring(shot.previous, shot.point(), shot.radius):
				_score_ring(entity)
			return false
		Entity.Kind.HOOP:
			var crossed := shot.previous.x < entity.x and shot.x >= entity.x
			if crossed and absf(shot.y - entity.y) < entity.radius:
				_score_hoop(entity)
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


func _announce_milestone(title: String, subtitle: String, sign_realm := -1) -> void:
	background.announce(title, subtitle, cam, view, realm if sign_realm < 0 else sign_realm)


func _announce_speed_tier() -> void:
	var tier := mini(5, int(difficulty * 5))
	if tier <= speed_tier:
		return
	speed_tier = tier
	_announce_milestone(L.t("NEXT LEVEL"), L.t("SPEED %d", [tier + 1]))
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
const BAT_TELL := 1.25
const BAT_DIVE_SPEED := 115.0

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
				var closing := scroll_speed + absf(bat.velocity.x - BAT_DIVE_SPEED)
				bat.swoop_duration = clampf((bat.x - player.x - 20) / closing, 0.65, 1.35)
				bat.hover_left = bat.swoop_duration
				bat.flap(true)
		2:
			bat.hover_left -= dt
			var k := 1.0 - maxf(0, bat.hover_left) / bat.swoop_duration
			var eased := k * k * (3 - 2 * k)
			bat.x += (bat.velocity.x - BAT_DIVE_SPEED) * dt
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
		hud.hide_transient_announcements()
		background.achievement_marquee(camera, view, L.t("QUETZAL RUSH!"), "quetzal-rush-electric", Color("b8ffd1"))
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
	return return_grace_until < 0.0 and now >= player.invulnerable_until and not a.on_foot and a.x < view_right - 90 and a.x > player.x + 240 and absf(a.y - cam.y) < view.y / 2 - 30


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
				_set_alien_gun_frame(a, idle)
				glow.modulate.a = 0
		return true
	if a.charge_left > 0:
		a.charge_left -= dt
		var progress := 1.0 - maxf(a.charge_left, 0) / T.LASER_CHARGE
		_set_alien_gun_frame(a, lit if int(a.charge_left / 0.08) % 2 == 0 else idle)
		glow.modulate.a = minf(1, 0.2 + progress)
		glow.scale = Vector2.ONE * (0.3 + 0.9 * progress)
		if a.charge_left <= 0:
			_fire_laser(a, speed, laser_scale)
			a.shots_left -= 1
			a.burst_left = _burst_extra
			if a.burst_left > 0:
				a.cooldown = 0.16
				return true
			_set_alien_gun_frame(a, idle)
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


func _set_alien_gun_frame(a: Entity, flyer_frame: String) -> void:
	if a.kind == Entity.Kind.WALKER:
		a.gun_sprite.texture = a.walker_frames[0]
	else:
		a.gun_sprite.modulate = Color("e1ffb7") if flyer_frame == "charge" else Color.WHITE


func _steer_aim(a: Entity, dt: float) -> void:
	var m := a.gun_point(a.muzzle)
	var dx := m.x - player.x
	var dy := player.y - m.y
	var want := clampf(atan2(dy, maxf(dx, 1)), -a.aim_limit, a.aim_limit)
	var turn := dt * 2.5
	a.aim += clampf(want - a.aim, -turn, turn)


func _fire_laser(a: Entity, speed: float, s: float) -> void:
	var m := a.gun_point(a.muzzle)
	if not _can_shoot(a):
		return
	var direction := (player.point() - m).normalized()
	var l := Entity.laser(direction, s)
	# World velocity is independent of Axel's scroll speed. Aim directly at his current position.
	l.velocity = direction * maxf(speed, 850.0)
	generator.add(l, m.x, m.y)
	_muzzle_flash(m, atan2(direction.y, direction.x))
	Sfx.play("laser")


func _update_walker(w: Entity, dt: float) -> void:
	var charging := false
	if not w.on_foot:
		charging = _update_gun(w, dt, "", "", T.LASER_SPEED, 1.1)
	if charging:
		w.gun_sprite.texture = w.walker_frames[0]
		w.y = w.base_y
		return
	w.timer += dt
	w.x += w.velocity.x * dt
	w.gun_sprite.texture = w.walker_frames[posmod(int(w.timer * 8), w.walker_frames.size())]
	w.y = w.base_y + absf(sin(w.timer * TAU * 2)) * 2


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
	var charging := _update_gun(f, dt, "idle", "charge", T.LASER_SPEED * 1.25, 0.77)
	# the whole flyer tilts to aim, with a gentle rock on top
	f.zrot = -f.aim + 0.06 * sin(f.timer * 3.4)
	f.hover_left -= dt
	var done_shooting := f.shots_left <= 0 and f.cooldown <= 0.6
	if (f.hover_left <= 0 or done_shooting) and not charging:
		f.hover_left = -1
		f.velocity = Vector2(scroll_speed + 380, 260)
		f.charge_glow.modulate.a = 0
		f.gun_sprite.modulate = Color.WHITE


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
		elif now >= player.invulnerable_until:
			_knock_over_alien(a)
			_hurt_player()


func _knock_over_alien(a: Entity) -> void:
	if not a.is_live:
		return
	if a.kind == Entity.Kind.WALKER and not a.on_foot:
		_break_walker(a)
		return
	var body := a.gun_sprite
	var seated := a.on_foot
	var pose := Art.tex("alien-redraw/foot-seated") if seated else body.texture
	var fallen := Art.sprite(pose)
	fallen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	fallen.position = body.to_global(body.offset)
	fallen.scale = body.global_scale
	fallen.z_index = a.z_index
	world.add_child(fallen)
	a.is_live = false
	a.hide()
	var floor_y := -T.floor_of(realm)
	# Align the actual opaque sprite bounds, rather than its transparent canvas, to the path.
	var pixels := pose.get_image()
	if pixels.is_compressed():
		pixels.decompress()
	var visible_bounds := pixels.get_used_rect()
	var visible_bottom := float(visible_bounds.end.y) - pose.get_height() / 2.0 if seated else float(visible_bounds.end.x) - pose.get_width() / 2.0
	var target_y := floor_y - visible_bottom * fallen.scale.y
	fallen.rotation = -0.16 if seated else 0.0
	var tumble := fallen.create_tween().set_parallel()
	tumble.tween_property(fallen, "rotation", 0.0 if seated else PI / 2.0, 0.38).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tumble.tween_property(fallen, "position", Vector2(fallen.position.x + 68.0, target_y), 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tumble.chain().tween_callback(func(): _dust(Vector2(fallen.position.x, T.floor_of(T.ABOVE) + 4), 0.22))
	tumble.chain().tween_interval(5.0)
	tumble.chain().tween_callback(fallen.queue_free)


## On impact the walker loses its legs, its chassis collapses, and its rider is thrown clear.
func _break_walker(a: Entity) -> void:
	a.is_live = false
	a.hide()
	var wreck := Node2D.new()
	wreck.position = Vector2(a.x, -T.floor_of(realm))
	wreck.z_index = a.z_index
	world.add_child(wreck)
	var chassis := Art.sprite(Art.tex("alien-redraw/buggy-body-intact"))
	chassis.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	chassis.scale = Vector2.ONE * a.scale.x
	chassis.position = Vector2(0, -chassis.texture.get_height() * chassis.scale.y / 2.0 - 20.0)
	wreck.add_child(chassis)
	var damaged := Art.tex("alien-redraw/buggy-body-broken")
	var slam := chassis.create_tween()
	slam.tween_property(chassis, "position", chassis.position + Vector2(7, -4), 0.09)
	slam.tween_callback(func(): chassis.texture = damaged)
	slam.tween_property(chassis, "position", Vector2(18, -damaged.get_height() * chassis.scale.y / 2.0), 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	slam.parallel().tween_property(chassis, "rotation", 0.04, 0.22)
	slam.tween_callback(func():
		_dust(Vector2(wreck.position.x, -wreck.position.y + 5.0), 0.25)
		Sfx.play("land"))
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var leg := Art.sprite(Art.tex("alien-redraw/buggy-leg-%d" % (i + 1)))
		leg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		leg.scale = Vector2.ONE * a.scale.x
		leg.position = Vector2(side * 40.0, -leg.texture.get_height() * leg.scale.y / 2.0)
		wreck.add_child(leg)
		leg.z_index = -1
		var fly := leg.create_tween()
		fly.tween_property(leg, "position", leg.position + Vector2(side * 22.0, -22.0), 0.14).set_ease(Tween.EASE_OUT)
		fly.parallel().tween_property(leg, "rotation", side * 0.7, 0.14)
		fly.tween_property(leg, "position", Vector2(side * 74.0, -leg.texture.get_width() * leg.scale.y / 2.0), 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		fly.parallel().tween_property(leg, "rotation", side * PI / 2.0, 0.24)
	# The pilot is independent of the mechanical artwork after the hit.
	var rider := Art.sprite(Art.tex("alien-redraw/foot-1"))
	rider.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rider.scale = Vector2.ONE * a.scale.x * 0.82
	rider.position = Vector2(-12, -95)
	rider.z_index = 1
	wreck.add_child(rider)
	var pilot_seated := Art.tex("alien-redraw/foot-seated")
	var seated_scale := a.scale.x
	var toss := rider.create_tween()
	toss.tween_property(rider, "position", Vector2(55, -123), 0.19).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	toss.parallel().tween_property(rider, "rotation", 0.65, 0.19)
	toss.tween_property(rider, "position", Vector2(111, -pilot_seated.get_height() * seated_scale / 2.0), 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	toss.parallel().tween_property(rider, "rotation", 0.0, 0.32)
	toss.tween_callback(func():
		rider.texture = pilot_seated
		rider.scale = Vector2.ONE * seated_scale
		_dust(Vector2(wreck.position.x + rider.position.x, -wreck.position.y + 5.0), 0.25))
	toss.tween_interval(5.0)
	toss.tween_callback(wreck.queue_free)


func _check_laser(l: Entity) -> void:
	if ball_in_flight and l.touches(ball.point(), ball.radius):
		_fizzle(l)
	elif l.touches(player.point(), T.PLAYER_RADIUS):
		_fizzle(l)
		_hurt_player()


## A ball strike knocks a grounded alien down for the rest of the encounter.
func _hit_alien(a: Entity) -> void:
	if a.kind != Entity.Kind.WALKER:
		_smash(a)
		return
	var points := a.smash_points * multiplier
	var at := a.point()
	_knock_over_alien(a)
	_register_hit()
	score += points
	_pop_text("+%d" % points, at, Color(1, 0.85, 0.2))
	Sfx.play("crack")
	Save.buzz(15)


## Green blast, and the cracked dome tumbles to the ground.
func _wreck(a: Entity) -> void:
	var c := a.hit_center()
	var boom := Flipbook.burst(Art.frames("alienBoom", 9), 0.04)
	boom.position = T.v(c.x, c.y)
	boom.z_index = T.z(20)
	boom.scale = Vector2(1.1, 1.1)
	boom.material = Art.add_material
	world.add_child(boom)
	if a.kind == Entity.Kind.WALKER:
		a.queue_free()
		return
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
				elif realm == T.UNDERWORLD and entity.kind == Entity.Kind.SKULL:
					_bat_bite(entity)
				else:
					_hurt_player()
		else:
			match entity.kind:
				Entity.Kind.SPACE_HELMET:
					if entity.touches(player.point(), T.PLAYER_RADIUS):
						_collect_space_helmet(entity)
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
				Entity.Kind.RING:
					if ball_in_flight:
						var impact := entity.ring_rim_impact(ball.previous, ball.point(), ball.radius)
						if impact.z >= 0.0:
							ball.bounce_ring(Vector2(impact.x, impact.y), impact.z)
							Sfx.play("crack")
						elif entity.crosses_ring(ball.previous, ball.point(), ball.radius):
							_score_ring(entity)
				Entity.Kind.HOOP:
					if ball_in_flight:
						var crossed := ball.previous.x < entity.x and ball.x >= entity.x
						if crossed and absf(ball.y - entity.y) < entity.radius:
							_score_hoop(entity)
		if state != State.RUNNING:
			return


func _check_serpent(s: Entity) -> void:
	var index := s.part_index(ball.point(), ball.radius) if ball_in_flight else -1
	if index >= 0:
		ball.reflect(s.part_center(index), float(s.part_radii[index]), scroll_speed)
		_smash(s)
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
	elif e.kind == Entity.Kind.SERPENT:
		_calcify_serpent(e)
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


## The serpent loses its spirit colour, breaks into individual bones, and leaves
## a noninteractive jumble of remains behind on the path.
func _calcify_serpent(serpent: Entity) -> void:
	var mineral := ShaderMaterial.new()
	mineral.shader = preload("res://shaders/serpent_calcify.gdshader")
	mineral.set_shader_parameter("progress", 0.0)
	var floor_y := T.floor_of(realm)
	for item in serpent.parts:
		var part := item as Sprite2D
		if part is Flipbook:
			(part as Flipbook).stop()
		for aura in part.get_children():
			aura.queue_free()
		part.material = mineral
	serpent.extent += 115.0
	var change := serpent.create_tween()
	change.tween_method(func(amount: float): mineral.set_shader_parameter("progress", amount), 0.0, 1.0, 0.32)
	change.tween_callback(func():
		mineral.set_shader_parameter("progress", 1.0)
		var outlines := {}
		for i in serpent.parts.size():
			var part := serpent.parts[i] as Sprite2D
			var size := part.texture.get_size() * part.scale.abs()
			var bone := "serpent-skull" if i == 0 else ("serpent-tail" if i == serpent.parts.size() - 1 else "serpent-spine")
			part.texture = Art.tex("death/" + bone)
			var fit := size / part.texture.get_size()
			part.scale = Vector2.ONE * minf(fit.x, fit.y)
			part.centered = true
			part.offset = Vector2.ZERO
			part.z_index = randi_range(10, 28)
			if not outlines.has(bone):
				outlines[bone] = _bone_outline(part.texture)
			_scatter_serpent_bone(serpent, part, outlines[bone], floor_y, i == 0))


## Each bone tumbles independently, touches down using its rotated visible
## bounds, then bounces and settles. The skeleton never becomes a hazard again.
func _scatter_serpent_bone(serpent: Entity, part: Sprite2D, outline: PackedVector2Array, floor_y: float, skull: bool) -> void:
	var floor_local := -floor_y - serpent.position.y
	var start := part.position
	var initial_angle := part.rotation
	var direction := -1.0 if randf() < 0.5 else 1.0
	var travel := randf_range(20.0, 75.0) * direction
	var landing_x := start.x + travel
	var landing_angle := randf_range(-0.75, 0.75) if skull else randf_range(-PI, PI)
	var turns := direction * (0.0 if skull else float(randi_range(0, 1)))
	landing_angle += turns * TAU
	var landing_y := floor_local - _rotated_bone_bottom(outline, part.scale, landing_angle)
	var height := maxf(0.0, landing_y - start.y)
	var kick := randf_range(45.0, 105.0) * (0.65 if skull else 1.0)
	var gravity := 980.0
	var duration := (kick + sqrt(kick * kick + 2.0 * gravity * height)) / gravity
	duration = maxf(0.25, duration)
	var fall := part.create_tween()
	fall.tween_interval(randf_range(0.0, 0.12))
	fall.tween_method(func(t: float):
		var seconds := t * duration
		part.rotation = lerpf(initial_angle, landing_angle, t)
		var lower_edge := _rotated_bone_bottom(outline, part.scale, part.rotation)
		var yy := start.y - kick * seconds + gravity * seconds * seconds * 0.5
		part.position = Vector2(lerpf(start.x, landing_x, t), minf(yy, floor_local - lower_edge)),
		0.0, 1.0, duration)
	fall.tween_callback(func(): _dust(Vector2(serpent.x + part.position.x, floor_y + 4.0), 0.18 if skull else 0.12))
	var settled_angle := landing_angle + randf_range(-0.24, 0.24)
	var slide := randf_range(6.0, 23.0) * direction
	var bounce := randf_range(4.0, 10.0) if skull else randf_range(9.0, 23.0)
	fall.tween_method(func(t: float):
		var eased := 1.0 - pow(1.0 - t, 3.0)
		part.rotation = lerpf(landing_angle, settled_angle, eased)
		var rest_y := floor_local - _rotated_bone_bottom(outline, part.scale, part.rotation)
		part.position = Vector2(landing_x + slide * eased, rest_y - sin(t * PI) * bounce),
		0.0, 1.0, randf_range(0.23, 0.38))


## Use the convex outline of the opaque bone pixels so irregular vertebrae
## and the tapering tail can actually rest on the ground after rotating.
func _bone_outline(texture: Texture2D) -> PackedVector2Array:
	var image := texture.get_image()
	if image.is_compressed():
		image.decompress()
	var points := PackedVector2Array()
	var center := texture.get_size() * 0.5
	for y in image.get_height():
		var left := image.get_width()
		var right := -1
		for x in image.get_width():
			if image.get_pixel(x, y).a >= 0.5:
				left = mini(left, x)
				right = maxi(right, x)
		if right >= left:
			points.append(Vector2(left, y) - center)
			points.append(Vector2(left, y + 1) - center)
			points.append(Vector2(right + 1, y) - center)
			points.append(Vector2(right + 1, y + 1) - center)
	return Geometry2D.convex_hull(points)


func _rotated_bone_bottom(outline: PackedVector2Array, sprite_scale: Vector2, angle: float) -> float:
	var lowest := -INF
	for point in outline:
		lowest = maxf(lowest, (point * sprite_scale).rotated(angle).y)
	return lowest


func _collect(e: Entity) -> void:
	e.is_live = false
	if e.kind == Entity.Kind.MAIZE:
		if Save.life_system:
			corn += 1
			hud.set_corn(corn)
			if realm == T.ABOVE:
				var screen_point := hud.get_global_transform_with_canvas().affine_inverse() * e.get_global_transform_with_canvas().origin
				hud.show_corn_pickup(screen_point)
		_pop_maize(e)
	else:
		if Save.life_system:
			var screen_point := hud.get_global_transform_with_canvas().affine_inverse() * e.get_global_transform_with_canvas().origin
			hud.show_soul_pickup(screen_point)
		e.hide()
		e.queue_free()
	if e.kind == Entity.Kind.WISP:
		Sfx.play("wisp")
		score += T.WISP_POINTS * multiplier
		if Save.life_system:
			soul = minf(1, soul + T.SOUL_PER_WISP)
			hud.set_soul(soul)
			player.set_soul_level(soul)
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
	hud.show_ring_feedback(rings_scored, rings_needed, points)
	if e.glow != null:
		e.glow.hide()
	_ring_paint_burst(e.point())
	e.spr.modulate = Color(0.9, 0.74, 0.43)
	Save.buzz(8)
	if rings_scored >= rings_needed:
		_begin_ballgame_won()


## A graffiti tag and angular paint splashes burst out of a successful ring.
func _ring_paint_burst(at: Vector2) -> void:
	var burst := Node2D.new()
	burst.position = T.v(at.x, at.y)
	burst.z_index = T.z(22)
	world.add_child(burst)
	var colors := [Color("43cbb7"), Color("f6bf52"), Color("eb7756"), Color("fff1bc")]
	for i in 16:
		var angle := TAU * float(i) / 16.0 + randf_range(-0.15, 0.15)
		var direction := Vector2(cos(angle), sin(angle))
		var paint := Polygon2D.new()
		paint.polygon = PackedVector2Array([Vector2(-7, -3), Vector2(12, -6), Vector2(22, 0), Vector2(6, 5), Vector2(-4, 3)])
		paint.color = colors[i % colors.size()]
		paint.rotation = angle
		burst.add_child(paint)
		var spray := paint.create_tween().set_parallel()
		spray.tween_property(paint, "position", direction * randf_range(42.0, 110.0), 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		spray.tween_property(paint, "modulate:a", 0.0, 0.25).set_delay(0.30)
	# The broad paint marks and drips form a short-lived tag through the ring itself.
	for i in 5:
		var daub := Polygon2D.new()
		daub.polygon = PackedVector2Array([Vector2(-13, -7), Vector2(9, -10), Vector2(16, 2), Vector2(5, 6), Vector2(4, 17), Vector2(0, 17), Vector2(-1, 7), Vector2(-12, 4)])
		daub.color = colors[i % 3]
		daub.position = Vector2(-40.0 + i * 18.0, randf_range(-6.0, 9.0))
		daub.rotation = randf_range(-0.25, 0.25)
		burst.add_child(daub)
	burst.scale = Vector2.ONE * 0.25
	var pop := burst.create_tween()
	pop.tween_property(burst, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.tween_interval(0.32)
	pop.tween_property(burst, "modulate:a", 0.0, 0.3)
	pop.tween_callback(burst.queue_free)


# MARK: Day cycle and eclipse

func _time_of_day_changed(phase: String) -> void:
	if phase == "dawn":
		days_completed += 1
		var day_points := T.DAY_BONUS * days_completed
		score += day_points
		var sign_info := MayaDays.sign_for(days_completed + 1)
		_announce_milestone(L.t("DAY %d · %s", [days_completed + 1, String(sign_info[0]).to_upper()]),
			L.t("+%d", [day_points]))
		Sfx.play("day")
		Save.buzz(30)
		if T.BONUS_STAGE_ON and tutorial_step < 0 and bonus == null and bonus_due < 0.0:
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
		_announce_milestone(L.t("THE SUN RETURNS"), "")


func _start_eclipse() -> void:
	eclipse_time_left = T.ECLIPSE_SECONDS
	_announce_milestone(L.t("ECLIPSE!"), L.t("The sun is devoured: everything scores double"))
	Sfx.play("warning")
	Save.buzz(40)


# MARK: Bonus stage

func _update_bonus(dt: float) -> void:
	if bonus == null:
		if bonus_due < 0:
			return
		# Wait until Axol is in the open sky and nothing else special is going on.
		if realm != T.ABOVE or is_rushing or is_eclipse or return_grace_until >= 0.0:
			return
		if helmet_launch_left >= 0.0:
			helmet_launch_left -= dt
			if helmet_launch_left <= 0.0:
				_start_bonus()
			return
		bonus_due = maxf(0.0, bonus_due - dt)
		if bonus_due == 0.0:
			if not is_instance_valid(helmet_pickup) or not helmet_pickup.is_live or helmet_pickup.x < player.x - 100.0:
				if is_instance_valid(helmet_pickup) and helmet_pickup.is_live:
					helmet_pickup.is_live = false
					helmet_pickup.queue_free()
				helmet_pickup = Entity.space_helmet()
				generator.add(helmet_pickup, maxf(player.x + 450.0, view_right - 70.0), T.floor_of(T.ABOVE) + 43.0)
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


func _collect_space_helmet(entity: Entity) -> void:
	entity.is_live = false
	helmet_pickup = null
	var helmet_position := entity.global_position
	entity.queue_free()
	state = State.HELMET_EQUIP
	fly_touches.clear()
	key_fly = false
	player.velocity_y = 0.0
	player.y = player.floor_level(T.ABOVE)
	var equip := player.equip_helmet(helmet_position)
	Sfx.play("charge")
	Save.buzz(25)
	equip.finished.connect(func():
		if state != State.HELMET_EQUIP:
			return
		player.invulnerable_until = maxf(player.invulnerable_until, now + 0.7)
		helmet_launch_left = 3.4
		state = State.RUNNING
		_announce_milestone(L.t("HELMET COLLECTED"), "")
		Sfx.play("click"))


func _start_bonus() -> void:
	background.clear_announcements()
	hud.hide_transient_announcements()
	bonus_due = -1.0
	helmet_launch_left = -1.0
	helmet_pickup = null
	generator.clear()
	bonus = BonusStage.new(world)
	bonus.clock = -3.6  # the waves start once Axol has reached space
	# Lift-off: helmet on, and up he goes while the sky turns to space around him.
	space = SpaceLayer.new()
	world.add_child(space)
	space_launch = true
	player.set_helmet(true)
	player.gravity_scale = SPACE_GRAVITY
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
			if not is_instance_valid(background.active_marquee):
				hud.show_banner(L.t("BONUS STAGE"), L.t("Shoot them all for a PERFECT!"), 2.4)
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
	_begin_surface_return()
	# Back down to Earth.
	if space != null:
		space.leave()
	space_launch = false
	player.space_floor = -INF
	player.gravity_scale = 1.0
	player.set_helmet(false)
	if hits == BonusStage.TOTAL:
		score += BonusStage.PERFECT_BONUS
		_announce_milestone(L.t("PERFECT!"), L.t("All %d hit!  +%d bonus", [hits, BonusStage.PERFECT_BONUS]))
		Sfx.play("day")
		Save.buzz(50)
	else:
		var why := L.t("An alien got you! Back to Earth") if crashed else ""
		_announce_milestone(L.t("HITS %d/%d  +%d", [hits, BonusStage.TOTAL, hits * BonusStage.POINTS]), why)
		Sfx.play("click")


# MARK: Damage and death

func _bat_bite(bat: Entity) -> void:
	if now < player.invulnerable_until or bat.has_meta("bit_player"):
		return
	bat.set_meta("bit_player", true)
	if not Save.life_system:
		_die("Taken by Xibalba")
		return
	combo = 0
	soul = maxf(0.0, soul - 0.5)
	hud.set_soul(soul)
	player.set_soul_level(soul)
	hud.flash_soul_damage()
	player.invulnerable_until = now + 1.3
	player.blink(1.0)
	Sfx.play("screech")
	Save.buzz(25)
	if soul <= 0.0:
		_die("Your soul faded")


func _hurt_player() -> void:
	if state != State.RUNNING or now < player.invulnerable_until or is_rushing:
		return
	combo = 0
	if realm == T.ABOVE:
		if Save.life_system and corn > 0:
			_lose_corn_on_hit()
			return
		_fall_to_underworld()
	else:
		_die("Taken by Xibalba")


func _lose_corn_on_hit() -> void:
	var lost := corn
	corn = 0
	hud.set_corn(corn)
	hud.flash_corn_damage()
	state = State.CORN_HIT
	rally = 0
	fly_touches.clear()
	key_fly = false
	player.invulnerable_until = INF
	var scattering_origin := player.position
	_scatter_lost_corn(scattering_origin, lost)
	var knockback := player.corn_knockback(T.ABOVE)
	player.blink(1.05)
	Sfx.play("smash")
	Save.buzz(35)
	knockback.finished.connect(func():
		if state == State.CORN_HIT:
			player.invulnerable_until = now + 1.0
			state = State.RUNNING)


## Physical-looking corn sprays out from Axel's position; the reserve is already empty.
func _scatter_lost_corn(origin: Vector2, lost: int) -> void:
	var count := mini(lost, 32)
	var floor_y := -T.floor_of(T.ABOVE)
	for i in count:
		var kernel := Art.sprite(Art.tex("maize%02d" % (1 + i % 8)))
		kernel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		kernel.position = origin
		kernel.z_index = T.z(19)
		kernel.scale = Vector2.ONE * randf_range(0.55, 0.80)
		world.add_child(kernel)
		var direction := -1.0 if i % 2 == 0 else 1.0
		var distance := direction * randf_range(85.0, 265.0)
		var landing := Vector2(origin.x + distance, floor_y - 10.0)
		var peak := Vector2(origin.x + distance * 0.45, minf(origin.y - randf_range(65.0, 160.0), floor_y - 35.0))
		var scatter := kernel.create_tween()
		scatter.tween_property(kernel, "position", peak, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		scatter.parallel().tween_property(kernel, "rotation", direction * PI, 0.28)
		scatter.tween_property(kernel, "position", landing, 0.44).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		scatter.parallel().tween_property(kernel, "rotation", direction * TAU, 0.44)
		scatter.tween_property(kernel, "position:y", floor_y - 23.0, 0.10)
		scatter.tween_property(kernel, "position:y", floor_y - 10.0, 0.11)
		scatter.tween_property(kernel, "modulate:a", 0.0, 0.24)
		scatter.tween_callback(kernel.queue_free)


func _collapse_dust() -> void:
	var floor_y := T.floor_of(realm)
	_dust(Vector2(player.x - 26, floor_y + 5), 0.20)
	_dust(Vector2(player.x + 26, floor_y + 5), 0.20)
	Sfx.play("land")


func _die(reason: String) -> void:
	if state == State.DEAD:
		return
	background.stop_clock()
	background.clear_announcements()
	generator.clear()
	_pop_all_shots()
	state = State.DEAD
	dead_time = 0
	fly_touches.clear()
	key_fly = false
	ball_in_flight = false
	ball.visible = false
	var on_land := func():
		var floor_y := T.floor_of(realm)
		_dust(Vector2(player.x - 19, floor_y + 5), 0.22)
		_dust(Vector2(player.x + 19, floor_y + 5), 0.22)
		Sfx.play("crack")
		Save.buzz(45)
	var death_animation := player.die(realm, _collapse_dust, on_land)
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
	death_animation.finished.connect(func():
		var reveal := create_tween()
		reveal.tween_interval(0.55)
		reveal.tween_callback(func():
			background.memorial_landmark(cam, view, realm)
			menus.show_game_over("NEW BEST!" if is_new_best else "GAME OVER", reason, final_score, distance, day, maxi(best, final_score), abducted_black_white)
			if is_new_best:
				Sfx.play("newbest")))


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


func _dust(p: Vector2, s := 0.5) -> void:
	var puff := Flipbook.burst(Art.frames("boom", 8), 0.03)
	puff.position = T.v(p.x, p.y)
	puff.scale = Vector2(s, s)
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
			if state in [State.INTRO, State.SURFACE_BURIAL, State.RECOVERING, State.CAVE_INSTRUCTION, State.HELMET_EQUIP, State.BALLGAME_WON, State.CORN_HIT]:
				return
			key_fly = event.pressed and state != State.DEAD and not is_game_paused
			if event.pressed and state == State.READY and not menus.is_blocking:
				start_run()
		elif event.pressed and event.keycode in [KEY_ESCAPE, KEY_P]:
			if is_game_paused:
				menu_resume()
			else:
				pause_game()
		elif event.pressed and event.keycode == KEY_K and Background.MIDDAY_ART_REVIEW and not is_game_paused:
			_hurt_player_forced()
		elif event.pressed and event.keycode == KEY_B and Background.MIDDAY_ART_REVIEW and not is_game_paused:
			if state == State.RUNNING and realm == T.ABOVE and bonus == null and bonus_due < 0.0:
				bonus_due = 0.0


func _touch_began(index: int, p: Vector2) -> void:
	if menus.consumes(p) or is_game_paused or state in [State.INTRO, State.SURFACE_BURIAL, State.RECOVERING, State.CAVE_INSTRUCTION, State.HELMET_EQUIP, State.BALLGAME_WON, State.CORN_HIT]:
		return
	if tutorial_step >= 0 and hud.is_on_skip(p):
		_finish_tutorial()
		return
	if state == State.READY:
		start_run()
		return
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
	if state != State.READY:
		return
	# Preserve the timing of the existing automated gameplay/marketing runs.
	if autoplay or bonus_test:
		_begin_running()
		return
	state = State.INTRO
	menus.hide_menu()
	menus.set_pause_button(false)
	hud.set_running(false)
	fly_touches.clear()
	key_fly = false
	intro.begin()
	if not intro.continuing_search:
		Save.set_value("intro_next_black_white", not intro.black_white)


func _begin_running() -> void:
	rapid_fire = Save.rapid_fire
	state = State.RUNNING
	start_x = player.x
	run_speed = T.START_SPEED
	speed_tier = 0
	menus.hide_menu()
	menus.set_pause_button(true)
	hud.set_running(true)
	hud.set_corn(corn)
	hud.set_day(1, Background.DISPLAY[background.time_of_day])
	if Save.tutorial_done:
		generator.start(player.x + T.FIRST_SPAWN_DISTANCE, T.ABOVE, true)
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
			var walker := Entity.walker(true)
			walker.shots_left = 0
			var foot_y := T.floor_of(realm) + T.WALKER_FOOT_DEPTH * T.WALKER_SCALE - 2
			generator.add(walker, view_right + 60, foot_y)
			var target := Entity.mine()
			var yy := clampf(player.y - 60.0, T.floor_of(realm) + 80, T.ceiling_of(realm) - 80)
			generator.add(target, view_right + 220, yy)
		_:
			hud.show_tutorial(3, 3, L.t("DODGE HELMETS, POP MAIZE"), L.t("Corn saves you once; a hit empties your reserve") if Save.life_system else L.t("Collect corn for points"), 0)
			generator.start(player.x + 500, T.ABOVE, true)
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
		generator.start(player.x + T.FIRST_SPAWN_DISTANCE, T.ABOVE, true)
	player.invulnerable_until = now + 1
	start_x = player.x
	background.start_clock()
	# The other fire mode lives in Settings; point new players at it once.
	var tip := "Tip: try Bouncy Ball mode in Settings" if Save.rapid_fire else "Tip: try Rapid Fire mode in Settings"
	hud.show_banner(L.t("GO!"), L.t(tip), 2.2)
	Sfx.play("day")


# MARK: Pause and menus

func pause_game() -> void:
	if is_game_paused or not (state in [State.RUNNING, State.FALLING, State.RISING, State.INTRO, State.SURFACE_BURIAL, State.RECOVERING, State.HELMET_EQUIP, State.BALLGAME_WON, State.CORN_HIT]):
		return
	is_game_paused = true
	pause_age = 0.0
	background.clear_announcements()
	hud.hide_transient_announcements()
	pause_sign = background.scene_title(L.t("PAUSED"), cam, view / camera.zoom, realm)
	pause_sign.set_meta("pause_title", true)
	if space != null or (realm == T.ABOVE and cam.y - view.y / 2.0 > T.floor_of(realm) + 300):
		pause_sign.position.y = -cam.y
		pause_sign.z_index = T.z(-20)
	if state == State.RUNNING and player.spr.visible:
		paused_grounded = absf(player.y - player.floor_level(realm)) < 3.0
		pause_pose = Flipbook.new()
		pause_pose.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pause_pose.material = player.ghost_material if player.is_ghost else Art.pixel_material
		pause_pose.modulate = player.spr.modulate
		player.add_child(pause_pose)
		if paused_grounded:
			var frames := _pause_idle_frames()
			pause_pose.play(frames, 0.34)
			pause_pose.position.y = Player.HALF_HEIGHT - pause_pose.texture.get_height() / 2.0
		else:
			var frames := player.flying_frames()
			pause_pose.play(frames, 0.10)
			pause_pose.position = player.spr.position
		player.spr.hide()
		paused_ball_visible = player._held_ball.visible
		paused_ball_position = player._held_ball.position
		player._held_ball.visible = player.has_ball
	for entity in generator.entities:
		if not is_instance_valid(entity) or not entity.is_live:
			continue
		if entity.kind == Entity.Kind.FLYER and entity.spr != null:
			paused_alien_offsets[entity.spr] = entity.spr.position
		elif entity.kind == Entity.Kind.WALKER and entity.on_foot and entity.gun_sprite != null:
			paused_walkers[entity.gun_sprite] = entity.gun_sprite.texture
	get_tree().paused = true
	fly_touches.clear()
	key_fly = false
	Sfx.set_rain(0)
	menus.set_pause_button(false)
	menus.show_pause()


func _pause_idle_frames() -> Array:
	if player.is_ghost:
		return [Art.tex("death/ghost-recover-4")]
	var frames: Array = []
	for i in [1, 1, 2, 1, 1, 2, 3, 4, 4, 3, 2, 1]:
		frames.append(Art.tex("pause/axel-idle-%d" % i))
	return frames


## Only decorative motion continues on the always-processing menu node.
func animate_living_pause(dt: float) -> void:
	pause_age += dt
	background.animate_paused(dt)
	if is_instance_valid(pause_pose):
		pause_pose._process(dt)
		if paused_grounded:
			pause_pose.position.y = Player.HALF_HEIGHT - pause_pose.texture.get_height() / 2.0
			if not player.is_ghost and player.has_ball:
				player._held_ball.position = Vector2(30, 25) if pause_pose._index in [6, 7, 8, 9] else paused_ball_position
		else:
			pause_pose.position.y = player.spr.position.y + sin(pause_age * 6.0) * 3.0
	for sprite in paused_alien_offsets:
		if is_instance_valid(sprite):
			sprite.position = paused_alien_offsets[sprite] + Vector2(0, sin(pause_age * 3.8) * 7.0)
			if sprite is Flipbook:
				sprite._process(dt)
	for sprite in paused_walkers:
		if is_instance_valid(sprite):
			var idle_order := [1, 1, 2, 3, 4, 4, 3, 2]
			sprite.texture = Art.tex("pause/alien-idle-%d" % idle_order[int(pause_age * 2.8) % idle_order.size()])


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if not autoplay:
			pause_game()


func menu_set_life_system(enabled: bool) -> void:
	Save.life_system = enabled
	corn = 0
	soul = 1.0
	hud.set_corn(corn)
	hud.set_soul(soul)
	hud.set_life_system(enabled)
	player.set_soul_level(soul)
	if is_instance_valid(pause_pose):
		pause_pose.modulate = player.spr.modulate


func menu_pause() -> void:
	pause_game()


func menu_resume() -> void:
	if is_instance_valid(pause_pose):
		pause_pose.queue_free()
		pause_pose = null
		player.spr.show()
		player._held_ball.visible = paused_ball_visible
		player._held_ball.position = paused_ball_position
	for sprite in paused_alien_offsets:
		if is_instance_valid(sprite):
			sprite.position = paused_alien_offsets[sprite]
	paused_alien_offsets.clear()
	for sprite in paused_walkers:
		if is_instance_valid(sprite):
			sprite.texture = paused_walkers[sprite]
	paused_walkers.clear()
	if is_instance_valid(pause_sign):
		pause_sign.queue_free()
		pause_sign = null
	is_game_paused = false
	get_tree().paused = false
	menus.hide_menu()
	if state == State.RUNNING:
		hud.hide_transient_announcements()
		background.achievement_marquee(camera, view, L.t("GAME ON!"), "game-on-electric", Color("a6f5ff"))
	menus.set_pause_button(state != State.INTRO)


func menu_play() -> void:
	start_run()


func menu_restart() -> void:
	_restart(true)


func menu_keep_searching() -> void:
	continuing_search = true
	missing_cat_black_white = abducted_black_white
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
		if is_instance_valid(helmet_pickup) or helmet_launch_left >= 0.0:
			key_fly = false
		auto_fire_clock -= dt
		if auto_fire_clock <= 0:
			auto_fire_clock = 0.12 if not (bonus_test and bonus != null) else 0.5
			var target := Vector2(player.x + 400, player.y)
			var best_d := INF
			for e in generator.entities:
				if not is_instance_valid(e) or not e.is_live:
					continue
				if e.kind in [Entity.Kind.MAIZE, Entity.Kind.WISP, Entity.Kind.SPACE_HELMET]:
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
	corn = 0
	hud.set_corn(corn)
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
		if is_instance_valid(helmet_pickup) or helmet_launch_left >= 0.0:
			key_fly = false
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
