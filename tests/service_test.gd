extends SceneTree
## Full campaigns with a repeatable opening war. Positioning is shortened
## for field engagements. The war clock, deployment and settlements are real.
const Game = preload("res://campaign.gd")
const Service = preload("res://service.gd")
const Combat = preload("res://combat.gd")
const War = preload("res://war.gd")
const Field = preload("res://field_orders.gd")
const March = preload("res://march.gd")
const Encounters = preload("res://encounters.gd")
const Geo = preload("res://geography.gd")

var scratch := "user://service-%d-%d.sav" % [OS.get_process_id(), Time.get_ticks_usec()]
var saves := 0


func _init():
	if not OS.is_debug_build() or DisplayServer.get_name() != "headless":
		quit(1)
		return
	var paths := [scratch, scratch + ".tmp"]
	for path in paths:
		if FileAccess.file_exists(path):
			quit(1)
			return
	var ok = _terms() and _forecast() and _break_and_amends() and _markets() \
			and _reputation() and _allegiance() and _relief() and _migration()
	for path in paths:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	if ok:
		print("PASS  Faction service · payroll, hostility, reparations, relief, migration and %d reloads" % saves)
	quit(0 if ok else 1)


func _company():
	var g := Game.new()
	g._seed = 441
	g.war = War.fresh(g._seed)
	g.gold = 5000
	g.food = 500
	return g


func _reload(g):
	var state: Dictionary = g._save_data().duplicate(true)
	assert(g._valid_save(state) and g.save_game(scratch))
	var other := Game.new()
	assert(other.load_game(scratch) and other._save_data() == state)
	saves += 1
	return other


func _terms():
	for term in 3:
		var g = _company()
		var faction: String = War.FACTIONS[term]
		var days: int = [7, 14, 28][term]
		var rate: int = [10, 13, 16][term] + term
		for hour in 5: March.tick(g)
		assert(Service.employer(g) == -1 and not Service.enemies(g))
		if term:
			g._repute(faction, term - 1)
			assert(Service.offer(g, term, term).blocked)
			Service.sign(g, term, term)
			assert(not g.service)
			g._repute(faction, 1)
		var offer := Service.offer(g, term, term)
		assert(not offer.blocked and offer.days == days and offer.need == term and offer.rate == rate)
		Service.sign(g, term, term)
		assert(Service.employer(g) == term and g.service.term == term and Service.enemies(g).size() == 2)
		assert(g.service.start == 5 and g.service.end == 5 + 24 * days)
		var signed: Dictionary = g._save_data().duplicate(true)
		Service.sign(g, (term + 1) % 3, 0)
		assert(g._save_data() == signed)
		for pair in [["term", 3], ["faction", -1], ["end", 999], ["rate", 99], ["wins", 1], ["paid", 10]]:
			var forged := signed.duplicate(true)
			forged.service[pair[0]] = pair[1]
			assert(not g._valid_save(forged))
		# A later rise in rank cannot reprice a signed deal. Payroll still
		# falls at midnight, five hours before each employer instalment.
		g._repute(faction, 1)
		var pay: int = g.wages()
		var purse: int = g.gold
		for hour in 23: March.tick(g)
		assert(g.gold == purse - pay and g.service.paid == 0)
		March.tick(g)
		assert(g.gold == purse - pay + rate and g.service.paid == rate)
		for day in days - 2: g.rest()
		assert(g.service.paid == (days - 1) * rate)
		for hour in 23: March.tick(g)
		g = _reload(g)
		assert(g and g.service.end == g.war.hour + 1)
		assert(Service.income(g, 0, g.service.end + 48) == days * rate)
		March.tick(g)
		assert(not g.service and g.gold == purse + days * (rate - pay))
		assert(g.reputation[faction] == term + 1 and not Service.offer(g, term, term).blocked)
		assert(not Service.enemies(g) and Service.income(g, 0, g.war.hour) == 0)
		g.rest()
		assert(g.gold == purse + days * (rate - pay) - pay)
	return true


func _forecast():
	# Ten gold short of payroll. A midnight signature keeps us solvent,
	# whereas signing one hour later leaves the first payroll unfunded.
	for offset in 2:
		var g = _company()
		if offset: March.tick(g)
		g.gold = g.wages() - 10
		var morale: int = g.morale
		Service.sign(g, 0, 0)
		var route := March.plan(g, Geo.PLACES[1], 0, 1)
		assert(route and route.days == 1 and route.short == (offset == 1))
		assert(not March.start(g, Geo.PLACES[1], 0, 1))
		for hour in 24 - offset: March.tick(g)
		assert(g.gold == 0 and g.morale == morale - 15 * offset)
		assert(g.service.paid == (0 if offset else 10))
	return true


func _break_and_amends():
	var g = _company()
	Service.sign(g, 0, 0)
	g.rest()
	var morale: int = g.morale
	var gold: int = g.gold
	Service.break_contract(g)
	assert(not g.service and g.morale == morale - 8 and g.reputation[Game.CROWN] == -2)
	assert(Service.enemies(g) == [0] and g.service_until == g.war.hour + 72)
	g = _reload(g)
	assert(g and Service.offer(g, 1, 0).blocked)
	Service.break_contract(g)
	assert(g.morale == morale - 8 and g.gold == gold)
	for hour in 71: March.tick(g)
	Service.sign(g, 1, 0)
	assert(not g.service)
	March.tick(g)
	Service.sign(g, 1, 0)
	assert(Service.employer(g) == 1)
	gold = g.gold
	Service.amends(g, 0)
	assert(g.reputation[Game.CROWN] == -2 and g.gold == gold)
	return true


func _markets():
	var g = _company()
	var hire: int = g.recruit_offer(0).cost
	for faction in War.FACTIONS: g._repute(faction, 2)
	assert(g.recruit_offer(0).cost == hire - 10)
	assert(g.food_cost() == 19 and g.rest_heal() == 26 and g.buy_price({"price":100}) == 90)
	Service.sign(g, 1, 0)
	assert(Service.enemies(g) == [0, 2] and g.reputation[Game.CROWN] == 2)
	assert(Service.trade_block(g) and not g.recruit_offer(0).available)
	assert(g.food_cost() == 31 and g.rest_heal() == 18 and g.buy_price({"price":100}) == 100)
	assert(g.contract(0).available, "Hostility locked the opening story")
	var state: Dictionary = g._save_data().duplicate(true)
	g.buy_item(g.shop[0].id)
	g.sell_item(g.stash[0].id)
	g.recruit()
	g.upgrade(g.roster[0].id, "armor")
	assert(g._save_data() == state)
	g.buy_food()
	assert(g.food == state.food + 18 and g.gold == state.gold - 31)
	g.location = 2
	assert(not Service.trade_block(g) and g.recruit_offer(2).available and g.food_cost() == 19)
	g.recruit()
	assert(g.roster.size() == state.roster.size() + 1)
	Service.break_contract(g)
	assert(g.buy_price({"price":100}) == 90 and g.rest_heal() == 26)
	# A prior pact can be released even if the post is now hostile.
	g = _company()
	g.march = March.fresh(6)
	Game.Strategy.arrive(g, 6)
	Game.Strategy.act(g, 6, 0)
	assert(6 in g.strategy.pacts)
	Service.sign(g, 1, 0)
	assert(Service.hostile(g, g.war.owners[6]))
	Game.Strategy.act(g, 6, 0)
	assert(6 not in g.strategy.pacts)
	state = g._save_data().duplicate(true)
	Game.Strategy.act(g, 6, 0)
	Game.Strategy.act(g, 6, 1)
	assert(g._save_data() == state)
	return true


func _reputation():
	var g = _company()
	# Even a failed attack costs standing. Pay it back in full or not at all.
	for id in [2, 7]:
		var op: Dictionary = Field.choices(g.war, id, g._seed)[0]
		assert(op.mode == "attack" and op.enemy_faction == 0)
		g.march.site = -1
		g.march.pos = War.party(g.war, id).pos
		var f := Combat.new()
		assert(g.begin_field(op, f))
		f.retreat()
		g.battle = f.dump()
		g.finish_battle(f.report())
		assert(not g.battle and Service.offer(g, 0, 0).blocked)
		if id == 2:
			assert(not Service.trade_block(g) and g.buy_price({"price":100}) == 105)
		assert(Service.hostile(g, 0) == (id == 7))
	g.location = 0
	assert(g.reputation[Game.CROWN] == -2 and not g.recruit_offer(0).available)
	g = _reload(g)
	assert(g and Service.amends_cost(g, 0) == 90)
	var forged: Dictionary = g._save_data().duplicate(true)
	forged.reputation[Game.CROWN] = -4
	assert(not g._valid_save(forged))
	g.gold = 89
	Service.amends(g, 0)
	assert(g.gold == 89 and Service.hostile(g, 0))
	g.gold = 300
	Service.amends(g, 0)
	assert(g.gold == 210 and g.reputation[Game.CROWN] == 0)
	assert(not Service.enemies(g) and not Service.offer(g, 0, 0).blocked)
	Service.amends(g, 0)
	assert(g.gold == 210 and g.recruit_offer(0).available)
	return true


func _allegiance():
	var g = _company()
	var own: Dictionary = Field.choices(g.war, 3, g._seed)[0]
	g.march.site = -1
	g.march.pos = War.party(g.war, 3).pos
	assert(not Service.field_block(g, own))
	Service.sign(g, 1, 0)
	assert(Service.field_block(g, own) and not g.begin_field(own, Combat.new()))
	g.location = 0
	March.tick(g)
	# The Commons forbid rescuing the Crown caravan from the Ragged Sons.
	var clash := Field.choices(g.war, 11, g._seed)
	assert(clash.size() == 2 and clash[0].ally_faction == 0 and clash[0].enemy_faction == -1)
	g.march.pos = Field.point(g.war, g.march.pos, clash[0])
	g.march.site = -1
	assert(not g.begin_field(clash[0], Combat.new()) and not g.battle)
	assert(not Service.field_block(g, clash[1]))
	assert(Service.victory_bonus(g, clash[1]) == 25)
	var pursuit := Combat.new()
	assert(g.begin_field(clash[1], pursuit))
	var tampered: Dictionary = g._save_data().duplicate(true)
	assert(g._valid_save(tampered))
	tampered.service.faction = 0
	assert(not g._valid_save(tampered), "Allowed switching sides during combat")
	pursuit.retreat()
	g.battle = pursuit.dump()
	g.finish_battle(pursuit.report())
	assert(not g.battle and g.service.wins == 0 and g.service.paid == 0)
	assert(g.reputation[Game.CROWN] == -1 and g.gold == 5000)
	g = _company()
	March.tick(g)
	var job: Dictionary = g.open_writs().filter(func(row): return row.source == 11)[0]
	var escort = _company()
	March.tick(escort)
	Service.sign(escort, 0, 0)
	assert(not Service.field_block(escort, clash[0]) and Service.victory_bonus(escort, clash[0]) == 0)
	g.sign_writ(job.id)
	assert(job.id in g.signed_writs)
	Service.sign(g, 1, 0)
	assert(not g.signed_writs)
	var row: Dictionary = g.open_writs().filter(func(item): return item.id == job.id)[0]
	assert(row.forbidden and not row.ready)
	g.sign_writ(job.id)
	assert(not g.signed_writs)
	var forged: Dictionary = g._save_data().duplicate(true)
	forged.signed_writs.append(job.id)
	assert(not g._valid_save(forged))
	for hour in 6: March.tick(g)
	g.location = 2
	var town := {"kind":"town", "target":2}
	var options := Encounters.actions(g, town)
	assert(options.size() == 2 and options[0].enabled and not options[1].enabled)
	var before: Dictionary = g._save_data().duplicate(true)
	Encounters.act(g, town, 1)
	assert(g._save_data() == before)
	Encounters.act(g, town, 0)
	assert(g.war.garrison[2] == before.war.garrison[2] + 12 and g.gold == before.gold - 32)
	return true


func _relief():
	var g = _company()
	g.fame = 60
	g.recruit()
	g.recruit()
	for member in g.roster:
		g.choose_origin(member.id, 1)
		for rank in 2:
			g.upgrade(member.id, "weapon")
			g.upgrade(member.id, "armor")
			g.train(member.id, "finesse")
	for hour in 6: March.tick(g)
	g.location = 2
	var job: Dictionary = g.open_writs().filter(func(row): return row.kind == "siege" and row.site == 2)[0]
	g.sign_writ(job.id)
	Service.sign(g, 1, 0)
	var ops := Field.choices(g.war, -3, g._seed)
	assert(job.id in g.signed_writs and g.writ_order(job.id) == ops[0])
	assert(not g.begin_field(ops[1], Combat.new()) and Service.victory_bonus(g, ops[1]) == 0)
	var f := Combat.new()
	assert(g.begin_field(ops[0], f))
	var opening := f.dump()
	opening.can_deploy = true
	var balance: int = g.gold
	var loaded := false
	# Resolve a real field battle, saving and reloading during the AI phase.
	for step in 640:
		if f.result: break
		if f.turn == 1:
			f.enemy_step()
			if not loaded:
				g.battle = f.dump()
				g.battle.opening = opening
				Service.break_contract(g)
				assert(g.service and g.gold == balance)
				g = _reload(g)
				f = Combat.new()
				assert(g and f.restore(g.battle) and f.operation == ops[0])
				loaded = true
			continue
		for unit in f.units:
			if not f.is_player(unit.id): continue
			for action in 4:
				if f.result or not unit.alive or unit.ap < 2: break
				var order := f._choose_order(unit)
				if not order: break
				assert(f.act(unit.id, order.key, order.pos))
		f.end_turn()
	assert(loaded and f.result == "victory")
	g.battle = f.dump()
	var report := f.report()
	g.finish_battle(report)
	assert(not g.battle and not g.war.sieges[2] and g.war.owners[2] == 1)
	assert(g.service.wins == 1 and g.service.paid == 25)
	assert(g.gold == balance + ops[0].reward + job.gold + 25)
	assert(g.reputation[Game.CROWN] == -1 and g.reputation[Game.COMMONS] == 1)
	if g.event: g.resolve(1)
	assert(not g._blocked())
	var settled: Dictionary = g._save_data().duplicate(true)
	g.finish_battle(report)
	assert(g._save_data() == settled)
	g = _reload(g)
	assert(g)
	for hour in g.service.end - g.war.hour: March.tick(g)
	assert(not g.service and g.reputation[Game.COMMONS] == 2)
	return true


func _migration():
	# A 0.9 save already has a live war and may carry signed commissions.
	var g = _company()
	March.tick(g)
	g.sign_writ(g.open_writs()[0].id)
	assert(not March.start(g, Geo.PLACES[23], 0, 23))
	var prior: Dictionary = g._save_data().duplicate(true)
	prior.erase("service")
	prior.erase("service_until")
	var file := FileAccess.open(scratch, FileAccess.WRITE)
	assert(file != null)
	file.store_var(prior)
	file.close()
	var other := Game.new()
	assert(other.load_game(scratch))
	assert(not other.service and other.service_until == 0 and other._save_data() == g._save_data())
	return true
