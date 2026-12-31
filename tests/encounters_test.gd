extends SceneTree

const Game = preload("res://campaign.gd")
const E = preload("res://encounters.gd")
const War = preload("res://war.gd")

func _init() -> void:
	if not OS.is_debug_build() or DisplayServer.get_name() != "headless":
		quit(1)
		return
	if _trade() and _town() and _army() and _mercs() and _dispatch() and _escape() and _bandits() and _save():
		print("PASS  Encounters · trade, sieges, reinforcements, hired support, escorts, skirmishes, saves")
		quit(0)
	else:
		quit(1)


func _meet(g, kind: String) -> Dictionary:
	for party in g.war.parties:
		if party.kind == kind:
			party.pos = g.march.pos
			return party
	return {}


func _trade() -> bool:
	var g := Game.new()
	var p := _meet(g, "caravan")
	var old := p.duplicate(true)
	var gold := g.gold
	var food := g.food
	assert(E.actions(g, p)[0].enabled and not E.actions(g, p)[2].enabled)
	p.pos.x += 71
	assert(E.act(g, old, 0).contains("closer"))
	assert(g.gold == gold and g.food == food and g.contacts == E.fresh())
	p.pos.x -= 1
	p.fight = 1
	assert(not E.actions(g, p)[0].enabled)
	p.fight = 0
	g.event = {"story":true}
	assert(not E.actions(g, p)[0].enabled)
	g.event.clear()
	assert(E.actions(g, p)[0].enabled)
	E.act(g, p, 0)
	assert(g.gold == gold - 13 and g.food == food + 12)
	assert(E.act(g, p, 1).contains("24 h") and g.food == food + 12)
	g.war.hour += 24
	E.act(g, p, 1)
	assert(g.food == food + 4 and g.gold == gold - 6)
	g.war.hour += 24
	g.roster[0].hp -= 4
	E.act(g, p, 2)
	assert(g.roster[0].hp == g.roster[0].max_hp and g.gold == gold - 24)
	g.war.hour += 24
	g.gold = 0
	assert(not E.actions(g, p)[0].enabled and g.gold == 0)
	assert(E.actions(g, {}).is_empty())
	return true


func _town() -> bool:
	var g := Game.new()
	var town := {"kind":"town", "target":0}
	var guard: int = g.war.garrison[0]
	var gold := g.gold
	assert(not E.actions(g, {"kind":"town", "target":1})[0].enabled)
	assert(E.actions(g, town).size() == 1)
	E.act(g, town, 0)
	assert(g.war.garrison[0] == guard + 12 and g.gold == gold - 32)
	assert(g.reputation["The Crown"] == 1)
	g.war.hour += 24
	var enemy: Dictionary = g.war.parties.filter(func(p): return p.kind == "army" and p.faction == 1)[0]
	var army: int = enemy.strength
	g.war.sieges[0] = {"faction":1, "progress":45, "strength":army, "leader":enemy.id}
	assert(E.actions(g, town).size() == 2)
	E.act(g, town, 1)
	assert(g.reputation["The Crown"] == 0 and g.reputation["The Commons"] == 1)
	assert(g.war.sieges[0].progress == 61 and enemy.strength == army + 16 and g.gold == gold - 68)
	assert(not E.actions(g, town)[0].enabled)
	g.war.hour += 24
	E.act(g, town, 0)
	assert(g.war.sieges[0].progress == 49 and g.war.garrison[0] == guard + 24)
	return true


func _army() -> bool:
	var g := Game.new()
	var p := _meet(g, "army")
	var troops: int = p.strength
	var food := g.food
	E.act(g, p, 0)
	assert(p.strength == troops + 9 and g.food == food - 6 and g.reputation[War.FACTIONS[p.faction]] == 1)
	p.strength = 120
	g.war.hour += 24
	assert(not E.actions(g, p)[0].enabled)
	return true


func _mercs() -> bool:
	var g := Game.new()
	var p := _meet(g, "mercenary")
	var base := g.party()
	var roster := g.roster.duplicate(true)
	var offers := E.actions(g, p)
	var gold := g.gold
	assert(offers.size() == 3)
	E.act(g, p, 0)
	assert(g.contacts.support == p.name and g.gold == gold - offers[0].gold)
	assert(g.party()[0].skill == base[0].skill + 5 and g.party()[0].defense == base[0].defense + 3)
	assert(roster == g.roster and E.valid(g.contacts))
	g.war.hour += 24
	assert(not E.actions(g, p)[0].enabled)
	E.settle(g)
	assert(g.party() == base and g.contacts.support.is_empty())
	for i in [1, 2]:
		var order: Dictionary = E.actions(g, p)[i]
		gold = g.gold
		E.act(g, p, i)
		assert(g.gold == gold - order.gold and p.target == order.site)
		assert(p.action == ("relief" if i == 1 else "assault"))
		g.war.hour += 24
	return true


func _dispatch() -> bool:
	var g := Game.new()
	g.gold = 2000
	var areas := {}
	for p in g.war.parties:
		var area := War.district(p)
		if not area or p.kind != "mercenary":
			continue
		g.march.pos = p.pos
		g.march.site = -1
		var offers := E.actions(g,p)
		assert(offers.size() == 3)
		for i in [1,2]:
			var job: Dictionary = offers[i]
			assert(job.enabled and job.site in War.posts(area))
			assert(job.name == ("Patrol " if i == 1 else "Occupy ") + War.NAMES[job.site])
			E.act(g,p,i)
			assert(p.target == job.site and p.action == ("patrol" if i == 1 else "claim"))
			assert(not E.actions(g,p)[0].enabled and E.valid(g.contacts) and War.valid(g.war))
			g.war.hour += 24
		E.act(g,p,0)
		assert(g.contacts.support == p.name and E.valid(g.contacts))
		E.settle(g)
		areas[area] = true
	assert(areas.size() == 3)
	return true


func _escape() -> bool:
	var g := Game.new()
	var p := _meet(g, "bandit")
	assert(not E.interceptor(g))
	g.march.site = -1
	g.march.moving = true
	p.pos.x += 42
	assert(E.interceptor(g) == p)
	g.strategy.pacts.append(6)
	assert(E.interceptor(g) != p)
	p.pos.x -= 20
	assert(E.interceptor(g) == p)
	g.strategy.pacts.clear()
	var food := g.food
	var morale := g.morale
	var odds: int = E.actions(g, p)[1].chance
	E.act(g, p, 2)
	assert(E.interceptor(g) != p and g.food == food - g.roster.size())
	g.war.hour += 24
	g.food = 0
	g.march.pace = 1
	assert(E.actions(g, p)[1].chance > odds)
	E.act(g, p, 2)
	assert(g.morale == morale and g.food == 0)
	g.war.hour += 24
	g.march.pace = 0
	assert(not E.actions(g, p)[0].enabled and E.actions(g, p)[2].enabled)
	E.act(g, p, 2)
	assert(g.morale == morale - 3)
	return true


func _bandits() -> bool:
	var g := Game.new()
	var p := _meet(g, "bandit")
	var start := E.strength(g)
	for s in g.roster:
		s.power += 6
		s.armor += 8
	assert(E.strength(g) > start)
	for s in g.roster:
		s.hp = 2
	assert(E.strength(g) < start)
	for action in [0, 1]:
		var won := false
		var lost := false
		for seed_value in range(1, 80):
			g.reset()
			g._seed = seed_value
			p = _meet(g, "bandit")
			p.strength = E.strength(g)
			var options := E.actions(g, p)
			assert(options[0].chance > options[1].chance)
			var gold := g.gold
			var food := g.food
			var hp: int = g.roster[0].hp
			var morale := g.morale
			E.act(g, p, action)
			assert(g.food == food - options[action].food)
			if p.strength == 0:
				assert(E.actions(g, p).is_empty() and p.wait == 36)
				assert(g.fame == 2 if action == 0 else g.gold == gold + options[1].prize)
				won = true
			else:
				assert(g.roster[0].hp == hp - (6 if action == 0 else 9))
				assert(g.morale == morale - (5 if action == 0 else 8))
				assert(not E.actions(g, p)[action].enabled)
				lost = true
			if won and lost:
				break
		assert(won and lost)
	return true


func _save() -> bool:
	var g := Game.new()
	var p := _meet(g, "mercenary")
	E.act(g, p, 0)
	var save: Dictionary = bytes_to_var(var_to_bytes(g._save_data()))
	assert(g._valid_save(save) and save.contacts == g.contacts)
	save.contacts.towns[0] = -1
	assert(not g._valid_save(save))
	assert(not E.valid({"towns":[], "support":"", "parties":{}}))
	assert(not E.valid(null))
	return true
