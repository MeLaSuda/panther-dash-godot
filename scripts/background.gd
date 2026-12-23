class_name Background
extends RefCounted
## The continuous jungle, sky and celestial bodies above; earth and the fire-lit cave below.

const TIMES := ["dawn", "morning", "midday", "twilight", "evening"]
const DISPLAY := {"dawn": "Dawn", "morning": "Morning", "midday": "Midday", "twilight": "Twilight", "evening": "Night"}
# Start the local art review at midday and keep its tuning shortcuts enabled.
const MIDDAY_ART_REVIEW := true
const CAVE_ROOF_Y := -T.UNDERWORLD_BASE - T.VIEW_HEIGHT

var world: Node2D
var current: BackgroundSet
var clouds: CloudLayer
var underworld: BackgroundSet
var earth: ParallaxStrip
var ceiling_fissure: GraveFissure
var ceiling_close: Tween
var time_index := 2 if MIDDAY_ART_REVIEW else 0
var clock := 0.0
var clock_running := false
var sun: Sprite2D
var sun_art: Sprite2D
var sun_inner: Sprite2D
var moon: Sprite2D
var eclipse_disc: Node2D
var corona: Sprite2D
var eclipse_shade: Sprite2D
var stars: Node2D
var announcements: Array[SceneryAnnouncement] = []
var active_marquee: Node2D

## How much of the sun the moon covers, 0...1.
var eclipse := 0.0
## 0 clear ... 1 full storm: the sun and moon fade behind the clouds.
var storminess := 0.0
var intro_night := 0.0

var time_of_day: String:
	get: return TIMES[time_index]

## 0 at the start of dawn, 1 at the end of the night.
var day_progress: float:
	get: return (float(time_index) + clock / T.TIME_OF_DAY_DURATION) / 5.0


func _init(w: Node2D) -> void:
	world = w
	current = BackgroundSet.new(time_of_day, T.WORLD_HEIGHT + 8)
	world.add_child(current)
	clouds = CloudLayer.new()
	world.add_child(clouds)
	underworld = BackgroundSet.new("underground", -T.UNDERWORLD_BASE + 8)
	underworld.position.y = -T.UNDERWORLD_BASE
	world.add_child(underworld)

	sun = Sprite2D.new()
	sun_art = Art.sprite(Art.tex("sun-mayan"))
	sun_inner = Art.sprite(sun_art.texture)
	for layer in [sun_art, sun_inner]:
		layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sun.add_child(layer)
	var glyph_material := ShaderMaterial.new()
	glyph_material.shader = preload("res://shaders/sun_inner.gdshader")
	sun_inner.material = glyph_material
	moon = Sprite2D.new()
	moon.texture = Art.tex("moon")
	for body in [sun, moon]:
		body.z_index = T.z(-97)
		body.modulate.a = 0
		world.add_child(body)
	sun.scale = Vector2(1.1, 1.1)
	moon.scale = Vector2(1.05, 1.05)

	corona = Art.glow(Art.tex("laserGlow"), Color.WHITE)
	corona.scale = Vector2(3.4, 3.4)
	corona.modulate.a = 0
	corona.z_index = 2
	sun.add_child(corona)
	eclipse_disc = Node2D.new()
	var disc := Polygon2D.new()
	var outline := Line2D.new()
	var pts := PackedVector2Array()
	for i in 48:
		var a := TAU * i / 48.0
		pts.append(Vector2(cos(a), sin(a)) * 72.0)
	disc.polygon = pts
	disc.color = Color(0.08, 0.07, 0.15)
	outline.points = pts
	outline.closed = true
	outline.width = 2
	outline.default_color = Color(0.32, 0.3, 0.46)
	eclipse_disc.add_child(disc)
	eclipse_disc.add_child(outline)
	eclipse_disc.z_index = 3
	eclipse_disc.modulate.a = 0
	sun.add_child(eclipse_disc)
	eclipse_shade = Art.rect(Color(0.04, 0.04, 0.13), 8, 8)
	eclipse_shade.z_index = T.z(-94.5)
	eclipse_shade.modulate.a = 0
	world.add_child(eclipse_shade)
	stars = Node2D.new()
	stars.z_index = T.z(-94.4)
	stars.modulate.a = 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 0x5EED
	for i in 46:
		var size := 1.5 + rng.randf() * 2.5
		var star := Art.rect(Color.WHITE, size, size)
		star.position = T.v((rng.randf() - 0.5) * 1500, (rng.randf() - 0.3) * 640)
		star.modulate.a = 0.5 + rng.randf() * 0.5
		var down := 0.6 + rng.randf()
		var up := 0.6 + rng.randf()
		stars.add_child(star)
		Art.when_in_tree(star, func():
			var tw := star.create_tween().set_loops()
			tw.tween_property(star, "modulate:a", 0.25, down)
			tw.tween_property(star, "modulate:a", 1.0, up))
	world.add_child(stars)

	var earth_tex := Art.background("dirt", "band")
	earth = ParallaxStrip.new([earth_tex], 1.0, -45)
	earth.position.y = earth_tex.get_size().y
	world.add_child(earth)
	# The cave mouth uses the very same fissure as the surface burial, seen from below.
	ceiling_fissure = GraveFissure.new()
	ceiling_fissure.position.y = CAVE_ROOF_Y
	ceiling_fissure.scale = Vector2(1.15, -1.15)
	ceiling_fissure.z_index = T.z(9.5)
	ceiling_fissure.hide()
	world.add_child(ceiling_fissure)


func start_ceiling_opening(at_x: float) -> void:
	if ceiling_close and ceiling_close.is_valid():
		ceiling_close.kill()
	ceiling_fissure.position.x = at_x
	set_ceiling_opening(0.0)


func set_ceiling_opening(amount: float) -> void:
	ceiling_fissure.opening = clampf(amount, 0.0, 1.0)
	ceiling_fissure.visible = ceiling_fissure.opening > 0.001


func close_ceiling_opening() -> void:
	ceiling_close = world.create_tween()
	ceiling_close.tween_method(set_ceiling_opening, 1.0, 0.0, 0.48).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func set_intro_night(amount: float) -> void:
	intro_night = clampf(amount, 0.0, 1.0)
	world.modulate = Color.WHITE.lerp(Color(0.37, 0.47, 0.72), intro_night)


func start_clock() -> void:
	clock_running = true


func stop_clock() -> void:
	clock_running = false


## Returns the new time of day's name when it changes this frame, else "".
func update(cam: Vector2, view: Vector2, dt: float, idle_breeze := false) -> String:
	var changed := ""
	if clock_running:
		clock += dt
		if clock >= T.TIME_OF_DAY_DURATION:
			clock = 0
			time_index = (time_index + 1) % TIMES.size()
			_crossfade(time_of_day)
			changed = time_of_day
	var view_bottom := cam.y - view.y / 2
	var view_top := cam.y + view.y / 2
	if view_top > -10:
		current.update(cam, view)
		current.animate_bushes(dt, idle_breeze)
		clouds.update(cam, view)
		_update_sun_and_moon(cam, view)
		sun_art.rotation += dt * 0.035
		sun_inner.rotation -= dt * 0.052
		_update_eclipse(cam, view)
	current.visible = view_top > -10
	clouds.visible = view_top > -10
	sun.visible = view_top > -10
	moon.visible = view_top > -10
	eclipse_shade.visible = view_top > -10
	stars.visible = view_top > -10
	if view_bottom < 0:
		underworld.update(cam, view)
		earth.update(cam.x, view.x)
	underworld.visible = view_bottom < 0
	earth.visible = view_bottom < 0
	_update_announcements(cam, view)
	return changed


## Milestones are scenery, with their own parallax behind the nearest bushes.
func announce(title: String, subtitle: String, cam: Vector2, view: Vector2, realm: int, welcome := false) -> void:
	var sign := SceneryAnnouncement.new(title, subtitle, view.x, realm, welcome)
	var start_x := cam.x * sign.rate + view.x / 2.0 + sign.width * (0.05 if welcome else 0.43)
	if is_instance_valid(active_marquee):
		start_x += view.x * 0.65
	for previous in announcements:
		if previous.realm == realm:
			var previous_x := previous.position.x - cam.x * (1.0 - sign.rate)
			start_x = maxf(start_x, previous_x + (previous.width + sign.width) / 2.0 + 170.0)
	sign.base_x = start_x
	sign.position.y = -(T.floor_of(realm) + 255.0)
	sign.follow(cam.x)
	world.add_child(sign)
	announcements.append(sign)


## Stationary scene lettering shares the same depth as scrolling milestones.
func scene_title(title: String, cam: Vector2, view: Vector2, realm: int, fiery := false) -> SceneryAnnouncement:
	var sign := SceneryAnnouncement.new(title, "", view.x * 0.82, realm, false, true, view.y)
	sign.z_index = T.z(-54 if realm == T.ABOVE else -53)
	sign.base_x = cam.x * sign.rate
	sign.position.y = minf(-(T.floor_of(realm) + 285.0), -cam.y + view.y * 0.06)
	sign.follow(cam.x)
	world.add_child(sign)
	if fiery:
		sign.add_fire()
	return sign


## The resurrection wordmark flashes across the view in a single fast sweep.
func resurrection_title(camera: Camera2D, view: Vector2) -> void:
	achievement_marquee(camera, view, L.t("RESURRECTED!"), "resurrected-electric", Color("a6f5ff"))


func achievement_marquee(camera: Camera2D, view: Vector2, title: String, asset: String, spark_color: Color) -> void:
	clear_announcements()
	var marquee := Node2D.new()
	active_marquee = marquee
	marquee.z_index = T.z(-53)
	marquee.position = Vector2(view.x, -view.y * 0.10)
	camera.add_child(marquee)
	if not L.spanish():
		var word := Art.sprite(Art.tex("ui-stone/" + asset))
		word.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		word.scale = Vector2.ONE * minf(view.x * 0.96 / word.texture.get_width(), view.y * 0.42 / word.texture.get_height())
		marquee.add_child(word)
	else:
		var words := Art.label(title, 84, spark_color, true)
		words.size.x = view.x
		words.pivot_offset = words.size / 2.0
		Art.place_label(words, Vector2.ZERO)
		marquee.add_child(words)
	var sparks := CPUParticles2D.new()
	sparks.amount = 42
	sparks.lifetime = 0.45
	sparks.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	sparks.emission_rect_extents = Vector2(view.x * 0.36, 44)
	sparks.direction = Vector2.LEFT
	sparks.spread = 22.0
	sparks.initial_velocity_min = 90.0
	sparks.initial_velocity_max = 380.0
	sparks.gravity = Vector2.ZERO
	sparks.texture = Art.white
	sparks.scale_amount_min = 0.45
	sparks.scale_amount_max = 1.4
	sparks.color = spark_color
	sparks.z_index = 1
	marquee.add_child(sparks)
	var tw := marquee.create_tween()
	tw.tween_property(marquee, "position:x", 0.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(marquee, "scale", Vector2(1.035, 1.035), 0.10)
	tw.tween_property(marquee, "scale", Vector2.ONE, 0.14)
	tw.tween_interval(0.58)
	tw.tween_property(marquee, "position:x", -view.x, 0.40).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(marquee, "modulate:a", 0.0, 0.36)
	tw.tween_callback(marquee.queue_free)


## The final cave scene is staged in three beats: title, fireball, monument.
func memorial_landmark(cam: Vector2, view: Vector2, realm: int) -> void:
	var base := Vector2(cam.x, -T.floor_of(realm) - 48.0)
	var wordmark := Node2D.new()
	wordmark.position = base + Vector2(0, -view.y * 0.51)
	wordmark.z_index = T.z(-55)
	if not L.spanish():
		var title := Art.sprite(Art.tex("ui-stone/damn-illustrated"))
		title.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		title.scale = Vector2.ONE * minf(view.x * 0.90 / title.texture.get_width(), view.y * 0.45 / title.texture.get_height())
		wordmark.add_child(title)
	else:
		var text := Art.stone_label(L.t("DAMN!"), 160)
		text.size = Vector2(view.x, 245)
		Art.place_label(text, Vector2.ZERO)
		wordmark.add_child(text)
	wordmark.scale = Vector2.ONE * 1.65
	wordmark.modulate.a = 0.0
	world.add_child(wordmark)
	var stamp := wordmark.create_tween().set_parallel()
	stamp.tween_property(wordmark, "scale", Vector2.ONE, 0.30).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	stamp.tween_property(wordmark, "modulate:a", 1.0, 0.16)

	var monument := Art.sprite(Art.tex("ui-stone/memorial-illustrated"))
	monument.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	monument.centered = false
	monument.offset = Vector2(-monument.texture.get_width() / 2.0, -monument.texture.get_height())
	monument.position = base
	monument.z_index = T.z(-53)
	var target_scale := minf(view.x * 0.31 / monument.texture.get_width(), view.y * 0.67 / monument.texture.get_height())
	monument.scale = Vector2.ONE * target_scale * 0.06
	monument.modulate = Color("bca58b")
	monument.hide()
	world.add_child(monument)
	var rise := monument.create_tween()
	rise.tween_interval(0.75)
	rise.tween_callback(func(): _memorial_fireball(base - Vector2(0, 34)))
	rise.tween_interval(0.15)
	rise.tween_callback(monument.show)
	rise.tween_property(monument, "scale", Vector2.ONE * target_scale, 0.76).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var ribbon_y := base.y - monument.texture.get_height() * target_scale * 0.38
	var ribbon_width := clampf(monument.texture.get_width() * target_scale * 1.35, 285.0, view.x * 0.36)
	rise.tween_callback(func(): _memorial_ribbon(Vector2(base.x, ribbon_y), ribbon_width))


## A folded parchment banner unrolls across the statue, with its ends curling behind it.
func _memorial_ribbon(at: Vector2, width: float) -> void:
	var ribbon := Node2D.new()
	ribbon.position = at
	ribbon.z_index = T.z(-50)
	world.add_child(ribbon)
	var half := width / 2.0
	for side in [-1.0, 1.0]:
		var tail := PackedVector2Array()
		for point in [Vector2(half - 12, -16), Vector2(half + 46, -26), Vector2(half + 33, -2), Vector2(half + 51, 15), Vector2(half - 8, 24)]:
			tail.append(Vector2(point.x * side, point.y))
		_ribbon_piece(ribbon, tail, Color("b68846"))
		var fold := PackedVector2Array([Vector2(side * (half - 12), -16), Vector2(side * (half + 15), 8), Vector2(side * (half - 8), 24)])
		_ribbon_piece(ribbon, fold, Color("80542e"))
	var face := PackedVector2Array()
	for i in range(13):
		var x := lerpf(-half, half, i / 12.0)
		face.append(Vector2(x, -22.0 + 8.0 * (1.0 - pow(x / half, 2.0))))
	for i in range(12, -1, -1):
		var x := lerpf(-half, half, i / 12.0)
		face.append(Vector2(x, 23.0 + 8.0 * (1.0 - pow(x / half, 2.0))))
	_ribbon_piece(ribbon, face, Color("f3d9a1"))
	var label := Art.label(L.t("Gone but not forgotten"), 25, Color("57361d"), true, 0)
	label.label_settings = label.label_settings.duplicate() as LabelSettings
	var handwriting := SystemFont.new()
	handwriting.font_names = PackedStringArray(["Bradley Hand", "Noteworthy", "cursive"])
	label.label_settings.font = handwriting
	label.label_settings.outline_size = 0
	label.label_settings.shadow_size = 0
	var text_width := handwriting.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x
	label.label_settings.font_size = mini(25, floori(25.0 * (width - 22.0) / maxf(text_width, 1.0)))
	ribbon.add_child(label)
	Art.place_label(label, Vector2(0, 5))
	ribbon.scale.x = 0.08
	ribbon.modulate.a = 0.0
	var unroll := ribbon.create_tween().set_parallel()
	unroll.tween_property(ribbon, "scale:x", 1.0, 0.48).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	unroll.tween_property(ribbon, "modulate:a", 1.0, 0.18)


func _ribbon_piece(parent: Node2D, points: PackedVector2Array, color: Color) -> void:
	var piece := Polygon2D.new()
	piece.polygon = points
	piece.color = color
	piece.antialiased = true
	parent.add_child(piece)
	var edge := Line2D.new()
	edge.points = points
	edge.closed = true
	edge.width = 2.4
	edge.default_color = Color("694521")
	edge.antialiased = true
	parent.add_child(edge)


func _memorial_fireball(at: Vector2) -> void:
	var fireball := Flipbook.new()
	for i in range(1, 5):
		fireball.frames.append(load("res://art/backgrounds/underworld-vents/small-fire-%d.png" % i))
	fireball.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	fireball.position = at
	fireball.scale = Vector2.ONE * 0.4
	fireball.z_index = T.z(-45)
	world.add_child(fireball)
	fireball.play(fireball.frames, 0.08)
	var glow := Art.glow(Art.tex("laserGlow"), Color("ff9f3c"))
	glow.position = at
	glow.z_index = T.z(-46)
	glow.scale = Vector2.ONE * 0.25
	world.add_child(glow)
	var flash := glow.create_tween().set_parallel()
	flash.tween_property(glow, "scale", Vector2.ONE * 3.0, 0.42)
	flash.tween_property(glow, "modulate:a", 0.0, 0.75)
	flash.chain().tween_callback(glow.queue_free)
	var flare := fireball.create_tween()
	flare.tween_property(fireball, "scale", Vector2.ONE * 3.6, 0.27).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	flare.tween_property(fireball, "scale", Vector2.ONE * 1.1, 0.43)
	flare.parallel().tween_property(fireball, "modulate:a", 0.0, 0.43)
	flare.tween_callback(fireball.queue_free)


func release_title(sign: SceneryAnnouncement) -> void:
	if is_instance_valid(sign):
		announcements.append(sign)


func animate_paused(dt: float) -> void:
	if current.visible:
		current.animate_bushes(dt, true)
		for strip in current.strips:
			if strip is ForestCanopy:
				for row in strip.rows:
					row.animate_breeze(dt * 1.35, true)
			elif strip is ForegroundPlantLine and strip not in current.plant_rows:
				strip.animate_breeze(dt, true)
		for cloud in clouds.clouds:
			cloud.position.x -= dt * 5.0
	if underworld.visible:
		for strip in underworld.strips:
			if strip is CaveFireLine:
				strip._process(dt)


func _update_announcements(cam: Vector2, view: Vector2) -> void:
	for sign in announcements.duplicate():
		sign.follow(cam.x)
		if sign.position.x + sign.width / 2.0 < cam.x - view.x / 2.0 - 120.0:
			announcements.erase(sign)
			sign.queue_free()


func clear_announcements() -> void:
	if is_instance_valid(active_marquee):
		active_marquee.queue_free()
		active_marquee = null
	for sign in announcements:
		sign.queue_free()
	announcements.clear()


class SceneryAnnouncement extends Node2D:
	const RATE := 0.77
	var base_x: float
	var width: float
	var realm: int
	var rate := RATE

	func _init(title: String, subtitle: String, screen_width: float, sign_realm: int, welcome := false, hollywood := true, pause_height := 0.0) -> void:
		width = screen_width * 0.94
		realm = sign_realm
		z_index = T.z(-53)
		if pause_height > 0.0:
			width = screen_width / 0.82
			if not L.spanish():
				var wordmark := Art.sprite(Art.tex("ui-stone/paused-illustrated"))
				wordmark.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
				wordmark.scale = Vector2(width * 0.95 / wordmark.texture.get_width(), pause_height * 0.57 / wordmark.texture.get_height())
				add_child(wordmark)
				return
			var font: Font = Art.stone_font if Art.stone_font != null and not L.spanish() else Art.title_font
			var text_width := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x
			var size := maxi(48, floori(pause_height * 0.57))
			var heading := Art.stone_label(title, size)
			heading.size = Vector2(text_width * size / 100.0, size * 1.4)
			Art.place_label(heading, Vector2.ZERO)
			heading.scale.x = width * 0.95 / heading.size.x
			heading.position.x = -heading.size.x / 2.0
			add_child(heading)
			return
		if welcome:
			width = minf(820.0, screen_width * 0.68)
			rate = 0.55
			if hollywood:
				_make_hillside_welcome(title)
			else:
				_make_welcome(title)
			return
		if title == L.t("RESURRECTED!"):
			width = screen_width * 1.65
			if not L.spanish():
				_stone_wordmark("resurrected", width * 0.94, Vector2(0, -35))
				return
			var wide_size := clampi(roundi(100.0 * width * 0.94 / maxf(1.0, Art.title_font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x)), 100, 320)
			_lettering(title, wide_size, Color("f4cd76"), -35.0, true)
			return
		if title == L.t("NEXT LEVEL"):
			width = screen_width * 1.15
			if not L.spanish():
				_stone_wordmark("next-level", width * 0.38, Vector2(0, -145))
				var speed_width := width * 0.68
				var digit_size := clampi(roundi(width * 0.15), 85, 230)
				var number := Art.stone_label(subtitle.get_slice(" ", 1), digit_size)
				var digit_width := number.label_settings.font.get_string_size(number.text, HORIZONTAL_ALIGNMENT_LEFT, -1, digit_size).x
				var gap := -width * 0.006
				var total_width := speed_width + digit_width + gap
				_stone_wordmark("speed", speed_width, Vector2(-total_width / 2.0 + speed_width / 2.0, -15))
				number.size = Vector2(digit_width + 4.0, digit_size * 1.4)
				Art.place_label(number, Vector2(total_width / 2.0 - digit_width / 2.0, -15))
				add_child(number)
				return
			var speed_title := subtitle
			subtitle = title
			title = speed_title
		var display_font: Font = Art.stone_font if Art.stone_font != null and not L.spanish() else Art.title_font
		var title_width := display_font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x
		width = screen_width * 1.25
		var title_size := clampi(roundi(100.0 * width * 0.91 / maxf(1.0, title_width)), 48, 205)
		# Short-height long words still sit close to the foreground plants.
		var title_y := maxf(-23.0, 100.0 - title_size * 0.60)
		_lettering(title, title_size, Color("e4b85e"), title_y, true)
		if not subtitle.is_empty():
			var subtitle_width := Art.body_font.get_string_size(subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x
			var subtitle_size := clampi(roundi(100.0 * width * 0.78 / maxf(1.0, subtitle_width)), 20, 42)
			_lettering(subtitle, subtitle_size, Color("e0d1a2"), title_y - title_size * 0.67 - 18.0, subtitle.begins_with("+"))

	func add_fire(base_y := 72.0) -> void:
		var frames: Array = []
		for i in range(1, 5):
			frames.append(load("res://art/backgrounds/underworld-vents/small-fire-%d.png" % i))
		for i in 7:
			var flame := Flipbook.new()
			flame.position = Vector2(lerpf(-width * 0.40, width * 0.40, float(i) / 6.0), base_y + 16 * sin(i * 2.4))
			flame.scale = Vector2.ONE * (0.65 + 0.20 * sin(i * 1.7))
			flame.z_index = 1
			add_child(flame)
			flame.play(frames, 0.10 + i * 0.012)

	func _stone_wordmark(asset: String, target_width: float, at: Vector2) -> void:
		var wordmark := Art.sprite(Art.tex("ui-stone/" + asset))
		wordmark.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		wordmark.scale = Vector2.ONE * target_width / wordmark.texture.get_width()
		wordmark.position = at
		add_child(wordmark)

	func _make_speed_heading(subtitle: String) -> void:
		var heading := Node2D.new()
		heading.position.y = -125.0
		add_child(heading)
		for i in 3:
			var bar := Polygon2D.new()
			var x := -167.0 - i * 27.0
			bar.polygon = PackedVector2Array([Vector2(x-30, -17), Vector2(x+2, -17), Vector2(x-10, 17), Vector2(x-42, 17)])
			bar.color = [Color("e76b42"), Color("edbb59"), Color("e8e0b2")][i]
			heading.add_child(bar)
		var label := Art.label(subtitle.to_upper(), 48, Color("fff0bf"), true)
		label.size = Vector2(width, 70)
		Art.place_label(label, Vector2(12, 0))
		heading.add_child(label)

	## Temporary illuminated roadside sign for the entrance to Xibalba.
	func _make_welcome(title: String) -> void:
		for side in [-1.0, 1.0]:
			var post := Art.rect(Color("35272c"), 17, 248)
			post.position = Vector2(side * width * 0.23, 174)
			post.z_index = -1
			add_child(post)
			var highlight := Art.rect(Color("a36340"), 4, 248)
			highlight.position = post.position + Vector2(-4, 0)
			highlight.z_index = -1
			add_child(highlight)
		var outer := PackedVector2Array([Vector2(-width * 0.50, 0), Vector2(-width * 0.35, -105), Vector2(-width * 0.20, -116), Vector2(width * 0.20, -116), Vector2(width * 0.35, -105), Vector2(width * 0.50, 0), Vector2(width * 0.35, 105), Vector2(width * 0.20, 116), Vector2(-width * 0.20, 116), Vector2(-width * 0.35, 105)])
		_sign_panel(outer, Color("d57d37"), Vector2.ONE)
		_sign_panel(outer, Color("8c3829"), Vector2(0.98, 0.92))
		_sign_panel(outer, Color("201b26"), Vector2(0.955, 0.82))
		# Steady warm bulbs and alternating small lights along the metal border.
		for i in 17:
			for side in [-1.0, 1.0]:
				var bulb := Art.rect(Color("ffe7a0"), 9, 9)
				bulb.position = Vector2(lerpf(-width * 0.33, width * 0.33, float(i) / 16.0), side * 103.0)
				bulb.rotation = PI / 4.0
				add_child(bulb)
				Art.when_in_tree(bulb, func():
					var flicker := bulb.create_tween().set_loops()
					flicker.tween_interval(float(i % 3) * 0.15)
					flicker.tween_property(bulb, "modulate:a", 0.60, 0.32)
					flicker.tween_property(bulb, "modulate:a", 1.0, 0.32))
		for side in [-1.0, 1.0]:
			var star := Polygon2D.new()
			var points := PackedVector2Array()
			for i in 16:
				var angle := TAU * float(i) / 16.0
				var radius := 35.0 if i % 2 == 0 else 10.0
				points.append(Vector2(cos(angle), sin(angle)) * radius)
			star.polygon = points
			star.color = Color("f6bd63")
			star.position = Vector2(side * width * 0.39, -22.0)
			add_child(star)
		_lettering(L.t("WELCOME TO"), 30, Color("ffce67"), -58.0, true)
		var title_size := clampi(roundi(width / 7.3), 56, 106)
		_lettering(title, title_size, Color("fff0ba"), 19.0, true)

	## Monumental freestanding letters, like a hillside landmark in the cave.
	func _make_hillside_welcome(title: String) -> void:
		var letter_spacing := width * 0.88 / float(title.length())
		var font_size := clampi(roundi(letter_spacing * 1.38), 60, 142)
		for i in title.length():
			var x := (float(i) - float(title.length() - 1) / 2.0) * letter_spacing
			var y := -30.0 + sin(float(i) * 0.74) * 12.0
			var footing := Art.rect(Color("362c2b"), letter_spacing * 0.72, 12)
			footing.position = Vector2(x, y + font_size * 0.51)
			add_child(footing)
			for side in [-1.0, 1.0]:
				var support := Art.rect(Color("52403a"), 8, 205)
				support.position = Vector2(x + side * letter_spacing * 0.24, y + 145)
				support.z_index = -1
				add_child(support)
			var label := Art.label(title.substr(i, 1), font_size, Color("f6dfaa"), false)
			var style := label.label_settings.duplicate() as LabelSettings
			style.outline_size = 3
			style.outline_color = Color("503222")
			style.shadow_size = 7
			style.shadow_offset = Vector2(6, 8)
			style.shadow_color = Color("7e5036")
			label.label_settings = style
			label.size = Vector2(letter_spacing * 1.5, font_size * 1.5)
			Art.place_label(label, Vector2(x, y))
			add_child(label)
		_lettering(L.t("WELCOME TO"), 26, Color("f2b976"), -131.0, false)

	func _sign_panel(outline: PackedVector2Array, tint: Color, panel_scale: Vector2) -> void:
		var panel := Polygon2D.new()
		panel.polygon = outline
		panel.color = tint
		panel.scale = panel_scale
		add_child(panel)

	func _lettering(text: String, font_size: int, color: Color, yy: float, title: bool) -> void:
		var label := Art.stone_label(text.to_upper(), font_size, Color.WHITE) if title else Art.label(text, font_size, color, false)
		var style := label.label_settings.duplicate() as LabelSettings
		style.outline_size = 0 if title and not L.spanish() else maxi(2, roundi(font_size * 0.065))
		style.outline_color = Color("3d2c20")
		style.shadow_size = 0 if title and not L.spanish() else 3
		style.shadow_offset = Vector2(3, 5)
		label.label_settings = style
		label.size = Vector2(width, font_size * 1.5)
		Art.place_label(label, Vector2(0, yy))
		add_child(label)

	func follow(cam_x: float) -> void:
		position.x = base_x + cam_x * (1.0 - rate)


func _update_sun_and_moon(cam: Vector2, view: Vector2) -> void:
	# The sky is infinitely distant horizontally, but its altitude belongs to the world.
	var spot := Vector2(cam.x + 0.27 * view.x, T.VIEW_HEIGHT * 0.67)
	_place(sun, day_progress / 0.8, 0.75, spot, T.VIEW_HEIGHT)
	_place(moon, (day_progress - 0.76) / 0.24, 0.85, spot, T.VIEW_HEIGHT)
	if intro_night > 0.0:
		sun.modulate.a *= 1.0 - intro_night
		moon.position = T.v(spot.x, spot.y + 75)
		moon.modulate.a = maxf(moon.modulate.a, intro_night)


func _place(body: Sprite2D, arc: float, strength: float, spot: Vector2, h: float) -> void:
	if arc < 0 or arc > 1:
		body.modulate.a = 0
		return
	var altitude := sin(PI * arc)
	body.position = T.v(spot.x, spot.y - (1.0 - altitude) * 0.6 * h)
	body.modulate.a = smoothstep(0.0, 0.25, altitude) * strength * (1 - storminess)


func _update_eclipse(cam: Vector2, view: Vector2) -> void:
	var cover := eclipse
	eclipse_shade.scale = Vector2((view.x + 40) / 4.0, (view.y + 40) / 4.0)
	eclipse_shade.position = T.v(cam.x, cam.y)
	eclipse_shade.modulate.a = 0.7 * cover
	stars.position = T.v(cam.x, cam.y)
	stars.modulate.a = maxf(0, (cover - 0.4) / 0.6)
	eclipse_disc.position = T.v(-150 * (1 - cover), 6 * (1 - cover))
	eclipse_disc.modulate.a = minf(1, cover * 3) if cover > 0 else 0.0
	corona.modulate.a = maxf(0, (cover - 0.75) / 0.25) * 0.9
	sun.z_index = T.z(-94) if cover > 0 else T.z(-97)
	if cover > 0:
		sun.modulate.a = maxf(sun.modulate.a, 0.9)


func _crossfade(name_of_time: String) -> void:
	current.transition_to(name_of_time)


## The surface trees and bushes persist throughout the day. Only the sky and their colour grade change.
## The cave consists of three original rock strips placed over the dark backing.
class BackgroundSet extends Node2D:
	var sky: Sprite2D
	var next_sky: Sprite2D
	var sky_transition: Tween
	var scenery := Node2D.new()
	var back_fill: Sprite2D
	var strips: Array = []
	var sky_height := 0.0
	var sky_size := Vector2.ONE
	var plant_rows: Array[ForegroundPlantLine] = []

	func _init(time_of_day: String, height: float) -> void:
		sky_height = height
		sky = Sprite2D.new()
		sky.centered = false
		sky.z_index = T.z(-100)
		add_child(sky)
		add_child(scenery)
		if time_of_day == "underground":
			sky.texture = Art.background("underground", "back")
			sky.modulate = Color(0.63, 0.58, 0.55)
			sky_size = sky.texture.get_size()
			_make_cave()
			return

		sky.texture = Art.background(time_of_day, "sky")
		sky.modulate = _sky_color(time_of_day)
		sky_size = sky.texture.get_size()
		next_sky = Sprite2D.new()
		next_sky.centered = false
		next_sky.z_index = sky.z_index + 1
		next_sky.hide()
		add_child(next_sky)

		var back := ParallaxStrip.new(Art.background_variants("midday", "back"), 0.08, -90, true)
		back.modulate = Color(0.72, 0.79, 0.73)
		strips.append(back)
		scenery.add_child(back)
		# A solid green ground behind the canopy covers every gap between trees.
		back_fill = Art.rect(Color("044703") * back.modulate, 1, 320)
		back_fill.z_index = T.z(-91)
		back_fill.position.y = -160
		scenery.add_child(back_fill)
		var path := ParallaxStrip.new(Art.background_variants("midday", "front"), 1.0, -50)
		strips.append(path)
		scenery.add_child(path)

		# Dense distant undergrowth overlaps the lower edge of the hill strip. It keeps
		# visible gaps between the seven main tree silhouettes filled with textured leaves.
		var distant_leaves: Array[Texture2D] = []
		for name in ["01-spotted", "02-curled-leaf", "07-paddle-leaves", "09-rounded-leaves"]:
			distant_leaves.append(load("res://art/backgrounds/midday-redraw/bushes/bush-%s.png" % name))
		var far_understory := ForegroundPlantLine.new(distant_leaves, 0.16, -86, -115, 64, Vector2(188, 224), 0.18, false)
		var low_understory := ForegroundPlantLine.new(distant_leaves, 0.22, -82, -4, 76, Vector2(150, 195), 0.21, false)
		for row in [far_understory, low_understory]:
			row.modulate = Color(0.39, 0.55, 0.43) if row == far_understory else Color(0.45, 0.60, 0.45)
			row.soft_material = ShaderMaterial.new()
			row.soft_material.shader = preload("res://shaders/tree_soften.gdshader")
			row.soft_material.set_shader_parameter("softness", 2.8)
			strips.append(row)
			scenery.add_child(row)

		var forest := ForestCanopy.new()
		strips.append(forest)
		scenery.add_child(forest)
		var structures := SceneryStructureLine.new()
		structures.modulate = Color(0.72, 0.77, 0.70)
		strips.append(structures)
		scenery.add_child(structures)
		var bush_textures: Array[Texture2D] = []
		for name in ForegroundPlantLine.BUSH_NAMES:
			bush_textures.append(load("res://art/backgrounds/midday-redraw/bushes/bush-%s.png" % name))
		var grass_textures: Array[Texture2D] = []
		for i in range(1, 7):
			grass_textures.append(load("res://art/backgrounds/midday-redraw/grass/grass-%d.png" % i))
		# Two dense bush rows and the existing grassy path edges.
		_add_plant_row(bush_textures, 0.84, -48, -68, 96, Vector2(104, 151), Color(0.69, 0.79, 0.66))
		_add_plant_row(bush_textures, 0.94, -47, -44, 80, Vector2(65, 103), Color(0.78, 0.86, 0.70))
		_add_plant_row(grass_textures, 0.98, -46, -43, 91, Vector2(12, 21), Color(0.75, 0.85, 0.69), 0.46, true)
		_add_plant_row(grass_textures, 1.08, 7, 2, 143, Vector2(14, 24), Color(0.78, 0.88, 0.72), 0.46, true)
		scenery.modulate = _grade(time_of_day)

	func _make_cave() -> void:
		var wall := ParallaxStrip.new([Art.background("underground", "mid1")], 0.26, -70)
		var ledge := ParallaxStrip.new([Art.background("underground", "mid0")], 0.55, -60)
		# Preserve the original walkway while replacing its flat cave silhouette with rock layers.
		var original_front := Art.background("underground", "front")
		var path_texture := AtlasTexture.new()
		path_texture.atlas = original_front
		path_texture.region = Rect2(0, original_front.get_height() - 44, original_front.get_width(), 44)
		path_texture.filter_clip = true
		var front := ParallaxStrip.new([path_texture], 1.0, -50)
		var layers := [wall, ledge, front]
		var lighting: Array[ShaderMaterial] = []
		for i in layers.size():
			var layer: ParallaxStrip = layers[i]
			var material := ShaderMaterial.new()
			material.shader = preload("res://shaders/cave_rock_light.gdshader")
			material.set_shader_parameter("ambient", [Vector3(0.32, 0.29, 0.27), Vector3(0.42, 0.37, 0.32), Vector3(0.51, 0.46, 0.42)][i])
			material.set_shader_parameter("light_strength", [0.55, 1.0, 0.40][i])
			for tile in layer.tiles:
				tile.material = material
			lighting.append(material)
			strips.append(layer)
			scenery.add_child(layer)
		var teeth: Array[Texture2D] = []
		var burnt_trees: Array[Texture2D] = []
		for i in range(1, 5):
			teeth.append(load("res://art/backgrounds/underworld-depth/teeth-%d.png" % i))
			burnt_trees.append(load("res://art/backgrounds/underworld-depth/burnt-tree-%d.png" % i))
		var dead_forest := ForegroundPlantLine.new(burnt_trees, 0.39, -65, -126, 202, Vector2(180, 260), 0.21, false)
		var lower_teeth := ForegroundPlantLine.new(teeth, 0.52, -57, -78, 162, Vector2(170, 245), 0.16, false)
		var upper_teeth := ForegroundPlantLine.new(teeth, 0.52, -57, -640, 182, Vector2(175, 270), 0.22, false)
		upper_teeth.hanging = true
		for row in [dead_forest, lower_teeth, upper_teeth]:
			var shade := ShaderMaterial.new()
			shade.shader = preload("res://shaders/cave_rock_light.gdshader")
			shade.set_shader_parameter("ambient", Vector3(0.39, 0.35, 0.32))
			shade.set_shader_parameter("light_strength", 0.30 if row == dead_forest else 0.55)
			shade.set_shader_parameter("outline_softening", 0.55 if row != dead_forest else 0.25)
			row.rock_material = shade
			lighting.append(shade)
			strips.append(row)
			scenery.add_child(row)
		var rocks: Array[Texture2D] = []
		for i in range(1, 7):
			rocks.append(load("res://art/backgrounds/underworld-rocks/outcrop-%d.png" % i))
		# Stagger the rocky shelves in depth, from the fire's own ledge to the path edge.
		var back_rocks := ForegroundPlantLine.new(rocks, 0.64, -54, -71, 156, Vector2(100, 145), 0.12, false)
		var middle_rocks := ForegroundPlantLine.new(rocks, 0.76, -52, -48, 126, Vector2(78, 116), 0.16, false)
		var front_rocks := ForegroundPlantLine.new(rocks, 0.90, -49, -32, 105, Vector2(55, 85), 0.15, false)
		var edge_rocks := ForegroundPlantLine.new(rocks, 0.97, -48, -41, 98, Vector2(25, 45), 0.18, false)
		var roof_rocks := ForegroundPlantLine.new(teeth, 0.76, -52, -640, 145, Vector2(170, 255), 0.19, false)
		roof_rocks.hanging = true
		for row in [back_rocks, middle_rocks, front_rocks, edge_rocks, roof_rocks]:
			var rock_light := ShaderMaterial.new()
			rock_light.shader = preload("res://shaders/cave_rock_light.gdshader")
			rock_light.set_shader_parameter("ambient", Vector3(0.55, 0.48, 0.42) if row != roof_rocks else Vector3(0.43, 0.38, 0.34))
			rock_light.set_shader_parameter("light_strength", 1.0 if row == back_rocks else 0.50)
			rock_light.set_shader_parameter("outline_softening", 0.80)
			row.rock_material = rock_light
			lighting.append(rock_light)
			strips.append(row)
			scenery.add_child(row)
		var fires := CaveFireLine.new(back_rocks.rate, lighting)
		strips.append(fires)
		scenery.add_child(fires)

	func _grade(phase: String) -> Color:
		return {
			"dawn": Color(0.83, 0.73, 0.68),
			"morning": Color(1.0, 0.91, 0.78),
			"midday": Color.WHITE,
			"twilight": Color(0.78, 0.64, 0.70),
			"evening": Color(0.40, 0.47, 0.66),
		}[phase]

	func _sky_color(phase: String) -> Color:
		return Color(0.86, 0.89, 0.88) if phase in ["dawn", "morning", "midday"] else Color.WHITE

	func transition_to(phase: String) -> void:
		if next_sky == null:
			return
		if sky_transition and sky_transition.is_valid():
			sky_transition.kill()
			_finish_sky_transition()
		next_sky.texture = Art.background(phase, "sky")
		next_sky.modulate = _sky_color(phase)
		next_sky.modulate.a = 0.0
		next_sky.show()
		sky_transition = create_tween().set_parallel()
		sky_transition.tween_property(next_sky, "modulate:a", 1.0, T.CROSSFADE_DURATION)
		sky_transition.tween_property(scenery, "modulate", _grade(phase), T.CROSSFADE_DURATION)
		sky_transition.chain().tween_callback(_finish_sky_transition)

	func _finish_sky_transition() -> void:
		sky.texture = next_sky.texture
		sky.modulate = next_sky.modulate
		sky.modulate.a = 1.0
		sky_size = sky.texture.get_size()
		next_sky.hide()

	func _add_plant_row(textures: Array[Texture2D], rate: float, depth: float, base_y: float, spacing: float, heights: Vector2, tint: Color, scatter := 0.36, clustered := false) -> void:
		var row := ForegroundPlantLine.new(textures, rate, depth, base_y, spacing, heights, scatter, clustered)
		row.modulate = tint
		plant_rows.append(row)
		strips.append(row)
		scenery.add_child(row)

	func update(cam: Vector2, view: Vector2) -> void:
		var w := view.x + 8
		sky.scale = Vector2(w / sky_size.x, sky_height / sky_size.y)
		sky.position = Vector2(cam.x - w / 2, 4 - sky_height)
		if next_sky != null and next_sky.visible:
			var size := next_sky.texture.get_size()
			next_sky.scale = Vector2(w / size.x, sky_height / size.y)
			next_sky.position = sky.position
		if back_fill != null:
			back_fill.position.x = cam.x
			back_fill.scale.x = w / 4.0
		for strip in strips:
			strip.update(cam.x, view.x)

	func animate_bushes(dt: float, idle_breeze: bool) -> void:
		for row in plant_rows:
			row.animate_breeze(dt, idle_breeze)


## A 1920-wide strip repeated sideways. `rate` 1 moves with the world, 0 stays fixed on screen.
class ParallaxStrip extends Node2D:
	var tiles: Array = []
	var textures: Array = []
	var rate := 1.0
	var tile_width := 1920.0
	var tile_height := 640.0
	var alternate_mirror := false

	func _init(sources: Array, scroll_rate: float, zz: float, mirror_tiles := false) -> void:
		textures = sources
		rate = scroll_rate
		alternate_mirror = mirror_tiles
		tile_width = textures[0].get_size().x - 1
		tile_height = textures[0].get_size().y
		z_index = T.z(zz)
		_ensure_tiles(3)

	func _ensure_tiles(count: int) -> void:
		while tiles.size() < count:
			var tile := Sprite2D.new()
			tile.texture = textures[tiles.size() % textures.size()]
			tile.centered = false
			if not tiles.is_empty():
				tile.material = tiles[0].material
			tiles.append(tile)
			add_child(tile)

	func update(cam_x: float, view_w: float) -> void:
		var left := cam_x * rate - view_w / 2.0
		var first := floori(left / tile_width)
		_ensure_tiles(maxi(3, ceili(view_w / tile_width) + 2))
		for i in tiles.size():
			var tile: Sprite2D = tiles[i]
			var index := first + i
			tile.texture = textures[posmod(index, textures.size())]
			tile.flip_h = alternate_mirror and posmod(index, 2) == 1
			tile.position = Vector2(index * tile_width + cam_x * (1.0 - rate), -tile_height)


## The same seven independently planted broadleaf trees continue indefinitely.
class ForestCanopy extends Node2D:
	var rows: Array[ForegroundPlantLine] = []

	func _init() -> void:
		var trees: Array[Texture2D] = []
		for i in range(1, 8):
			trees.append(load("res://art/backgrounds/midday-redraw/trees/tree-%d.png" % i))
		var far := ForegroundPlantLine.new(trees, 0.30, -70, -136, 230, Vector2(230, 290), 0.11, false)
		far.modulate = Color(0.72, 0.83, 0.76)
		far.soft_material = ShaderMaterial.new()
		far.soft_material.shader = preload("res://shaders/tree_soften.gdshader")
		far.soft_material.set_shader_parameter("softness", 2.0)
		rows.append(far)
		add_child(far)
		var near := ForegroundPlantLine.new(trees, 0.55, -60, -83, 290, Vector2(290, 350), 0.08, false)
		near.soft_material = ShaderMaterial.new()
		near.soft_material.shader = preload("res://shaders/tree_soften.gdshader")
		near.soft_material.set_shader_parameter("softness", 0.7)
		rows.append(near)
		add_child(near)
		modulate = Color(0.72, 0.79, 0.73)

	func update(cam_x: float, view_w: float) -> void:
		for row in rows:
			row.update(cam_x, view_w)


## Deterministic rows of independent foliage sprites with their own parallax.
class ForegroundPlantLine extends Node2D:
	const BUSH_NAMES := [
		"01-spotted", "02-curled-leaf", "03-flowering", "04-purple-prickles",
		"05-turquoise-spines", "06-lime-rosette", "07-paddle-leaves", "08-ochre-prickles",
		"09-rounded-leaves", "10-ringed", "11-triangles", "12-colour-rosette",
	]
	var textures: Array[Texture2D]
	var rate: float
	var ground_y: float
	var spacing: float
	var heights: Vector2
	var scatter: float
	var clustered: bool
	var plants := {}
	var breeze_time := 0.0
	var breeze_strength := 0.0
	var soft_material: ShaderMaterial
	var rock_material: ShaderMaterial
	var hanging := false

	func _init(sources: Array[Texture2D], scroll_rate: float, depth: float, base_y: float, plant_spacing: float, height_range: Vector2, horizontal_scatter: float, plant_clusters: bool) -> void:
		textures = sources
		rate = scroll_rate
		ground_y = base_y
		spacing = plant_spacing
		heights = height_range
		scatter = horizontal_scatter
		clustered = plant_clusters
		z_index = T.z(depth)

	func update(cam_x: float, view_w: float) -> void:
		position.x = cam_x * (1.0 - rate)
		var middle := cam_x * rate
		var first := floori((middle - view_w / 2 - 380) / spacing)
		var last := floori((middle + view_w / 2 + 380) / spacing)
		for cell in range(first, last + 1):
			if not plants.has(cell):
				_plant(cell)
		for cell in plants.keys():
			if cell < first or cell > last:
				plants[cell].queue_free()
				plants.erase(cell)

	func animate_breeze(dt: float, active: bool) -> void:
		breeze_time += dt
		# Gentle movement continues in the jungle after the title sequence.
		breeze_strength = move_toward(breeze_strength, 1.0 if active else 0.55, dt * 1.8)
		for cell in plants:
			var plant: Node2D = plants[cell]
			plant.rotation = sin(breeze_time * 2.3 + cell * 0.8) * (0.055 if active else 0.025) * breeze_strength

	func _plant(cell: int) -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 4198057 + cell * 7919 + z_index * 137
		var group := Node2D.new()
		group.position = Vector2(cell * spacing + rng.randf_range(-spacing * scatter, spacing * scatter), ground_y)
		group.z_index = posmod(cell, 2)
		var count := rng.randi_range(1, 3) if clustered else 1
		var offset := -float(count - 1) * 11.0
		for i in count:
			var sprite := Sprite2D.new()
			sprite.texture = textures[rng.randi_range(0, textures.size() - 1)]
			if soft_material != null:
				sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
				sprite.material = soft_material
				var shade := rng.randf_range(0.84, 1.0)
				sprite.modulate = Color(shade, lerpf(shade, 1.0, 0.55), shade)
			if rock_material != null:
				sprite.material = rock_material
			sprite.offset.y = sprite.texture.get_height() / 2.0 if hanging else -sprite.texture.get_height() / 2.0
			sprite.flip_v = hanging
			sprite.flip_h = rng.randf() < 0.5
			var height := rng.randf_range(heights.x, heights.y)
			var factor := height / sprite.texture.get_height()
			sprite.scale = Vector2.ONE * factor
			sprite.position.x = offset
			offset += rng.randf_range(13.0, 25.0)
			group.add_child(sprite)
		add_child(group)
		plants[cell] = group


## Widely spaced clusters of continuous flames, rooted behind the larger crags.
class CaveFireLine extends Node2D:
	const FLAME_NAMES := ["small-fire-1", "small-fire-2", "small-fire-3", "small-fire-4"]
	const SPACING := 1530.0
	const MAX_LIGHTS := 8
	var flames: Array[Texture2D] = []
	var lighting: Array[ShaderMaterial]
	var fires := {}
	var rate: float
	var age := 0.0
	var camera_x := 0.0
	var view_width := 1386.0

	func _init(scroll_rate: float, materials: Array[ShaderMaterial]) -> void:
		rate = scroll_rate
		z_index = T.z(-55)
		lighting = materials
		for name in FLAME_NAMES:
			flames.append(load("res://art/backgrounds/underworld-vents/%s.png" % name))

	func update(cam_x: float, view_w: float) -> void:
		position.x = cam_x * (1.0 - rate)
		camera_x = cam_x
		view_width = view_w
		var middle := cam_x * rate
		var first := floori((middle - view_w / 2.0 - SPACING) / SPACING)
		var last := floori((middle + view_w / 2.0 + SPACING) / SPACING)
		for cell in range(first, last + 1):
			if not fires.has(cell):
				_add_cluster(cell)
		for cell in fires.keys():
			if cell < first or cell > last:
				fires[cell].queue_free()
				fires.erase(cell)

	func _process(dt: float) -> void:
		if not is_visible_in_tree():
			return
		age += dt
		var sources := PackedVector4Array()
		for cell in fires:
			for node in fires[cell].get_children():
				var flame: Sprite2D = node
				var base_scale: Vector2 = flame.get_meta("base_scale")
				var phase: float = flame.get_meta("phase")
				var heat := 0.92 + 0.08 * sin(age * 4.0 + phase)
				flame.texture = flames[posmod(int(age * 9.0 + phase * 2.0), flames.size())]
				flame.modulate.a = 0.96 + 0.04 * sin(age * 5.0 + phase)
				if absf(flame.global_position.x - camera_x) < view_width / 2.0 + 220.0 and sources.size() < MAX_LIGHTS:
					var at := flame.global_position - Vector2(0.0, flame.texture.get_height() * base_scale.y * 0.23)
					sources.append(Vector4(at.x, at.y, heat * 0.58, 112.0))
		sources.resize(MAX_LIGHTS)
		for material in lighting:
			material.set_shader_parameter("fire_sources", sources)

	func _add_cluster(cell: int) -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 845113 + cell * 9931
		var group := Node2D.new()
		group.position = Vector2(cell * SPACING + rng.randf_range(-SPACING * 0.29, SPACING * 0.29), -163.0)
		var count := rng.randi_range(1, 3)
		var offset := -float(count - 1) * 58.0
		for i in count:
			var kind := rng.randi_range(0, flames.size() - 1)
			var flame := Sprite2D.new()
			flame.texture = flames[kind]
			flame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			flame.position.x = offset
			offset += rng.randf_range(70.0, 135.0)
			flame.offset.y = -flame.texture.get_height() / 2.0
			var flame_height := rng.randf_range(78.0, 112.0)
			var flame_scale := Vector2.ONE * flame_height / flame.texture.get_height()
			flame.scale = flame_scale
			var phase := rng.randf_range(0.0, TAU)
			flame.set_meta("base_scale", flame_scale)
			flame.set_meta("phase", phase)
			group.add_child(flame)
		add_child(group)
		fires[cell] = group


## Inhabited huts and carved monuments peeking out from behind the bushes.
## Alien buildings are much rarer and use the same persistent scenery positions.
class SceneryStructureLine extends Node2D:
	const SPACING := 1600.0
	const RATE := 0.76
	const GROUND_Y := -86.0
	const NAMES := ["adobe-house", "thatch-hut", "axel-deity", "painted-stela", "alien-dome", "alien-pod"]
	var textures: Array[Texture2D] = []
	var structures := {}

	func _init() -> void:
		z_index = T.z(-55)
		for name in NAMES:
			textures.append(load("res://art/backgrounds/midday-redraw/structures/%s.png" % name))

	func update(cam_x: float, view_w: float) -> void:
		position.x = cam_x * (1.0 - RATE)
		var middle := cam_x * RATE
		var first := floori((middle - view_w / 2 - 900) / SPACING)
		var last := floori((middle + view_w / 2 + 900) / SPACING)
		for cell in range(first, last + 1):
			if not structures.has(cell):
				_add_structure(cell)
		for cell in structures.keys():
			if cell < first or cell > last:
				structures[cell].queue_free()
				structures.erase(cell)

	func _add_structure(cell: int) -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 7331 + cell * 104729
		var kind := rng.randi_range(0, 3)
		if cell == 0:
			kind = 0
		elif posmod(cell, 10) == 6:
			kind = rng.randi_range(4, 5)
		var sprite := Sprite2D.new()
		sprite.texture = textures[kind]
		sprite.centered = false
		var height := rng.randf_range(250.0, 300.0)
		var factor := height / sprite.texture.get_height()
		var width := sprite.texture.get_width() * factor
		var x := cell * SPACING + 680.0
		if cell != 0:
			x += rng.randf_range(-220.0, 220.0)
		sprite.scale = Vector2.ONE * factor
		sprite.position = Vector2(x - width / 2, GROUND_Y - height)
		add_child(sprite)
		structures[cell] = sprite


## Clouds scattered through the upper sky; they drift at half speed and lag when you climb.
class CloudLayer extends Node2D:
	var clouds: Array = []
	var next_x := NAN

	func _init() -> void:
		z_index = T.z(-95)

	func update(cam: Vector2, view: Vector2) -> void:
		var px := cam.x * 0.55
		var py := cam.y * 0.25
		position = T.v(px, py)
		var left := cam.x - view.x / 2 - px
		var right := cam.x + view.x / 2 - px
		var xx := left if is_nan(next_x) else next_x
		var guard := 0
		while xx < right + 300 and guard < 20:
			guard += 1
			_spawn(xx)
			xx += randf_range(320, 760)
		next_x = xx
		var kept := []
		for c in clouds:
			if c.position.x < left - 500:
				c.queue_free()
			else:
				kept.append(c)
		clouds = kept

	func _spawn(xx: float) -> void:
		var c := Sprite2D.new()
		c.texture = Art.tex("cloud%02d" % randi_range(1, 8))
		var depth := randf()
		var s := 0.45 + 0.55 * depth
		c.scale = Vector2(s * (1.0 if randf() < 0.5 else -1.0), s)
		c.modulate.a = minf(0.85, 0.4 + 0.4 * depth + randf_range(-0.05, 0.08))
		c.position = T.v(xx, randf_range(560, T.WORLD_HEIGHT - 60))
		add_child(c)
		clouds.append(c)
