class_name SpaceLayer
extends Node2D

## Cartoon space for the bonus stage: an indigo-violet sky, soft nebula clouds, two drifting star layers, Venus, two planets,
## a small Earth and the odd comet. It sits in front of the sky and clouds but behind
## everything that plays, follows the camera, and fades in on the way up and out on the way down.

const FADE_IN := 2.0
const FADE_OUT := 1.8
const RUSH := 1500.0

var alpha := 0.0
var leaving := false
## How far there still is to travel, in screen px. Everything sits at its resting place minus
## rush x its depth rate: on the way up rush eases from RUSH to 0 (scenery slides down into place),
## and on the way home it grows again (scenery streams up the screen as Axol falls).
var rush := 1500.0
var _rush_speed := 0.0
var _time := 0.0
var _comet_in := 2.5
var _black: Sprite2D
var _far: Array = []
var _near: Array = []
var _milky: Sprite2D
var _venus: Sprite2D
var _ringed: Sprite2D
var _small: Sprite2D
var _earth: Sprite2D
var _comets: Array = []


func _init() -> void:
	z_index = T.z(-93)
	modulate.a = 0
	_black = Sprite2D.new()
	_black.texture = Art.tex("spaceSky")  # indigo at the top fading to violet
	add_child(_black)
	_milky = _sprite("spaceMilkyWay")
	for i in 6:
		_far.append(_sprite("spaceStarsFar"))
	_venus = _sprite("spaceVenus")
	_small = _sprite("spacePlanetSmall")
	_ringed = _sprite("spacePlanetRinged")
	_ringed.scale = Vector2(0.8, 0.8)
	for i in 6:
		_near.append(_sprite("spaceStarsNear"))
	_earth = _sprite("spaceEarth")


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
	_black.scale = Vector2((w + 80) / 8.0, (h + 80) / 640.0)
	# Local coordinates here are y-down, origin at the screen centre.
	_tile(_far, cam.x * 0.03, -rush * 0.35, view)
	_tile(_near, cam.x * 0.09, -rush * 1.0, view)
	_milky.position = Vector2(60, -40 - rush * 0.2)
	_venus.position = Vector2(view.x * 0.10, -view.y * 0.30 - rush * 0.25)
	_venus.scale = Vector2.ONE * (0.9 + 0.12 * sin(_time * 3.1))
	_ringed.position = Vector2(view.x * 0.31, -view.y * 0.13 - rush * 0.32)
	_ringed.rotation = sin(_time * 0.2) * 0.04
	_small.position = Vector2(-view.x * 0.31, -view.y * 0.26 - rush * 0.28)
	# Home: a little cartoon Earth low on the left that rises into view, and sinks away again.
	_earth.position = Vector2(-view.x * 0.37, view.y * 0.30 + rush * 0.3)
	_update_comets(dt, view)


func _tile(tiles: Array, ox: float, oy: float, view: Vector2) -> void:
	var size := 1024.0
	var sx := -fposmod(ox, size) - view.x / 2
	var sy := fposmod(oy, size) - size - view.y / 2
	for i in tiles.size():
		var t: Sprite2D = tiles[i]
		t.centered = false
		t.position = Vector2(sx + (i % 3) * size, sy + int(i / 3) * size)


func _update_comets(dt: float, view: Vector2) -> void:
	_comet_in -= dt
	if _comet_in <= 0 and not leaving:
		_comet_in = randf_range(3.5, 6.5)
		var c := _sprite("spaceComet")
		var ang := randf_range(0.12, 0.42)  # heading down and to the left
		c.rotation = PI - ang  # head first, tail streaming up behind
		c.position = Vector2(randf_range(-0.1, 0.5) * view.x, -view.y / 2 - 40)
		c.set_meta("vel", Vector2(-cos(ang), sin(ang)) * randf_range(520, 760))
		c.scale = Vector2.ONE * randf_range(0.6, 1.0)
		_comets.append(c)
	for c in _comets.duplicate():
		c.position += c.get_meta("vel") * dt
		if c.position.x < -view.x / 2 - 400 or c.position.y > view.y / 2 + 200:
			_comets.erase(c)
			c.queue_free()
