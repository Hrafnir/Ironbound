extends RefCounted
## Hourly movement on the world map. The route includes the exact stopping
## point of each hour. Saving mid-journey never requires a new path search.
const Geo = preload("res://geography.gd")
const War = preload("res://war.gd")
const Strategy = preload("res://strategy.gd")
const HOURS := 24
const DAILY_DISTANCE := 530.0
const PACE := [1.0, 0.92, 1.4]
const SAMPLE := 10.0
const MAX_HOURS := 2048
const MAX_VERTICES := 8192


static func fresh(site: int) -> Dictionary:
	return {
		"site":site, "pos":Geo.PLACES[site], "moving":false, "pace":0, "dest":-1, "chase":-1,
		"path":PackedVector2Array(), "steps":PackedInt32Array(), "hours":0, "forced":0,
	}


static func _land(p: Vector2) -> bool:
	return p.is_finite() and Geo.speed(p) > 0


static func valid(m: Dictionary) -> bool:
	var schema := fresh(0)
	for key in schema:
		if typeof(m.get(key)) != typeof(schema[key]):
			return false
	if m.site < -1 or m.site >= Geo.PLACES.size() or m.dest < -1 or m.dest >= Geo.PLACES.size():
		return false
	if m.chase != -1 and (m.chase < 1 or m.chase > War.COLUMNS.size() or not m.moving):
		return false
	if m.has("intent"):
		var a = m.intent
		if not m.moving or not a is Dictionary or not a.get("target") is int or not a.get("side") is int:
			return false
		if a.target==0 or a.target < -6 or a.target>War.COLUMNS.size() or a.side not in [-1,0,1]:
			return false
		if a.get("mode") not in ["attack","clash","siege"] or not a.get("opponent") is int:
			return false
	if not _land(m.pos) or (m.site >= 0 and m.pos != Geo.PLACES[m.site]):
		return false
	if m.pace < 0 or m.pace >= PACE.size() or m.forced < 0 or m.forced >= HOURS:
		return false
	if m.hours != m.steps.size() or m.hours > MAX_HOURS or m.path.size() > MAX_VERTICES:
		return false
	if not m.moving:
		return m.hours == 0 and m.path.is_empty() and m.dest == -1 and m.pace == 0
	if m.site != -1 or m.hours < 1 or m.path.size() < 2 or m.path[0] != m.pos:
		return false
	if m.dest >= 0 and m.path[-1] != Geo.PLACES[m.dest]:
		return false
	var index := 0
	for span in m.steps:
		if span < 1 or index + span >= m.path.size():
			return false
		var length := 0.0
		for j in span:
			var a: Vector2 = m.path[index]
			var b: Vector2 = m.path[index + 1]
			if not _land(b) or a.distance_to(b) > SAMPLE + 0.01:
				return false
			length += a.distance_to(b)
			index += 1
		# Even at a forced march the fastest road and pass can only
		# cover about 81 map units per hour.
		if length <= 0.0 or length > 90.0:
			return false
	return index + 1 == m.path.size()


# Integrate the cost along the actual polyline. A straight segment can
# cross several terrain types. Retain all bends for drawing and pursuit.
# Mission deadlines and travel orders use identical terrain and rounding.
static func route_between(start:Vector2, goal:Vector2, pace:int, site:int, shortcut:=false) -> Dictionary:
	if not _land(goal) or start.distance_to(goal) < 0.001:
		return {}
	var source := Geo.path(start, goal)
	if source.size() < 2 or source[0] != start or source[-1] != goal:
		return {}
	var points := PackedVector2Array([start])
	var cumulative := PackedFloat64Array([0.0])
	var cost := 0.0
	for i in range(1, source.size()):
		var a := source[i - 1]
		var b := source[i]
		var pieces := ceili(a.distance_to(b) / SAMPLE)
		for j in range(1, pieces + 1):
			var p := b if j == pieces else a.lerp(b, float(j) / pieces)
			var prev := points[-1]
			if p == prev:
				continue
			var speed := Geo.speed(prev.lerp(p, 0.5))
			if speed <= 0.0 or not _land(p):
				return {}
			cost += prev.distance_to(p) / speed
			points.append(p)
			cumulative.append(cost)
	# Use the full hourly allowance until the last hour. A moving target
	# can be pursued without repeatedly losing time to fractional rounding.
	var budget: float = DAILY_DISTANCE * PACE[pace] / HOURS
	var hours := ceili((cost - 0.0004) / budget)
	if hours < 1 or hours > MAX_HOURS:
		return {}
	if shortcut:
		var adjusted := mini(hours, maxi(HOURS, hours - HOURS))
		budget *= float(hours) / adjusted
		hours = adjusted
	var path := PackedVector2Array([start])
	var steps := PackedInt32Array()
	var cursor := 1
	for hour in range(1, hours + 1):
		var mark := cost if hour == hours else budget * hour
		var before := path.size()
		while cursor < points.size() - 1 and cumulative[cursor] < mark:
			if path[-1] != points[cursor]:
				path.append(points[cursor])
			cursor += 1
		var portion := (mark - cumulative[cursor - 1]) / (cumulative[cursor] - cumulative[cursor - 1])
		var next := goal if hour == hours else points[cursor - 1].lerp(points[cursor], portion)
		if not _land(next):
			return {}
		if path[-1] != next:
			path.append(next)
		steps.append(path.size() - before)
	if path.size() > MAX_VERTICES:
		return {}
	return {"path":path, "steps":steps, "hours":hours, "site":site, "pace":pace}


# Switching pace shortly before midnight cannot change an entire day's
# meals or recovery. Whole warriors eat whole rations.
static func _discount(count: int, forced: int) -> int:
	return floori(floori(count * 0.5) * forced / float(HOURS))


static func _healing(g, forced: int) -> int:
	var normal := 9 if 14 in g.strategy.pacts else 4
	return roundi(normal * (HOURS - forced) / float(HOURS))


static func plan(g, pos: Vector2, pace: int = 0, site: int = -1) -> Dictionary:
	if pace < 0 or pace >= PACE.size() or site < -1 or site >= Geo.PLACES.size():
		return {}
	# Exact arrival at a named site counts as docking even when the order
	# was a free destination or the last known position of another party.
	if site == -1:
		site = Geo.PLACES.find(pos)
	var goal: Vector2 = pos if site < 0 else Geo.PLACES[site]
	var m: Dictionary = g.march
	var same: bool = m.moving and m.pace == pace and m.dest == site and m.path[-1] == goal
	var route := {}
	if same:
		route = {"path":m.path.duplicate(), "steps":m.steps.duplicate(), "hours":m.hours, "site":site, "pace":pace}
	else:
		var shortcut:bool = site >= 0 and 10 in g.strategy.pacts and Strategy.province(g.strategy.position) != Strategy.province(site)
		route = route_between(m.pos, goal, pace, site, shortcut)
	if route.is_empty():
		return {}
	var count: int = g.roster.size()
	var elapsed: int = g.war.hour % HOURS
	var days := floori((elapsed + route.hours) / float(HOURS))
	var toll := 8 * ceili(route.hours / float(HOURS)) if pace == 1 and not same else 0
	var wages: int = g.wages()
	var gold: int = g.gold - toll
	var food: int = g.food
	var short := gold < 0
	var rations := 0
	var recovery := 0
	var income := Strategy.daily_gold(g)
	var supplies := Strategy.daily_food(g)
	for i in days:
		var forced: int = g.march.forced if i == 0 else 0
		if pace == 2:
			forced += HOURS - (elapsed if i == 0 else 0)
		var meals := count - _discount(count, forced)
		rations += meals
		recovery += _healing(g, forced)
		var payday:int = g.war.hour-elapsed+(i+1)*HOURS
		gold += g.Service.income(g,maxi(g.war.hour,payday-HOURS),payday)
		short = short or gold < wages or food < meals
		gold += income - wages
		food += supplies - meals
	route.merge({
		"days":days, "toll":toll, "gold":toll + days * wages, "food":rations,
		"short":short, "healing":0 if pace == 2 else _healing(g, 0), "recovery":recovery,
		"meals":count - (_discount(count, HOURS) if pace == 2 else 0),
	})
	return route


static func start(g, pos: Vector2, pace: int = 0, site: int = -1) -> String:
	var reason: String = g._blocked()
	if not reason.is_empty():
		return reason
	var route := plan(g, pos, pace, site)
	if route.is_empty():
		return "Choose a reachable destination on land."
	if g.gold < route.toll:
		return "Not enough gold for an escort."
	g.gold -= route.toll
	var m: Dictionary = g.march
	m.site = -1
	m.moving = true
	m.erase("intent")
	m.chase = -1
	m.pace = pace
	m.dest = route.site
	m.path = route.path
	m.steps = route.steps
	m.hours = route.hours
	return ""


static func redirect(g, pos: Vector2) -> String:
	var m: Dictionary = g.march
	if m.pos.distance_to(pos) < 0.001:
		stop(g)
		return ""
	if m.moving and m.pace == 0 and m.dest == -1 and m.path[-1] == pos:
		return ""
	return start(g, pos)


static func stop(g) -> void:
	var m: Dictionary = g.march
	m.moving = false
	m.erase("intent")
	m.chase = -1
	m.path = PackedVector2Array()
	m.steps = PackedInt32Array()
	m.hours = 0
	m.dest = -1
	m.pace = 0
	# Cancelling an order before the first tick keeps the company docked.
	if m.pos == Geo.PLACES[g.strategy.position]:
		m.site = g.strategy.position


static func next_pos(g) -> Vector2:
	var m: Dictionary = g.march
	return m.path[m.steps[0]] if m.moving else m.pos


static func tick(g) -> String:
	var reason: String = g._blocked()
	if not reason.is_empty():
		return reason
	var m: Dictionary = g.march
	if m.moving:
		m.pos = next_pos(g)
		m.path = m.path.slice(m.steps[0])
		m.steps = m.steps.slice(1)
		m.hours -= 1
		if m.pace == 2:
			m.forced += 1
	g._war_hour()
	var warnings := PackedStringArray()
	if g.war.hour % HOURS == 0:
		var had_freight: bool = g.strategy.freight != -1
		g.food += _discount(g.roster.size(), m.forced)
		var daily: String = g._day(_healing(g, m.forced), 0, false)
		m.forced = 0
		if not daily.is_empty():
			warnings.append(daily.strip_edges())
		if g.status != "active":
			stop(g)
			return "The company disbanded. " + " ".join(warnings)
		if had_freight and g.strategy.freight == -1:
			warnings.append("Cargo overdue. The bond was lost.")
		if not m.moving and m.site >= 0 and m.site < 6:
			g._restock()
	if m.moving and m.hours == 0:
		var dest: int = m.dest
		stop(g)
		m.site = dest
		if dest >= 0:
			# The town setter can replace the march ledger. Preserve the
			# fraction of today's travel already spent at a forced pace.
			var forced: int = m.forced
			warnings.append(Strategy.arrive(g, dest))
			g.march.forced = forced
		else:
			warnings.append("Destination reached.")
	return " ".join(warnings)
