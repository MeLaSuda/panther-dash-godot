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
	pause_button.position = sp(72, screen.y / 2 - 34) - pause_button.size / 2


func sp(px: float, py: float) -> Vector2:
	return Vector2(screen.x / 2 + px, screen.y / 2 - py)


func set_pause_button(shown: bool) -> void:
	pause_button.visible = shown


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
	var mask := TextureRect.new()
	mask.texture = Art.tex("uiMayaMask")
	_put_texture(s, mask, sp(0, screen.y / 2 - 108), 0.62)
	mask.modulate.a = 0.95
	var logo := TextureRect.new()
	logo.texture = Art.tex("uiLogo")
	_put_texture(s, logo, sp(0, screen.y / 2 - 150), 1.0)
	logo.scale = Vector2(0.1, 0.1)
	var tw := logo.create_tween()
	tw.tween_property(logo, "scale", Vector2(1.08, 1.08), 0.25)
	tw.tween_property(logo, "scale", Vector2.ONE, 0.1)
	var play := _button("PLAY", 260, 70, 34, false, func(): game.menu_play())
	_put(s, play, sp(0, -20))
	var pulse := play.create_tween().set_loops()
	pulse.tween_property(play, "scale", Vector2(1.05, 1.05), 0.6)
	pulse.tween_property(play, "scale", Vector2.ONE, 0.6)
	var controls := "HOLD RIGHT TO FLY  ·  TAP LEFT TO FIRE" if Save.swap_controls else "HOLD LEFT TO FLY  ·  TAP RIGHT TO FIRE"
	_text(s, controls, 18, Art.WHITE, false, 0, sp(0, -80))
	if not OS.has_feature("mobile") and not OS.has_feature("web_android") and not OS.has_feature("web_ios"):
		_text(s, "On a computer: hold SPACE to fly, click to fire", 15, Color(1, 1, 1, 0.8), false, 0, sp(0, -104))
	if best > 0:
		_text(s, "BEST  %d   ·   DAY %d" % [best, maxi(1, best_day)], 20, Art.YELLOW, true, 0, sp(0, -136))
	_text(s, "TEST BUILD", 14, Color(1, 1, 1, 0.6), false, -1, sp(-screen.x / 2 + 40, -screen.y / 2 + 30))
	var help := _icon_button("Question", 64, func(): show_how_to_play(func(): show_title(best, best_day)))
	var settings := _icon_button("Gear", 64, func(): show_settings(func(): show_title(best, best_day)))
	_put(s, help, sp(screen.x / 2 - 200, -screen.y / 2 + 56))
	_put(s, settings, sp(screen.x / 2 - 124, -screen.y / 2 + 56))


func show_pause() -> void:
	var s := _present(true, true)
	_panel(s, 420, 380, sp(0, -12))
	_mask(s, 168)
	_text(s, "PAUSED", 46, Art.YELLOW, true, 0, sp(0, 112))
	_put(s, _button("RESUME", 280, 62, 28, false, func(): game.menu_resume()), sp(0, 38))
	_put(s, _button("RESTART", 280, 62, 28, false, func(): game.menu_restart()), sp(0, -36))
	_put(s, _button("HOME", 280, 62, 28, true, func(): game.menu_home()), sp(0, -110))
	_put(s, _icon_button("Gear", 52, func(): show_settings(func(): show_pause())), sp(170, 136))


func show_game_over(title: String, reason: String, score: int, metres: int, day: int, best: int) -> void:
	var s := _present(true, true)
	_panel(s, 520, 420, sp(0, -14))
	_mask(s, 188)
	var heading := _text(s, title, 46, Art.TURQUOISE if title == "NEW BEST!" else Art.YELLOW, true, 0, sp(0, 126))
	heading.scale = Vector2(0.2, 0.2)
	var tw := heading.create_tween()
	tw.tween_property(heading, "scale", Vector2(1.12, 1.12), 0.2)
	tw.tween_property(heading, "scale", Vector2.ONE, 0.08)
	_text(s, reason, 18, Art.WHITE, false, 0, sp(0, 84))
	var rows := [["SCORE", str(score)], ["DISTANCE", "%d m" % metres], ["DAY REACHED", str(day)], ["BEST", str(best)]]
	for i in rows.size():
		var yy := 38.0 - i * 38.0
		_text(s, rows[i][0], 20, Art.WHITE, false, -1, sp(-190, yy))
		_text(s, rows[i][1], 26, Art.YELLOW, true, 1, sp(190, yy))
	_put(s, _button("PLAY AGAIN", 300, 62, 28, false, func(): game.menu_restart()), sp(-36, -150))
	_put(s, _icon_button("Home", 62, func(): game.menu_home()), sp(170, -150))


func show_settings(back: Callable) -> void:
	var s := _present(true, true)
	_panel(s, 560, 520, sp(0, -10))
	_text(s, "SETTINGS", 44, Art.YELLOW, true, 0, sp(0, 196))
	var rows := [
		["SOUND", func(): return "ON" if Save.sound_on else "OFF", func(): Save.sound_on = not Save.sound_on],
		["MUSIC", func(): return "ON" if Save.music_on else "OFF", func(): Save.music_on = not Save.music_on],
		["VIBRATION", func(): return "ON" if Save.haptics else "OFF", func(): Save.haptics = not Save.haptics],
		["FIRE MODE", func(): return "RAPID FIRE" if Save.rapid_fire else "BOUNCY BALL", func(): Save.rapid_fire = not Save.rapid_fire],
		["CONTROLS", func(): return "FLY RIGHT" if Save.swap_controls else "FLY LEFT", func(): Save.swap_controls = not Save.swap_controls],
	]
	var gap := 48.0
	for i in rows.size():
		var yy := 142.0 - i * gap
		var row: Array = rows[i]
		_text(s, row[0], 20, Art.WHITE, false, -1, sp(-240, yy))
		var title_fn: Callable = row[1]
		var flip: Callable = row[2]
		var toggle := _button(title_fn.call(), 230, 44, 22, false, Callable())
		toggle.pressed.connect(func():
			flip.call()
			toggle.text = title_fn.call())
		_put(s, toggle, sp(130, yy))
	var reset_y := 142.0 - rows.size() * gap
	_text(s, "BEST SCORE", 20, Art.WHITE, false, -1, sp(-240, reset_y))
	var reset := _button("RESET", 230, 44, 22, true, Callable())
	reset.set_meta("armed", false)
	reset.pressed.connect(func():
		if reset.get_meta("armed"):
			game.menu_reset_best()
			reset.text = "DONE!"
			reset.set_meta("armed", false)
		else:
			reset.set_meta("armed", true)
			reset.text = "TAP AGAIN"
			get_tree().create_timer(2.5).timeout.connect(func():
				if is_instance_valid(reset) and reset.get_meta("armed"):
					reset.set_meta("armed", false)
					reset.text = "RESET"))
	_put(s, reset, sp(130, reset_y))
	_put(s, _button("BACK", 220, 54, 28, false, back), sp(0, -232))


func show_how_to_play(back: Callable) -> void:
	var s := _present(true, true)
	_panel(s, 640, 450, sp(0, -14))
	_text(s, "HOW TO PLAY", 42, Art.YELLOW, true, 0, sp(0, 160))
	var fly := "Hold the RIGHT side to fly" if Save.swap_controls else "Hold the LEFT side to fly"
	var side := "LEFT" if Save.swap_controls else "RIGHT"
	var fire := ("Tap the %s side to fire at your finger" % side) if Save.rapid_fire else ("Tap the %s side to throw the ball, then catch it" % side)
	var lines := [fly, fire, "Pop maize, smash helmets, shoot through hoops",
		"Watch out for little green aliens and their lasers",
		"Catch the teal quetzal for a rush of speed and corn",
		"Hit? You fall into Xibalba: shoot the rings to rise again",
		"Survive to a new dawn for a day bonus"]
	for i in lines.size():
		var yy := 104.0 - i * 36.0
		_text(s, "•", 22, Art.YELLOW, true, 0, sp(-270, yy))
		_text(s, lines[i], 19, Art.WHITE, false, -1, sp(-250, yy))
	_put(s, _button("GOT IT", 220, 56, 28, false, back), sp(0, -186))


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
	p.texture = Art.tex("uiPanel")
	p.patch_margin_left = 48
	p.patch_margin_right = 48
	p.patch_margin_top = 48
	p.patch_margin_bottom = 48
	p.size = Vector2(w, h)
	p.position = center - p.size / 2
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.add_child(p)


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
	b.text = text
	b.size = Vector2(w, h)
	b.custom_minimum_size = Vector2(w, h)
	b.focus_mode = Control.FOCUS_NONE
	var sb := StyleBoxTexture.new()
	sb.texture = Art.tex("uiButtonRed" if red else "uiButton")
	sb.texture_margin_left = 40
	sb.texture_margin_right = 40
	sb.texture_margin_top = 19
	sb.texture_margin_bottom = 19
	sb.content_margin_top = 0
	sb.content_margin_bottom = 4
	for state in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(state, sb)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_font_override("font", Art.title_font)
	b.add_theme_font_size_override("font_size", font_size)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, Art.YELLOW)
	b.add_theme_color_override("font_outline_color", Art.INK)
	b.add_theme_constant_override("outline_size", maxi(2, int(round(font_size * 0.16))))
	b.pressed.connect(func(): _press(b))
	if action.is_valid():
		b.pressed.connect(action)
	return b


func _icon_button(icon: String, diameter: float, action: Callable) -> Button:
	var b := Button.new()
	b.size = Vector2(diameter, diameter)
	b.custom_minimum_size = b.size
	b.focus_mode = Control.FOCUS_NONE
	var sb := StyleBoxTexture.new()
	sb.texture = Art.tex("uiRound")
	var pad := diameter * 0.19
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	for state in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(state, sb)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.icon = Art.tex("icon" + icon)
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
