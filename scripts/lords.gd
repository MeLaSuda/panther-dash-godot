class_name XibalbaLords
extends RefCounted
## The Lords of Xibalba loom in the back of the cave with red eyes that blink and follow Axol, leaning in
## as his soul runs low. Now and then Camazotz, the bat god, sweeps across. Pure atmosphere.

const SPAN := 2600.0
const PARALLAX := 0.12
const Z := -85.0

var world: Node2D
var lords: Array = []  # each: {node, eyes, slot, blink_in, scale}
var bat: Flipbook
var bat_in := randf_range(8, 14)
var bat_flying := false
var bat_screen := Vector2.ZERO
var lean := 0.0


func _init(w: Node2D) -> void:
	world = w
	var specs := [
		["lordDeath", [Vector2(-22, 100), Vector2(22, 100)], 300.0, 1.0],
		["lordJaguar", [Vector2(-34, 90), Vector2(34, 90)], 1600.0, 0.95],
	]
	for spec in specs:
		var node := Sprite2D.new()
		node.texture = Art.tex(spec[0])
		var size := node.texture.get_size()
		node.centered = false
		node.offset = Vector2(-size.x / 2, -size.y)  # anchored at its feet
		node.scale = Vector2(spec[3], spec[3])
		node.z_index = T.z(Z)
		node.modulate.a = 0.9
		node.visible = false
		var lift := size.y / 2
		var eyes := []
		for p in spec[1]:
			var eye := _make_eye(Vector2(p.x, p.y + lift), 1.0)
			node.add_child(eye)
			eyes.append(eye)
		world.add_child(node)
		lords.append({"node": node, "eyes": eyes, "slot": spec[2], "blink_in": randf_range(1, 4), "scale": spec[3]})
	bat = Flipbook.new()
	bat.texture = Art.tex("camazotz01")
	bat.z_index = T.z(Z + 1)
	bat.visible = false
	bat.scale = Vector2(0.8, 0.8)
	for p in [Vector2(-12, 54), Vector2(12, 54)]:
		bat.add_child(_make_eye(p, 0.6))
	world.add_child(bat)


## A red glow with a hot core; the core shifts to look at you. `p` is y-up.
func _make_eye(p: Vector2, size: float) -> Node2D:
	var eye := Node2D.new()
	eye.position = T.v(p.x, p.y)
	var g := Art.glow(Art.tex("laserGlow"), Color(1, 0.12, 0.05))
	g.scale = Vector2(0.42, 0.42) * size
	g.name = "glow"
	eye.add_child(g)
	var core := Art.rect(Color(1, 0.55, 0.4), 9 * size, 6 * size)
	core.material = Art.add_material
	core.name = "core"
	eye.add_child(core)
	return eye


func update(dt: float, cam: Vector2, view: Vector2, target: Vector2, soul: float, in_cave: bool) -> void:
	for lord in lords:
		lord["node"].visible = in_cave
	if not in_cave:
		bat.visible = false
		bat_flying = false
		return
	var want := maxf(0, (0.4 - soul) / 0.4)
	lean += (want - lean) * minf(1, dt * 1.5)
	var fl := T.floor_of(T.UNDERWORLD) - 14
	for i in lords.size():
		var lord: Dictionary = lords[i]
		var node: Sprite2D = lord["node"]
		var screen_x := fposmod(float(lord["slot"]) - cam.x * PARALLAX, SPAN)
		var x := cam.x + screen_x - SPAN / 2
		node.position = T.v(x, fl - 40 * (1 - lean))
		var s := float(lord["scale"]) * (1 + 0.12 * lean)
		node.scale = Vector2(s, s)
		node.modulate.a = 0.82 + 0.15 * lean
		for e in lord["eyes"]:
			var eye: Node2D = e
			var g := eye.global_position
			var dx := target.x - g.x
			var dy := target.y - (-g.y)
			var d := maxf(T.hyp(dx, dy), 1)
			eye.get_node("core").position = T.v(dx / d * 3, dy / d * 2)
			eye.get_node("glow").modulate.a = 0.75 + 0.25 * lean
		lord["blink_in"] = float(lord["blink_in"]) - dt
		if lord["blink_in"] <= 0:
			lord["blink_in"] = randf_range(2.5, 6)
			for e in lord["eyes"]:
				var tw: Tween = e.create_tween()
				tw.tween_property(e, "scale:y", 0.1, 0.07)
				tw.tween_property(e, "scale:y", 1.0, 0.1)
	_update_bat(dt, cam, view)


func _update_bat(dt: float, cam: Vector2, view: Vector2) -> void:
	if not bat_flying:
		bat_in -= dt
		if bat_in > 0:
			return
		bat_flying = true
		bat_in = randf_range(18, 32)
		bat.visible = true
		bat.modulate.a = 0.85
		bat_screen = Vector2(view.x / 2 + 260, view.y * randf_range(0.05, 0.28))
		bat.play(Art.frames("camazotz", 2), 0.16)
	bat_screen.x -= 150 * dt
	var bob := sin(bat_screen.x / 40) * 10
	bat.position = T.v(cam.x + bat_screen.x, cam.y + bat_screen.y + bob)
	if bat_screen.x < -view.x / 2 - 300:
		bat_flying = false
		bat.visible = false
		bat.stop()
