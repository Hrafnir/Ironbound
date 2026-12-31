extends SceneTree
## Test the hourly world clock without starting the map or a window.
const Campaign = preload("res://campaign.gd")
const March = preload("res://march.gd")
const Geo = preload("res://geography.gd")
const Strategy = preload("res://strategy.gd")
const War = preload("res://war.gd")
var path := "user://march-test-%d-%d.save" % [OS.get_process_id(), Time.get_ticks_usec()]


func _initialize() -> void:
	if not OS.is_debug_build() or DisplayServer.get_name() != "headless":
		quit(1)
		return
	var ok = _frontier() and _routes() and _hours() and _orders() and _costs() and _pacts() and _saves()
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	if ok:
		print("PASS  March · %d routes, wilderness, pursuit, waiting, mixed pace, payroll, pacts, freight, mid-route saves" % (Geo.PLACES.size() * (Geo.PLACES.size() - 1) * 3))
	quit(0 if ok else 1)


func _company():
	var g := Campaign.new()
	g.gold = 5000
	g.food = 500
	g.war = War.fresh(39)
	return g


func _frontier():
	assert(Geo.PLACES.size() == 40 and Geo.PLACES[0] == Vector2(1450,1005))
	assert(Geo.ORIGIN == Vector2(-3200,-1800) and Geo.SIZE == Vector2(6400,3600))
	assert(Geo.speed(Vector2.ZERO) > 0 and Geo.speed(Vector2(-1,-1)) > 0)
	assert(Geo.speed(Vector2(3050,1720)) == 0)
	for ford in Geo.FORDS:
		assert(Geo.speed(ford) == 1.0)
	for i in Geo.PLACES.size():
		var site: Vector2 = Geo.PLACES[i]
		assert(Geo.PLACES.count(site) == 1 and Geo.speed(site) > 0)
		if i >= 16:
			assert((site.x < 0) == (i < 32) and (site.y < 0) == (i >= 24))
	var g = _company()
	for dest in [16, 26, 33, 0]:
		var plan := March.plan(g, Geo.PLACES[dest], 2, dest)
		assert(plan.hours > 1 and not plan.short)
		assert(March.start(g, Geo.PLACES[dest], 2, dest).is_empty())
		for h in plan.hours:
			March.tick(g)
			if h == plan.hours / 2:
				assert(g.save_game(path))
				var loaded := Campaign.new()
				assert(loaded.load_game(path) and loaded.march == g.march)
				g = loaded
		assert(g.march.site == dest and g.march.pos == Geo.PLACES[dest])
		assert(g.strategy.position == dest and g.location == 0)
	return true


func _routes():
	var g = _company()
	for i in Geo.PLACES.size():
		g.strategy.position = i
		g.march = March.fresh(i)
		assert(March.valid(g.march))
		for j in Geo.PLACES.size():
			var goal: Vector2 = Geo.PLACES[j]
			if i == j:
				assert(March.plan(g, goal, 0, j).is_empty())
				continue
			var normal := 0
			for pace in 3:
				var plan := March.plan(g, goal, pace, j)
				assert(not plan.is_empty(), "No route %d → %d" % [i, j])
				assert(plan.path[0] == Geo.PLACES[i] and plan.path[-1] == goal)
				assert(plan.hours > 0 and plan.days == floori(plan.hours / 24.0))
				assert(plan.food == plan.meals * plan.days and plan.gold == g.wages() * plan.days + plan.toll)
				assert(not plan.short and (plan.toll > 0) == (pace == 1))
				if pace == 0:
					normal = plan.hours
				elif pace == 1:
					assert(plan.hours >= normal)
				else:
					assert(plan.hours <= normal and plan.healing == 0)
				if i >= 6 and j == Strategy.POSTS[i - 6].get("delivery", -1):
					var window: int = Strategy.POSTS[i - 6].time * 24
					print("Cargo %d → %d · %s · %d h / %d h" % [i, j, Strategy.PACES[pace], plan.hours, window])
					assert(plan.hours <= window)
				var route := March.fresh(i)
				route.merge({"path":plan.path, "steps":plan.steps, "pace":pace, "hours":plan.hours,
					"dest":j, "site":-1, "moving":true}, true)
				assert(March.valid(route), "Invalid route %d → %d" % [i, j])
	return true


func _hours():
	var g = _company()
	var expected: Dictionary = g.war.duplicate(true)
	for h in 22:
		War.tick(expected)
		assert(March.tick(g).is_empty())
	assert(expected == g.war and g.war.hour == 22 and g.day == 1)
	var origin: Vector2 = g.march.pos
	var goal := origin + Vector2(2, 0)
	var plan := March.plan(g, goal)
	assert(plan.hours == 1 and plan.days == 0 and plan.gold == 0 and plan.food == 0)
	assert(March.start(g, goal).is_empty() and March.next_pos(g) == goal)
	assert(not March.tick(g).is_empty() and g.march.pos == goal and g.march.site == -1)
	assert(g.location == 0 and g.strategy.position == 0 and not g.contract(0).available)
	assert(g.gold == 5000 and g.food == 500 and g.war.hour == 23)
	plan = March.plan(g, origin)
	assert(plan.hours == 1 and plan.days == 1 and plan.gold == g.wages() and plan.food == 4)
	assert(March.start(g, origin).is_empty() and g.march.dest == 0)
	assert(not March.tick(g).is_empty() and g.march.site == 0 and g.march.pos == origin)
	assert(g.war.hour == 24 and g.day == 2 and g.gold == 5000 - g.wages() and g.food == 496)
	assert(March.valid(g.march) and g.contract(0).available)
	return true


func _orders():
	var g = _company()
	for bad in [Vector2(NAN, 0), Geo.ORIGIN - Vector2.ONE, Geo.LIMIT + Vector2.ONE, Vector2(3040, 1700)]:
		assert(not March.start(g, bad).is_empty() and not g.march.moving)
	assert(March.plan(g, Geo.PLACES[1], -1).is_empty())
	assert(March.plan(g, Geo.PLACES[1], 0, Geo.PLACES.size()).is_empty())
	g.gold = 0
	var escorted := March.plan(g, Geo.PLACES[5], 1, 5)
	assert(escorted.short and not March.start(g, Geo.PLACES[5], 1, 5).is_empty())
	assert(g.march == March.fresh(0))
	g.gold = 5000
	assert(March.start(g, Geo.PLACES[5], 0, 5).is_empty())
	March.stop(g)
	assert(g.march == March.fresh(0))
	assert(March.start(g, Geo.PLACES[5], 1, 5).is_empty())
	assert(g.gold == 5000 - escorted.toll and g.march.site == -1)
	assert(March.start(g, Geo.PLACES[5], 1, 5).is_empty())
	assert(g.gold == 5000 - escorted.toll)
	var pos := March.next_pos(g)
	assert(March.tick(g).is_empty() and pos == g.march.pos)
	var prior: Dictionary = g.march.duplicate(true)
	assert(not March.start(g, Geo.ORIGIN - Vector2.ONE).is_empty() and g.march == prior)
	var target: Vector2 = Geo.PLACES[3] + Vector2(12, 1)
	assert(March.redirect(g, target).is_empty() and g.march.pace == 0)
	assert(March.redirect(g, target).is_empty() and g.gold == 5000 - escorted.toll)
	assert(g.war.hour == 1 and g.march.pos == pos and g.march.path[0] == pos)
	assert(g.march.path[-1] == target and g.march.dest == -1)
	March.stop(g)
	assert(March.valid(g.march) and g.march.pos == pos and g.march.site == -1)
	assert(March.tick(g).is_empty() and g.war.hour == 2 and g.march.pos == pos)
	g.event = {"title":"Pending"}
	assert(not March.tick(g).is_empty() and g.war.hour == 2)
	assert(not March.start(g, target).is_empty())
	return true


func _costs():
	var g = _company()
	g.roster[0].hp = 10
	assert(March.start(g, Geo.PLACES[6], 2, 6).is_empty())
	for i in 12:
		assert(March.tick(g).is_empty())
	March.stop(g)
	assert(g.march.forced == 12 and g.day == 1)
	for i in 12:
		assert(March.tick(g).is_empty())
	assert(g.day == 2 and g.roster[0].hp == 12 and g.food == 497)
	assert(g.march.forced == 0 and g.war.hour == 24)
	g.gold = 0
	g.food = 0
	var morale: int = g.morale
	for i in 23:
		assert(March.tick(g).is_empty())
	assert(not March.tick(g).is_empty() and g.morale == morale - 30)
	assert(g.roster[0].hp == 12 and g.day == 3)
	g._spirits(-g.morale + 1)
	assert(March.start(g, Geo.PLACES[5], 0, 5).is_empty())
	for i in 24:
		March.tick(g)
	assert(g.status == "lost" and not g.march.moving and March.valid(g.march))
	return true


func _pacts():
	var g = _company()
	g.strategy.pacts = [7, 12, 14]
	g.strategy.seen = [7, 12, 14]
	var plan := March.plan(g, Geo.PLACES[6], 1, 6)
	g.roster[0].hp = 4
	assert(March.start(g, Geo.PLACES[6], 1, 6).is_empty())
	for i in plan.hours:
		assert(March.next_pos(g) != g.march.pos)
		March.tick(g)
	assert(g.day == 1 + plan.days and g.gold == 5000 - plan.gold + plan.days * 6)
	assert(g.food == 500 - plan.food + plan.days * 2 and g.roster[0].hp == mini(51, 4 + plan.recovery))
	assert(g.fame == 2 and g.strategy.position == 6 and g.march.site == 6 and g.location == 0)
	var long := March.plan(g, Geo.PLACES[4], 0, 4)
	g.strategy.pacts = [10]
	var fast := March.plan(g, Geo.PLACES[4], 0, 4)
	assert(fast.hours == mini(long.hours, maxi(24, long.hours - 24)))
	g = _company()
	g.strategy.pacts = [13]
	g.strategy.seen = [7, 13]
	g.march = March.fresh(7)
	Strategy.arrive(g, 7)
	Strategy.act(g, 7, 1)
	var before: int = g.gold
	plan = March.plan(g, Geo.PLACES[4], 2, 4)
	assert(g.strategy.freight == 7 and g.day + plan.days <= g.strategy.deadline)
	assert(March.start(g, Geo.PLACES[4], 2, 4).is_empty())
	for i in plan.hours:
		March.tick(g)
	assert(g.gold == before - plan.gold + 205 and g.strategy.freight == -1)
	assert(g.march.forced == g.war.hour % 24 and g.march.site == 4 and g.location == 4)
	g.march = March.fresh(13)
	Strategy.arrive(g, 13)
	Strategy.act(g, 13, 1)
	assert(g.strategy.freight == 13)
	var expired := false
	for i in 96:
		if "overdue" in March.tick(g):
			expired = true
	assert(expired and g.strategy.freight == -1)
	return true


func _saves():
	var g = _company()
	assert(March.start(g, Geo.PLACES[5], 2, 5).is_empty())
	for i in 7:
		March.tick(g)
	assert(g.march.moving and g.save_game(path))
	var other := Campaign.new()
	assert(other.load_game(path) and other.march == g.march)
	for hour in g.march.hours:
		assert(March.tick(g) == March.tick(other))
		assert(g.march == other.march and g.war == other.war and March.valid(g.march))
	assert(g.location == 5 and g.march.site == 5)
	assert(g.gold == other.gold and g.food == other.food and g.day == other.day)
	assert(March.start(g, Geo.PLACES[7], 0, 7).is_empty())
	for bad in [{"steps":[]}, {"site":5}, {"dest":12}, {"pace":3}, {"hours":0}, {"forced":24},
			{"pos":Vector2(INF, 1)}, {"moving":false}, {"path":PackedVector2Array()}]:
		var copy: Dictionary = g.march.duplicate(true)
		copy.merge(bad, true)
		assert(not March.valid(copy))
	var m: Dictionary = g.march.duplicate(true)
	m.steps[0] = 0
	assert(not March.valid(m))
	m = g.march.duplicate(true)
	m.path[1] = Vector2(-40, -40)
	assert(not March.valid(m))
	return true
