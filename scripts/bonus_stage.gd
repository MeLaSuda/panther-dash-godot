class_name BonusStage
extends RefCounted

## A Galaga-style "challenging stage" played between days: waves of aliens swoop in on looping flight
## paths, a few peel off and dive past Axol, and nothing shoots back. Hit them for points; hit all of
## them for a PERFECT bonus.
##
## Paths are authored in screen space (origin at the camera centre, y up, the view is 1386 x 640), so the
## formations always fly across the screen while the world scrolls underneath.

const WAVES := 5
const PER_WAVE := 8
const TOTAL := WAVES * PER_WAVE
const SPEED := 560.0  # along the path, screen pixels a second
const SPACING := 0.17  # seconds between aliens in a stream
const WAVE_GAP := 3.6  # seconds between wave starts
const DIVE_SPEED := 720.0
const TELL := 0.5  # a diver shudders this long before it commits
## Formations stay over on the right, well away from Axol: path x is squeezed into this band.
const FORMATION_X := 230.0
const FORMATION_SCALE := 0.62
const SCALE := 0.34
const RADIUS := 34.0
const POINTS := 50
const PERFECT_BONUS := 1500

var world: Node2D
var clock := -1.6  # a short pause before the first wave
var hits := 0
var finished := false
## A diver reached Axol: the stage is over and he falls back to Earth.
var crashed := false
var crash_at := Vector2.ZERO
## Sounds for the game to play this frame ("tell").
var events: Array = []
var aliens: Array = []  # each: {node, path, delay, mirror, dive_at, diving, dive_dir, pos, live, gone}
var _paths: Array = []


func _init(w: Node2D) -> void:
	world = w
	_paths = [_path_top_loop(), _path_snake(), _path_dive_figure8(), _path_big_circle(), _path_top_loop()]
	for wave in WAVES:
		var path: Dictionary = _paths[wave]
		var paired := wave == 1 or wave == 4  # two mirrored streams of 4
		for i in PER_WAVE:
			var a := {}
			a.path = path
			a.mirror = paired and i % 2 == 1
			a.delay = wave * WAVE_GAP + (int(i / 2) if paired else i) * SPACING
			# Now and then one or two of a wave break off, shudder, and dive straight at Axol.
			var divers := [3] if wave % 2 == 0 else [2, 6]
			a.dive_at = randf_range(0.35, 0.6) if i in divers else INF
			a.diving = false
			a.tell = 0.0
			a.dive_dir = Vector2.ZERO
			a.pos = Vector2(INF, INF)
			a.live = true
			a.gone = false
			a.node = null
			aliens.append(a)


## Advance the stage. `cam` is the camera centre (y up); `player` is Axol's position (y up).
func update(dt: float, cam: Vector2, player: Vector2) -> void:
	clock += dt
	var all_done := true
	for a in aliens:
		if a.gone:
			continue
		all_done = false
		var t: float = clock - a.delay
		if t < 0:
			continue
		if a.node == null:
			a.node = _make_node()
		var screen: Vector2
		var path: Dictionary = a.path
		var s := t * SPEED
		var node0: Node2D = a.node
		if a.diving and a.tell > 0:
			# The tell: hold still, shudder and flush red, then lock onto where Axol is and go.
			a.tell -= dt
			screen = a.pos
			var spr0: Sprite2D = node0.get_child(0)
			spr0.position = Vector2(sin(clock * 70) * 4, 0)
			spr0.modulate = Color(1, 0.55, 0.5)
			node0.scale = Vector2.ONE * (1.0 + 0.15 * sin(clock * 30))
			if a.tell <= 0:
				spr0.position = Vector2.ZERO
				node0.scale = Vector2.ONE
				a.dive_dir = (player - cam - a.pos).normalized()
		elif a.diving:
			screen = a.pos + a.dive_dir * DIVE_SPEED * dt
		else:
			if a.pos.x != INF and s / path.length >= a.dive_at:
				a.diving = true
				a.tell = TELL
				events.append("tell")
				continue
			screen = _point_at(path, s)
			screen.x = FORMATION_X + screen.x * FORMATION_SCALE
			if a.mirror:
				screen.y = -screen.y
			# Keep the formations in the open sky, clear of the treetops.
			screen.y = screen.y * 0.72 + 50
			if s >= path.length:
				_retire(a)
				continue
		var prev: Vector2 = a.pos
		a.pos = screen
		var node: Node2D = a.node
		node.position = T.v(cam.x + screen.x, cam.y + screen.y)
		if prev.x != INF:
			var v := (screen - prev) / maxf(dt, 0.001)
			var spr: Sprite2D = node.get_child(0)
			spr.flip_h = v.x > 40  # the alien art faces left; turn to face the way it flies
			node.rotation = clampf(-v.y / 1600.0, -0.45, 0.45) * (-1.0 if spr.flip_h else 1.0)
		# A diver that reaches Axol knocks him out of the stage.
		if a.diving and a.tell <= 0 and a.live and (cam + screen).distance_to(player) < RADIUS * 0.8 + T.PLAYER_RADIUS:
			crashed = true
			crash_at = cam + screen
			a.live = false
			_retire(a)
			continue
		# Divers that leave the screen are done.
		if a.diving and (absf(screen.x) > 820 or absf(screen.y) > 460):
			_retire(a)
	if all_done and clock > 0:
		finished = true


## World-space hit test for a shot. Returns the alien's world position if one was hit, else NAN vector.
func hit(p: Vector2, r: float, cam: Vector2) -> Vector2:
	for a in aliens:
		if not a.live or a.node == null or a.gone:
			continue
		var w: Vector2 = cam + a.pos
		if w.distance_to(p) < RADIUS + r:
			a.live = false
			hits += 1
			_retire(a)
			return w
	return Vector2(NAN, NAN)


func clear() -> void:
	for a in aliens:
		_retire(a)


func _retire(a: Dictionary) -> void:
	a.gone = true
	if a.node != null and is_instance_valid(a.node):
		a.node.queue_free()
	a.node = null


func _make_node() -> Node2D:
	var n := Node2D.new()
	var spr := Flipbook.new()
	spr.play(Entity.jet_frames(), 0.11)
	spr.randomize_phase()
	spr.scale = Vector2(SCALE, SCALE)
	n.add_child(spr)
	n.z_index = T.z(9)
	world.add_child(n)
	return n


# MARK: Paths

## A path is a smooth curve through control points: { points: PackedVector2Array, cumulative: [], length }.
func _build(ctrl: Array) -> Dictionary:
	var pts := PackedVector2Array()
	for i in ctrl.size() - 1:
		var p0: Vector2 = ctrl[maxi(i - 1, 0)]
		var p1: Vector2 = ctrl[i]
		var p2: Vector2 = ctrl[i + 1]
		var p3: Vector2 = ctrl[mini(i + 2, ctrl.size() - 1)]
		for k in 12:
			var t := k / 12.0
			var t2 := t * t
			var t3 := t2 * t
			pts.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3))
	pts.append(ctrl[ctrl.size() - 1])
	var cum := [0.0]
	for i in range(1, pts.size()):
		cum.append(cum[i - 1] + pts[i].distance_to(pts[i - 1]))
	return {"points": pts, "cumulative": cum, "length": cum[cum.size() - 1]}


func _point_at(path: Dictionary, s: float) -> Vector2:
	var cum: Array = path.cumulative
	var pts: PackedVector2Array = path.points
	if s <= 0:
		return pts[0]
	var lo := 0
	var hi := cum.size() - 1
	while hi - lo > 1:
		var mid := (lo + hi) / 2
		if cum[mid] < s:
			lo = mid
		else:
			hi = mid
	var seg: float = cum[hi] - cum[lo]
	var f: float = 0.0 if seg <= 0 else (s - float(cum[lo])) / seg
	return pts[lo].lerp(pts[hi], f)


static func _arc(c: Vector2, r: float, from_deg: float, to_deg: float, step := 30.0) -> Array:
	var out := []
	var n := int(ceil(absf(to_deg - from_deg) / step))
	for i in n + 1:
		var a := deg_to_rad(lerpf(from_deg, to_deg, float(i) / n))
		out.append(c + Vector2(cos(a), sin(a)) * r)
	return out


## Swoop in from the top right, down through the middle, a full loop, and away up and to the right.
func _path_top_loop() -> Dictionary:
	var c := [Vector2(560, 420), Vector2(380, 200)]
	c.append_array(_arc(Vector2(60, -20), 160, 110, 110 + 360 + 40))
	c.append_array([Vector2(360, 260), Vector2(760, 420)])
	return _build(c)


## Snake in from the right toward Axol, then curl back up and out to the right.
func _path_snake() -> Dictionary:
	var c := []
	for i in 7:
		c.append(Vector2(780 - i * 150, 150 * sin(i * 1.1) - 40))
	c.append_array(_arc(Vector2(-140, 60), 150, 200, 200 - 220))
	c.append_array([Vector2(300, 260), Vector2(780, 380)])
	return _build(c)


## Drop in from above, dive low, a figure of eight, and out to the right.
func _path_dive_figure8() -> Dictionary:
	var c := [Vector2(200, 420), Vector2(140, 150), Vector2(40, -160)]
	c.append_array(_arc(Vector2(140, -120), 110, 180, 180 + 300))
	c.append_array(_arc(Vector2(140, 100), 110, 270 - 30, 270 - 330))
	c.append_array([Vector2(420, 120), Vector2(800, 60)])
	return _build(c)


## Sweep in low from the right, ring the middle of the screen, and leave high.
func _path_big_circle() -> Dictionary:
	var c := [Vector2(780, -260), Vector2(420, -230)]
	c.append_array(_arc(Vector2(120, 0), 230, 270, 270 - 380))
	c.append_array([Vector2(420, 280), Vector2(780, 400)])
	return _build(c)
