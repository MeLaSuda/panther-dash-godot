class_name HUD
extends Control
## Everything drawn on top of the game (HUD.swift): distance, score, multiplier, the altimeter, bird warnings,
## banners, the Xibalba soul bar and ring pips, and the first-run tutorial card.

const SIDE_MARGIN := 40.0
const SOUL_COLOR := Color(0.45, 0.9, 1)
const LOW_SOUL := Color(1, 0.35, 0.3)

var screen := Vector2(1386, 640)
var distance_label: Label
var score_label: Label
var corn_label: Label
var corn_icon: TextureRect
var corn_visible := true
var life_system := true
var corn_flash := 0.0
var corn_pickup_flash := 0.0
var multiplier_label: Label
var day_label: Label
var ball_icon: TextureRect
var ball_label: Label
var banner_title: Label
var banner_subtitle: Label
var ring_instructions: Label
var ring_feedback: Label
var soul_icon: TextureRect
var _ring_tween: Tween
var _instructions_tween: Tween
var soul_flash := 0.0
var soul_pickup_flash := 0.0
var _banner_tween: Tween

var running_visible := false
var underworld_visible := false
var soul := 1.0
var soul_display := 1.0
var soul_reveal := 0.0
var rings_revealed := 0
var rings_needed := 0
var rings_scored := 0
var altimeter := {"player": 0.0, "ball": NAN, "camera": 0.0, "visible": true}
var ball_arrow_x := NAN
var warnings: Array = []  # screen y-up offsets from the centre
var _clock := 0.0

# Tutorial card
var tutorial_root: Control
var tutorial_title: Label
var tutorial_hint: Label
var tutorial_step: Label
var tutorial_side := 0  # -1 fly side highlight on the left, 1 right, 0 none
var tutorial_pulse := 0.0
var skip_rect := Rect2()


func _init() -> void:
	life_system = Save.life_system
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	distance_label = _add(Art.stone_label("", 25, Color("73502f"), -1))
	score_label = _add(Art.stone_label("", 20, Color("73502f"), -1))
	corn_label = _add(Art.stone_label("0", 26, Color("73502f")))
	corn_icon = TextureRect.new()
	corn_icon.texture = Art.tex("maize01")
	corn_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	corn_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	corn_icon.size = Vector2(42, 42)
	corn_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	corn_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(corn_icon)
	multiplier_label = _add(Art.label("", 30, Color(1, 0.85, 0.2), true, 1))
	multiplier_label.hide()
	day_label = _add(Art.label("", 18, Color(1, 0.88, 0.55), true, -1))
	day_label.hide()
	ball_label = _add(Art.label("", 16, Art.WHITE, true, 1))
	ball_icon = TextureRect.new()
	ball_icon.texture = Art.tex("ball")
	ball_icon.size = Vector2(33, 33)
	ball_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ball_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ball_icon)
	banner_title = _add(Art.stone_label("", 54, Color.WHITE))
	banner_subtitle = _add(Art.label("", 22, Art.WHITE, true, 0))
	banner_title.modulate.a = 0
	banner_subtitle.modulate.a = 0
	ring_instructions = _add(Art.label("", 26, Art.WHITE, false, 0))
	ring_instructions.visible = false
	ring_feedback = _add(Art.stone_label("", 64, Color.WHITE))
	ring_feedback.visible = false
	soul_icon = TextureRect.new()
	soul_icon.texture = Art.tex("wisp01")
	soul_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	soul_icon.size = Vector2(49, 49)
	soul_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	soul_icon.hide()
	add_child(soul_icon)

	tutorial_root = Control.new()
	tutorial_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tutorial_root.visible = false
	add_child(tutorial_root)
	tutorial_step = Art.label("", 18, Art.WHITE, false, 0)
	tutorial_title = Art.label("", 34, Art.YELLOW, true, 0)
	tutorial_hint = Art.label("", 20, Art.WHITE, false, 0)
	for l in [tutorial_step, tutorial_title, tutorial_hint]:
		tutorial_root.add_child(l)
	set_running(false)


func _add(l: Label) -> Label:
	add_child(l)
	return l


## A point given in the iOS HUD's space ((0, 0) = screen centre, y up) → this control's space.
func sp(px: float, py: float) -> Vector2:
	return Vector2(screen.x / 2 + px, screen.y / 2 - py)


func layout(size_now: Vector2) -> void:
	screen = size_now
	size = size_now
	var left := -screen.x / 2 + SIDE_MARGIN + 30
	var right := screen.x / 2 - SIDE_MARGIN
	var top := screen.y / 2
	Art.place_label(distance_label, Vector2(12, 31))
	Art.place_label(score_label, Vector2(12, 77))
	Art.place_label(corn_label, sp(18, top - 42))
	corn_icon.position = sp(-69, top - 42) - corn_icon.size / 2.0
	Art.place_label(day_label, sp(left + 20, top - 104))
	Art.place_label(multiplier_label, sp(right, top - 38))
	ball_icon.position = sp(right - 10, top - 76) - ball_icon.size / 2
	Art.place_label(ball_label, sp(right - 32, top - 76))
	Art.place_label(banner_title, sp(0, 60))
	Art.place_label(banner_subtitle, sp(0, 12))
	Art.place_label(ring_instructions, sp(0, top - 160))
	Art.place_label(ring_feedback, screen / 2.0)
	ring_feedback.pivot_offset = ring_feedback.size / 2.0
	soul_icon.position = sp(-145, top - 80) - soul_icon.size / 2.0
	Art.place_label(tutorial_step, sp(0, top - 120))
	Art.place_label(tutorial_title, sp(0, top - 160))
	Art.place_label(tutorial_hint, sp(0, top - 200))
	skip_rect = Rect2(sp(screen.x / 2 - SIDE_MARGIN - 110, -screen.y / 2 + 70), Vector2(110, 44))
	queue_redraw()


func set_running(shown: bool) -> void:
	running_visible = shown
	for n in [distance_label, score_label, ball_icon, ball_label]:
		n.visible = shown
	corn_label.visible = shown and corn_visible and life_system and not underworld_visible
	corn_icon.visible = corn_label.visible
	queue_redraw()


func set_stats(metres: int, score: int, multiplier: int, word: String) -> void:
	distance_label.text = "%d M" % metres
	score_label.text = L.t("%d pts", [score]).to_upper()
	multiplier_label.text = ("%s ×%d" % [L.t(word), multiplier]) if multiplier > 1 else ""


func set_life_system(enabled: bool) -> void:
	life_system = enabled
	set_corn_visible(corn_visible)
	soul_icon.visible = underworld_visible and enabled
	if enabled and underworld_visible:
		soul_display = 0.0
	queue_redraw()


func set_corn(count: int) -> void:
	corn_label.text = str(count)
	queue_redraw()


func set_corn_visible(shown: bool) -> void:
	corn_visible = shown
	corn_label.visible = running_visible and shown and life_system and not underworld_visible
	corn_icon.visible = corn_label.visible
	queue_redraw()


func flash_corn_damage() -> void:
	corn_flash = 0.8


func show_corn_pickup(origin: Vector2) -> void:
	var target := corn_icon.position + corn_icon.size * 0.5
	_pickup_dust(origin, target, Color("fff1a2"), Color("dba42d"), func(): corn_pickup_flash = 1.0)


func set_ball(holding: bool, recharge: float) -> void:
	ball_icon.modulate.a = 1.0 if holding else 0.3
	ball_label.text = "" if is_nan(recharge) else ("%.1fs" % recharge)


func set_day(day: int, phase: String) -> void:
	day_label.text = L.t("DAY %d %s  ·  %s", [day, String(MayaDays.sign_for(day)[0]).to_upper(), L.t(phase)])


func show_banner(title: String, subtitle: String, duration := 2.4) -> void:
	banner_title.text = title
	banner_subtitle.text = subtitle
	if _banner_tween and _banner_tween.is_valid():
		_banner_tween.kill()
	banner_title.modulate.a = 0
	banner_subtitle.modulate.a = 0
	_banner_tween = create_tween().set_parallel()
	for n in [banner_title, banner_subtitle]:
		_banner_tween.tween_property(n, "modulate:a", 1.0, 0.2)
		_banner_tween.tween_property(n, "modulate:a", 0.0, 0.5).set_delay(0.2 + duration)


func show_underworld(needed: int) -> void:
	underworld_visible = true
	set_corn_visible(false)
	rings_needed = needed
	rings_scored = 0
	soul = 1
	soul_display = 0.0
	soul_reveal = 0.0
	rings_revealed = 0
	altimeter["visible"] = false
	ring_instructions.hide()
	soul_icon.visible = life_system
	soul_flash = 0.0
	queue_redraw()


func hide_underworld() -> void:
	underworld_visible = false
	set_corn_visible(true)
	altimeter["visible"] = true
	ring_instructions.visible = false
	soul_icon.hide()
	queue_redraw()


func flash_ring_instructions() -> void:
	if _instructions_tween and _instructions_tween.is_valid():
		_instructions_tween.kill()
	ring_instructions.text = L.t("Shoot the ball through the holes to leave")
	ring_instructions.modulate.a = 0.0
	ring_instructions.show()
	_instructions_tween = create_tween()
	_instructions_tween.tween_property(ring_instructions, "modulate:a", 1.0, 0.18)
	_instructions_tween.tween_interval(1.7)
	_instructions_tween.tween_property(ring_instructions, "modulate:a", 0.0, 0.4)
	_instructions_tween.tween_callback(ring_instructions.hide)


func show_ring_feedback(count: int, needed: int, points: int) -> void:
	if _ring_tween and _ring_tween.is_valid():
		_ring_tween.kill()
	ring_feedback.text = "%d/%d!  +%d" % [count, needed, points]
	ring_feedback.modulate.a = 1.0
	ring_feedback.scale = Vector2.ONE * 0.35
	ring_feedback.show()
	_ring_tween = create_tween()
	_ring_tween.tween_property(ring_feedback, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_ring_tween.tween_interval(0.55)
	_ring_tween.tween_property(ring_feedback, "modulate:a", 0.0, 0.25)
	_ring_tween.tween_callback(ring_feedback.hide)


## A short victory beat at centre screen, before Axel launches from Xibalba.
func show_ballgame_won() -> void:
	if _ring_tween and _ring_tween.is_valid():
		_ring_tween.kill()
	ring_feedback.text = L.t("BALLGAME WON!")
	ring_feedback.modulate.a = 1.0
	ring_feedback.scale = Vector2.ONE * 0.35
	ring_feedback.show()
	_ring_tween = create_tween()
	_ring_tween.tween_property(ring_feedback, "scale", Vector2.ONE * 1.08, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_ring_tween.tween_property(ring_feedback, "scale", Vector2.ONE, 0.20).set_trans(Tween.TRANS_SINE)
	_ring_tween.tween_interval(0.73)
	_ring_tween.tween_property(ring_feedback, "modulate:a", 0.0, 0.30)
	_ring_tween.tween_callback(ring_feedback.hide)


## A burst of spirit dust travels from the pickup's screen position to the soul medallion.
func show_soul_pickup(origin: Vector2) -> void:
	var target := soul_icon.position + soul_icon.size * 0.5
	_pickup_dust(origin, target, Color("baffed"), Color("63e1dd"), func(): soul_pickup_flash = 1.0)


func _pickup_dust(origin: Vector2, target: Vector2, bright: Color, dark: Color, on_arrival: Callable) -> void:
	for i in 16:
		var dust := ColorRect.new()
		dust.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dust.size = Vector2.ONE * (4.0 if i % 3 else 6.0)
		dust.color = bright if i % 2 else dark
		dust.position = origin
		add_child(dust)
		var angle := TAU * float(i) / 16.0
		var puff := origin + Vector2(cos(angle), sin(angle)) * randf_range(18.0, 42.0)
		var drift := Vector2(randf_range(-67.0, 67.0), -70.0)
		var flight := randf_range(0.48, 0.78)
		var tw := dust.create_tween()
		tw.tween_property(dust, "position", puff, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_method(func(t: float): dust.position = puff.lerp(target, t) + drift * sin(t * PI), 0.0, 1.0, flight).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_callback(func():
			on_arrival.call()
			dust.queue_free())


func set_soul(value: float) -> void:
	soul = value


func flash_soul_damage() -> void:
	soul_flash = 0.8


func set_rings_scored(n: int) -> void:
	rings_scored = n


func update_altimeter(player_y: float, ball_y: float, camera_y: float) -> void:
	altimeter["player"] = player_y
	altimeter["ball"] = ball_y
	altimeter["camera"] = camera_y


func set_ball_arrow(screen_x: float) -> void:
	ball_arrow_x = screen_x


func set_warnings(ys: Array) -> void:
	warnings = ys


func hide_transient_announcements() -> void:
	for tween in [_banner_tween, _ring_tween, _instructions_tween]:
		if tween and tween.is_valid():
			tween.kill()
	banner_title.modulate.a = 0.0
	banner_subtitle.modulate.a = 0.0
	ring_feedback.hide()
	ring_instructions.hide()


func clear_for_game_over() -> void:
	set_running(false)
	hide_tutorial()
	multiplier_label.text = ""
	underworld_visible = false
	ring_instructions.visible = false
	soul_icon.hide()
	ring_feedback.hide()
	banner_title.modulate.a = 0
	banner_subtitle.modulate.a = 0
	warnings = []
	ball_arrow_x = NAN


# MARK: Tutorial

func show_tutorial(step: int, of: int, title: String, hint: String, side: int) -> void:
	tutorial_root.visible = true
	tutorial_step.text = L.t("STEP %d OF %d", [step, of])
	tutorial_title.text = title
	tutorial_hint.text = hint
	tutorial_side = side
	tutorial_root.modulate.a = 0
	create_tween().tween_property(tutorial_root, "modulate:a", 1.0, 0.2)
	pulse()


func hide_tutorial() -> void:
	tutorial_side = 0
	var tw := create_tween()
	tw.tween_property(tutorial_root, "modulate:a", 0.0, 0.2)
	tw.tween_callback(func(): tutorial_root.visible = false)


func pulse() -> void:
	tutorial_pulse = 1.0


func is_on_skip(p: Vector2) -> bool:
	return tutorial_root.visible and skip_rect.grow(12).has_point(p)


# MARK: Drawing

func _process(delta: float) -> void:
	_clock += delta
	if underworld_visible:
		soul_reveal += delta
		if rings_revealed < rings_needed and soul_reveal >= 0.12 + rings_revealed * 0.23:
			Sfx.play("pop%d" % (1 + rings_revealed % 3), 0.6)
			rings_revealed += 1
	soul_display = move_toward(soul_display, clampf(soul, 0.0, 1.0), delta * 1.5)
	soul_flash = maxf(0.0, soul_flash - delta)
	corn_flash = maxf(0.0, corn_flash - delta)
	corn_pickup_flash = maxf(0.0, corn_pickup_flash - delta * 2.0)
	soul_pickup_flash = maxf(0.0, soul_pickup_flash - delta * 2.0)
	tutorial_pulse = maxf(0, tutorial_pulse - delta * 3)
	queue_redraw()


func _draw() -> void:
	var left := -screen.x / 2 + SIDE_MARGIN + 30
	var top := screen.y / 2
	if running_visible:
		for item in [distance_label, score_label]:
			var label_width: float = item.label_settings.font.get_string_size(item.text, HORIZONTAL_ALIGNMENT_LEFT, -1, item.label_settings.font_size).x
			var tab_width := maxf(120.0, label_width + 38.0)
			draw_texture_rect(Art.tex("ui-stone/button-secondary"), Rect2(Vector2(-18, item.position.y + item.size.y / 2.0 - 22), Vector2(tab_width + 18, 44)), false)
	if corn_label.visible:
		var center := sp(18, top - 42)
		var color := Color.WHITE.lerp(Color("ff9f74"), corn_flash)
		if corn_pickup_flash > 0.0:
			color = color.lerp(Color("fff3a1"), corn_pickup_flash)
		draw_texture_rect(Art.tex("ui-stone/button-secondary"), Rect2(center - Vector2(52, 24), Vector2(104, 48)), false, color)
	if running_visible and altimeter["visible"]:
		var bottom := -screen.y / 2 + 40
		var height := screen.y - 150
		var ax := left - 30
		draw_rect(Rect2(sp(ax - 3, bottom + height), Vector2(6, height)), Color(1, 1, 1, 0.25))
		var win_h := height * minf(1, T.VIEW_HEIGHT / T.WORLD_HEIGHT)
		var cam_y := bottom + height * clampf(float(altimeter["camera"]) / T.WORLD_HEIGHT, 0, 1)
		var win := Rect2(sp(ax - 9, cam_y + win_h / 2), Vector2(18, win_h))
		draw_rect(win, Color(1, 1, 1, 0.18))
		draw_rect(win, Color(1, 1, 1, 0.5), false, 1.5)
		var ball_y: float = altimeter["ball"]
		if not is_nan(ball_y):
			var by := bottom + height * clampf(ball_y / T.WORLD_HEIGHT, 0, 1)
			draw_circle(sp(ax + 10, by), 5.5, Color.BLACK)
			draw_circle(sp(ax + 10, by), 4.5, Color.WHITE)
		var py := bottom + height * clampf(float(altimeter["player"]) / T.WORLD_HEIGHT, 0, 1)
		draw_circle(sp(ax, py), 7, Color.BLACK)
		draw_circle(sp(ax, py), 6, Color(1, 0.8, 0.1))

	if underworld_visible and life_system:
		var c := sp(0, top - 80)
		var track := Rect2(c - Vector2(169, 23), Vector2(301, 46))
		var track_style := StyleBoxFlat.new()
		track_style.bg_color = Color("242025")
		track_style.border_color = Color("e9c18c").lerp(Color("d2ffef"), soul_pickup_flash)
		track_style.set_border_width_all(3)
		track_style.set_corner_radius_all(23)
		draw_style_box(track_style, track)
		var fill := clampf(soul_display, 0.0, 1.0) * 239.0
		var liquid_color := LOW_SOUL if soul < 0.3 or (soul_flash > 0.0 and fposmod(soul_flash, 0.24) > 0.09) else SOUL_COLOR
		if fill > 1.0:
			var edge := -122.0 + fill
			var points := PackedVector2Array([c + Vector2(-145, -18), c + Vector2(edge, -18)])
			for row in range(1, 13):
				var y := -18.0 + row * 3.0
				var wave := sin(y * 0.25 + _clock * 8.0) * minf(fill * 0.4, 5.0)
				points.append(c + Vector2(clampf(edge + wave, -123.0, 117.0), y))
			points.append(c + Vector2(-145, 18))
			draw_colored_polygon(points, liquid_color)
			for i in 16:
				var offset := fposmod(_clock * 26.0 + i * 19.0, 239.0)
				if offset < fill - 5.0:
					var glint := c + Vector2(-122.0 + offset, sin(_clock * 3.0 + i) * 12.5)
					draw_circle(glint, 1.6, Color(0.94, 1, 1, 0.45 + 0.35 * sin(_clock * 4.0 + i)))
			for i in 6:
				var drift := fposmod(_clock * 20.0 + i * 5.0, 30.0)
				if edge + drift < 128.0:
					draw_circle(c + Vector2(edge + drift, sin(i * 2.3 + _clock * 5.0) * 15.0), 1.8, Color(0.7, 1.0, 0.98, 1.0 - drift / 30.0))
		var medallion := c + Vector2(-145, 0)
		draw_circle(medallion, 21, Color("352719"))
		draw_circle(medallion, 18, Color("212332").lerp(liquid_color, soul_display * 0.5))
		draw_arc(medallion, 20, PI, TAU, 26, Color("ffe0a2"), 2.0, true)
	if underworld_visible:
		for i in rings_needed:
			var reveal := clampf((soul_reveal - 0.12 - i * 0.23) / 0.21, 0.0, 1.0)
			if reveal <= 0.0:
				continue
			var px := (float(i) - float(rings_needed - 1) / 2) * 34
			var center := sp(px, top - (126.0 if life_system else 80.0))
			var lit := i < rings_scored
			var radius := 14.0 * (1.0 - pow(1.0 - reveal, 3.0) + sin(reveal * PI) * 0.15)
			if lit:
				draw_circle(center, radius * 0.6, Color("48b8ae"))
			var tint := Color.WHITE if lit else Color(0.83, 0.72, 0.46)
			tint.a = reveal
			draw_texture_rect(Art.tex("ui-stone/ring"), Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, tint)

	if not is_nan(ball_arrow_x):
		var ax2 := clampf(ball_arrow_x, -screen.x / 2 + 30, screen.x / 2 - 30)
		var tip := sp(ax2, screen.y / 2 - 22)
		var pts := PackedVector2Array([tip + Vector2(0, -12), tip + Vector2(-11, 8), tip + Vector2(11, 8)])
		draw_colored_polygon(pts, Color.WHITE)
		draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[0]]), Color.BLACK, 2)

	for wy in warnings:
		var yy := clampf(float(wy), -screen.y / 2 + 40, screen.y / 2 - 40)
		var cc := sp(screen.x / 2 - SIDE_MARGIN - 40, yy)
		var pulse_scale := 1.0 + 0.15 * absf(sin(_clock * 13))
		var tri := PackedVector2Array([cc + Vector2(0, -30) * pulse_scale, cc + Vector2(-28, 20) * pulse_scale,
			cc + Vector2(28, 20) * pulse_scale])
		draw_colored_polygon(tri, Color(0.95, 0.15, 0.1))
		draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), Color.WHITE, 3)
		draw_string(Art.title_font, cc + Vector2(-6, 14) * pulse_scale, "!", HORIZONTAL_ALIGNMENT_LEFT, -1, int(34 * pulse_scale))

	if tutorial_root.visible:
		var a := tutorial_root.modulate.a
		var card := Rect2(sp(-330, top - 92), Vector2(660, 140))
		draw_rect(card, Color(0.06, 0.04, 0.14, 0.72 * a))
		draw_rect(card, Color(1, 0.86, 0.16, 0.6 * a), false, 2)
		if tutorial_side != 0:
			var half := Rect2(Vector2(0 if tutorial_side < 0 else screen.x / 2, 0), Vector2(screen.x / 2, screen.y))
			draw_rect(half, Color(1, 1, 1, (0.08 + 0.12 * tutorial_pulse) * a))
			draw_rect(half.grow(-6), Color(1, 0.86, 0.16, (0.4 + 0.4 * tutorial_pulse) * a), false, 4)
		draw_rect(skip_rect, Color(0, 0, 0, 0.45 * a))
		draw_rect(skip_rect, Color(1, 1, 1, 0.6 * a), false, 2)
		draw_string(Art.body_font, skip_rect.position + Vector2(0, 30), L.t("SKIP  ›"), HORIZONTAL_ALIGNMENT_CENTER, skip_rect.size.x, 20, Color(1, 1, 1, a))


func _draw_ellipse(center: Vector2, radii: Vector2, color: Color, filled: bool) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		var t := TAU * i / 24.0
		pts.append(center + Vector2(cos(t) * radii.x, sin(t) * radii.y))
	if filled:
		draw_colored_polygon(pts, color)
	else:
		pts.append(pts[0])
		draw_polyline(pts, color, 3)
