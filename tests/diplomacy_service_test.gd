extends SceneTree
## Script individual treaties for precise side changes, then let the war
## run its own councils through a full 28-day retainer.
const Diplomacy = preload("res://diplomacy.gd")
const Game = preload("res://campaign.gd")
const War = preload("res://war.gd")
const March = preload("res://march.gd")
const Service = preload("res://service.gd")
const Field = preload("res://field_orders.gd")
const Encounters = preload("res://encounters.gd")
const Combat = preload("res://combat.gd")

var scratch := "user://diplomacy-service-%d-%d.sav" % [OS.get_process_id(), Time.get_ticks_usec()]
var reloads := 0


func _company():
	var g := Game.new()
	g._seed = 441
	g.war = War.fresh(g._seed)
	g.gold = 5000
	g.food = 500
	return g


func _reload(g):
	var data: Dictionary = g._save_data().duplicate(true)
	assert(g._valid_save(data) and g.save_game(scratch))
	var loaded := Game.new()
	assert(loaded.load_game(scratch) and loaded._save_data() == data)
	assert(loaded.open_writs() == g.open_writs() and Service.enemies(loaded) == Service.enemies(g))
	reloads += 1
	return loaded


func _write(data: Dictionary) -> bool:
	var file := FileAccess.open(scratch, FileAccess.WRITE)
	if not file: return false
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
	var ok = _legacy() and _clock() and _pursuit() and _independent() and _military() and _fronts()
	for path in paths:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	if ok: print("PASS  Diplomacy and service · shifting fronts, writs, payroll, legacy campaigns and %d reloads" % reloads)
	quit(0 if ok else 1)


func _change(g, a: int, b: int, state: String):
	var before: Dictionary = g.service.duplicate(true)
	var orders: Array = g.Contracts.signed(g)
	assert(Diplomacy.set_relation(g.war, a, b, state, "The envoys return from Stoneford."))
	War.realign(g.war)
	g.Contracts.reconcile(g, orders)
	Service.realign(g)
	assert(Diplomacy.relation(g.war, b, a) == state and g.service == before)
	return true


func _row(g, id: int) -> Dictionary:
	for row in g.open_writs():
		if row.id == id: return row
	return {}


func _fronts():
	var g = _company()
	g._repute(Game.CROWN, 2)
	March.tick(g)
	Service.sign(g, 1, 0)
	var hunt: Dictionary = g.open_writs().filter(func(r): return r.target == 14)[0]
	var clash := Field.choices(g.war, 11, g._seed)
	assert(hunt.faction == 0 and hunt.forbidden and not hunt.ready)
	assert(Service.enemies(g) == [0, 2] and Service.status(g, 0) == "Enemy")
	assert(Service.trade_block(g) and g.food_cost() == 39 and g.buy_price({"price":100}) == 100)
	assert(Service.field_block(g, clash[0]) and Service.victory_bonus(g, clash[1]) == 25)
	# Peace reopens trade and permits defending the neutral grain train.
	assert(_change(g, 0, 1, "peace"))
	assert(Service.status(g, 0) == "At peace" and Service.enemies(g) == [2])
	assert(not Service.trade_block(g) and g.food_cost() == 27 and g.buy_price({"price":100}) == 90)
	assert(not Service.field_block(g, clash[0]) and Service.field_block(g, clash[1]))
	assert(Service.victory_bonus(g, clash[1]) == 0)
	g.sign_writ(hunt.id)
	var escort: Dictionary = g.writ_order(hunt.id)
	assert(hunt.id in g.signed_writs and escort.enemy == clash[0].enemy and escort.ally == clash[0].ally)
	g.march.site = -1
	g.march.pos = Field.point(g.war, g.march.pos, clash[0])
	assert(not g.begin_field(clash[1], Combat.new()) and not g.battle)
	# Neither a peaceful Crown trader nor an allied company can be raided.
	var trader := War.party(g.war, 29)
	g.march.pos = trader.pos
	assert(Encounters.actions(g, trader)[0].enabled)
	assert(not g.begin_field(Field.choices(g.war, trader.id, g._seed)[0], Combat.new()))
	var kites := War.party(g.war, 7)
	g.march.pos = kites.pos
	assert(not Encounters.actions(g, kites)[0].enabled)
	assert(_change(g, 0, 1, "alliance"))
	assert(Service.status(g, 0) == "Ally" and Service.enemies(g) == [2])
	assert(not g.begin_field(Field.choices(g.war, kites.id, g._seed)[0], Combat.new()))
	Encounters.act(g, kites, 0)
	assert(g.contacts.support == kites.name)
	g = _reload(g)
	assert(g and _row(g, hunt.id).accepted)
	assert(_change(g, 0, 1, "peace"))
	assert(not g.contacts.support and _row(g, hunt.id).accepted)
	assert(_change(g, 0, 1, "war"))
	assert(g.reputation[Game.CROWN] == 2 and Service.enemies(g) == [0, 2])
	assert(_row(g, hunt.id).forbidden and hunt.id not in g.signed_writs)
	g.sign_writ(hunt.id)
	assert(hunt.id not in g.signed_writs)
	var invalid: Dictionary = g._save_data().duplicate(true)
	invalid.signed_writs.append(hunt.id)
	assert(not g._valid_save(invalid))
	assert(_reload(g))
	return true


func _military():
	# The Commons have lost Brookstead. Their own supply order and the
	# Crown's hunt remain live when an unrelated alliance is dissolved.
	var g = _company()
	for hour in 20: March.tick(g)
	var supply: Dictionary = g.open_writs().filter(func(r): return r.kind == "supply" and r.faction == 1)[0]
	var defense: Dictionary = g.open_writs().filter(func(r): return r.kind == "siege" and r.site == 0)[0]
	var hunt: Dictionary = g.open_writs().filter(func(r): return r.target == 14)[0]
	Service.sign(g, 2, 0)
	assert(_change(g, 2, 0, "peace"))
	assert(not _row(g, hunt.id).forbidden and _row(g, defense.id).forbidden)
	var town := {"kind":"town", "target":0}
	assert(not Encounters.actions(g, town)[0].enabled)
	assert(_change(g, 2, 0, "alliance"))
	assert(Encounters.actions(g, town)[0].enabled)
	g.sign_writ(hunt.id)
	g.sign_writ(defense.id)
	assert(_row(g, defense.id).accepted and _row(g, hunt.id).accepted)
	var op: Dictionary = g.writ_order(defense.id)
	assert(Service.victory_bonus(g, op) == 25 and not Service.field_block(g, op))
	# An allied garrison may have a different banner from the employer.
	# Branch from the same save to check deployment and treaty withdrawal.
	var deployed = _reload(g)
	assert(deployed and deployed.begin_field(op, Combat.new()))
	deployed = _reload(deployed)
	assert(deployed and deployed.service.faction == 2 and deployed.battle.operation.ally_faction == 0)
	assert(Combat.new().restore(deployed.battle))
	assert(_change(g, 2, 0, "peace"))
	assert(not _row(g, defense.id).accepted and _row(g, defense.id).forbidden)
	assert(_row(g, hunt.id).accepted and not g.begin_field(op, Combat.new()))
	# A previously signed shipment must not leak food or pay a bonus if
	# the recipient loses its alliance before the Wolves hand it over.
	assert(_change(g, 2, 0, "war"))
	assert(_change(g, 2, 1, "peace"))
	g.location = supply.site
	assert(_row(g, supply.id).forbidden)
	assert(_change(g, 2, 1, "alliance"))
	g.sign_writ(supply.id)
	assert(_row(g, supply.id).accepted and _row(g, supply.id).ready)
	assert(_change(g, 2, 1, "peace"))
	assert(_row(g, supply.id).forbidden and not g.signed_writs)
	var before: Dictionary = g._save_data().duplicate(true)
	g.sign_writ(supply.id)
	g.deliver_writ(supply.id)
	assert(g._save_data() == before and _reload(g))
	return true


func _pursuit():
	var g = _company()
	Service.sign(g, 1, 0)
	var order: Dictionary = Field.choices(g.war, 7, g._seed)[0]
	assert(not Service.field_block(g, order))
	assert(not March.start(g, Field.point(g.war, g.march.pos, order), 2))
	g.march.chase = order.target
	g.march.intent = {"target":order.target, "side":0, "mode":order.mode, "opponent":order.enemy}
	g = _reload(g)
	assert(g and g.march.moving and _change(g, 1, 2, "peace"))
	assert(g.march.moving and g.march.intent.target == 7)
	assert(_change(g, 1, 0, "peace"))
	assert(not g.march.moving and not g.march.has("intent") and g.march.chase == -1)
	assert(not Service.enemies(g) and Service.field_block(g, order))
	return true


func _independent():
	# A retainer grants safe passage, but cannot erase a personal feud.
	var g = _company()
	March.tick(g)
	g._repute(Game.CROWN, -2)
	g._repute(Game.COMMONS, 1)
	assert(_change(g, 0, 1, "peace"))
	assert(Service.enemies(g) == [0])
	Service.sign(g, 1, 0)
	assert(Service.enemies(g) == [2])
	var hunt: Dictionary = g.open_writs().filter(func(r): return r.target == 14)[0]
	g.sign_writ(hunt.id)
	assert(_row(g, hunt.id).accepted)
	Service.break_contract(g)
	assert(Service.enemies(g) == [0] and _row(g, hunt.id).forbidden)
	assert(not g.signed_writs and _reload(g))
	return true


func _clock():
	# Let an entire retainer run without scripting any diplomatic changes.
	# A treaty must change the permissions by the same hour it takes effect.
	var g = _company()
	g._repute(Game.CROWN, 2)
	Service.sign(g, 0, 2)
	var previous: int = g.war.diplomacy.changes
	var shifts := 0
	for hour in 28 * 24 - 1:
		March.tick(g)
		assert(g.service and g.service.paid == (g.war.hour / 24) * 18)
		var enemies := []
		for faction in [1, 2]:
			if Diplomacy.at_war(g.war, 0, faction): enemies.append(faction)
		assert(Service.enemies(g) == enemies)
		if previous != g.war.diplomacy.changes:
			assert(g.war.hour >= 72)
			shifts += 1
			previous = g.war.diplomacy.changes
			for row in g.open_writs():
				var permitted: bool = row.faction not in enemies if row.kind == "hunt" else Diplomacy.allied(g.war, 0, row.faction)
				assert(row.forbidden != permitted and not (row.accepted and row.forbidden))
			g = _reload(g)
			assert(g)
		if g.war.hour % 12 == 1:
			for row in g.open_writs():
				if not row.accepted and not row.forbidden:
					g.sign_writ(row.id)
					assert(row.id in g.signed_writs)
	assert(shifts > 0)
	March.tick(g)
	assert(not g.service and not Service.enemies(g))
	return true


func _legacy():
	# Resume the same siege from either side of the service release.
	# Version 0.9 already recorded writs, 0.10 added active retainers.
	for retained in [false, true]:
		var g = _company()
		if retained: Service.sign(g, 0, 0)
		for hour in 27: March.tick(g)
		var defense: Dictionary = g.open_writs().filter(func(r): return r.kind == "siege" and r.site == 0)[0]
		g.sign_writ(defense.id)
		var fight := Combat.new()
		assert(g.begin_field(g.writ_order(defense.id), fight))
		fight.end_turn()
		g.battle = fight.dump()
		var prior: Dictionary = g._save_data().duplicate(true)
		prior.war.erase("diplomacy")
		if not retained:
			prior.erase("service")
			prior.erase("service_until")
		assert(_write(prior))
		var loaded := Game.new()
		assert(loaded.load_game(scratch))
		assert(loaded.service == g.service and loaded.signed_writs == [defense.id])
		assert(loaded.battle == g.battle and loaded.war.hour == 27)
		for pair in Diplomacy.PAIRS: assert(Diplomacy.at_war(loaded.war, pair[0], pair[1]))
		for pact in loaded.war.diplomacy.pairs: assert(pact.until >= loaded.war.hour + 72)
		var resumed := Combat.new()
		assert(resumed.restore(loaded.battle) and resumed.operation == fight.operation)
		assert(_reload(loaded))
		var damaged: Dictionary = loaded._save_data().duplicate(true)
		damaged.war.diplomacy.pairs[0].state = "unknown"
		var before: Dictionary = loaded._save_data().duplicate(true)
		assert(_write(damaged) and not loaded.load_game(scratch) and loaded._save_data() == before)
	return true
