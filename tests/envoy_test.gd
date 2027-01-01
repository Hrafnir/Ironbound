extends SceneTree
## Exercise the same campaign clock and saves a travelling company uses.
const Envoy = preload("res://envoy.gd")
const Geo = preload("res://geography.gd")
const Encounters = preload("res://encounters.gd")
const Game = preload("res://campaign.gd")
const War = preload("res://war.gd")
const Diplomacy = preload("res://diplomacy.gd")
const March = preload("res://march.gd")
const Service = preload("res://service.gd")
const Combat = preload("res://combat.gd")

var scratch := "user://envoy-%d-%d.sav" % [OS.get_process_id(), Time.get_ticks_usec()]
var reloads := 0


func _company(seed_value := 441):
	var g := Game.new()
	g._seed = seed_value
	g.war = War.fresh(seed_value)
	g.gold = 5000
	g.food = 500
	return g


func _reload(g):
	var data: Dictionary = g._save_data().duplicate(true)
	assert(g._valid_save(data) and g.save_game(scratch))
	var loaded := Game.new()
	assert(loaded.load_game(scratch) and loaded._save_data() == data)
	reloads += 1
	return loaded


func _write(data: Dictionary) -> bool:
	var file := FileAccess.open(scratch, FileAccess.WRITE)
	if file == null: return false
	file.store_var(data, false)
	file.close()
	return true


func _init():
	if not OS.is_debug_build() or DisplayServer.get_name() != "headless":
		quit(1)
		return
	var paths := [scratch, scratch + ".tmp"]
	for path in paths:
		if FileAccess.file_exists(path):
			quit(1)
			return
	var ok = _journey() and _costs() and _outcomes() and _fronts() and _joint_front() and _deadlines() and _routes() and _saves()
	for path in paths:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	if ok: print("PASS  Diplomatic missions · journey, 36 decision paths, costs, deadlines, migration and %d reloads" % reloads)
	quit(0 if ok else 1)


func _treaty(g, a: int, b: int, state: String):
	var before: Array = g.Contracts.signed(g)
	assert(Diplomacy.set_relation(g.war, a, b, state, "The envoys return from Stoneford."))
	War.realign(g.war)
	g.Contracts.reconcile(g, before)
	Service.realign(g)
	return true


func _arrival(g, site: int):
	g.march = March.fresh(site)
	Game.Strategy.arrive(g, site)
	assert(g.march.site == site)
	return true


func _journey():
	# An opening-day journey on the initial purse and provisions. Compare
	# the moving company with a saved copy through the next arrival.
	var g = Game.new()
	g._seed = 441
	g.war = War.fresh(g._seed)
	var offer := Envoy.view(g, 0)
	assert(offer.kind == "broker" and not offer.blocked)
	Envoy.accept(g, 0)
	assert(g.envoy.active.expires == 96)
	var elapsed := 0
	for step in 2:
		var site: int = offer.first if step == 0 else offer.second
		if g.march.site != site:
			assert(not March.start(g, Geo.PLACES[site], 2, site))
			var hours: int = g.march.hours
			elapsed += hours
			assert(hours > 0 and elapsed < 72)
			var travelling: Dictionary = g._save_data().duplicate(true)
			Envoy.choose(g, 0)
			assert(g._save_data() == travelling)
			var other = _reload(g)
			assert(other)
			for hour in hours:
				March.tick(g)
				March.tick(other)
			assert(g._save_data() == other._save_data())
		var row := Envoy.view(g, 0)
		assert(row.active and row.here and row.step == step and not row.choices[0].blocked)
		var food: int = g.food
		var gold: int = g.gold
		var fame: int = g.fame
		Envoy.choose(g, 0)
		if not step:
			assert(g.envoy.active.expires == 96 and g.envoy.active.step == 1)
			assert(g.food == food - 6 and g.gold == gold)
			g = _reload(g)
			assert(g)
		else:
			assert(g.gold == gold - 35 and g.fame == fame + 8)
	assert(g.war.hour == elapsed and elapsed > 0 and Diplomacy.relation(g.war, 0, 1) == "peace")
	assert(g.reputation[Game.CROWN] == 1 and g.reputation[Game.COMMONS] == 1)
	assert(not g.envoy.active and g.envoy.news and _reload(g))
	print("  ", War.NAMES[offer.first], " to ", War.NAMES[offer.second], " · ", elapsed, " h")
	for hour in 167: March.tick(g)
	assert(Envoy.view(g, 0).finished)
	March.tick(g)
	assert(not Envoy.view(g, 0).blocked)
	return true


func _costs():
	var g = _company()
	Envoy.accept(g, 0)
	for step in 2:
		assert(_arrival(g, g.envoy.active.site))
		if step == 0: g.food = 5
		else: g.gold = 34
		var short: Dictionary = g._save_data().duplicate(true)
		assert(Envoy.view(g, 0).choices[0].blocked)
		Envoy.choose(g, 0)
		assert(g._save_data() == short)
		if step == 0: g.food += 1
		else: g.gold += 1
		assert(not Envoy.view(g, 0).choices[0].blocked)
		Envoy.choose(g, 0)
	assert(not g.envoy.active and g.food == 0 and g.gold == 0)
	# A hostage exchange must leave the company at least one morale.
	g = _company()
	Envoy.accept(g, 0)
	Envoy.choose(g, 0)
	assert(_arrival(g, g.envoy.active.site))
	g._spirits(8 - g.morale)
	assert(Envoy.view(g, 0).choices[1].blocked)
	Envoy.choose(g, 1)
	assert(g.envoy.active and g.morale == 8)
	g._spirits(1)
	Envoy.choose(g, 1)
	assert(not g.envoy.active and g.morale == 1 and g.status == "active")
	return true


func _outcomes():
	# Check each first and second decision for all nine delegations.
	for state in ["war", "peace", "alliance"]:
		for pair in 3:
			for first in 2:
				for last in 2:
					assert(_branch(state, pair, first, last))
	return true


func _branch(state: String, pair: int, first: int, last: int):
	var g = _company()
	g.fame = 100
	for name in War.FACTIONS: g._repute(name, 2)
	var parties: Array = Diplomacy.PAIRS[pair]
	if state != "war": assert(_treaty(g, parties[0], parties[1], "peace"))
	if state == "alliance": assert(_treaty(g, parties[0], parties[1], "alliance"))
	var before: Dictionary = g._save_data().duplicate(true)
	var offer := Envoy.view(g, pair)
	assert(offer.state == state and offer.kind == {"war":"broker", "peace":"provoke", "alliance":"sabotage"}[state])
	assert(not offer.active and not offer.blocked and offer.first != offer.second)
	assert(offer.choices.size() == 2 and offer.second_choices.size() == 2)
	assert(Envoy.view(g, pair) == offer and g._save_data() == before)
	Envoy.accept(g, pair)
	assert(g.envoy.active.pair == pair and g.envoy.active.expires == g.war.hour + 96)
	assert(_arrival(g, offer.first))
	var start := Envoy.view(g, pair)
	assert(start.here and start.step == 0 and not start.choices[first].blocked)
	Envoy.choose(g, first)
	assert(g.envoy.active.site == offer.second and g.envoy.active.step == 1 and g.envoy.active.method == first)
	assert(Diplomacy.relation(g.war, parties[0], parties[1]) == state)
	var midway: Dictionary = g._save_data().duplicate(true)
	Envoy.choose(g, last)
	assert(g._save_data() == midway)
	assert(_arrival(g, offer.second))
	var end := Envoy.view(g, pair)
	assert(end.here and end.step == 1 and not end.choices[last].blocked)
	var changes: int = g.war.diplomacy.changes
	var renown: int = g.fame
	Envoy.choose(g, last)
	assert(not g.envoy.active and g.envoy.locks[pair] == g.war.hour + 168)
	assert(g.war.diplomacy.changes == changes + 1 and g.war.diplomacy.news)
	assert(Diplomacy.relation(g.war, parties[0], parties[1]) == ("war" if state == "peace" else "peace"))
	var x: String = War.FACTIONS[offer.lead]
	var y: String = War.FACTIONS[parties[1] if parties[0] == offer.lead else parties[0]]
	match state:
		"war":
			assert(g.gold == before.gold - 30 * first - 35 * (1 - last))
			assert(g.food == before.food - 6 * (1 - first) and g.morale == before.morale - 8 * last)
			assert(g.reputation[x] == 3 and g.reputation[y] == 3)
		"peace":
			var aggressor: String = y if last == 0 else x
			assert(aggressor in g.war.diplomacy.news[0])
			assert(g.gold == before.gold + 50 - 30 * (1 - first))
			assert(g.food == before.food - 5 * first and g.morale == before.morale - 4 * first)
			assert(g.reputation[aggressor] == 3 and g.reputation[x if last == 0 else y] == 0)
		"alliance":
			assert(g.gold == before.gold + 65 - 30 * (1 - first) - 40 * last)
			assert(g.food == before.food and g.morale == before.morale - 5 * first)
			assert(g.reputation[x] == 1 + last and g.reputation[y] == 3 - last)
	assert(g.fame == renown + (8 if state == "war" else 0))
	assert(g.plot == before.plot and g._wins == before.wins)
	assert(g._valid_save(g._save_data()))
	var settled: Dictionary = g._save_data().duplicate(true)
	Envoy.choose(g, last)
	Envoy.accept(g, pair)
	Envoy.abandon(g)
	assert(g._save_data() == settled, "Replaying a mission changed the campaign")
	return true


func _fronts():
	# A negotiated peace should release a signed relief order without
	# awarding field pay, changing ownership or injuring the garrison.
	var g = _company()
	for hour in 7: March.tick(g)
	var job: Dictionary = g.open_writs().filter(func(r): return r.kind == "siege" and r.site == 2)[0]
	Service.sign(g, 1, 0)
	g.sign_writ(job.id)
	assert(job.id in g.signed_writs and g.war.sieges[2] and Service.hostile(g, 0))
	var garrison: int = g.war.garrison[2]
	var service: Dictionary = g.service.duplicate(true)
	var report := {}
	assert(_complete(g, 0, report))
	assert("Brookstead" in report.impact and "1 order closed" in report.impact and "Stood down" in report.impact)
	assert(not g.war.sieges[2] and g.war.owners[2] == 1 and g.war.garrison[2] == garrison)
	assert(not g.signed_writs and not War.Writs.find(g.war, job.id))
	assert(g.service == service and not Service.hostile(g, 0) and _reload(g))
	# The Commons and Church are allied at peace with the Crown. A
	# declaration against either opens two fronts and voids a royal bounty.
	g = _company()
	March.tick(g)
	for pair in Diplomacy.PAIRS: assert(_treaty(g, pair[0], pair[1], "peace"))
	assert(_treaty(g, 1, 2, "alliance"))
	Service.sign(g, 1, 0)
	var bounty: Dictionary = g.open_writs().filter(func(r): return r.target == 14)[0]
	g.sign_writ(bounty.id)
	assert(bounty.id in g.signed_writs and not Service.enemies(g))
	assert(_complete(g, 0, report))
	assert("New enemy" in report.impact and "The Church joins the war" in report.impact)
	assert(Service.enemies(g) == [0] and not g.signed_writs and War.Writs.find(g.war, bounty.id))
	assert(Diplomacy.at_war(g.war, 0, 2) and Diplomacy.allied(g.war, 1, 2))
	assert(g.envoy.locks == [169, 169, 0] and _reload(g))
	# Once an alliance ends, the Wolves can trade with the Crown, but
	# hired royal mercenaries must stand down.
	g = _company()
	assert(_treaty(g, 0, 1, "peace") and _treaty(g, 0, 1, "alliance"))
	Service.sign(g, 1, 0)
	var hired := War.party(g.war, 7)
	g.march.site = -1
	g.march.pos = hired.pos
	Encounters.act(g, hired, 0)
	assert(hired.name == g.contacts.support)
	assert(_complete(g, 0, report))
	assert("Support withdrawn" in report.impact)
	assert(not g.contacts.support and not Service.hostile(g, 0) and not Service.can_aid(g, 0))
	assert(_reload(g))
	return true


func _complete(g, pair: int, report: Dictionary = {}):
	Envoy.accept(g, pair)
	for step in 2:
		assert(g.envoy.active and g.envoy.active.step == step)
		assert(_arrival(g, g.envoy.active.site))
		var row := Envoy.view(g, pair)
		assert(row.here and not row.choices[0].blocked)
		Envoy.choose(g, 0, report)
	assert(not g.envoy.active and g.envoy.locks[pair] == g.war.hour + 168)
	return true


func _joint_front():
	# The Crown and Commons fight the Church together. A cooling-off
	# period on either front binds both halves of the alliance.
	for in_transit in [false, true]:
		var g = _company()
		Envoy.accept(g, 1)
		Envoy.abandon(g)
		assert(_treaty(g, 0, 1, "peace"))
		if in_transit:
			Envoy.accept(g, 2)
			assert(g.envoy.active.pair == 2)
		assert(_treaty(g, 0, 1, "alliance"))
		Envoy.tick(g)
		assert(not g.envoy.active and Envoy.view(g, 2).blocked)
		assert(g.envoy.locks[2] == (48 if in_transit else 0))
		Envoy.accept(g, 2)
		assert(not g.envoy.active)
		for hour in 48: March.tick(g)
		assert(_complete(g, 2))
		assert(g.envoy.locks == [0, 216, 216])
		assert(Diplomacy.allied(g.war, 0, 1) and not Diplomacy.at_war(g.war, 0, 2))
		assert(_reload(g))
	return true


func _deadlines():
	var g = _company()
	Envoy.accept(g, 1)
	var booked: Dictionary = g._save_data().duplicate(true)
	Envoy.accept(g, 1)
	Envoy.accept(g, 2)
	Envoy.choose(g, -1)
	Envoy.choose(g, 2)
	assert(g._save_data() == booked)
	# Stoneford changes hands during the journey. The first meeting
	# remains at the original address and expires on the original hour.
	var site: int = g.envoy.active.site
	var owner: int = g.war.owners[site]
	for hour in 95: March.tick(g)
	assert(g.war.owners[site] != owner and Envoy.view(g, 1).site == site)
	assert(g.envoy.active.expires == 96)
	g = _reload(g)
	assert(g)
	var purse: int = g.gold
	var fame: int = g.fame
	March.tick(g)
	assert(g.war.hour == 96 and not g.envoy.active and g.envoy.locks[1] == 144)
	assert(g.gold == purse - g.wages() and g.fame == fame)
	for hour in 47: March.tick(g)
	Envoy.accept(g, 1)
	assert(not g.envoy.active)
	March.tick(g)
	Envoy.accept(g, 1)
	assert(g.envoy.active.pair == 1 and g.envoy.active.expires == 240)
	assert(_arrival(g, g.envoy.active.site))
	Envoy.choose(g, 0)
	assert(g.envoy.active.step == 1)
	var paid: Array = [g.gold, g.food, g.morale]
	Envoy.abandon(g)
	assert(not g.envoy.active and g.envoy.locks[1] == 192)
	assert([g.gold, g.food, g.morale] == paid)
	Envoy.accept(g, 2)
	assert(g.envoy.active.pair == 2 and _reload(g))
	# The opening council can settle an outstanding mission before
	# its deadline, even if the company spends all three days in camp.
	g = _company()
	Envoy.accept(g, 0)
	for day in 3: g.rest()
	assert(g.war.hour == 72 and Diplomacy.relation(g.war, 0, 1) == "peace")
	assert(not g.envoy.active and g.envoy.locks[0] == 120)
	return true


func _routes():
	# Cover the whole opening map, including the long way around rivers.
	var g = _company()
	var extended := 0
	for start in Geo.PLACES.size():
		for pair in 3:
			g.march = March.fresh(start)
			var job := Envoy.view(g,pair)
			assert(not job.blocked)
			var travel := 0
			for stop in [job.first,job.second]:
				if stop==g.march.site: continue
				var plan := March.plan(g,Geo.PLACES[stop],0,stop)
				assert(not plan.is_empty())
				travel += plan.hours
				g.march = March.fresh(stop)
			assert(job.expires>=travel+12 and job.expires>=96)
			if job.expires>96:
				extended += 1
				if extended==1:
					var remote = _company()
					assert(_arrival(remote,start))
					Envoy.accept(remote,pair)
					assert(remote.envoy.active.expires==job.expires and _reload(remote))
	assert(extended>0)
	print("  All 120 opening routes reachable at normal pace, %d extended deadlines"%extended)
	return true


func _saves():
	var g = _company()
	Envoy.accept(g, 0)
	assert(_arrival(g, g.envoy.active.site))
	Envoy.choose(g, 0)
	assert(g.envoy.active.step == 1)
	var before: Dictionary = g._save_data().duplicate(true)
	for pair in [["pair", 3], ["step", -1], ["step", 2], ["site", 40], ["expires", 0], ["expires", 99999],
			["origin", Vector2.INF], ["origin", 5], ["method", -1], ["first", before.envoy.active.second], ["state", "peace"], ["lead", 2], ["since", 5]]:
		var bad := before.duplicate(true)
		bad.envoy.active[pair[0]] = pair[1]
		assert(_write(bad) and not g.load_game(scratch))
		assert(g._save_data() == before)
	for pair in [["active", null], ["locks", []], ["locks", [0, -1, 0]], ["locks", [0, 169, 0]], ["news", [2]]]:
		var bad := before.duplicate(true)
		bad.envoy[pair[0]] = pair[1]
		assert(_write(bad) and not g.load_game(scratch))
		assert(g._save_data() == before)
	# Version 0.11 has the council, signed orders and the active retainer.
	# Loading adds an empty mission ledger and leaves all of these intact.
	g = _company()
	Service.sign(g, 0, 0)
	for hour in 27: March.tick(g)
	var defense: Dictionary = g.open_writs().filter(func(r): return r.kind == "siege" and r.site == 0)[0]
	g.sign_writ(defense.id)
	var fight := Combat.new()
	assert(g.begin_field(g.writ_order(defense.id), fight))
	fight.end_turn()
	g.battle = fight.dump()
	var legacy: Dictionary = g._save_data().duplicate(true)
	legacy.erase("envoy")
	assert(_write(legacy))
	var resumed := Game.new()
	assert(resumed.load_game(scratch))
	assert(resumed._save_data() == g._save_data())
	assert(not resumed.envoy.active and resumed.envoy.locks == [0, 0, 0] and not resumed.envoy.news)
	Envoy.accept(resumed, 0)
	assert(resumed._save_data() == g._save_data() and _reload(resumed))
	return true
