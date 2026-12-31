extends SceneTree
## Exercise actual map hit regions and press/release handling. Advance the
## production frame loop in fixed increments to avoid wall-clock races.
const Geo = preload("res://geography.gd")
const War = preload("res://war.gd")
const March = preload("res://march.gd")
const Contact = preload("res://encounters.gd")
var path := "user://overland-test-%d-%d.save" % [OS.get_process_id(), Time.get_ticks_usec()]
var m
var clicks := 0


func _initialize() -> void:
	if not OS.is_debug_build() or DisplayServer.get_name() != "headless":
		quit(1)
		return
	_run.call_deferred()


func _run():
	var ok = await _controls()
	if ok:
		ok = await _overview()
	if ok:
		ok = await _bandits()
	if ok:
		ok = await _caravan()
	await _detach()
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	if ok:
		print("PASS  Overland · %d clicks, zoom, pan, orders, clock, keyboard, halt, pursuit, caravan trade, roadblock and saves" % clicks)
	quit(0 if ok else 1)


func _detach():
	if is_instance_valid(m):
		m.queue_free()
		await process_frame


func _attach(resume := false):
	await _detach()
	if not resume and FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	m = load("res://main.tscn").instantiate()
	m.save_path = path
	m.muted = true
	m.mixer.mute(true)
	if not resume:
		m.game._seed = 39
		m.game.war = War.fresh(39)
	root.add_child(m)
	m.set_process(false)
	await _draw_map()
	return m.modal.is_empty() and not m.atlas.running and not m.save_failed


func _draw_map():
	m._process(0.0)
	await process_frame
	await process_frame


func _button(at: Vector2, which: MouseButton, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.button_index = which
	event.pressed = down
	event.factor = 1.0
	m._input(event)


func _tap(at: Vector2, which: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	_button(at, which, true)
	_button(at, which, false)
	clicks += 1


func _key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		m._input(event)


# Some banners overlap their labels. The point must actually belong to
# the requested enabled region when all visible layers are hit-tested.
func _click(key: String):
	await _draw_map()
	for r in m.atlas.regions:
		if r.key != key or not r.enabled:
			continue
		for fraction in [Vector2(0.5, 0.5), Vector2(0.25, 0.5), Vector2(0.75, 0.5), Vector2(0.5, 0.25)]:
			var point: Vector2 = r.rect.position + r.rect.size * fraction
			var hit: Dictionary = m._area(point)
			if hit.get("key") == key and hit.enabled:
				_tap(point)
				return true
	push_error("No clickable region for " + key)
	return false


func _ground(near: Vector2) -> Vector2:
	for x in range(-50, 60, 20):
		for y in range(-50, 60, 20):
			var point := near + Vector2(x, y)
			var goal: Vector2 = m.atlas.world(point)
			if not m.atlas.MAP.has_point(point) or not m._area(point).is_empty() or Geo.speed(goal) == 0:
				continue
			if Geo.PLACES.any(func(site): return goal.distance_to(site) < 45):
				continue
			return point
	return Vector2.INF


func _advance_hour() -> bool:
	var before: int = m.game.war.hour
	for frame in 9:
		m._process(0.1)
		if m.game.war.hour != before:
			return m.game.war.hour == before + 1
	return false


func _controls():
	assert(await _attach())
	var a = m.atlas
	var g = m.game
	var initial: Vector2 = g.march.pos
	var at := Vector2(748, 476)
	var old_zoom: float = a.zoom
	var world_point: Vector2 = a.world(at)
	_tap(at, MOUSE_BUTTON_WHEEL_UP)
	assert(a.zoom > old_zoom and a.world(at).distance_to(world_point) < 0.01 and not a.follow)
	await _draw_map()
	var start := _ground(Vector2(780, 510))
	assert(start.is_finite())
	var center: Vector2 = a.center
	var drag := Vector2(71, -47)
	_button(start, MOUSE_BUTTON_LEFT, true)
	var motion := InputEventMouseMotion.new()
	motion.position = start + drag
	motion.relative = drag
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	m._input(motion)
	_button(motion.position, MOUSE_BUTTON_LEFT, false)
	assert(a.center.distance_to(center - drag / a.zoom) < 0.01)
	assert(not a.running and not g.march.moving and g.march.pos == initial)
	_key(KEY_F)
	assert(a.follow and a.center.distance_to(initial) < 0.01)
	await _draw_map()
	var first := _ground(Vector2(830, 550))
	assert(first.is_finite())
	var goal: Vector2 = a.world(first)
	_button(first, MOUSE_BUTTON_LEFT, true)
	assert(not g.march.moving and not a.running)
	_button(first, MOUSE_BUTTON_LEFT, false)
	clicks += 1
	assert(a.running and g.march.moving and g.march.path[-1] == goal and g.march.dest == -1)
	assert(_advance_hour() and g.march.pos != initial and not a.caught)
	_key(KEY_SPACE)
	assert(not a.running and g.march.moving and not _advance_hour())
	var halt_at: Vector2 = g.march.pos
	await _draw_map()
	var second := _ground(Vector2(365, 550))
	assert(second.is_finite())
	var changed: Vector2 = a.world(second)
	_tap(second)
	assert(a.running and changed != goal and g.march.path[-1] == changed and g.march.pos == halt_at)
	assert(_advance_hour())
	_key(KEY_SPACE)
	assert(not a.running and not m.save_failed)
	var order: Dictionary = g.march.duplicate(true)
	var world: Dictionary = g.war.duplicate(true)
	assert(await _attach(true))
	a = m.atlas
	g = m.game
	assert(g.march == order and g.war == world and a.destination == changed and not a.running)
	_key(KEY_SPACE)
	assert(_advance_hour() and g.march.pos != order.pos)
	assert(await _click("halt"))
	assert(not a.running and not g.march.moving and g.march.site == -1 and g.march.path.is_empty())
	halt_at = g.march.pos
	_key(KEY_SPACE)
	assert(a.running and _advance_hour() and g.march.pos == halt_at)
	_key(KEY_G)
	assert(m.modal == "war" and not a.running and not _advance_hour())
	_key(KEY_ESCAPE)
	assert(not m.modal and not a.running)
	await _draw_map()
	var next := _ground(Vector2(819, 574))
	assert(next.is_finite())
	_tap(next)
	assert(a.running and g.march.moving)
	_tap(next, MOUSE_BUTTON_RIGHT)
	assert(not a.running and not g.march.moving and g.march.pos == halt_at)
	return true


func _overview():
	assert(await _attach())
	var a = m.atlas
	assert(await _click("zoom/0"))
	assert(a.zoom == a.MIN_ZOOM and a.center == Vector2.ZERO and not a.follow)
	for corner in [Geo.ORIGIN, Geo.LIMIT]:
		assert(a.MAP.grow(0.01).has_point(a.screen(corner)))
	for point in Geo.PLACES:
		assert(a.MAP.has_point(a.screen(point)))
		assert(a.world(a.screen(point)).distance_to(point) < 0.01)
	await _draw_map()
	_key(KEY_F)
	assert(a.follow and a.center.distance_to(m.game.march.pos) < 0.01 and a.zoom > a.MIN_ZOOM)
	a.follow = false
	a.zoom = 0.82
	for i in Geo.PLACES.size():
		a.center = Geo.PLACES[i]
		a._bound()
		assert(await _click("site/%d" % i))
		assert(m.place == i and a.destination == Geo.PLACES[i])
		assert(a.MAP.has_point(a.screen(a.destination)))
	for corner in [Geo.ORIGIN, Geo.LIMIT]:
		a.center = corner
		a._bound()
		assert(a.world(a.MAP.position if corner == Geo.ORIGIN else a.MAP.end).distance_to(corner) < 0.01)
	_key(KEY_F)
	assert(m.game.war.hour == 0 and not m.game.march.moving)
	return true


func _bandits():
	assert(await _attach())
	var goal := _ground(Vector2(797, 593))
	assert(goal.is_finite())
	_tap(goal)
	assert(m.atlas.running and m.game.march.hours > 2)
	# Stage a resting band along the course. The live world clock and
	# interceptor must interrupt the player's march without a manual click.
	var id := -1
	for p in m.game.war.parties:
		if p.kind == "bandit":
			id = p.id
			p.pos = March.next_pos(m.game)
			p.wait = 4
			p.route = PackedVector2Array()
			break
	assert(id > 0 and _advance_hour())
	assert(m.atlas.caught and m.atlas.selected == id and not m.atlas.running)
	assert(m.game.march.moving and not m.save_failed)
	var stop: Vector2 = m.game.march.pos
	assert(await _attach(true))
	assert(m.atlas.caught and m.atlas.selected == id and m.game.march.pos == stop)
	_key(KEY_SPACE)
	_tap(goal, MOUSE_BUTTON_RIGHT)
	assert(not _advance_hour() and m.game.march.moving and m.atlas.caught)
	var food: int = m.game.food
	assert(await _click("contact/2"))
	assert(not m.atlas.caught and not m.atlas.running and m.game.food == food - m.game.roster.size())
	assert(m.game.contacts.parties[id] == m.game.war.hour + Contact.PARTY_COOLDOWN)
	_key(KEY_SPACE)
	assert(_advance_hour() and m.atlas.running and not m.atlas.caught and m.game.march.pos != stop)
	_tap(goal, MOUSE_BUTTON_RIGHT)
	assert(not m.game.march.moving)
	return true


func _caravan():
	assert(await _attach())
	# Send the Crown's grain train towards Stoneford. Keep nearby bandits
	# resting so the caravan reaches speaking distance during this test.
	var g = m.game
	var cart := {}
	for p in g.war.parties:
		if p.kind == "bandit":
			p.wait = 15
		if p.kind == "caravan" and p.faction == 0 and cart.is_empty():
			cart = p
	assert(not cart.is_empty())
	var origin: Vector2 = g.march.pos + Vector2(-257, 143)
	cart.pos = origin
	cart.target = 0
	cart.route = Geo.path(origin, Geo.PLACES[0])
	assert(await _click("party/%d" % cart.id))
	assert(m.atlas.selected == cart.id and not m.atlas.running)
	assert(await _click("pursue"))
	assert(m.atlas.running and m.atlas.chasing == cart.id)
	assert(_advance_hour() and cart.pos != origin)
	var first: Vector2 = cart.pos
	var saved_id: int = cart.id
	_key(KEY_SPACE)
	assert(await _attach(true))
	g = m.game
	cart = War.party(g.war, saved_id)
	assert(m.atlas.chasing == saved_id and m.atlas.selected == saved_id)
	_key(KEY_SPACE)
	assert(_advance_hour() and g.march.path[-1] == first)
	for hour in 10:
		if not m.atlas.running:
			break
		assert(_advance_hour())
	assert(not m.atlas.running and not g.march.moving and m.atlas.chasing == -1)
	assert(m.atlas.selected == cart.id and cart.pos.distance_to(g.march.pos) <= Contact.RANGE)
	var gold: int = g.gold
	var food: int = g.food
	assert(await _click("contact/0"))
	assert(g.gold == gold - 13 and g.food == food + 12 and not m.save_failed)
	assert(await _attach(true))
	assert(m.game.gold == gold - 13 and m.game.food == food + 12)
	assert(m.game.contacts.parties[cart.id] > m.game.war.hour)
	return true
