extends Node
## All textures, loaded on demand and kept. Sprite names match the iOS asset catalog.

var _cache := {}
var add_material: CanvasItemMaterial
var white: ImageTexture
var tint_shader: Shader
var title_font: Font
var body_font: Font
var _label_settings := {}

const YELLOW := Color(1, 0.86, 0.16)
const WHITE := Color(1, 0.98, 0.94)
const INK := Color(0.09, 0.05, 0.1)
const TURQUOISE := Color(0.45, 0.92, 0.88)
const CORAL := Color(1, 0.45, 0.4)


func _ready() -> void:
	add_material = CanvasItemMaterial.new()
	add_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var image := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	white = ImageTexture.create_from_image(image)
	tint_shader = load("res://shaders/tint_add.gdshader")
	title_font = load("res://fonts/Poppins-BoldItalic.ttf")
	body_font = load("res://fonts/Poppins-Bold.ttf")


## Runs `action` now if `node` is in the scene, otherwise as soon as it enters (tweens need the scene tree).
func when_in_tree(node: Node, action: Callable) -> void:
	if node.is_inside_tree():
		action.call()
	else:
		node.tree_entered.connect(action, CONNECT_ONE_SHOT)


func tex(name: String) -> Texture2D:
	if not _cache.has(name):
		_cache[name] = load("res://art/sprites/%s.png" % name)
	return _cache[name]


## e.g. frames("axolRun", 8) → axolRun01 ... axolRun08.
func frames(prefix: String, count: int) -> Array:
	var list := []
	for i in range(1, count + 1):
		list.append(tex(prefix + ("%02d" % i)))
	return list


## Background strips are big, so they aren't cached: each time of day loads its own and lets them go.
func background(time_of_day: String, layer: String) -> Texture2D:
	return load("res://art/backgrounds/bg_%s_%s.png" % [time_of_day, layer])


func sprite(texture: Texture2D, additive := false) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = texture
	if additive:
		s.material = add_material
	return s


## A flat coloured rectangle, centred.
func rect(color: Color, w: float, h: float) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = white
	s.modulate = color
	s.scale = Vector2(w / 4.0, h / 4.0)
	return s


## A glow recoloured to one colour and added (SpriteKit colorize + .add).
func glow(texture: Texture2D, color: Color) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = texture
	var m := ShaderMaterial.new()
	m.shader = tint_shader
	m.set_shader_parameter("tint", color)
	s.material = m
	return s


## Lettering with a dark outline and soft shadow, like the iOS Style.label.
func label_settings(size: int, color: Color, italic := true) -> LabelSettings:
	var key := "%d|%s|%s" % [size, color.to_html(), italic]
	if _label_settings.has(key):
		return _label_settings[key]
	var ls := LabelSettings.new()
	ls.font = title_font if italic else body_font
	ls.font_size = size
	ls.font_color = color
	ls.outline_size = maxi(2, int(round(size * 0.14)))
	ls.outline_color = INK
	ls.shadow_size = 1
	ls.shadow_color = Color(INK.r, INK.g, INK.b, 0.45)
	ls.shadow_offset = Vector2(2, 3)
	_label_settings[key] = ls
	return ls


## A label whose `position` you set as its anchor point: align is -1 (left), 0 (centre) or 1 (right),
## vertically centred. Use place_label to move it afterwards.
func label(text: String, size: int, color: Color = YELLOW, italic := true, align := 0) -> Label:
	var l := Label.new()
	l.text = text
	l.label_settings = label_settings(size, color, italic)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.horizontal_alignment = [HORIZONTAL_ALIGNMENT_LEFT, HORIZONTAL_ALIGNMENT_CENTER, HORIZONTAL_ALIGNMENT_RIGHT][align + 1]
	l.size = Vector2(1000, size * 1.8)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.set_meta("align", align)
	return l


## Puts a label's anchor (see `label`) at `point` (in its parent's coordinates, y down).
func place_label(l: Label, point: Vector2) -> void:
	var align: int = l.get_meta("align", 0)
	var x := point.x
	if align == 0:
		x -= l.size.x / 2.0
	elif align == 1:
		x -= l.size.x
	l.position = Vector2(x, point.y - l.size.y / 2.0)
	l.pivot_offset = Vector2(l.size.x / 2.0 if align == 0 else (0.0 if align == -1 else l.size.x), l.size.y / 2.0)
