class_name Entity
extends WNode
## Anything placed in the level: hazards, pickups, hoops and ballgame rings (Entity.swift).

enum Kind { MINE, BIRD, MAIZE, HOOP, WALKER, FLYER, LASER, QUETZAL, RING, WISP, STALACTITE, SERPENT, SKULL, SPACE_HELMET }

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
var on_foot := false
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
var walker_frames: Array = []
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

func _init(k: int = Kind.MINE, texture: Texture2D = null, s: float = 1.0, r: float = 20.0, zz: float = 0.0) -> void:
	kind = k
	radius = r
	scale = Vector2(s, s)
	set_z(zz)
	if texture:
		spr = Flipbook.new()
		spr.texture = texture
		add_child(spr)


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

## An upright floating conquistador skull, with a gentle hover and double eye flash.
static func mine() -> Entity:
	var e := Entity.new(Kind.MINE, Art.tex("helmetMine"), 0.45, 36, 5)
	var visual := Node2D.new()
	e.add_child(visual)
	e.remove_child(e.spr)
	visual.add_child(e.spr)
	e.spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var eyes := Art.sprite(Art.tex("helmetEyes"), true)
	eyes.z_index = 1
	eyes.modulate.a = 0.1
	visual.add_child(eyes)
	var start_delay := randf_range(0, 0.9)
	Art.when_in_tree(visual, func():
		var hover := visual.create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		hover.tween_property(visual, "position:y", -12.0, 0.95)
		hover.tween_property(visual, "position:y", 0.0, 0.95)
		var begin := eyes.create_tween()
		begin.tween_interval(start_delay)
		begin.tween_callback(func():
			var blink := eyes.create_tween().set_loops()
			blink.tween_property(eyes, "modulate:a", 1.0, 0.16)
			blink.tween_property(eyes, "modulate:a", 0.12, 0.14)
			blink.tween_property(eyes, "modulate:a", 1.0, 0.13)
			blink.tween_property(eyes, "modulate:a", 0.1, 0.32)
			blink.tween_interval(0.65)))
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


## A space helmet sits on the path until Axel runs into it.
static func space_helmet() -> Entity:
	var e := Entity.new(Kind.SPACE_HELMET, Art.tex("spaceHelmet"), 1.0, 37.0, 8)
	var shine := Art.sprite(Art.tex("laserGlow"), true)
	shine.scale = Vector2(0.7, 0.7)
	shine.modulate = Color(0.55, 0.88, 1.0, 0.4)
	shine.z_index = -1
	e.add_child(shine)
	Entity._pulse(shine, 0.15, 0.50, 0.55, 0.55)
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

## The green alien patrols on foot or rides a small mechanical walker.
static func walker(on_foot := false) -> Entity:
	var e := Entity.new(Kind.WALKER, null, T.WALKER_SCALE, 29 if on_foot else 51, 5)
	e.on_foot = on_foot
	e.hit_offset = Vector2(0, -47 if on_foot else -24)
	e.health = 1
	e.aim_limit = 0.38
	var variant := "foot" if on_foot else "buggy"
	for i in range(1, 5):
		e.walker_frames.append(Art.tex("alien-redraw/%s-%d" % [variant, i]))
	var body := Sprite2D.new()
	body.texture = e.walker_frames[0]
	body.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	body.offset.y = T.WALKER_FOOT_DEPTH - body.texture.get_height() / 2.0
	e.add_child(body)
	e.gun_sprite = body
	var pivot := Node2D.new()
	# The foot alien fires from its hand; the buggy fires from its forward lamp.
	pivot.position = Vector2(-29, 83) if on_foot else Vector2(-65, 69)
	e.add_child(pivot)
	e.gun_node = pivot
	e.muzzle = Vector2.ZERO
	e._add_charge_glow()
	e.velocity.x = -55
	e.phase = randf_range(0, TAU)
	return e


## Matching walker body with animated jet thrusters.
static func jet_frames() -> Array:
	var frames: Array = []
	for i in range(1, 5):
		frames.append(Art.tex("alien-redraw/jet-%d" % i))
	return frames


## The same alien flying its buggy. Parks in front of you, fires darts, then zooms off. One hit.
static func flyer() -> Entity:
	var e := Entity.new(Kind.FLYER, Art.tex("alien-redraw/jet-1"), T.WALKER_SCALE, 48, 6)
	var flipbook := e.spr as Flipbook
	flipbook.play(jet_frames(), 0.11)
	flipbook.randomize_phase()
	e.hit_offset = Vector2(0, 4)
	e.muzzle = Vector2(-57, -22)
	e.aim_limit = 0.7
	e.gun_node = e
	e.gun_sprite = e.spr
	e._add_charge_glow()
	e.phase = randf_range(0, TAU)
	return e


## A green laser bolt, turned to face its direction of travel (y-up direction).
static func laser(_direction: Vector2, s: float) -> Entity:
	var e := Entity.new(Kind.LASER, null, s, 9.0 * s, 9)
	var glow := Art.sprite(Art.tex("laserGlow"), true)
	glow.modulate = Color(0.35, 1.0, 0.55, 0.70)
	glow.scale = Vector2.ONE * (31.0 / glow.texture.get_width())
	e.add_child(glow)
	var core := Art.sprite(Art.laser_core)
	core.scale = Vector2(2.0, 2.0)
	core.modulate = Color("d9ffad")
	core.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	core.material = Art.pixel_material
	e.add_child(core)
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
# The ring is viewed edge-on: its top and bottom have solid rounded rims.
const RING_RIM_CENTER := 72.0
const RING_RIM_RADIUS := 12.0


func ring_rim_impact(from: Vector2, to: Vector2, projectile_radius: float) -> Vector3:
	var first := -1.0
	var center := Vector2.ZERO
	for side in [-1.0, 1.0]:
		var rim := point() + Vector2(0.0, side * RING_RIM_CENTER)
		var hit := Geometry2D.segment_intersects_circle(from, to, rim, RING_RIM_RADIUS + projectile_radius)
		if hit >= 0.0 and (first < 0.0 or hit < first):
			first = hit
			center = rim
	return Vector3(center.x, center.y, first)


func crosses_ring(from: Vector2, to: Vector2, projectile_radius: float) -> bool:
	if from.x >= x or to.x < x:
		return false
	var crossing_y := lerpf(from.y, to.y, (x - from.x) / (to.x - from.x))
	return absf(crossing_y - y) < RING_RIM_CENTER - RING_RIM_RADIUS - projectile_radius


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
	var sparkles := CPUParticles2D.new()
	sparkles.amount = 18
	sparkles.lifetime = 1.6
	sparkles.texture = Art.white
	sparkles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	sparkles.emission_rect_extents = Vector2(16, 54)
	sparkles.direction = Vector2.UP
	sparkles.spread = 58.0
	sparkles.gravity = Vector2(0, -5)
	sparkles.initial_velocity_min = 8.0
	sparkles.initial_velocity_max = 32.0
	sparkles.scale_amount_min = 0.35
	sparkles.scale_amount_max = 0.80
	sparkles.z_index = 81
	var shimmer := Gradient.new()
	shimmer.colors = PackedColorArray([Color(1, 0.80, 0.40, 0.0), Color("ffe5a7"), Color(0.25, 0.90, 0.85, 0.0)])
	shimmer.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	sparkles.color_ramp = shimmer
	e.add_child(sparkles)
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
	var wings := spr as Flipbook
	var frame_time := 0.10 if fast else 0.16
	if wings.playing:
		# Speed changes preserve the current phase instead of snapping to an upstroke.
		wings.time_per_frame = frame_time
	else:
		wings.play([flap_frames[0], flap_frames[1], flap_frames[2], flap_frames[1]], frame_time)
		wings.randomize_phase()
