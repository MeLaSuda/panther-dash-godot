class_name Entity
extends WNode
## Anything placed in the level: hazards, pickups, hoops and ballgame rings (Entity.swift).

enum Kind { MINE, BIRD, MAIZE, HOOP, WALKER, FLYER, LASER, QUETZAL, RING, WISP, STALACTITE, SERPENT, SKULL }

var kind: int = Kind.MINE
## Collision radius in world units (already includes the sprite's scale).
var radius := 20.0
## Where the collision circle sits relative to the centre (y up).
var hit_offset := Vector2.ZERO
var velocity := Vector2.ZERO
## False once smashed, collected or scored; it may still be animating out.
var is_live := true

var base_y := 0.0
var phase := 0.0
var is_triggered := false
var timer := 0.0
var bob := 0.0
var bob_speed := 0.0
## Which maize pattern this belongs to (0 = none).
var group := 0

# Aliens
var health := 1
var hurt_until := 0.0
var shots_left := 0
var cooldown := 0.0
var charge_left := 0.0
var hover_left := 0.0
## Where the gun's muzzle is, in the gun node's own space (y up, unscaled).
var muzzle := Vector2.ZERO
var burst_left := 0
var aim := 0.0
var aim_limit := 0.4
## The node that tilts to aim (the walker's dome, or the whole flyer) and the sprite that swaps when charging.
var gun_node: Node2D
var gun_sprite: Sprite2D
var charge_glow: Sprite2D
var glow: Node2D  # the hoop's / ring's pulsing glow
var leg_front: Node2D
var leg_back: Node2D
## The main picture.
var spr: Sprite2D

# Multi-part hazards (the serpent): the pieces and their collision circles, in local space (y up).
var parts: Array = []
var part_radii: Array = []
var part_offsets: Array = []
## How far it reaches to the right of its position (so long ones aren't culled early).
var extent := 0.0

# Demon bats: 0 cruising, 1 the tell (pull up, eyes flare, screech), 2 diving, 3 climbing away.
var swoop_stage := 0
var swoop_from := 0.0
var swoop_to := 0.0
var swoop_duration := 0.0
var can_swoop := false
var eye_glow: Sprite2D
var flap_frames: Array = []

# Helmet spin: 0 = still, 1 = spinning, 2 = rocking (handled by a tween).
var _spin := 0.0


func _init(k: int = Kind.MINE, texture: Texture2D = null, s: float = 1.0, r: float = 20.0, zz: float = 0.0) -> void:
	kind = k
	radius = r
	scale = Vector2(s, s)
	set_z(zz)
	if texture:
		spr = Flipbook.new()
		spr.texture = texture
		add_child(spr)


func _process(delta: float) -> void:
	if _spin != 0.0:
		rotation += _spin * delta


var is_hazard: bool:
	get: return kind in [Kind.MINE, Kind.BIRD, Kind.STALACTITE, Kind.SERPENT, Kind.SKULL, Kind.WALKER, Kind.FLYER, Kind.LASER]

var is_alien: bool:
	get: return kind == Kind.WALKER or kind == Kind.FLYER

var smash_points: int:
	get:
		match kind:
			Kind.MINE: return T.MINE_POINTS
			Kind.BIRD: return T.BIRD_POINTS
			Kind.STALACTITE: return T.STALACTITE_POINTS
			Kind.SERPENT: return T.SERPENT_POINTS
			Kind.SKULL: return T.SKULL_POINTS
			Kind.WALKER: return T.WALKER_POINTS
			Kind.FLYER: return T.FLYER_POINTS
		return 0

var world_scale: float:
	get: return scale.x


func hit_center() -> Vector2:
	return Vector2(x + hit_offset.x, y + hit_offset.y)


func touches(p: Vector2, r: float) -> bool:
	if not parts.is_empty():
		return part_index(p, r) >= 0
	var c := hit_center()
	return T.hyp(p.x - c.x, p.y - c.y) < radius + r


## Which part (0 = head) a circle touches, or -1.
func part_index(p: Vector2, r: float) -> int:
	for i in parts.size():
		var c := part_center(i)
		if T.hyp(p.x - c.x, p.y - c.y) < float(part_radii[i]) + r:
			return i
	return -1


func part_center(i: int) -> Vector2:
	var part: Node2D = parts[i]
	var off: Vector2 = part_offsets[i]
	return Vector2(x + part.position.x + off.x, y - part.position.y + off.y)


func _add_part(node: Node2D, r: float, off := Vector2.ZERO) -> void:
	add_child(node)
	parts.append(node)
	part_radii.append(r)
	part_offsets.append(off)


## Converts a point in the gun node's space (y up) to world space (y up).
func gun_point(local: Vector2) -> Vector2:
	var g := gun_node.to_global(Vector2(local.x, -local.y))
	return Vector2(g.x, -g.y)


## A child sprite sized to (w, h) regardless of texture size.
static func _sized(texture: Texture2D, w: float, h: float) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = texture
	var size := texture.get_size()
	s.scale = Vector2(w / size.x, h / size.y)
	return s


## A looping fade between two alphas, starting once the node is in the scene.
static func _pulse(node: CanvasItem, low: float, high: float, down: float, up: float, wait := 0.0) -> void:
	Art.when_in_tree(node, func():
		var tw := node.create_tween().set_loops()
		tw.tween_property(node, "modulate:a", low, down)
		tw.tween_property(node, "modulate:a", high, up)
		if wait > 0.0:
			tw.tween_interval(wait)
		node.set_meta("pulse", tw))


# MARK: Above

## A floating conquistador helmet with a skull inside. Its red eyes pulse; half rock ±30°, half spin.
static func mine() -> Entity:
	var e := Entity.new(Kind.MINE, Art.tex("helmetMine"), 0.45, 36, 5)
	var eyes := Art.sprite(Art.tex("helmetEyes"), true)
	eyes.z_index = 1
	e.add_child(eyes)
	var start_delay := randf_range(0, 0.9)
	Art.when_in_tree(eyes, func():
		var tw := eyes.create_tween()
		tw.tween_interval(start_delay)
		tw.tween_callback(func(): Entity._pulse(eyes, 0.1, 1.0, 0.45, 0.2, 0.25)))
	var speed := deg_to_rad(T.HELMET_SPIN)
	if randf() < 0.5:
		var limit := PI / 6.0
		var swing := 2.0 * limit / speed
		e.rotation = randf_range(-limit, limit)
		Art.when_in_tree(e, func():
			var rock := e.create_tween()
			rock.tween_property(e, "rotation", limit, maxf(0.01, absf(e.rotation - limit) / speed))
			rock.tween_callback(func():
				var loop := e.create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
				loop.tween_property(e, "rotation", -limit, swing)
				loop.tween_property(e, "rotation", limit, swing)))
	else:
		e.rotation = randf_range(0, TAU)
		e._spin = speed * (1.0 if randf() < 0.5 else -1.0)
	return e


## The teal quetzal, flapping in toward you. Catch it (touch, ball or shot) for a rush.
static func quetzal() -> Entity:
	var e := Entity.new(Kind.QUETZAL, Art.tex("quetzal01"), 0.5, 38, 6)
	var f: Array = Art.frames("quetzal", 5)
	var cycle: Array = f.duplicate()
	for i in range(f.size() - 2, 0, -1):
		cycle.append(f[i])
	(e.spr as Flipbook).play(cycle, 0.07)
	var g := Art.glow(Art.tex("laserGlow"), Color(0.3, 1, 0.85))
	g.scale = Vector2(2.6, 2.6)
	g.modulate.a = 0.5
	g.z_index = -1
	e.add_child(g)
	Entity._pulse(g, 0.25, 0.55, 0.5, 0.5)
	e.phase = randf_range(-1, 1)
	return e


static func bird() -> Entity:
	var e := Entity.new(Kind.BIRD, Art.tex("robotBird01"), 0.6, 32, 6)
	(e.spr as Flipbook).play(Art.frames("robotBird", 5), 0.07)
	return e


static func maize() -> Entity:
	var e := Entity.new(Kind.MAIZE, Art.tex("maize01"), 0.8, 22, 4)
	(e.spr as Flipbook).play(Art.frames("maize", 8), 0.08)
	(e.spr as Flipbook).randomize_phase()
	return e


## A gold hoop split into back and front halves so the ball visibly passes through.
static func hoop() -> Entity:
	var e := Entity.new(Kind.HOOP, Art.tex("hoopBack"), 1, 46, 4)
	var front := Sprite2D.new()
	front.texture = Art.tex("hoopFront")
	front.z_index = 80
	e.add_child(front)
	var g := Art.sprite(Art.tex("hoopGlow"), true)
	g.z_index = -10
	g.modulate.a = 0.3
	e.add_child(g)
	e.glow = g
	Entity._pulse(g, 0.12, 0.35, 0.8, 0.8)
	return e


# MARK: Aliens

## A little green alien in a glass dome on two mechanical legs. Stops, charges and fires. Takes two hits.
static func walker() -> Entity:
	var e := Entity.new(Kind.WALKER, null, T.WALKER_SCALE, 51, 5)
	e.hit_offset = Vector2(0, -6)
	e.health = 2
	e.aim_limit = 0.38
	var pivot_y := -57.0
	var body := Sprite2D.new()
	body.texture = Art.tex("alienWalk")
	body.offset = Vector2(0, pivot_y)  # texture centre sits 57 above the pivot
	body.position = T.v(0, pivot_y)
	e.add_child(body)
	e.gun_node = body
	e.gun_sprite = body
	e.muzzle = Vector2(-78, 0)  # relative to the dome's pivot, as on iOS
	var back := Sprite2D.new()
	back.texture = Art.tex("alienLegBack")
	var bh := back.texture.get_size().y
	back.offset = Vector2(0, 0.47 * bh)
	back.position = T.v(-18, -65)
	back.z_index = -1
	back.modulate = Color(0.25, 0.25, 0.4).lerp(Color.WHITE, 0.65)
	e.add_child(back)
	e.leg_back = back
	var front := Sprite2D.new()
	front.texture = Art.tex("alienLegFront")
	var fh := front.texture.get_size().y
	front.offset = Vector2(0, 0.47 * fh)
	front.position = T.v(8, -65)
	front.z_index = 1
	e.add_child(front)
	e.leg_front = front
	e._add_charge_glow()
	e.velocity.x = -55
	e.phase = randf_range(0, TAU)
	return e


## The same alien flying its dome. Parks in front of you, fires darts, then zooms off. One hit.
static func flyer() -> Entity:
	var e := Entity.new(Kind.FLYER, Art.tex("alienFly"), 0.61, 48, 6)
	e.hit_offset = Vector2(0, 4)
	e.muzzle = Vector2(-78, -39)
	e.aim_limit = 0.7
	e.gun_node = e
	e.gun_sprite = e.spr
	e._add_charge_glow()
	e.phase = randf_range(0, TAU)
	return e


## A green laser bolt, turned to face its direction of travel (y-up direction).
static func laser(direction: Vector2, s: float) -> Entity:
	var e := Entity.new(Kind.LASER, Art.tex("laserBolt"), s, 10 * s, 9)
	e.zrot = atan2(direction.y, direction.x) - PI
	e.hit_offset = Vector2(direction.x * 20 * s, direction.y * 20 * s)
	var g := Art.sprite(Art.tex("laserGlow"), true)
	g.modulate.a = 0.7
	g.scale = Vector2(0.6, 0.6)
	g.position = Vector2(-20, 0)
	g.z_index = -1
	e.add_child(g)
	return e


func _add_charge_glow() -> void:
	var g := Art.sprite(Art.tex("laserGlow"), true)
	g.modulate.a = 0
	g.position = Vector2(muzzle.x, -muzzle.y)
	g.z_index = 3
	gun_node.add_child(g)
	charge_glow = g


# MARK: Xibalba

## A stone ballgame ring; the ball threads through between its back and front halves.
static func ring() -> Entity:
	var e := Entity.new(Kind.RING, Art.tex("ringBack"), 1, 44, 4)
	var front := Sprite2D.new()
	front.texture = Art.tex("ringFront")
	front.z_index = 80
	e.add_child(front)
	var g := Art.sprite(Art.tex("ringGlow"), true)
	g.z_index = -10
	g.modulate.a = 0.35
	e.add_child(g)
	e.glow = g
	Entity._pulse(g, 0.15, 0.4, 0.7, 0.7)
	return e


static func wisp() -> Entity:
	var e := Entity.new(Kind.WISP, Art.tex("wisp01"), 1.6, 40, 4)
	e.spr.material = Art.add_material
	(e.spr as Flipbook).play(Art.frames("wisp", 4), 0.09)
	e.phase = randf_range(0, TAU)
	return e


## Hangs from the cave roof and drops when you get close. The collision circle is at the tip.
static func stalactite() -> Entity:
	var e := Entity.new(Kind.STALACTITE, Art.tex("stalactite"), 1, 20, 5)
	e.hit_offset = Vector2(0, -45)
	return e


## A long ghostly stone serpent: head, a chain of segments and a tail, each with a pale aura.
static func serpent(count: int) -> Entity:
	var e := Entity.new(Kind.SERPENT, null, 1, 40, 5)
	var head := Flipbook.new()
	var hf: Array = Art.frames("serpentStone", 4)
	var hcycle: Array = hf.duplicate()
	for i in range(hf.size() - 1, -1, -1):
		hcycle.append(hf[i])
	head.play(hcycle, 0.1)
	var hsize := (hf[0] as Texture2D).get_size()
	head.scale = Vector2(150.0 / hsize.x, 119.0 / hsize.y)
	head.z_index = 30
	e._add_part(head, 40, Vector2(-16, -6))
	head.add_child(Entity._aura(210, head.scale))
	for i in count:
		var shrink := 1.0 - 0.4 * float(i) / float(maxi(count, 1))
		var size := 62.0 * shrink
		var seg := Entity._sized(Art.tex("serpentBody" if i % 2 == 0 else "serpentBodyPlain"), size, size)
		seg.z_index = 20 - int(i * 0.1)
		e._add_part(seg, size * 0.4)
		seg.add_child(Entity._aura(size * 2.0, seg.scale))
	var tail := Entity._sized(Art.tex("serpentTail"), 64, 48)
	tail.centered = false
	var tsize := tail.texture.get_size()
	tail.offset = Vector2(-0.15 * tsize.x, -0.5 * tsize.y)
	tail.z_index = 15
	e._add_part(tail, 14)
	tail.add_child(Entity._aura(90, tail.scale))
	e.extent = 70.0 + float(count + 1) * T.SERPENT_SPACING + 60.0
	e.velocity.x = -T.SERPENT_SPEED
	e.phase = randf_range(0, TAU)
	return e


## Soft pulsing glow behind a serpent part. `parent_scale` undoes the part's own scaling.
static func _aura(size: float, parent_scale: Vector2) -> Sprite2D:
	var tex := Art.tex("ghostAura")
	var g := Art.sprite(tex, true)
	var ts := tex.get_size()
	g.scale = Vector2(size / ts.x / parent_scale.x, size / ts.y / parent_scale.y)
	g.modulate.a = 0.55
	g.z_index = -1
	Entity._pulse(g, 0.3, 0.6, 0.9, 0.9)
	return g


## A demon bat from the House of Bats (it took over from the floating skull; the kind keeps its old name).
## Half are bone bats (a fanged skull on violet wings), half crimson flesh bats on bare bone wings.
static func skull() -> Entity:
	var frames: Array = Art.frames("batBone" if randf() < 0.5 else "batFlesh", 3)
	var e := Entity.new(Kind.SKULL, frames[1], 0.8, 34, 5)
	e.hit_offset = Vector2(0, 6)
	e.flap_frames = frames
	e.flap(false)
	var g := Art.sprite(Art.tex("batEyeGlow"), true)
	g.modulate.a = 0
	g.position = T.v(0, 20)
	g.z_index = 1
	g.scale = Vector2(1.5, 1.5)
	e.add_child(g)
	e.eye_glow = g
	e.velocity.x = -90
	e.phase = randf_range(0, TAU)
	e.can_swoop = randf() < 0.75
	return e


## The bat's wing beat: up, middle, down, middle.
func flap(fast: bool) -> void:
	if flap_frames.size() != 3:
		return
	(spr as Flipbook).play([flap_frames[0], flap_frames[1], flap_frames[2], flap_frames[1]], 0.045 if fast else 0.085)
