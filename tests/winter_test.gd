extends SceneTree
## Play the campaign on ordinary roads, with the starting purse, real payroll,
## supplies, contracts and freight. Only the tactical victories are simulated.
const Campaign = preload("res://campaign.gd")
const Combat = preload("res://combat.gd")
const Winter = preload("res://winter.gd")
const Strategy = preload("res://strategy.gd")
var scratch := "user://winter-%d-%d.sav" % [OS.get_process_id(), Time.get_ticks_usec()]
var g: Campaign
var saves := 0
var victories := 0
var route := 0


func _init():
	if not OS.is_debug_build() or DisplayServer.get_name() != "headless":
		quit(1)
		return
	if FileAccess.file_exists(scratch) or FileAccess.file_exists(scratch + ".tmp"):
		quit(1)
		return
	var ok = _campaign(0) and _campaign(1)
	for file in [scratch, scratch + ".tmp"]:
		if FileAccess.file_exists(file): DirAccess.remove_absolute(file)
	if ok:
		print("PASS  The Winter Tithe · both endings, all leads, retry, freight, %d victories, %d reloads" % [victories, saves])
	quit(0 if ok else 1)


# Always continue on the newly deserialized company. This also checks that
# resuming a decision or a battle does not grant its reward prematurely.
func _resume():
	assert(g.save_game(scratch))
	var loaded := Campaign.new()
	assert(loaded.load_game(scratch), "Load failed at step %d, site %d" % [g.plot.step, g.march.site])
	assert(loaded._save_data() == g._save_data())
	g = loaded
	saves += 1
	return true


func _supplies(needed: int):
	while g.food < needed:
		var price := g.food_cost()
		var cash := g.gold
		var stock := g.food
		assert(cash >= price, "Cannot feed the company on day %d" % g.day)
		g.buy_food()
		assert(g.gold == cash - price and g.food == stock + 18)
	return true


func _travel(dest: int, freight := false):
	var origin: int = g.march.site
	var parcel := {}
	if freight:
		parcel = Strategy.POSTS[origin - 6]
		assert(parcel.delivery == dest and Strategy.reason(g, origin, 1).is_empty())
		Strategy.act(g, origin, 1)
		assert(g.strategy.freight == origin and _resume())
	var plan := Strategy.route(g, dest)
	assert(plan and plan.hours > 0)
	assert(_supplies(plan.food + g.roster.size()))
	var gold := g.gold
	var food := g.food
	var day := g.day
	var hour: int = g.war.hour
	assert(gold >= plan.gold, "Cannot pay %d on day %d (%d to %d): %d gold" % [plan.gold, day, origin, dest, gold])
	g.travel(dest)
	assert(g.status == "active" and g.march.site == dest and not g.march.moving)
	assert(g.day == day + plan.days and g.war.hour == hour + plan.hours)
	assert(g.gold == gold - plan.gold + parcel.get("pay", 0))
	assert(g.food == food - plan.food + parcel.get("provisions", 0))
	if freight:
		assert(g.strategy.freight == -1 and Strategy.completed(g.strategy, origin))
	if Winter.current(g).site != dest: assert(Winter.choice(g, route).is_empty())
	return true


func _decision(site: int, key: String):
	assert(g.march.site == site and Winter.current(g).site == site and not g.current_job())
	assert(_resume())
	var step: int = g.plot.step
	var gold := g.gold
	var food := g.food
	assert(Winter.choice(g, -1).is_empty() and Winter.choice(g, 2).is_empty())
	assert(Winter.choice(g, route) and g.plot[key] == route and g.plot.step == step + 1)
	match key:
		"ash":
			assert(g.food == food + (18 if route == 0 else 0))
			assert(g.gold == gold + (85 if route == 1 else 0))
		"road": assert(Winter.current(g).site == (29 if route == 0 else 28))
		"truth": assert(g.food == food + (28 if route == 1 else 0))
		"bell": assert(Winter.mission(g, 39).guards == (1 if route == 0 else -1))
	assert(_resume())
	var state := g._save_data().duplicate(true)
	assert(not Winter.choice(g, 1 - route) and g._save_data() == state)
	return true


func _prepare():
	for s in g.roster:
		if s.training.origin == -1: g.choose_origin(s.id, route)
		for rank in s.training.points:
			var stat := "might" if s.training.ranks.might < 3 else "finesse"
			g.train(s.id, stat)
		for skill in ["eagle", "pierce", "oak", "parry", "stride", "rally"]:
			if s.points > 0 and skill not in s.traits: g.learn(s.id, skill)
		assert(s.training.origin == route and s.training.points == 0 and s.points == 0)
	return true


func _deployment(site: int):
	var job := g.current_job()
	assert(job.available and job.site == site and g.march.site == site)
	var fight := Combat.new()
	var squad := g.quest_party(site)
	if job.kind == "final":
		assert(g.plot.step == Winter.FINAL and job.seal == (route == 0))
		assert(job.dark == (33 in g.plot.deeds))
		var ordinary := g.party()
		for i in squad.size():
			assert(squad[i].skill == ordinary[i].skill + (7 if route == 1 else 0))
			assert(squad[i].power == ordinary[i].power + (2 if 27 in g.plot.deeds else 0))
			assert(squad[i].armor == ordinary[i].armor + (8 if 34 in g.plot.deeds else 0))
	fight.start(squad, job)
	if site < 6: assert(g.take_oath("none"))
	g.battle = fight.dump()
	assert(g._sworn == (site < 6))
	assert(_resume())
	var loaded := Combat.new()
	assert(loaded.restore(g.battle) and loaded.dump() == fight.dump())
	if site >= 6:
		assert(loaded.objective == job.order)
		var invalid := g._save_data().duplicate(true)
		invalid.sworn = true
		assert(not g._valid_save(invalid))
		invalid.sworn = false
		invalid.plot.step = Winter.DONE
		assert(not g._valid_save(invalid))
	return loaded


func _fight(site: int, side := false, retry := false):
	assert(_prepare() and _supplies(g.roster.size()))
	var job := g.current_job()
	var step: int = g.plot.step
	var patrol := step == Winter.DONE
	assert(side == (site >= 6 and site != Winter.current(g).site))
	if retry:
		var first = _deployment(site)
		assert(first and g.gold >= g.wages())
		first.retreat()
		var money := g.gold - g.wages()
		g.finish_battle(first.report())
		assert(g.gold == money and g.plot.step == step and not g.last_loot)
		assert(_resume() and _supplies(g.roster.size()))
		# A day has passed. The local faction may have changed hands.
		var renewed := g.current_job()
		assert(renewed.available and renewed.name == job.name and renewed.seed == job.seed)
		job = renewed
	var fight = _deployment(site)
	assert(fight)
	var foes: Array = fight.units.filter(func(u): return u.team == 1)
	if site == 39: assert(foes.size() == (6 if route == 0 else 5))
	if job.kind == "final":
		assert(foes.size() == (5 if route == 0 else 6))
		for unit in foes:
			if unit.weapon == "bow": assert(unit.skill == (82 if route == 0 else 70))
			if not unit.leader and unit.weapon != "bow": assert(unit.armor == (20 if route == 0 else 26))
	if job.has("leader"): assert(foes[0].leader and foes[0].name == job.leader)
	# Use the deployed IDs and bring back a few wounds. A raid or hold
	# need not wipe out the enemy. Campaign handles healing and promotions.
	var report: Dictionary = fight.report()
	report.result = "victory"
	report.rounds = 5 if job.kind == "hold" else 4
	report.enemy_losses = mini(3, foes.size()) if job.kind in ["raid", "hold"] else foes.size()
	for i in report.enemy_losses: report.party[(i + step) % report.party.size()].kills += 1
	for u in report.party:
		u.hits = 2 + u.kills
		u.hp -= 4
		assert(u.hp > 0)
	var day := g.day
	var gold := g.gold + int(job.reward) - g.wages()
	var fame := g.fame + int(job.fame)
	var food := g.food - g.roster.size()
	var text := g.finish_battle(report)
	assert(not g.battle and g.last_loot and g.day == day + 1, text)
	assert(g.gold == gold + (80 if site == 16 else 0) and g.fame == fame)
	assert(g.food == food + (14 if site == 0 and not patrol else (30 if site == 22 else 0)))
	assert(g.plot.step == step + (0 if side or patrol else 1))
	assert((site in g.plot.deeds) == side and not Winter.lead(g.plot, site))
	assert(_resume())
	while g.event:
		var pending := g.event
		g.resolve(route)
		assert(g.event != pending and _resume())
	if site >= 6: assert(not g.current_job())
	if site >= 6 or g.current_job().kind == "cleared":
		var before := g._save_data().duplicate(true)
		g.finish_battle(report)
		assert(before == g._save_data(), "A completed job paid out twice")
	if job.kind == "final":
		assert(g.status == "won" and g.war.freed and text == Winter.ending(g))
		assert(("market square" if route == 0 else "winter pass") in text)
		assert(("locksmith" in text) == (34 in g.plot.deeds))
	elif patrol:
		assert(g.status == "active" and g.current_job().name != job.name)
	else:
		assert(g.status == "active" and g.goal() == Winter.current(g).task)
	victories += 1
	return true


func _campaign(branch: int):
	g = Campaign.new()
	route = branch
	assert(g.plot == Winter.fresh() and g.current_job().name == "Bridge Watch")
	assert(not g.contract(5).available and not Winter.mission(g, 39))
	assert(_fight(0))
	assert(not g.current_job().available and not Winter.choice(g, route))
	if branch == 1:
		g.recruit()
		assert(g.roster.size() == 5)
	assert(_travel(23) and _decision(23, "ash"))
	if branch == 1:
		assert(_travel(22) and _fight(22, true))
		assert(_travel(16, true) and _fight(16, true))
	assert(_travel(20) and _fight(20))
	assert(_travel(30, true) and _decision(30, "road"))
	if branch == 1:
		assert(_travel(27) and _fight(27, true))
		assert(_travel(24) and _fight(24, true))
	var next := 29 if branch == 0 else 28
	assert(not Winter.mission(g, 28 if branch == 0 else 29))
	assert(_travel(next) and _fight(next))
	assert(_travel(35, true) and _decision(35, "truth"))
	if branch == 1:
		assert(_travel(33) and _fight(33, true))
		assert(_travel(34) and _fight(34, true))
	assert(_travel(38, branch == 0) and _decision(38, "bell"))
	assert(not g.contract(5).available)
	assert(_travel(39, true) and _fight(39, false, branch == 1))
	assert(g.plot.deeds.size() == branch * Winter.LEADS.size())
	assert(_travel(5))
	for s in g.roster: assert(s.level >= 3)
	print("  %s at Wolfscar: day %d, %d warriors, %d renown, %d gold, %d rations, %d wages" % [
		"Seal" if branch == 0 else "Guides", g.day, g.roster.size(), g.fame, g.gold, g.food, g.wages()])
	assert(_fight(5))
	assert(g.plot.step == Winter.DONE and g._wins[5] == 1)
	g.continue_company()
	assert(_resume() and g.status == "active" and g.current_job().kind != "final")
	for site in range(6, 40): assert(not Winter.mission(g, site))
	if branch == 0:
		# Neither the Jarl nor his stragglers should respawn after a reload.
		for job in Campaign.WOLFSCAR_PATROLS:
			assert(g.current_job().name == job[0] and _fight(5))
		assert(g.current_job().kind == "cleared" and not g.current_job().available)
		assert(_travel(0) and g.current_job().name == "The Last Watch")
		assert(_fight(0) and not g.current_job().available)
		assert(_resume() and g.current_job().kind == "cleared")
	return true
