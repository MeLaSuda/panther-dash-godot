extends Node
## All textures, loaded on demand and kept. Sprite names match the iOS asset catalog.

var _cache := {}
var add_material: CanvasItemMaterial
var pixel_material: ShaderMaterial
var solid_pixel_material: ShaderMaterial
var pixel_add_material: ShaderMaterial
var white: ImageTexture
var laser_core: ImageTexture
var tint_shader: Shader
var title_font: Font
var body_font: Font
var stone_font: Font
var _label_settings := {}

const YELLOW := Color(1, 0.86, 0.16)
const WHITE := Color(1, 0.98, 0.94)
const INK := Color(0.09, 0.05, 0.1)
const TURQUOISE := Color(0.45, 0.92, 0.88)
const CORAL := Color(1, 0.45, 0.4)


func _ready() -> void:
	add_material = CanvasItemMaterial.new()
	add_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	pixel_material = ShaderMaterial.new()
	pixel_material.shader = preload("res://shaders/gameplay_pixel.gdshader")
	solid_pixel_material = pixel_material.duplicate() as ShaderMaterial
	solid_pixel_material.set_shader_parameter("solid_sprite", true)
	pixel_add_material = ShaderMaterial.new()
	pixel_add_material.shader = preload("res://shaders/gameplay_pixel_add.gdshader")
	get_tree().node_added.connect(_on_sprite_added)
	var image := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	white = ImageTexture.create_from_image(image)
	var laser := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	laser.fill(Color.TRANSPARENT)
	for y in 8:
		for x in 8:
			if Vector2(x + 0.5, y + 0.5).distance_to(Vector2(4, 4)) <= 4.0:
				laser.set_pixel(x, y, Color.WHITE)
	laser_core = ImageTexture.create_from_image(laser)
	tint_shader = load("res://shaders/tint_add.gdshader")
	title_font = load("res://fonts/Poppins-BoldItalic.ttf")
	body_font = load("res://fonts/Poppins-Bold.ttf")
	stone_font = load("res://fonts/PantherStone.fnt")
	if FileAccess.file_exists("res://fonts/PantherStonePunctuation.png") and FileAccess.file_exists("res://fonts/PantherStone.fnt"):
		var updated_font := FontFile.new()
		if updated_font.load_bitmap_font("res://fonts/PantherStone.fnt") == OK:
			updated_font.fixed_size_scale_mode = TextServer.FIXED_SIZE_SCALE_ENABLED
			stone_font = updated_font
	if stone_font != null:
		stone_font.fallbacks = [body_font]


## Gameplay textures share a world-space sampling grid. Scenery and interface art
## retain their original texture and materials; no source PNG is overwritten.
func _on_sprite_added(node: Node) -> void:
	if node is Sprite2D:
		var sprite := node as Sprite2D
		_apply_gameplay_pixels(sprite)
		# Flipbooks can receive their first frame after entering the world.
		var refresh := _apply_gameplay_pixels.bind(sprite)
		if not sprite.texture_changed.is_connected(refresh):
			sprite.texture_changed.connect(refresh)
	elif node is Polygon2D and (node as Polygon2D).texture != null:
		_apply_gameplay_pixels(node as Polygon2D)


func _is_gameplay_sprite(sprite: CanvasItem, texture: Texture2D) -> bool:
	if texture == null:
		return false
	var path := texture.resource_path
	if not path.begins_with("res://art/sprites/"):
		return false
	var asset := path.trim_prefix("res://art/sprites/")
	for prefix in ["ui", "icon", "puTitle", "puHint", "cloud", "sun", "moon", "spaceSky", "spaceStars", "spaceMilkyWay", "spaceConstStar", "spaceComet", "lord", "camazotz", "rainDrop", "intro/axel-house", "intro/cat-photo"]:
		if asset.begins_with(prefix):
			return false
	# Ambient glow and other scene decorations sometimes reuse a gameplay texture.
	var depth := 0
	var ancestor: Node = sprite
	while ancestor is CanvasItem:
		var item := ancestor as CanvasItem
		depth += item.z_index
		if not item.z_as_relative:
			break
		ancestor = ancestor.get_parent()
	return depth >= 0


func _apply_gameplay_pixels(sprite: CanvasItem) -> void:
	var texture := sprite.get("texture") as Texture2D
	if not _is_gameplay_sprite(sprite, texture):
		return
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if sprite.material == null or sprite.material == pixel_material or sprite.material == solid_pixel_material:
		var asset_name := texture.resource_path.trim_prefix("res://art/sprites/")
		sprite.material = solid_pixel_material if _is_solid_gameplay_art(asset_name) else pixel_material
	elif sprite.material == add_material:
		sprite.material = pixel_add_material
	elif sprite.material is ShaderMaterial and sprite.material.shader == tint_shader:
		sprite.material.set_shader_parameter("pixel_grid", true)



## Character bodies have authored opaque silhouettes; glass, spirits, glows and
## translucent projectiles retain the alpha in their source textures.
func _is_solid_gameplay_art(asset: String) -> bool:
	for prefix in ["axolRun", "axolFly", "axolSpaceFly", "alien-redraw/jet-", "axolDeathTombstone", "alien-redraw/foot-", "alien-redraw/buggy-", "batBone", "batFlesh", "helmetMine", "serpentBody", "serpentStone", "serpentTail", "robotBird", "quetzal", "maize", "death/serpent-"]:
		if asset.begins_with(prefix):
			return true
	return false

## Runs `action` now if `node` is in the scene, otherwise as soon as it enters (tweens need the scene tree).
func when_in_tree(node: Node, action: Callable) -> void:
	if node.is_inside_tree():
		action.call()
	else:
		node.tree_entered.connect(action, CONNECT_ONE_SHOT)


func tex(name: String) -> Texture2D:
	if not _cache.has(name):
		var path := "res://art/sprites/%s.png" % name
		if ResourceLoader.exists(path):
			_cache[name] = load(path)
		else:
			var source := Image.load_from_file(path)
			if source != null and not source.is_empty():
				_cache[name] = ImageTexture.create_from_image(source)
	return _cache.get(name)


## e.g. frames("axolRun", 8) → axolRun01 ... axolRun08.
func frames(prefix: String, count: int) -> Array:
	var list := []
	for i in range(1, count + 1):
		list.append(tex(prefix + ("%02d" % i)))
	return list


## Background strips are big, so they aren't cached: each time of day loads its own and lets them go.
func background(time_of_day: String, layer: String) -> Texture2D:
	return load("res://art/backgrounds/bg_%s_%s.png" % [time_of_day, layer])


## The midday art review uses the redrawn jungle layers and a separate ground
## strip so individual foreground bushes can be placed independently.
func background_variants(time_of_day: String, layer: String) -> Array:
	if time_of_day == "midday":
		if layer == "front":
			return [load("res://art/backgrounds/midday-redraw/front-ground.png")]
		if layer in ["back", "mid1", "mid0"]:
			return [load("res://art/backgrounds/midday-redraw/%s.png" % layer)]
	return [background(time_of_day, layer)]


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


## English display headings use our hand-cut sandstone alphabet; localized text uses Poppins.
func stone_label(text: String, size: int, color: Color = Color.WHITE, align := 0) -> Label:
	var l := label(text, size, color, false, align)
	if stone_font != null and not L.spanish():
		var style := l.label_settings.duplicate() as LabelSettings
		style.font = stone_font
		style.outline_size = 0
		style.shadow_size = 0
		style.shadow_color = Color.TRANSPARENT
		l.label_settings = style
		l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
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
