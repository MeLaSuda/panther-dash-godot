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
var multiplier_label: Label
var day_label: Label
var ball_icon: TextureRect
var ball_label: Label
var banner_title: Label
var banner_subtitle: Label
var soul_label: Label
var _banner_tween: Tween

var running_visible := false
var underworld_visible := false
var soul := 1.0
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
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	distance_label = _add(Art.label("", 30, Art.WHITE, true, -1))
	score_label = _add(Art.label("", 22, Art.WHITE, true, -1))
	multiplier_label = _add(Art.label("", 30, Color(1, 0.85, 0.2), true, 1))
	day_label = _add(Art.label("", 18, Color(1, 0.88, 0.55), true, -1))
	ball_label = _add(Art.label("", 16, Art.WHITE, true, 1))
	ball_icon = TextureRect.new()
	ball_icon.texture = Art.tex("ball")
	ball_icon.size = Vector2(33, 33)
	ball_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ball_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ball_icon)
	banner_title = _add(Art.label("", 54, Color(0.6, 0.95, 1), true, 0))
	banner_subtitle = _add(Art.label("", 22, Art.WHITE, true, 0))
	banner_title.modulate.a = 0
	banner_subtitle.modulate.a = 0
	soul_label = _add(Art.label(L.t("SOUL"), 16, SOUL_COLOR, true, 1))
	soul_label.visible = false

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
	Art.place_label(distance_label, sp(left + 20, top - 38))
	Art.place_label(score_label, sp(left + 20, top - 72))
	Art.place_label(day_label, sp(left + 20, top - 104))
	Art.place_label(multiplier_label, sp(right, top - 38))
	ball_icon.position = sp(right - 10, top - 76) - ball_icon.size / 2
	Art.place_label(ball_label, sp(right - 32, top - 76))
	Art.place_label(banner_title, sp(0, 60))
	Art.place_label(banner_subtitle, sp(0, 12))
	Art.place_label(soul_label, sp(-144, top - 80))
	Art.place_label(tutorial_step, sp(0, top - 120))
	Art.place_label(tutorial_title, sp(0, top - 160))
	Art.place_label(tutorial_hint, sp(0, top - 200))
	skip_rect = Rect2(sp(screen.x / 2 - SIDE_MARGIN - 110, -screen.y / 2 + 70), Vector2(110, 44))
	queue_redraw()


func set_running(shown: bool) -> void:
	running_visible = shown
	for n in [distance_label, score_label, multiplier_label, ball_icon, ball_label, day_label]:
		n.visible = shown
	queue_redraw()


func set_stats(metres: int, score: int, multiplier: int, word: String) -> void:
	distance_label.text = "%d m" % metres
	score_label.text = L.t("%d pts", [score])
	multiplier_label.text = ("%s ×%d" % [L.t(word), multiplier]) if multiplier > 1 else ""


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
	rings_needed = needed
	rings_scored = 0
	soul = 1
	altimeter["visible"] = false
	soul_label.visible = true
	queue_redraw()


func hide_underworld() -> void:
	underworld_visible = false
	altimeter["visible"] = true
	soul_label.visible = false
	queue_redraw()


func set_soul(value: float) -> void:
	soul = value
	soul_label.label_settings = Art.label_settings(16, LOW_SOUL if soul < 0.3 else SOUL_COLOR, true)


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


func clear_for_game_over() -> void:
	multiplier_label.text = ""
	underworld_visible = false
	soul_label.visible = false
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
	tutorial_pulse = maxf(0, tutorial_pulse - delta * 3)
	queue_redraw()


func _draw() -> void:
	var left := -screen.x / 2 + SIDE_MARGIN + 30
	var top := screen.y / 2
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

	if underworld_visible:
		var c := sp(0, top - 80)
		var track := Rect2(c - Vector2(132, 9), Vector2(264, 18))
		draw_rect(track, Color(0, 0, 0, 0.5))
		draw_rect(track, Color(1, 1, 1, 0.6), false, 2)
		var fill := clampf(soul, 0, 1) * 256
		draw_rect(Rect2(c - Vector2(128, 5), Vector2(fill, 10)), LOW_SOUL if soul < 0.3 else SOUL_COLOR)
		for i in rings_needed:
			var px := (float(i) - float(rings_needed - 1) / 2) * 26
			var center := sp(px, top - 112)
			var lit := i < rings_scored
			_draw_ellipse(center, Vector2(7, 13), Color(0.35, 0.95, 0.85) if lit else Color(0, 0, 0, 0.4), true)
			_draw_ellipse(center, Vector2(7, 13), Color(0.75, 0.72, 0.58), false)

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
