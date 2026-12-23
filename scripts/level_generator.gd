class_name LevelGenerator
extends RefCounted
## Lays out the level ahead of the camera in patterns (LevelGenerator.swift). Above, patterns use the full
## height of the sky; in Xibalba they fit inside the cave and always include ballgame rings.

var world: Node2D
var entities: Array = []
var next_x := INF
var realm := T.ABOVE
var patterns_since_ring := 0
var next_quetzal_x := INF
## Quetzals aren't offered during the tutorial or a rush; during a rush only maize appears.
var allow_quetzal := true
var bonus_mode := false
var next_group := 1
var group_remaining := {}
var group_info := {}
var alien_review_count := 0
var skull_review_pending := true
var opening_alien_pending := false

var bottom: float:
	get: return T.floor_of(realm) + 45
var top: float:
	get: return T.ceiling_of(realm) - 45


func _init(w: Node2D) -> void:
	world = w


func start(at_x: float, r: int, lead_with_alien := false) -> void:
	realm = r
	alien_review_count = 0
	skull_review_pending = true
	opening_alien_pending = lead_with_alien and r == T.ABOVE
	next_x = at_x
	patterns_since_ring = 1
	next_quetzal_x = at_x + T.QUETZAL_EVERY_METRES * T.PIXELS_PER_METRE * 0.7


## Stop spawning and fade out everything currently placed.
func clear() -> void:
	for e in entities:
		if not is_instance_valid(e):
			continue
		var entity: Entity = e
		entity.is_live = false
		var tw := entity.create_tween()
		tw.tween_property(entity, "modulate:a", 0.0, 0.3)
		tw.tween_callback(entity.queue_free)
	entities.clear()
	next_x = INF


## `difficulty` runs from 0 (start) to 1 (full speed, dense hazards).
func update(view_left: float, view_right: float, difficulty: float) -> void:
	var guard := 0
	while next_x < view_right + 400 and guard < 12:
		guard += 1
		var before := next_x
		var width := _spawn_above(next_x, difficulty) if realm == T.ABOVE else _spawn_underworld(next_x, difficulty)
		var gap_scale := 1.0 - 0.4 * difficulty
		next_x = before + maxf(width, 60.0) + randf_range(T.MIN_GAP, T.MAX_GAP) * gap_scale
	var kept := []
	for e in entities:
		if not is_instance_valid(e):
			continue
		var entity: Entity = e
		if entity.x + entity.extent < view_left - 300 or entity.y < T.UNDERWORLD_BASE - 300:
			entity.queue_free()
			continue
		kept.append(entity)  # scored rings and hoops stay visible until they scroll away
	entities = kept


func add(entity: Entity, x: float, y: float) -> void:
	entity.x = x
	entity.y = y
	entity.base_y = y
	world.add_child(entity)
	entities.append(entity)


# MARK: Above

func _spawn_above(x: float, difficulty: float) -> float:
	if bonus_mode:
		return _maize_pattern(x)
	if opening_alien_pending:
		opening_alien_pending = false
		alien_review_count = 1
		var walker := Entity.walker(true)
		walker.shots_left = 2
		add(walker, x, T.floor_of(realm) + T.WALKER_FOOT_DEPTH * T.WALKER_SCALE - 2)
		return 360.0
	if Background.MIDDAY_ART_REVIEW and skull_review_pending:
		skull_review_pending = false
		add(Entity.mine(), x, bottom)
		add(Entity.mine(), x + 250, bottom + 180)
		return 480.0
	if Background.MIDDAY_ART_REVIEW and alien_review_count < 2 and _live_aliens() < 2:
		var walker := Entity.walker(alien_review_count == 0)
		alien_review_count += 1
		walker.shots_left = 2
		add(walker, x, T.floor_of(realm) + T.WALKER_FOOT_DEPTH * T.WALKER_SCALE - 2)
		return 360.0
	if allow_quetzal and x >= next_quetzal_x:
		next_quetzal_x = x + T.QUETZAL_EVERY_METRES * T.PIXELS_PER_METRE * randf_range(0.75, 1.3)
		add(Entity.quetzal(), x + 120, (bottom + top) / 2)
		return 360.0
	var aliens := _maybe_aliens(x, difficulty)
	if aliens > 0:
		return aliens
	var roll := randf()
	if roll < 0.15 + 0.15 * difficulty:
		return _mine_wall(x, difficulty)
	if roll < 0.55:
		return _mine_scatter(x, difficulty)
	if roll < 0.82:
		return _maize_pattern(x)
	return _hoop(x)


func _live_aliens() -> int:
	var n := 0
	for e in entities:
		if is_instance_valid(e) and e.is_live and e.is_alien:
			n += 1
	return n


## Aliens sometimes take the place of a helmet pattern. Never more than two shooters, only one flyer.
## Returns the width used, or 0 for none.
func _maybe_aliens(x: float, difficulty: float) -> float:
	var metres := difficulty * T.FULL_DIFFICULTY_METRES
	if metres < T.walker_from_metres or _live_aliens() >= 2:
		return 0.0
	var chance := minf(0.4, 0.14 + 0.22 * difficulty) * T.ALIEN_RATE
	if randf() >= chance:
		return 0.0
	var flyer_around := false
	for e in entities:
		if is_instance_valid(e) and e.is_live and e.kind == Entity.Kind.FLYER:
			flyer_around = true
	if metres >= T.flyer_from_metres and not flyer_around and randf() < 0.5:
		return _flyer(x)
	return _walkers(x, difficulty)


func _walkers(x: float, difficulty: float) -> float:
	var count := 2 if difficulty > 0.6 and randf() < 0.4 else 1
	count = mini(count, 2 - _live_aliens())
	var spacing := 520.0
	var foot_y := T.floor_of(realm) + T.WALKER_FOOT_DEPTH * T.WALKER_SCALE - 2
	for i in count:
		var w := Entity.walker(randf() < 0.45)
		w.shots_left = 3 if difficulty > 0.6 else 2
		add(w, x + i * spacing, foot_y)
	var width := (count - 1) * spacing + 360.0
	if difficulty > 0.5:
		for i in 3:
			add(Entity.mine(), x + 120 + i * width / 3.0, randf_range(bottom + 360, top))
	return width


func _flyer(x: float) -> float:
	var f := Entity.flyer()
	f.shots_left = 3
	add(f, x, (bottom + top) / 2)
	var y := randf_range(bottom + 80, top - 80)
	for i in 6:
		add(Entity.maize(), x + 300 + i * 55, y)
	return 700.0


## A full-height column of helmets with one gap. Fly to the gap, or blast your own.
func _mine_wall(x: float, difficulty: float) -> float:
	var spacing := 104.0
	var slots := int((top - bottom) / spacing) + 1
	var gap_size := 2 if difficulty > 0.6 else 3
	var gap_start := randi_range(0, slots - gap_size)
	var slides := difficulty > 0.45 and randf() < 0.5 * T.MOVING_MINES
	var ph := randf_range(0, TAU)
	for slot in slots:
		if slot >= gap_start and slot < gap_start + gap_size:
			continue
		var m := Entity.mine()
		if slides:
			m.bob = 90
			m.bob_speed = 1.6
			m.phase = ph
		add(m, x, bottom + slot * spacing)
	return 120.0


## Helmets sprinkled through a block of sky.
func _mine_scatter(x: float, difficulty: float) -> float:
	var width := 800.0
	var count := 5 + int(difficulty * 7)
	var bob_chance := clampf((difficulty - 0.15) * 0.9, 0, 0.7) * T.MOVING_MINES
	var drift_chance := 0.25 * T.MOVING_MINES if difficulty > 0.5 else 0.0
	var placed := []
	for i in count:
		for attempt in 6:
			var p := Vector2(x + randf_range(0, width), randf_range(bottom, top))
			var ok := true
			for q in placed:
				if (q as Vector2).distance_to(p) <= 150:
					ok = false
					break
			if ok:
				placed.append(p)
				var m := Entity.mine()
				if randf() < bob_chance:
					m.bob = randf_range(50, 120)
					m.bob_speed = randf_range(1.5, 3)
					m.phase = randf_range(0, TAU)
				if randf() < drift_chance:
					m.velocity.x = -randf_range(60, 160)
				add(m, p.x, p.y)
				break
	return width


func _maize_trail(x: float) -> float:
	var count := 10
	var spacing := 55.0
	var amplitude := randf_range(40, 170)
	var base := randf_range(bottom + amplitude, top - amplitude)
	for i in count:
		var t := float(i) / float(count - 1)
		add(Entity.maize(), x + i * spacing, base + sin(t * PI * 2) * amplitude)
	return count * spacing


func _maize_pattern(x: float) -> float:
	var roll := randf()
	if roll < 0.25:
		return _maize_trail(x)
	var pattern: Dictionary
	if roll < 0.45:
		pattern = MaizePatterns.block(randi_range(4, 9), randi_range(2, 4))
	elif roll < 0.72:
		pattern = MaizePatterns.shape()
	else:
		pattern = MaizePatterns.word(MaizePatterns.random_word())
	return _place(pattern, x)


func _place(pattern: Dictionary, x: float) -> float:
	var cell := 34.0
	var height := (MaizePatterns.height_of(pattern) - 1) * cell
	var top_y := randf_range(bottom + height, maxf(bottom + height, top))
	var cs := MaizePatterns.cells(pattern)
	var g := next_group
	next_group += 1
	group_remaining[g] = cs.size()
	group_info[g] = [pattern["name"], cs.size()]
	for c in cs:
		var m := Entity.maize()
		m.group = g
		add(m, x + c.x * cell, top_y - c.y * cell)
	return MaizePatterns.width_of(pattern) * cell


## Call when a maize is collected. If it was the last of its pattern, returns [name, count]; else [].
func maize_collected(maize: Entity) -> Array:
	if maize.group == 0 or not group_remaining.has(maize.group):
		return []
	var remaining: int = group_remaining[maize.group]
	if remaining <= 1:
		group_remaining.erase(maize.group)
		var info: Array = group_info.get(maize.group, [])
		group_info.erase(maize.group)
		return info
	group_remaining[maize.group] = remaining - 1
	return []


func _hoop(x: float) -> float:
	var y := randf_range(bottom + 120, top - 80)
	add(Entity.hoop(), x, y)
	for i in range(1, 4):
		add(Entity.maize(), x + 60 + i * 50, y)
	return 260.0


# MARK: Xibalba

func _spawn_underworld(x: float, difficulty: float) -> float:
	if patterns_since_ring >= 2:
		patterns_since_ring = 0
		return _ring(x)
	patterns_since_ring += 1
	var roll := randf()
	if roll < 0.25:
		return _ring(x)
	if roll < 0.5:
		return _stalactites(x, difficulty)
	if roll < 0.7:
		return _serpent(x)
	if roll < 0.86:
		return _skulls(x, difficulty)
	return _wisp_trail(x)


func _ring(x: float) -> float:
	var y := randf_range(bottom + 70, top - 70)
	add(Entity.ring(), x, y)
	for i in range(1, 3):
		add(Entity.wisp(), x + 90 + i * 55, y + randf_range(-60, 60))
	patterns_since_ring = 0
	return 260.0


func _stalactites(x: float, difficulty: float) -> float:
	var count := 2 + int(difficulty * 3) + randi_range(0, 1)
	var offset := 0.0
	for i in count:
		add(Entity.stalactite(), x + offset, T.ceiling_of(realm) + 40)
		offset += randf_range(150, 240)
	return offset


func _serpent(x: float) -> float:
	var middle := (T.floor_of(realm) + T.ceiling_of(realm)) / 2
	var s := Entity.serpent(T.SERPENT_LENGTH)
	add(s, x, middle)
	for i in 3:
		add(Entity.wisp(), x + 140 + i * 120, randf_range(bottom + 30, top - 30))
	return s.extent + 60


func _skulls(x: float, difficulty: float) -> float:
	var count := 2 + int(difficulty * 2)
	for i in count:
		add(Entity.skull(), x + i * 300, randf_range(bottom + 60, top - 60))
	return count * 300.0


func _wisp_trail(x: float) -> float:
	var count := 6
	var base := randf_range(bottom + 80, top - 80)
	for i in count:
		var t := float(i) / float(count - 1)
		add(Entity.wisp(), x + i * 55, base + sin(t * PI * 2) * 60)
	return count * 55.0
