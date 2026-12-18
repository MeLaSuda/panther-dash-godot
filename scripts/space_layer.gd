class_name SpaceLayer
extends Node2D

## Space for the bonus stage: a dark blue sky full of stars with a faint coloured haze, the odd shooting
## star, and Maya constellations (jaguar, quetzal, turtle, feathered serpent) that quietly draw themselves,
## hold for a moment and fade, one after another. Everything stays dim so Axol and the aliens always read
## first. It sits in front of the sky and clouds but behind everything that plays, follows the camera, and
## fades in on the way up and out on the way down.

const FADE_IN := 2.0
const FADE_OUT := 1.8
const RUSH := 1500.0
## Constellation timing (seconds) and look.
const DRAW_TIME := 3.2
const HOLD_TIME := 1.8
const FADE_TIME := 1.2
const GAP_TIME := 0.5
const LINE_ALPHA := 0.42
const GLOW_ALPHA := 0.13
const STAR_ALPHA := 0.85
## Where the figures appear, as fractions of the screen from the centre (x right, y up).
const SLOTS := [Vector2(0.17, 0.10), Vector2(-0.10, 0.16), Vector2(0.22, -0.06), Vector2(0.02, 0.12)]

var alpha := 0.0
var leaving := false
## How far there still is to travel, in screen px. Everything sits at its resting place minus
## rush x its depth rate: on the way up rush eases from RUSH to 0 (scenery slides down into place),
## and on the way home it grows again (scenery streams up the screen as Axol falls).
var rush := RUSH
var _rush_speed := 0.0
var _time := 0.0
var _comet_in := 3.0
var _sky: Sprite2D
var _far: Array = []
var _near: Array = []
var _haze: Sprite2D
var _comets: Array = []
# The constellation being drawn.
var _figure: Node2D
var _strokes: Array = []  # each: {line, glow, points, lengths, start}
var _stars: Array = []
var _total := 0.0
var _clock := -0.8
var _index := 0
var _slot := 0


func _init() -> void:
	z_index = T.z(-93)
	modulate.a = 0
	_sky = _sprite("spaceSky")
	for i in 6:
		_far.append(_sprite("spaceStarsFar"))
	_haze = _sprite("spaceMilkyWay")
	_figure = Node2D.new()
	add_child(_figure)
	for i in 6:
		_near.append(_sprite("spaceStarsNear"))
	_index = randi() % ConstellationData.all.size()
	_build_figure()


func _sprite(name: String) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = Art.tex(name)
	add_child(s)
	return s


func leave() -> void:
	leaving = true


## True once it has faded away after leave().
func is_gone() -> bool:
	return leaving and alpha <= 0


## `cam` is the camera centre (y up). Everything inside is placed in screen space around it.
func update(dt: float, cam: Vector2, view: Vector2) -> void:
	_time += dt
	if leaving:
		alpha = maxf(0, alpha - dt / FADE_OUT)
		_rush_speed = minf(_rush_speed + 2600 * dt, 2400)
		rush += _rush_speed * dt
	else:
		alpha = minf(1, alpha + dt / FADE_IN)
		rush *= exp(-dt * 1.7)
	modulate.a = alpha * alpha * (3 - 2 * alpha)
	position = T.v(cam.x, cam.y)
	var w := view.x + 8
	var h := view.y + 8
	_sky.scale = Vector2((w + 80) / 8.0, (h + 80) / 640.0)
	# Local coordinates here are y-down, origin at the screen centre.
	_tile(_far, cam.x * 0.03, -rush * 0.35, view)
	_tile(_near, cam.x * 0.09, -rush * 1.0, view)
	_haze.position = Vector2(60, -30 - rush * 0.2)
	_update_figure(dt, view)
	_update_comets(dt, view)


func _tile(tiles: Array, ox: float, oy: float, view: Vector2) -> void:
	var size := 1024.0
	var sx := -fposmod(ox, size) - view.x / 2
	var sy := fposmod(oy, size) - size - view.y / 2
	for i in tiles.size():
		var t: Sprite2D = tiles[i]
		t.centered = false
		t.position = Vector2(sx + (i % 3) * size, sy + int(i / 3) * size)


# MARK: Constellations

func _build_figure() -> void:
	for c in _figure.get_children():
		c.queue_free()
	_strokes.clear()
	_stars.clear()
	_total = 0.0
	var data: Dictionary = ConstellationData.all[_index]
	for pts in data.strokes:
		var points := PackedVector2Array()
		for p in pts:
			points.append(Vector2(p.x, -p.y))
		var lengths := [0.0]
		for i in range(1, points.size()):
			lengths.append(lengths[i - 1] + points[i].distance_to(points[i - 1]))
		var glow := Line2D.new()
		glow.width = 7
		glow.default_color = Color(0.55, 0.72, 1.0, GLOW_ALPHA)
		glow.joint_mode = Line2D.LINE_JOINT_ROUND
		glow.begin_cap_mode = Line2D.LINE_CAP_ROUND
		glow.end_cap_mode = Line2D.LINE_CAP_ROUND
		var line := Line2D.new()
		line.width = 1.8
		line.default_color = Color(0.82, 0.9, 1.0, LINE_ALPHA)
		line.joint_mode = Line2D.LINE_JOINT_ROUND
		line.antialiased = true
		_figure.add_child(glow)
		_figure.add_child(line)
		_strokes.append({"line": line, "glow": glow, "points": points, "lengths": lengths, "start": _total})
		_total += lengths[lengths.size() - 1]
	for st in data.stars:
		var s := Sprite2D.new()
		s.texture = Art.tex("spaceConstStar")
		s.position = Vector2(st[0], -st[1])
		s.scale = Vector2.ONE * 0.55 * st[2]
		s.modulate.a = 0
		_figure.add_child(s)
		_stars.append(s)
	_figure.modulate.a = 1


func _update_figure(dt: float, view: Vector2) -> void:
	_clock += dt
	var slot: Vector2 = SLOTS[_slot % SLOTS.size()]
	_figure.position = Vector2(slot.x * view.x, -slot.y * view.y - rush * 0.5)
	if _clock < 0:
		_figure.modulate.a = 0
		return
	# Stars first (twinkling in one by one), then the lines draw themselves.
	for i in _stars.size():
		var s: Sprite2D = _stars[i]
		var k := clampf((_clock - i * 0.09) / 0.4, 0, 1)
		s.modulate.a = STAR_ALPHA * k * (0.85 + 0.15 * sin(_time * 3.0 + i))
	var drawn := _total * clampf((_clock - 0.5) / DRAW_TIME, 0, 1)
	for st in _strokes:
		_reveal(st, drawn - st.start)
	var t := _clock - 0.5 - DRAW_TIME - HOLD_TIME
	_figure.modulate.a = 1.0 - clampf(t / FADE_TIME, 0, 1)
	if t > FADE_TIME + GAP_TIME:
		_index = (_index + 1) % ConstellationData.all.size()
		_slot += 1
		_clock = 0.0
		_build_figure()


## Show the first `d` px of a stroke.
func _reveal(st: Dictionary, d: float) -> void:
	var line: Line2D = st.line
	var glow: Line2D = st.glow
	var points: PackedVector2Array = st.points
	var lengths: Array = st.lengths
	var full: float = lengths[lengths.size() - 1]
	if d <= 0:
		if line.get_point_count() > 0:
			line.clear_points()
			glow.clear_points()
		return
	if d >= full:
		if line.get_point_count() != points.size():
			line.points = points
			glow.points = points
		return
	var shown := PackedVector2Array()
	for i in points.size():
		if lengths[i] <= d:
			shown.append(points[i])
		else:
			var seg: float = lengths[i] - lengths[i - 1]
			var f: float = (d - lengths[i - 1]) / seg if seg > 0 else 0.0
			shown.append(points[i - 1].lerp(points[i], f))
			break
	line.points = shown
	glow.points = shown


# MARK: Shooting stars

func _update_comets(dt: float, view: Vector2) -> void:
	_comet_in -= dt
	if _comet_in <= 0 and not leaving:
		_comet_in = randf_range(4.0, 7.5)
		var c := _sprite("spaceComet")
		var ang := randf_range(0.12, 0.42)  # heading down and to the left
		c.rotation = PI - ang  # head first, tail streaming up behind
		c.position = Vector2(randf_range(-0.1, 0.5) * view.x, -view.y / 2 - 40)
		c.set_meta("vel", Vector2(-cos(ang), sin(ang)) * randf_range(620, 860))
		c.scale = Vector2.ONE * randf_range(0.35, 0.55)
		c.modulate.a = 0.7
		_comets.append(c)
	for c in _comets.duplicate():
		c.position += c.get_meta("vel") * dt
		if c.position.x < -view.x / 2 - 400 or c.position.y > view.y / 2 + 200:
			_comets.erase(c)
			c.queue_free()
