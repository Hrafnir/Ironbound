extends SceneTree
## Headless campaign test. All offers originate in the hourly war simulation.
## Only company positioning is shortened. Combat uses legal orders and saves.
const Game = preload("res://campaign.gd")
const Combat = preload("res://combat.gd")
const War = preload("res://war.gd")
const March = preload("res://march.gd")
const Field = preload("res://field_orders.gd")
const Geo = preload("res://geography.gd")
var scratch := "user://war-contracts-%d-%d.sav" % [OS.get_process_id(), Time.get_ticks_usec()]
var saves := 0
var fights := 0


func _init():
	if not OS.is_debug_build() or DisplayServer.get_name() != "headless":
		quit(1)
		return
	var paths := [scratch, scratch + ".tmp"]
	for path in paths:
		if FileAccess.file_exists(path):
			quit(1)
			return
	var ok = _board() and _battles() and _pursuit() and _supplies() and _deadlines() and _migration()
	for path in paths:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	if ok:
		print("PASS  War contracts · hunt, siege relief, supply, expiration, migration, %d field reports and %d reloads" % [fights, saves])
	quit(0 if ok else 1)


func _company(veterans := false):
	var g := Game.new()
	g._seed = 441
	g.war = War.fresh(g._seed)
	g.gold = 5000
	g.food = 500
	if veterans:
		g.fame = 60
		g.recruit()
		g.recruit()
		for member in g.roster:
			g.choose_origin(member.id, 1)
			for rank in 2:
				g.upgrade(member.id, "weapon")
				g.upgrade(member.id, "armor")
				g.train(member.id, "finesse")
	return g


func _reload(g):
	var state: Dictionary = g._save_data().duplicate(true)
	assert(g._valid_save(state) and g.save_game(scratch))
	var other := Game.new()
	assert(other.load_game(scratch))
	assert(other._save_data() == state)
	assert(other.open_writs() == g.open_writs())
	saves += 1
	return other


func _row(g, id: int) -> Dictionary:
	for row in g.open_writs():
		if row.id == id: return row
	return {}


func _wait(g, kind: String, site := -1) -> Dictionary:
	for hour in 240:
		for row in g.open_writs():
			if row.kind == kind and (site < 0 or row.site == site):
				return row
		March.tick(g)
	return {}


func _dock(g, site: int):
	g.march = March.fresh(site)
	Game.Strategy.arrive(g, site)


func _check_board(g):
	var snapshot: Dictionary = g._save_data().duplicate(true)
	var rows: Array = g.open_writs()
	assert(rows == g.open_writs() and rows.size() == g.war.writs.open.size())
	var ids := []
	var targets := []
	for row in rows:
		assert(row.has_all(["id", "kind", "site", "faction", "target", "source", "created", "expires",
			"reason", "title", "objective", "effect", "gold", "fame", "food",
			"accepted", "near", "distance", "position", "ready", "blocked"]))
		assert(row.id is int and row.id > 0 and row.id not in ids)
		assert(row.site >= 0 and row.site < War.NAMES.size() and row.faction in [0, 1, 2])
		assert(row.created <= g.war.hour and (row.expires == 0 or row.expires > g.war.hour))
		assert(row.accepted == (row.id in g.signed_writs))
		assert(row.gold > 0 and row.fame >= 0 and row.food >= 0)
		assert(row.reason and row.title and row.objective and row.effect)
		assert(row.position is Vector2 and row.position.is_finite() and row.distance >= 0)
		ids.append(row.id)
		if row.kind == "supply":
			assert(row.food > 0 and row.target == 0 and row.position == Geo.PLACES[row.site])
			assert(g.war.owners[row.site] == row.faction)
		else:
			assert(row.kind in ["hunt", "siege"] and row.food == 0 and row.target not in targets)
			targets.append(row.target)
			if row.kind == "siege":
				assert(g.war.sieges[row.site].leader == row.target)
				assert(g.war.owners[row.site] == row.faction)
			else:
				var bandit := War.party(g.war, row.target)
				assert(bandit.kind == "bandit" and bandit.strength > 0)
				assert(War.party(g.war, row.source).kind == "caravan")
	for id in g.signed_writs:
		assert(id in ids and g.signed_writs.count(id) == 1)
	assert(snapshot == g._save_data(), "Reading offers changed the campaign")
	return true


func _board():
	var g = _company()
	assert(g.war.hour == 0 and not g.open_writs() and not g.signed_writs)
	assert(March.start(g, Geo.PLACES[5], 0, 5).is_empty())
	March.tick(g)
	var hunt := _wait(g, "hunt")
	assert(hunt and hunt.created == 1 and hunt.target == 14 and hunt.source == 11)
	assert(g.march.moving and _check_board(g))
	# Changing a displayed reward must not alter the real offer.
	var price: int = hunt.gold
	hunt.gold += 1000
	assert(_row(g, hunt.id).gold == price)
	var march: Dictionary = g.march.duplicate(true)
	g.sign_writ(hunt.id)
	assert(g.signed_writs == [hunt.id] and _row(g, hunt.id).accepted)
	g.sign_writ(hunt.id)
	assert(g.signed_writs == [hunt.id] and g.march == march)
	g = _reload(g)
	assert(g and g.march.moving and _check_board(g))
	g.drop_writ(hunt.id)
	assert(not g.signed_writs and _row(g, hunt.id) and not _row(g, hunt.id).accepted)
	g.sign_writ(hunt.id)
	var siege := _wait(g, "siege", 2)
	assert(siege and siege.site == 2 and siege.target == 1)
	g.sign_writ(siege.id)
	assert(_row(g, siege.id).accepted and _check_board(g))
	assert(g.signed_writs.size() == 2 and hunt.id in g.signed_writs)
	g = _reload(g)
	assert(g and g.signed_writs.size() == 2)
	assert(g.open_writs()[0].accepted and g.open_writs()[1].accepted)
	for id in [-1, 0, 999999]:
		var before: Dictionary = g._save_data().duplicate(true)
		g.sign_writ(id)
		g.drop_writ(id)
		g.deliver_writ(id)
		assert(not g.writ_order(id) and g._save_data() == before)
	for forged in [[siege.id, siege.id], [999999], ["bad"]]:
		var corrupt: Dictionary = g._save_data().duplicate(true)
		corrupt.signed_writs = forged
		assert(not g._valid_save(corrupt))
	# A full day in camp also reconciles vanished orders. There is no
	# relief bonus when the garrison falls while the company sleeps.
	March.stop(g)
	var purse: int = g.gold
	var payroll: int = g.wages()
	var hour: int = g.war.hour
	g.rest()
	assert(g.war.hour == hour + 24 and g.gold == purse - payroll)
	assert(siege.id not in g.signed_writs and _check_board(g) and _reload(g))
	return true


# Use the tactical AI only to choose legal player orders. Actual turns,
# casualties, guest actions and results still go through the combat engine.
func _round(f: Combat):
	for unit in f.units:
		if not f.is_player(unit.id): continue
		for action in 4:
			if f.result or not unit.alive or unit.ap < 2: break
			var order := f._choose_order(unit)
			if not order: break
			assert(f.act(unit.id, order.key, order.pos))
	f.end_turn()
	return true


func _play(f: Combat):
	for tick in 640:
		if f.result: break
		if f.turn == 1:
			f.enemy_step()
			continue
		assert(_round(f))
	assert(f.result == "victory", "Expected a victory in " + f.operation.name)
	return true


func _battle(kind: String, choice: String):
	var g = _company(true)
	var row := _wait(g, kind, 2 if kind == "siege" else -1)
	assert(row)
	var accepted := choice != "unsigned"
	if accepted:
		g.sign_writ(row.id)
		assert(row.id in g.signed_writs)
	if kind == "siege":
		_dock(g, row.site)
	else:
		g.march.site = -1
		g.march.pos = War.party(g.war, row.target).pos
	var options := Field.choices(g.war, -1-row.site if kind == "siege" else row.target, g._seed)
	assert(options.size() == 2)
	var correct: Dictionary = options[0] if options[0].enemy == row.target else options[1]
	assert(correct.enemy == row.target and correct.ally_faction == row.faction)
	if accepted:
		assert(_row(g, row.id).near and _row(g, row.id).ready)
		assert(g.writ_order(row.id) == correct)
	# Simulate selecting a side from Battles without going through the writ.
	var op: Dictionary = options[1-options.find(correct)] if choice == "wrong" else correct
	var before: Dictionary = g._save_data().duplicate(true)
	var f := Combat.new()
	assert(g.begin_field(op, f))
	# Neither side may sign or release an order retroactively.
	var deployed: Dictionary = g._save_data().duplicate(true)
	g.sign_writ(row.id)
	g.drop_writ(row.id)
	assert(g._save_data() == deployed)
	var opening := f.dump()
	opening.can_deploy = true
	if choice == "retreat":
		f.retreat()
	else:
		assert(_round(f))
		f.enemy_step()
		assert(f.turn == 1 and not f.result)
		g.battle = f.dump()
		g.battle.opening = opening
		g = _reload(g)
		assert(g and (row.id in g.signed_writs) == accepted)
		f = Combat.new()
		assert(f.restore(g.battle) and f.operation == op)
		assert(_play(f))
	assert(g.gold == before.gold and g.fame == before.fame and g.war.hour == before.war.hour)
	g.battle = f.dump()
	var report := f.report()
	var win: bool = report.result == "victory"
	assert(win == (choice != "retreat"))
	var result: String = g.finish_battle(report)
	assert(not g.battle and g.war.hour == before.war.hour + Field.HOURS, result)
	var reward: int = op.reward if win else 0
	var fame: int = op.fame if win else 0
	if choice == "signed":
		reward += row.gold
		fame += row.fame
		assert(row.id not in g.signed_writs and not _row(g, row.id))
	assert(g.gold == before.gold + reward and g.fame == before.fame + fame, result)
	assert(g.last_loot.is_empty() != win and g._wins == before.wins and g.plot == before.plot)
	if choice == "signed":
		# Allied field standing and writ standing must never stack.
		assert(g.reputation[War.FACTIONS[row.faction]] == 1)
		assert(g.writ_news != before.writ_news)
	elif choice == "wrong" or choice == "retreat":
		assert(g.reputation[War.FACTIONS[row.faction]] == (-1 if choice == "wrong" else 0))
	if win and kind == "siege":
		assert(not g.war.sieges[row.site] and g.war.owners[row.site] == op.ally_faction)
	if win and choice != "wrong":
		assert(not War.party(g.war, row.target).strength)
	var settled: Dictionary = g._save_data().duplicate(true)
	g.finish_battle(report)
	assert(g._save_data() == settled, "A stale field report paid twice")
	assert(_check_board(g) and _reload(g))
	fights += 1
	return true


func _battles():
	for kind in ["hunt", "siege"]:
		for choice in ["signed", "wrong", "unsigned", "retreat"]:
			assert(_battle(kind, choice))
	return true


# If the convoy falls, the same bounty follows the victorious bandit
# into open country. Test direct combat, safe passage, and Auto.
func _pursuit():
	var g = _company(true)
	var job := _wait(g, "hunt")
	assert(job and g.writ_order(job.id).mode == "clash")
	g.sign_writ(job.id)
	for hour in 12:
		March.tick(g)
		if g.writ_order(job.id).get("mode") == "attack": break
	var bandit := War.party(g.war, job.target)
	var direct: Dictionary = g.writ_order(job.id)
	assert(direct and direct.mode == "attack" and direct.enemy == job.target)
	assert(_row(g, job.id).accepted and _row(g, job.id).position == bandit.pos)
	g.march.site = -1
	g.march.pos = bandit.pos
	var auto = _reload(g)
	assert(auto)
	# Wounded mercenaries who never act eventually lose to the band.
	# Taking the correct side without winning must earn nothing.
	var losing = _reload(g)
	assert(losing)
	for member in losing.roster: member.hp = 1
	var defeat := Combat.new()
	assert(losing.begin_field(direct, defeat))
	for step in 640:
		if defeat.result: break
		if defeat.turn == 1: defeat.enemy_step()
		else: defeat.end_turn()
	assert(defeat.result == "defeat")
	losing.battle = defeat.dump()
	losing.finish_battle(defeat.report())
	assert(not losing.battle and not losing.last_loot)
	assert(losing.gold == g.gold and losing.fame == g.fame and _check_board(losing))
	fights += 1
	var before: Dictionary = g._save_data().duplicate(true)
	var f := Combat.new()
	assert(g.begin_field(direct, f) and _play(f))
	g.battle = f.dump()
	g.finish_battle(f.report())
	assert(g.gold == before.gold + direct.reward + job.gold and g.fame == before.fame + direct.fame + job.fame)
	assert(not g.signed_writs and not bandit.strength and g.last_loot)
	assert(_check_board(g) and _reload(g))
	fights += 1
	# Reload the same position for safe passage and an automatic skirmish.
	var avoid = _reload(auto)
	assert(avoid)
	var other := War.party(avoid.war, job.target)
	Game.Encounters.act(avoid, other, 2)
	assert(avoid.gold == before.gold and avoid.fame == before.fame and job.id in avoid.signed_writs)
	other = War.party(auto.war, job.target)
	assert(Game.Encounters.actions(auto, other)[0].enabled)
	var message: String = Game.Encounters.act(auto, other, 0)
	assert(not other.strength and not auto.signed_writs, message)
	assert(auto.gold == before.gold + job.gold and auto.fame == before.fame + 2 + job.fame)
	assert(auto.food == before.food - 2 and not auto.last_loot and auto.war.hour == before.war.hour)
	assert(_check_board(auto) and _reload(auto))
	return true


func _supplies():
	var g = _company()
	var row := _wait(g, "supply")
	assert(row and row.food > 0 and row.target == 0)
	assert(row.source == 2 and row.site == 4 and g.war.owners[row.source] != row.faction)
	assert(_check_board(g) and not g.writ_order(row.id))
	# Neither arriving without a signature nor signing from afar hands
	# over rations. In particular the normal arrival hook must not pay.
	_dock(g, row.site)
	var funds := [g.gold, g.food, g.fame]
	g.deliver_writ(row.id)
	assert([g.gold, g.food, g.fame] == funds and not _row(g, row.id).accepted)
	_dock(g, (row.site + 1) % 6)
	g.sign_writ(row.id)
	assert(_row(g, row.id).accepted and not _row(g, row.id).ready)
	g.deliver_writ(row.id)
	assert([g.gold, g.food, g.fame] == funds and row.id in g.signed_writs)
	_dock(g, row.site)
	assert([g.gold, g.food, g.fame] == funds)
	g.food = row.food - 1
	assert(not _row(g, row.id).ready)
	g.deliver_writ(row.id)
	assert(g.food == row.food - 1 and g.gold == funds[0] and g.fame == funds[2])
	assert(row.id in g.signed_writs)
	g.food = row.food
	g = _reload(g)
	assert(g and _row(g, row.id).ready)
	var before: Dictionary = g._save_data().duplicate(true)
	g.deliver_writ(row.id)
	assert(g.food == 0 and g.gold == before.gold + row.gold and g.fame == before.fame + row.fame)
	assert(g.war.hour == before.war.hour and g.war.owners == before.war.owners)
	assert(g.war.stock[row.site] > before.war.stock[row.site])
	assert(g.war.garrison[row.site] > before.war.garrison[row.site])
	assert(g.reputation[War.FACTIONS[row.faction]] == 1)
	assert(not _row(g, row.id) and row.id not in g.signed_writs)
	assert(_check_board(g))
	g = _reload(g)
	assert(g)
	var paid: Dictionary = g._save_data().duplicate(true)
	g.sign_writ(row.id)
	g.deliver_writ(row.id)
	assert(g._save_data() == paid, "A closed supply order could be reused")
	March.tick(g)
	assert(not _row(g, row.id))
	for other in g.open_writs():
		assert(other.kind != "supply" or other.source != row.source or other.faction != row.faction)
	return true


func _deadlines():
	# Missing the relief window closes the order immediately, even if
	# the same army later besieges the same town again.
	var g = _company()
	var siege := _wait(g, "siege", 2)
	assert(siege and siege.expires == 0)
	g.sign_writ(siege.id)
	var old_owner: int = g.war.owners[siege.site]
	var initial := [g.gold, g.fame, g.day]
	for hour in 96:
		if not g.war.sieges[siege.site]: break
		March.tick(g)
	assert(g.war.owners[siege.site] != old_owner)
	assert(not _row(g, siege.id) and siege.id not in g.signed_writs and not g.writ_order(siege.id))
	assert(g.gold == initial[0] - g.wages() * (g.day - initial[2]) and g.fame == initial[1])
	assert(_check_board(g))
	# The fall of Brookstead creates an appeal in Brinehaven. The last
	# eligible hour can be saved and loaded, but the next one is too late.
	var row := _wait(g, "supply", 4)
	assert(row.source == siege.site and row.expires == row.created + 120)
	g.sign_writ(row.id)
	for tick in range(g.war.hour, row.expires - 1): March.tick(g)
	_dock(g, row.site)
	assert(g.war.hour == row.expires - 1 and _row(g, row.id).ready)
	g = _reload(g)
	assert(g and row.id in g.signed_writs)
	var gold: int = g.gold
	var food: int = g.food
	var fame: int = g.fame
	var midnight: bool = row.expires % 24 == 0
	March.tick(g)
	assert(g.war.hour == row.expires and not _row(g, row.id) and row.id not in g.signed_writs)
	assert("deadline" in g.writ_news[0].to_lower())
	g.deliver_writ(row.id)
	assert(g.gold == gold - (g.wages() if midnight else 0) and g.fame == fame)
	assert(g.food == food - (g.roster.size() if midnight else 0))
	assert(_check_board(g) and _reload(g))
	return true


func _migration():
	# A 0.8 save already had the expanded map and plot, but no public
	# notices or signatures. Migrate it on the road and in combat.
	for in_combat in [false, true]:
		var g = _company(true)
		March.tick(g)
		if in_combat:
			var order: Dictionary = Field.choices(g.war, 11, g._seed)[0]
			g.march.pos = Field.point(g.war, g.march.pos, order)
			g.march.site = -1
			var f := Combat.new()
			assert(g.begin_field(order, f))
			f.end_turn()
			g.battle = f.dump()
		else:
			assert(not March.start(g, Geo.PLACES[23], 0, 23))
			for hour in 9: March.tick(g)
		var prior: Dictionary = g._save_data().duplicate(true)
		prior.erase("signed_writs")
		prior.erase("writ_news")
		prior.war.erase("writs")
		var file := FileAccess.open(scratch, FileAccess.WRITE)
		assert(file != null)
		file.store_var(prior)
		file.close()
		var loaded := Game.new()
		assert(loaded.load_game(scratch) and not loaded.signed_writs)
		assert(loaded.battle == prior.battle and loaded.plot == prior.plot and loaded.march == prior.march)
		assert(loaded.gold == prior.gold and loaded.food == prior.food and loaded.fame == prior.fame)
		for key in prior.war:
			assert(loaded.war[key] == prior.war[key], "Migration changed war." + str(key))
		assert(_check_board(loaded))
		g = _reload(loaded)
		assert(g)
		if in_combat:
			var resumed := Combat.new()
			assert(resumed.restore(g.battle) and _play(resumed))
			g.battle = resumed.dump()
			g.finish_battle(resumed.report())
			assert(g.gold == prior.gold + resumed.operation.reward)
			assert(g.fame == prior.fame + resumed.operation.fame and not g.signed_writs)
		else:
			March.tick(g)
			assert(g.march.hours == prior.march.hours - 1 and g.war.hour == prior.war.hour + 1)
		assert(_check_board(g) and _reload(g))
	return true
