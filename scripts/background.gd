class_name Background
extends RefCounted
## The backdrop (Background.swift). Above: sky + five parallax strips cross-fading through the day, clouds,
## the sun and moon, and the eclipse. Below the floor: a band of earth, then the Xibalba cave.

const TIMES := ["dawn", "morning", "midday", "twilight", "evening"]
const DISPLAY := {"dawn": "Dawn", "morning": "Morning", "midday": "Midday", "twilight": "Twilight", "evening": "Night"}

var world: Node2D
var current: BackgroundSet
var outgoing: BackgroundSet
var clouds: CloudLayer
var underworld: BackgroundSet
var earth: ParallaxStrip
var time_index := 0
var clock := 0.0
var clock_running := false
var sun: Sprite2D
var moon: Sprite2D
var eclipse_disc: Node2D
var corona: Sprite2D
var eclipse_shade: Sprite2D
var stars: Node2D

## How much of the sun the moon covers, 0...1.
var eclipse := 0.0
## 0 clear ... 1 full storm: the sun and moon fade behind the clouds.
var storminess := 0.0

var time_of_day: String:
	get: return TIMES[time_index]

## 0 at the start of dawn, 1 at the end of the night.
var day_progress: float:
	get: return (float(time_index) + clock / T.TIME_OF_DAY_DURATION) / 5.0


func _init(w: Node2D) -> void:
	world = w
	current = BackgroundSet.new("dawn", T.WORLD_HEIGHT + 8)
	world.add_child(current)
	clouds = CloudLayer.new()
	world.add_child(clouds)
	underworld = BackgroundSet.new("underground", -T.UNDERWORLD_BASE + 8)
	underworld.position.y = -T.UNDERWORLD_BASE
	world.add_child(underworld)

	sun = Sprite2D.new()
	sun.texture = Art.tex("sun")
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
	earth = ParallaxStrip.new(earth_tex, 1.0, -45)
	earth.position.y = earth_tex.get_size().y
	world.add_child(earth)


func start_clock() -> void:
	clock_running = true


func stop_clock() -> void:
	clock_running = false


## Returns the new time of day's name when it changes this frame, else "".
func update(cam: Vector2, view: Vector2, dt: float) -> String:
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
		if outgoing:
			if not is_instance_valid(outgoing):
				outgoing = null
			else:
				outgoing.update(cam, view)
		clouds.update(cam, view)
		_update_sun_and_moon(cam, view)
		_update_eclipse(cam, view)
	current.visible = view_top > -10
	clouds.visible = view_top > -10
	if view_bottom < 0:
		underworld.update(cam, view)
		earth.update(cam.x, view.x)
	underworld.visible = view_bottom < 0
	earth.visible = view_bottom < 0
	return changed


func _update_sun_and_moon(cam: Vector2, view: Vector2) -> void:
	var spot := Vector2(cam.x + 0.27 * view.x, cam.y + 0.17 * view.y)
	_place(sun, day_progress / 0.8, 0.75, spot, view.y)
	_place(moon, (day_progress - 0.76) / 0.24, 0.85, spot, view.y)


func _place(body: Sprite2D, arc: float, strength: float, spot: Vector2, h: float) -> void:
	if arc < 0 or arc > 1:
		body.modulate.a = 0
		return
	var up := minf(1, minf(arc / 0.15, (1 - arc) / 0.15))
	var eased := up * up * (3 - 2 * up)
	body.position = T.v(spot.x, spot.y - (1 - eased) * 0.6 * h)
	body.modulate.a = minf(1, eased * 1.5) * strength * (1 - storminess)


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
	if outgoing and is_instance_valid(outgoing):
		outgoing.queue_free()
	var old := current
	old.z_index = 0
	var tw := old.create_tween()
	tw.tween_interval(T.CROSSFADE_DURATION)
	tw.tween_callback(old.queue_free)
	outgoing = old
	var incoming := BackgroundSet.new(name_of_time, T.WORLD_HEIGHT + 8)
	incoming.z_index = 5
	incoming.modulate.a = 0
	world.add_child(incoming)
	incoming.create_tween().tween_property(incoming, "modulate:a", 1.0, T.CROSSFADE_DURATION)
	current = incoming


## One time of day: a sky (or cave darkness) and five horizontally tiled strips.
class BackgroundSet extends Node2D:
	var sky: Sprite2D
	var strips: Array = []
	var sky_height := 0.0
	var sky_size := Vector2.ONE

	func _init(time_of_day: String, height: float) -> void:
		sky_height = height
		z_as_relative = true
		sky = Sprite2D.new()
		sky.centered = false
		if time_of_day == "underground":
			sky.texture = Art.white
			sky.modulate = Color(0.13, 0.08, 0.06)
		else:
			sky.texture = Art.background(time_of_day, "sky")
		sky_size = sky.texture.get_size()
		sky.z_index = T.z(-100)
		add_child(sky)
		var layers := [["back", 0.08, -90], ["mid2", 0.2, -80], ["mid1", 0.35, -70], ["mid0", 0.55, -60], ["front", 1.0, -50]]
		for l in layers:
			var strip := ParallaxStrip.new(Art.background(time_of_day, l[0]), l[1], l[2])
			strips.append(strip)
			add_child(strip)

	func update(cam: Vector2, view: Vector2) -> void:
		var w := view.x + 8
		sky.scale = Vector2(w / sky_size.x, sky_height / sky_size.y)
		sky.position = Vector2(cam.x - w / 2, 4 - sky_height)
		for s in strips:
			s.update(cam.x, view.x)


## A 1920-wide strip repeated sideways. `rate` 1 moves with the world, 0 stays fixed on screen.
class ParallaxStrip extends Node2D:
	var tiles: Array = []
	var rate := 1.0
	var tile_width := 1920.0
	var tile_height := 640.0

	func _init(texture: Texture2D, scroll_rate: float, zz: float) -> void:
		rate = scroll_rate
		tile_width = texture.get_size().x - 1
		tile_height = texture.get_size().y
		z_index = T.z(zz)
		for i in 3:
			var t := Sprite2D.new()
			t.texture = texture
			t.centered = false
			tiles.append(t)
			add_child(t)

	func update(cam_x: float, view_w: float) -> void:
		var shift := fposmod(cam_x * rate, tile_width)
		var start := cam_x - view_w / 2 - shift
		for i in tiles.size():
			tiles[i].position = Vector2(start + i * tile_width, -tile_height)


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
