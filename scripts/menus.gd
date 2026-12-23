class_name Menus
extends Control
## All the menus (Menus.swift + MenuKit.swift): the home screen, pause, game over, settings and how to play,
## in the same indigo panel / turquoise button look as the iPhone version.

var game: Node  # receives menu_play, menu_resume, menu_restart, menu_home, menu_pause, menu_reset_best
var screen := Vector2(1386, 640)
var current: Control
var is_blocking := false
var pause_button: Button
var _buttons: Array = []
var _redraw_title: Callable


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	pause_button = _icon_button("Pause", 50, func(): game.menu_pause())
	pause_button.visible = false
	add_child(pause_button)


func layout(size_now: Vector2) -> void:
	screen = size_now
	size = size_now
	var fire_edge := -screen.x / 2 + 40.0 if Save.swap_controls else screen.x / 2 - 40.0
	pause_button.position = sp(fire_edge, screen.y / 2 - 34) - pause_button.size / 2


func sp(px: float, py: float) -> Vector2:
	return Vector2(screen.x / 2 + px, screen.y / 2 - py)


func set_pause_button(shown: bool) -> void:
	pause_button.visible = shown
	if shown:
		layout(screen)


## True if a screen point lands on any button, or a blocking menu covers the game.
func consumes(p: Vector2) -> bool:
	if is_blocking:
		return true
	if pause_button.visible and pause_button.get_global_rect().grow(6).has_point(p):
		return true
	for b in _buttons:
		if is_instance_valid(b) and b.is_visible_in_tree() and b.get_global_rect().grow(6).has_point(p):
			return true
	return false


func hide_menu() -> void:
	if current:
		var old := current
		var tw := old.create_tween()
		tw.tween_property(old, "modulate:a", 0.0, 0.12)
		tw.tween_callback(old.queue_free)
	current = null
	_buttons = []
	is_blocking = false


# MARK: Screens

func show_title(best: int, best_day: int) -> void:
	var s := _present(false, false)
	var logo := TextureRect.new()
	logo.texture = Art.tex("ui-stone/logo")
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_put_texture(s, logo, sp(0, screen.y / 2 - 150), 1.0)
	logo.scale = Vector2(0.1, 0.1)
	var tw := logo.create_tween()
	tw.tween_property(logo, "scale", Vector2(1.08, 1.08), 0.25)
	tw.tween_property(logo, "scale", Vector2.ONE, 0.1)
	var play := _button(L.t("PLAY"), 260, 70, 34, false, func(): game.menu_play())
	_put(s, play, sp(0, -20))
	var pulse := play.create_tween().set_loops()
	pulse.tween_property(play, "scale", Vector2(1.05, 1.05), 0.6)
	pulse.tween_property(play, "scale", Vector2.ONE, 0.6)
	_put(s, _button(L.t("SETTINGS"), 220, 54, 25, true, func(): show_settings(func(): show_title(best, best_day))), sp(0, -94))
	var controls := L.t("HOLD RIGHT TO FLY  ·  TAP LEFT TO FIRE") if Save.swap_controls else L.t("HOLD LEFT TO FLY  ·  TAP RIGHT TO FIRE")
	_text(s, controls, 18, Art.WHITE, false, 0, sp(0, -144))
	if not OS.has_feature("mobile") and not OS.has_feature("web_android") and not OS.has_feature("web_ios"):
		_text(s, L.t("On a computer: hold SPACE to fly, click to fire"), 15, Color(1, 1, 1, 0.8), false, 0, sp(0, -168))
	if best > 0:
		_text(s, L.t("BEST  %d   ·   DAY %d", [best, maxi(1, best_day)]), 20, Art.YELLOW, true, 0, sp(0, -198))
	_text(s, "TEST BUILD", 14, Color(1, 1, 1, 0.6), false, -1, sp(-screen.x / 2 + 40, -screen.y / 2 + 30))
	var help := _icon_button("Question", 64, func(): show_how_to_play(func(): show_title(best, best_day)))
	_put(s, help, sp(screen.x / 2 - 200, -screen.y / 2 + 56))


func show_cave_instruction(confirm: Callable) -> void:
	var s := _present(true, false)
	_panel(s, 550, 214, sp(0, 12))
	_heading(s, L.t("XIBALBA"), 37, sp(0, 82))
	_text(s, L.t("Shoot the ball through the holes to leave"), 22, Color("513525"), false, 0, sp(0, 26))
	_put(s, _button(L.t("GOT IT"), 230, 56, 25, false, confirm), sp(0, -49))


func _process(delta: float) -> void:
	if is_instance_valid(game) and game.is_game_paused:
		game.animate_living_pause(delta)


func show_pause() -> void:
	var s := _present(true, false)
	var bottom := -screen.y / 2.0 + 65.0
	var diameter := 98.0
	_put(s, _glyph_button("restart", diameter, func(): game.menu_restart()), sp(-125, bottom))
	_put(s, _glyph_button("play", diameter, func(): game.menu_resume()), sp(0, bottom))
	_put(s, _glyph_button("home", diameter, func(): game.menu_home()), sp(125, bottom))
	_put(s, _glyph_button("gear", diameter, func(): show_settings(func(): show_pause())), sp(screen.x / 2.0 - 63, bottom))


func show_game_over(title: String, _reason: String, score: int, metres: int, day: int, best: int, black_white: bool) -> void:
	var s := _present(true, false)
	var rows := [[L.t("SCORE"), str(score)], [L.t("DISTANCE"), "%d M" % metres], [L.t("DAY REACHED"), str(day)], [L.t("BEST"), str(best)]]
	for i in rows.size():
		var x := screen.x * (float(i) - 1.5) / 4.5
		var tab := TextureRect.new()
		tab.texture = Art.tex("ui-stone/button-secondary")
		tab.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tab.size = Vector2(minf(238.0, screen.x * 0.218), 86.0)
		tab.position = sp(x, screen.y / 2.0 - 57.0) - tab.size / 2.0
		tab.mouse_filter = Control.MOUSE_FILTER_IGNORE
		s.add_child(tab)
		var caption := Art.stone_label(rows[i][0], 20, Color("73502f"))
		var caption_width := caption.label_settings.font.get_string_size(caption.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		if caption_width > tab.size.x - 26:
			caption.label_settings.font_size = floori(20.0 * (tab.size.x - 26) / caption_width)
		s.add_child(caption)
		Art.place_label(caption, sp(x, screen.y / 2.0 - 37))
		var value := Art.stone_label(rows[i][1], 35, Color("73502f"))
		s.add_child(value)
		Art.place_label(value, sp(x, screen.y / 2.0 - 72))
	if title == "NEW BEST!":
		_text(s, L.t(title), 25, Art.YELLOW, true, 0, sp(0, screen.y / 2.0 - 125))

	# These physical paper pieces land on the scene independently.
	var board := Control.new()
	board.position = screen / 2.0
	board.scale = Vector2.ONE * minf(screen.x / 1386.0, screen.y / 640.0)
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.add_child(board)
	var poster := _missing_cat_poster(board, Vector2(-445, 4), black_white)
	poster.scale = Vector2.ONE * 0.82
	_drop_paper(poster, 2.10)
	var coat := "-tuxedo" if black_white else ""
	var photo_1 := _polaroid(board, Vector2(355, -68), "intro/cat-photo-1" + coat, -0.12)
	photo_1.scale = Vector2.ONE * 0.82
	_drop_paper(photo_1, 1.35)
	var photo_2 := _polaroid(board, Vector2(496, 68), "intro/cat-photo-2" + coat, 0.10)
	photo_2.scale = Vector2.ONE * 0.82
	_drop_paper(photo_2, 1.70)
	var bottom := -screen.y / 2.0 + 60.0
	_put(s, _glyph_button("home", 94, func(): game.menu_home()), sp(-65, bottom))
	_put(s, _glyph_button("restart", 94, func(): game.menu_keep_searching()), sp(65, bottom))


func _drop_paper(card: Control, delay: float) -> void:
	var rest := card.position
	var tilt := card.rotation
	card.position = rest - Vector2(28, screen.y + 130.0)
	card.rotation = tilt - 0.20
	card.modulate.a = 0.0
	var drop := card.create_tween()
	drop.tween_interval(delay)
	drop.tween_property(card, "modulate:a", 1.0, 0.10)
	drop.parallel().tween_property(card, "position", rest + Vector2(0, 9), 0.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	drop.parallel().tween_property(card, "rotation", tilt + 0.06, 0.48)
	drop.tween_property(card, "position", rest - Vector2(0, 5), 0.10)
	drop.parallel().tween_property(card, "rotation", tilt - 0.025, 0.10)
	drop.tween_property(card, "position", rest, 0.14)
	drop.parallel().tween_property(card, "rotation", tilt, 0.14)


func _glyph_button(icon: String, diameter: float, action: Callable) -> Button:
	var b := Button.new()
	b.size = Vector2(diameter, diameter)
	b.custom_minimum_size = b.size
	b.focus_mode = Control.FOCUS_NONE
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var style := StyleBoxTexture.new()
	var path := "res://art/sprites/ui-stone/glyph-%s-plain.png" % icon
	# Local source PNGs can appear before Godot's editor has imported them.
	if ResourceLoader.exists(path):
		style.texture = Art.tex("ui-stone/glyph-" + icon + "-plain")
	else:
		style.texture = ImageTexture.create_from_image(Image.load_from_file(path))
	for mode in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(mode, style)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.tooltip_text = L.t("RESUME" if icon == "play" else icon.to_upper())
	b.pressed.connect(func(): _press(b))
	b.pressed.connect(action)
	return b


func _paper_card(parent: Control, center: Vector2, dimensions: Vector2, tilt: float, color: Color) -> Control:
	var card := Control.new()
	card.size = dimensions
	card.position = center - dimensions / 2.0
	card.pivot_offset = dimensions / 2.0
	card.rotation = tilt
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(card)
	var shadow := ColorRect.new()
	shadow.size = dimensions
	shadow.position = Vector2(6, 9)
	shadow.color = Color(0.03, 0.02, 0.04, 0.55)
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(shadow)
	var paper := ColorRect.new()
	paper.size = dimensions
	paper.color = color
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(paper)
	return card


func _paper_text(card: Control, words: String, yy: float, font_size: int, ink: Color, bold := true) -> void:
	var label := Label.new()
	label.text = L.t(words)
	var font := Art.title_font if bold else Art.body_font
	label.add_theme_font_override("font", font)
	var text_width := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	label.add_theme_font_size_override("font_size", mini(font_size, floori(font_size * (card.size.x - 20.0) / maxf(1.0, text_width))))
	label.add_theme_color_override("font_color", ink)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size = Vector2(card.size.x - 20, font_size * 1.6)
	label.position = Vector2(10, yy)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(label)


func _missing_cat_poster(parent: Control, center: Vector2, black_white: bool) -> Control:
	var poster := _paper_card(parent, center, Vector2(298, 425), -0.045, Color("ead4a6"))
	_paper_text(poster, "MISSING CAT", 20, 33, Color("783c31"))
	var portrait_back := ColorRect.new()
	portrait_back.position = Vector2(35, 91)
	portrait_back.size = Vector2(228, 216)
	portrait_back.color = Color("d9bf85")
	portrait_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	poster.add_child(portrait_back)
	var portrait := TextureRect.new()
	portrait.texture = Art.tex("intro/cat-tuxedo" if black_white else "intro/cat")
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_put_texture(poster, portrait, Vector2(149, 199), 3.8)
	_paper_text(poster, "LAST SEEN", 321, 26, Color("783c31"))
	_paper_text(poster, "IN AN ALIEN SHIP", 355, 19, Color("513d2d"), false)
	return poster


func _polaroid(parent: Control, center: Vector2, asset: String, tilt: float) -> Control:
	var card := _paper_card(parent, center, Vector2(222, 243), tilt, Color("f5ecda"))
	var photo := TextureRect.new()
	photo.texture = Art.tex(asset)
	photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	photo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	photo.position = Vector2(10, 10)
	photo.size = Vector2(202, 202)
	photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(photo)
	return card


func show_settings(back: Callable) -> void:
	var s := _present(true, true)
	var panel_width := minf(1240.0, screen.x - 38.0)
	var column := (panel_width - 64.0) / 4.0
	var control_width := minf(254.0, column - 24.0)
	_panel(s, panel_width, 540, sp(0, -4))
	_heading(s, L.t("SETTINGS"), 48, sp(0, 213))

	var switches := [
		[L.t("SOUND"), Save.sound_on, func(on: bool): Save.sound_on = on],
		[L.t("MUSIC"), Save.music_on, func(on: bool): Save.music_on = on],
		[L.t("VIBRATION"), Save.haptics, func(on: bool): Save.haptics = on],
		[L.t("LIFE SYSTEM"), Save.life_system, func(on: bool): game.menu_set_life_system(on)],
	]
	for i in switches.size():
		var x := (i - 1.5) * column
		var setting: Array = switches[i]
		_text(s, setting[0], 25, Color("513525"), false, 0, sp(x, 155))
		_put(s, _ball_switch(setting[1], minf(136.0, control_width), setting[2]), sp(x, 88))

	var choices := [
		[L.t("FIRE MODE"), func(): return L.t("RAPID FIRE" if Save.rapid_fire else "BOUNCY BALL"), func(): Save.rapid_fire = not Save.rapid_fire],
		[L.t("CONTROLS"), func(): return L.t("LEFT-HANDED" if Save.swap_controls else "RIGHT-HANDED"), func(): Save.swap_controls = not Save.swap_controls],
		[L.t("LANGUAGE"), func(): return "ESPAÑOL" if L.spanish() else "ENGLISH", func():
			Save.language = "en" if L.spanish() else "es"
			show_settings.call_deferred(back)],
	]
	for i in choices.size():
		var x := (i - 1.5) * column
		var setting: Array = choices[i]
		_text(s, setting[0], 25, Color("513525"), false, 0, sp(x, -6))
		var title_fn: Callable = setting[1]
		var flip: Callable = setting[2]
		var choice := _settings_button(title_fn.call(), control_width, 84, 26, false, Callable())
		choice.pressed.connect(func():
			flip.call()
			choice.text = title_fn.call()
			_fit(choice, 26))
		_put(s, choice, sp(x, -76))

	var reset_x := 1.5 * column
	_text(s, L.t("BEST SCORE"), 25, Color("513525"), false, 0, sp(reset_x, -6))
	var reset := _settings_button(L.t("HOLD TO RESET"), control_width, 84, 24, true, Callable())
	reset.set_meta("armed", false)
	reset.set_meta("confirm_down", false)
	reset.button_down.connect(func():
		if reset.get_meta("armed"):
			reset.set_meta("confirm_down", true)
			return
		reset.text = L.t("HOLD %dS", [5])
		var hold := reset.create_tween()
		reset.set_meta("hold_tween", hold)
		hold.tween_method(func(remaining: float):
			reset.text = L.t("HOLD %dS", [maxi(1, ceili(remaining))]), 5.0, 0.0, 5.0)
		hold.tween_callback(func():
			reset.set_meta("armed", true)
			reset.text = L.t("TAP AGAIN")
			Sfx.play("click")))
	reset.button_up.connect(func():
		if reset.get_meta("armed"):
			if reset.get_meta("confirm_down") and reset.get_global_rect().has_point(reset.get_global_mouse_position()):
				game.menu_reset_best()
				reset.text = L.t("DONE!")
				reset.set_meta("armed", false)
			reset.set_meta("confirm_down", false)
			return
		if reset.has_meta("hold_tween"):
			var hold: Tween = reset.get_meta("hold_tween")
			if hold.is_valid():
				hold.kill()
		reset.text = L.t("HOLD TO RESET"))
	_put(s, reset, sp(reset_x, -76))
	_put(s, _settings_button(L.t("BACK"), 260, 70, 30, false, back), sp(0, -207))


## Thin gold metal borders and small diamond studs leave the label clear.
func _settings_button(text: String, width: float, height: float, font_size: int, secondary: bool, action: Callable) -> Button:
	var button := _button(text, width, height, font_size, secondary, action)
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color("e6c992") if secondary else Color("286a65")
	frame.border_color = Color("a77b40")
	frame.set_border_width_all(3)
	frame.set_corner_radius_all(8)
	for mode in ["normal", "hover", "pressed", "disabled"]:
		button.add_theme_stylebox_override(mode, frame)
	button.add_theme_constant_override("outline_size", 0)
	_settings_diamonds(button, width, height)
	return button


func _settings_diamonds(parent: Control, width: float, height: float) -> void:
	for x in [9.0, width - 9.0]:
		for y in [9.0, height - 9.0]:
			var diamond := Polygon2D.new()
			diamond.position = Vector2(x, y)
			diamond.polygon = PackedVector2Array([Vector2(0, -5), Vector2(5, 0), Vector2(0, 5), Vector2(-5, 0)])
			diamond.color = Color("ddb66c")
			parent.add_child(diamond)


## The actual gameplay ball slides between the two states of this carved switch.
func _ball_switch(enabled: bool, width: float, changed: Callable) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(width, 88)
	button.size = button.custom_minimum_size
	button.focus_mode = Control.FOCUS_NONE
	button.toggle_mode = true
	button.set_pressed_no_signal(enabled)
	button.tooltip_text = L.t("ON" if enabled else "OFF")
	var track := StyleBoxFlat.new()
	track.bg_color = Color("286a65") if enabled else Color("775b42")
	track.border_color = Color("b18b48")
	track.set_border_width_all(3)
	track.set_corner_radius_all(44)
	for style in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		button.add_theme_stylebox_override(style, track)
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var ball := TextureRect.new()
	ball.texture = Art.tex("ball")
	ball.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ball.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ball.size = Vector2(68, 68)
	ball.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ball.position = Vector2(width - 78.0 if enabled else 10.0, 10.0)
	button.add_child(ball)
	button.toggled.connect(func(on: bool):
		changed.call(on)
		track.bg_color = Color("286a65") if on else Color("775b42")
		button.tooltip_text = L.t("ON" if on else "OFF")
		var slide := ball.create_tween()
		slide.tween_property(ball, "position:x", width - 78.0 if on else 10.0, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		Sfx.play("click")
		Save.buzz(10))
	return button


func show_how_to_play(back: Callable) -> void:
	var s := _present(true, true)
	_panel(s, 640, 450, sp(0, -14))
	_heading(s, L.t("HOW TO PLAY"), 42, sp(0, 160))
	var fly := L.t("Hold the %s side to fly", [L.side(not Save.swap_controls)])
	var side := L.side(Save.swap_controls)
	var fire := L.t("Tap the %s side to fire at your finger", [side]) if Save.rapid_fire else L.t("Tap the %s side to throw the ball, then catch it", [side])
	var lines := [fly, fire, L.t("Corn saves you once; a hit empties your reserve") if Save.life_system else L.t("Collect corn for points"),
		L.t("Watch out for little green aliens and their lasers"),
		L.t("Catch the teal quetzal for a rush of speed and corn"),
		L.t("Out of corn? A hit sends you to Xibalba") if Save.life_system else L.t("A hit sends you to Xibalba"),
		L.t("Survive to a new dawn for a day bonus")]
	for i in lines.size():
		var yy := 104.0 - i * 36.0
		_text(s, "•", 22, Color("865426"), false, 0, sp(-270, yy))
		_text(s, lines[i], 19, Color("513525"), false, -1, sp(-250, yy))
	_put(s, _button(L.t("GOT IT"), 220, 56, 28, false, back), sp(0, -186))


# MARK: Helpers

func _present(blocking: bool, dim: bool) -> Control:
	if current:
		current.queue_free()
	_buttons = []
	var s := Control.new()
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.size = screen
	if dim:
		var shade := ColorRect.new()
		shade.color = Color(0.04, 0.02, 0.1, 0.6)
		shade.position = Vector2(-20, -20)
		shade.size = screen + Vector2(40, 40)
		shade.mouse_filter = Control.MOUSE_FILTER_STOP if blocking else Control.MOUSE_FILTER_IGNORE
		s.add_child(shade)
	s.modulate.a = 0
	add_child(s)
	s.create_tween().tween_property(s, "modulate:a", 1.0, 0.15)
	move_child(pause_button, -1)
	current = s
	is_blocking = blocking
	return s


func _panel(s: Control, w: float, h: float, center: Vector2) -> void:
	var p := NinePatchRect.new()
	p.texture = Art.tex("ui-stone/panel-plain")
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.patch_margin_left = 45
	p.patch_margin_right = 45
	p.patch_margin_top = 45
	p.patch_margin_bottom = 45
	p.size = Vector2(w, h)
	p.position = center - p.size / 2
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.add_child(p)


func _pause_panel(parent: Control, center: Vector2) -> void:
	_panel(parent, 420, 245, center)

func _mask(s: Control, py: float) -> void:
	var m := TextureRect.new()
	m.texture = Art.tex("uiMayaMask")
	_put_texture(s, m, sp(0, py), 0.32)


func _put_texture(s: Control, t: TextureRect, center: Vector2, k: float) -> void:
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.size = t.texture.get_size() * k
	t.position = center - t.size / 2
	t.pivot_offset = t.size / 2
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.add_child(t)


func _text(s: Control, text: String, font_size: int, color: Color, italic: bool, align: int, at: Vector2) -> Label:
	var l := Art.label(text, font_size, color, italic, align)
	if color == Color("513525") or color == Color("865426"):
		var style := l.label_settings.duplicate() as LabelSettings
		style.outline_size = 0
		style.shadow_size = 0
		style.shadow_color = Color.TRANSPARENT
		l.label_settings = style
	s.add_child(l)
	Art.place_label(l, at)
	return l


func _heading(s: Control, text: String, font_size: int, at: Vector2) -> Label:
	var l := Art.stone_label(text, font_size, Color("73502f"))
	s.add_child(l)
	Art.place_label(l, at)
	return l


func _put(s: Control, b: Button, center: Vector2) -> void:
	b.position = center - b.size / 2
	b.pivot_offset = b.size / 2
	s.add_child(b)
	_buttons.append(b)


func _button(text: String, w: float, h: float, font_size: int, red: bool, action: Callable) -> Button:
	var b := Button.new()
	b.clip_text = true  # never grow wider than designed; _fit shrinks the text instead
	b.text = text
	b.size = Vector2(w, h)
	b.custom_minimum_size = Vector2(w, h)
	b.focus_mode = Control.FOCUS_NONE
	var sb := StyleBoxTexture.new()
	sb.texture = Art.tex("ui-stone/button-secondary" if red else "ui-stone/button-primary")
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sb.texture_margin_left = 30
	sb.texture_margin_right = 30
	sb.texture_margin_top = minf(16.0, h * 0.25)
	sb.texture_margin_bottom = minf(16.0, h * 0.25)
	sb.content_margin_left = 15
	sb.content_margin_right = 15
	sb.content_margin_top = 0
	sb.content_margin_bottom = 4
	for state in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(state, sb)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_font_override("font", Art.body_font)
	b.add_theme_font_size_override("font_size", font_size)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, Color("513525") if red else Color("fff0d0"))
	b.add_theme_color_override("font_outline_color", Art.INK)
	b.add_theme_constant_override("outline_size", 0 if red else 2)
	b.pressed.connect(func(): _press(b))
	if action.is_valid():
		b.pressed.connect(action)
	_fit(b, font_size)
	b.resized.connect(func(): _fit(b, font_size))
	return b


## Longer (Spanish) titles shrink to fit inside the button.
func _fit(b: Button, font_size: int) -> void:
	var room := b.size.x - 36
	var w := Art.body_font.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	b.add_theme_font_size_override("font_size", font_size if w <= room else maxi(10, int(font_size * room / w)))


func _icon_button(icon: String, diameter: float, action: Callable) -> Button:
	var b := Button.new()
	b.size = Vector2(diameter, diameter)
	b.custom_minimum_size = b.size
	b.focus_mode = Control.FOCUS_NONE
	var sb := StyleBoxTexture.new()
	sb.texture = Art.tex("ui-stone/pause" if icon == "Pause" else "ui-stone/panel-plain")
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var pad := diameter * 0.19
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	for state in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(state, sb)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	if icon != "Pause":
		b.icon = Art.tex("intro/axel-house" if icon == "Home" else "icon" + icon)
	b.tooltip_text = L.t("RESUME" if icon == "Play" else icon.to_upper())
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.pivot_offset = b.size / 2
	b.pressed.connect(func(): _press(b))
	b.pressed.connect(action)
	return b


## The same press feel for every button: a squash, a click and a tick.
func _press(b: Control) -> void:
	var base := b.scale
	var tw := b.create_tween()
	tw.tween_property(b, "scale", base * 0.9, 0.05)
	tw.tween_property(b, "scale", base, 0.09)
	Sfx.play("click")
	Save.buzz(10)
