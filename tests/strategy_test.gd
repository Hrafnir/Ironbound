extends SceneTree
## Headless field test. Uses a private disposable save and real map regions.
const Campaign = preload("res://campaign.gd")
const Strategy = preload("res://strategy.gd")
const Combat = preload("res://combat.gd")
var path := "user://strategy-%d-%d.save"%[OS.get_process_id(),Time.get_ticks_usec()]
var m
var checks := 0

func _initialize():
	if not OS.is_debug_build() or DisplayServer.get_name()!="headless":
		quit(1)
		return
	_run.call_deferred()

func _run():
	var ok = _roads() and _posts() and _freight() and _deliveries() and _subsidies() and _battle() and _saves()
	if ok: ok = await _atlas()
	if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	if ok: print("PASS  Strategy · 34 pacts and services, 11 one-off deliveries, payroll, combat, migration and %d map clicks"%checks)
	quit(0 if ok else 1)

func _roads():
	var g := Campaign.new()
	g.food = 5000
	g.gold = 50000
	var points:Array = Campaign.March.Geo.PLACES
	# One start per province. March's own tests cover every pair of sites.
	for start in [0,7,12,17,26,39]:
		g.strategy.position = start
		g.march = Campaign.March.fresh(start)
		for dest in points.size():
			if start==dest: continue
			for mode in 3:
				var p := Strategy.route(g,dest,mode)
				assert(p.path[0]==points[start] and p.path[-1]==points[dest])
				assert(p.hours>0 and p.days==p.hours/24 and p.steps.size()==p.hours)
				assert(p.food==p.meals*p.days and p.gold==g.wages()*p.days+p.toll)
				if mode==1: assert(p.toll==8*ceili(p.hours/24.0))
				if mode==2: assert(p.healing==0 and p.meals==2)
	g.location = 0
	assert(not Strategy.route(g,-1) and not Strategy.route(g,points.size()) and not Strategy.route(g,7,3))
	var base := Strategy.route(g,7)
	var forced := Strategy.route(g,7,2)
	assert(forced.hours<base.hours and forced.food<base.food)
	var day := g.day
	var gold := g.gold
	var food := g.food
	g.roster[0].hp = 20
	# Compare automatic travel with a manual sequence of hourly updates,
	# including a mid-route save and a prepaid escort.
	assert(Campaign.March.start(g,points[7],2,7).is_empty())
	for i in 5: Campaign.March.tick(g)
	assert(g.save_game(path))
	var manual := Campaign.new()
	assert(manual.load_game(path))
	for i in manual.march.hours: Campaign.March.tick(manual)
	g.travel(7,2)
	assert(g._save_data()==manual._save_data())
	assert(g.day==day+forced.days and g.war.hour==forced.hours)
	assert(g.food==food-forced.food and g.gold==gold-forced.gold)
	assert(g.roster[0].hp==20 and g.march.site==7)
	var escort := Strategy.route(g,0,1)
	assert(Campaign.March.start(g,points[0],1,0).is_empty())
	Campaign.March.tick(g)
	assert(Strategy.route(g,0,1).toll==0)
	g.travel(0,1)
	assert(g.gold==gold-forced.gold-escort.gold and g.march.site==0)
	g.gold = 0
	var before := g._save_data().duplicate(true)
	g.travel(7,1)
	assert(before==g._save_data())
	# An actual bandit patrol can intercept the company. Losing a raid
	# injures each warrior and costs morale, even on a short march.
	var hit := false
	for n in 32:
		g.reset()
		g._seed = 1+n
		assert(Campaign.March.start(g,points[7],2,7).is_empty())
		var bandit:Dictionary = g.war.parties.filter(func(p): return p.kind=="bandit")[0]
		bandit.pos = g.march.pos
		var ambush := Campaign.Encounters.interceptor(g)
		assert(ambush==bandit)
		Campaign.Encounters.act(g,ambush,1)
		if g.morale==64:
			assert(g.roster[0].hp==g.roster[0].max_hp-9)
			hit = true
			break
	assert(hit)
	return true

func _posts():
	var g := Campaign.new()
	assert(Strategy.POSTS.size()==34 and Strategy.PROVINCES.size()==6)
	assert(Strategy.POSTS.size()+6 == Campaign.March.Geo.PLACES.size())
	for i in range(6,6+Strategy.POSTS.size()):
		g.reset()
		g.gold = 3000
		g.food = 500
		g.travel(i,1)
		assert(g.location==0 and g.strategy.position==i and g.fame==2)
		assert(not g.contract(0).available and not g.take_oath("none"))
		assert(not Strategy.reason(g,i,0))
		var post := Strategy.site(g,i)
		assert(post.name==Campaign.War.NAMES[i])
		if i>=16: assert(Strategy.province(i)==3+(i-16)/8)
		var old := g.gold
		var unassisted := Strategy.route(g,0)
		Strategy.act(g,i,0)
		assert(g.strategy.pacts==[i] and g.gold==old-post.cost)
		if "buffs" in post:
			var benefited := false
			var team := g.party()
			for n in g.roster.size():
				var member:Dictionary = g.roster[n]
				var applies:bool = "weapon" not in post or member.weapon==post.weapon
				benefited = benefited or applies
				for stat in post.buffs:
					var expected:int = member[stat]+(post.buffs[stat] if applies else 0)
					assert(team[n][stat]==(mini(expected,100) if stat=="morale" else expected))
			assert(benefited)
		if "wages" in post: assert(Strategy.daily_gold(g)==post.wages)
		if "meals" in post: assert(Strategy.daily_food(g)==mini(2,post.meals))
		g.roster[0].hp = 10
		assert(not Strategy.reason(g,i,1))
		var amount := g.food
		Strategy.act(g,i,1)
		assert(g.gold==old-post.cost-post.fee and Strategy.reason(g,i,1))
		if "food" in post: assert(g.food==amount+post.food)
		if "heal" in post: assert(g.roster[0].hp==mini(g.roster[0].max_hp,10+post.heal))
		if "boost" in post: assert(g.morale==72+post.boost)
		match i:
			6:
				# Place the same active patrol at each side of the watch line.
				# A live bandit might have been routed on the way to the tower.
				var probe := Campaign.new()
				assert(Campaign.March.start(probe,Campaign.March.Geo.PLACES[9],0,9).is_empty())
				var bandit:Dictionary = probe.war.parties.filter(func(p): return p.kind=="bandit")[0]
				bandit.pos = probe.march.pos+Vector2(32,0)
				assert(Campaign.Encounters.interceptor(probe)==bandit)
				probe.strategy.pacts = g.strategy.pacts.duplicate()
				assert(not Campaign.Encounters.interceptor(probe))
				bandit.pos = probe.march.pos+Vector2(15,0)
				assert(Campaign.Encounters.interceptor(probe)==bandit)
			7,13: assert(g.strategy.freight==i)
			10:
				var quicker := Strategy.route(g,0)
				assert(quicker.hours==mini(unassisted.hours,maxi(24,unassisted.hours-24)))
				assert(g.travel_days(0)==quicker.days)
			12: assert(g.food==amount+24)
			14: assert(g.morale==87 and Strategy.route(g,11).healing==9)
			15: assert(g.roster[0].hp==34)
		if "stat" in post:
			var copy := g.party()
			assert(copy[0][post.stat] >= g.roster[0][post.stat]+post.bonus)
		assert(g._valid_save(g._save_data()))
		Strategy.act(g,i,0)
		assert(g.strategy.pacts.is_empty())
		g.travel(0,1)
		g.travel(i,1)
		assert(g.fame==2 and g._valid_save(g._save_data()))
	return true

func _freight():
	var g := Campaign.new()
	g.gold = 2000
	g.food = 200
	for i in [13,12,7]:
		g.travel(i,1)
		Strategy.act(g,i,0)
	Strategy.act(g,7,1)
	assert(g.strategy.deadline==g.day+4)
	var start := g.gold
	var rations := g.food
	var p := Strategy.route(g,4,1)
	assert(g.day+p.days<=g.strategy.deadline)
	g.travel(4,1)
	assert(g.strategy.freight==-1 and g.gold==start-p.gold+p.days*6+155+50)
	assert(g.food==rations-p.food+p.days*2)
	g.travel(13,1)
	Strategy.act(g,13,1)
	assert(g.strategy.freight==13 and g.strategy.deadline==g.day+3)
	for i in 4: g.rest()
	assert(g.strategy.freight==-1 and g.strategy.deadline==0)
	assert(not Strategy.completed(g.strategy,13))
	for i in 2: g.rest()
	Strategy.act(g,13,1)
	assert(g.strategy.freight==13)
	return true

func _deliveries():
	var count := 0
	for i in range(6,6+Strategy.POSTS.size()):
		var post:Dictionary = Strategy.POSTS[i-6]
		if "delivery" not in post: continue
		count += 1
		var g := Campaign.new()
		g.gold = 1500
		g.food = 200
		g.march = Campaign.March.fresh(i)
		Strategy.arrive(g,i)
		Strategy.act(g,i,1)
		assert(g.strategy.freight==i and g.strategy.deadline==g.day+post.time)
		assert(Strategy.cargo(g).contains(Strategy.site(g,post.delivery).name))
		assert(g.save_game(path))
		var loaded := Campaign.new()
		assert(loaded.load_game(path) and loaded.strategy==g.strategy)
		for mode in 3:
			var route := Strategy.route(g,post.delivery,mode)
			assert(route.hours<=post.time*24 and route.gold+post.fee<post.pay)
		var escorted := Strategy.route(g,post.delivery,1)
		var start := g.gold
		var rations := g.food
		g.travel(post.delivery,1)
		assert(g.gold==start-escorted.gold+post.pay)
		assert(g.food==rations-escorted.food+post.get("provisions",0))
		assert(Strategy.completed(g.strategy,i) and g.strategy.freight==-1)
		assert(g.save_game(path) and loaded.load_game(path))
		assert(Strategy.completed(loaded.strategy,i))
		# A return after the former six-day cooldown may never pay twice.
		for day in 7: loaded.rest()
		loaded.march = Campaign.March.fresh(i)
		Strategy.arrive(loaded,i)
		var before := loaded._save_data().duplicate(true)
		assert(Strategy.act(loaded,i,1)=="Delivery complete")
		assert(before==loaded._save_data())
	assert(count==11)
	return true

func _subsidies():
	var g := Campaign.new()
	g.gold = 1000
	g.food = 150
	g.strategy.pacts = [16,20,25]
	g.strategy.seen = [16,20,25]
	assert(Strategy.daily_gold(g)==g.wages()-1)
	var plan := Strategy.route(g,28)
	g.travel(28)
	assert(g.gold==1000-plan.days)
	g.strategy.pacts = [22,23,32]
	g.strategy.seen.append_array([22,23,32])
	assert(Strategy.daily_food(g)==2 and Strategy.daily_gold(g)==8)
	# The first partial day still includes hours of normal travel.
	var food := g.food
	plan = Strategy.route(g,39,2)
	g.travel(39,2)
	assert(g.food==food-plan.food+2*plan.days and g.food<=food)
	food = g.food
	g.roster.resize(1)
	assert(Strategy.daily_gold(g)==g.wages()-1 and Strategy.daily_food(g)==1)
	var gold := g.gold
	g.rest()
	assert(g.gold==gold-1 and g.food==food)
	return true

func _battle():
	var g := Campaign.new()
	g.gold = 3000
	g.food = 300
	for i in [8,9,15,11]:
		g.travel(i,1)
		if i==11: assert(Strategy.reason(g,i,0))
		Strategy.act(g,i,0)
	assert(g.strategy.pacts==[8,9,15])
	Strategy.act(g,11,1)
	g.travel(0,1)
	var combat := Combat.new()
	var original:Dictionary = g.roster[0].duplicate(true)
	combat.start(g.party(),g.contract(0))
	var soldier:Dictionary = combat.units[0]
	assert(soldier.power==original.power+1 and soldier.defense==original.defense+11 and soldier.mend==original.mend+1)
	assert(g.roster[0]==original and g.take_oath("none"))
	g.battle = combat.dump()
	assert(g.save_game(path))
	var restored := Campaign.new()
	assert(restored.load_game(path) and restored.strategy==g.strategy and restored.battle==g.battle)
	var report := combat.report()
	report.result = "retreat"
	restored.finish_battle(report)
	assert(restored.strategy.drill==-1 and restored.party()[0].defense==original.defense+4)
	return true

func _saves():
	# Keep active cargo, close previously used routes and leave unused
	# services alone. A second pass must preserve new cooldowns and flags.
	var s := Strategy.fresh()
	s.ready = [6,9,0,0,0,0,0,8,0,0]
	s.seen = [6,7,13]
	s.freight = 7
	s.deadline = 7
	assert(Strategy.expand_legacy(s) and Strategy.valid(s,0,4,false))
	assert(s.ready.size()==34 and s.ready[0]==6 and s.ready[-1]==0)
	assert(not Strategy.completed(s,7) and Strategy.completed(s,13))
	var migrated := s.duplicate(true)
	assert(Strategy.expand_legacy(s) and s==migrated)
	s.ready[1] = Strategy.DELIVERED
	assert(not Strategy.valid(s,0,4,false))
	s = migrated.duplicate(true)
	s.ready[0] = Strategy.DELIVERED
	assert(not Strategy.valid(s,0,4,false))
	assert(not Strategy.expand_legacy({"ready":[1],"freight":-1}))
	var g := Campaign.new()
	g.travel(1)
	var old := g._save_data().duplicate(true)
	old.erase("strategy")
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_var(old)
	file.close()
	var loaded := Campaign.new()
	assert(loaded.load_game(path) and loaded.strategy.position==1)
	g.travel(9,1)
	Strategy.act(g,9,0)
	assert(g.save_game(path) and loaded.load_game(path))
	assert(g._save_data()==loaded._save_data())
	for bad in [{"pacts":[9,9]},{"position":23},{"ready":[1]},{"pacts":[3]},{"seen":[]},{"freight":8},{"drill":8}]:
		var copy := g._save_data().duplicate(true)
		copy.strategy.merge(bad,true)
		assert(not g._valid_save(copy))
	return true

func _click(key:String):
	await process_frame
	await process_frame
	for region in (m.panel.regions if m.modal else m.atlas.regions):
		if region.key!=key or not region.enabled: continue
		var center:Vector2 = region.rect.get_center()
		if m._area(center).get("key","")!=key: continue
		var ev := InputEventMouseButton.new()
		ev.position = center
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = true
		m._input(ev)
		checks += 1
		return true
	push_error("Map control missing or obscured: "+key)
	return false

func _click_site(site:int):
	# Selecting a site at overview zoom now zooms in on that province.
	m.atlas.follow = false
	m.atlas.zoom = 0.75
	m.atlas.center = Campaign.March.Geo.PLACES[site]
	m.atlas._bound()
	return await _click("site/%d"%site)

func _atlas():
	m = load("res://main.tscn").instantiate()
	m.save_path = path
	m.muted = true
	m.mixer.mute(true)
	root.add_child(m)
	await process_frame
	assert(m.place==9 and m.game.strategy.position==9)
	m.game.gold = 1000
	m.game.food = 100
	assert(await _click("zoom/0"))
	for site in Campaign.March.Geo.PLACES.size():
		assert(await _click_site(site))
		assert(m.place==site)
	assert(await _click("war"))
	assert(m.modal=="war")
	assert(await _click("locate/2"))
	assert(m.place==2 and not m.modal)
	assert(await _click_site(13))
	assert(await _click("pace/2"))
	assert(await _click("pace/1"))
	assert(await _click("travel"))
	assert(await _arrive(13))
	assert(m.game.strategy.position==13)
	assert(await _click("post/0"))
	assert(await _click("post/1"))
	assert(m.game.strategy.freight==13)
	m.toast_left = 0
	assert(await _click_site(3))
	assert(m.place==3)
	assert(await _click("travel"))
	assert(await _arrive(3))
	assert(m.game.strategy.freight==-1 and m.game.location==3)
	m.mixer.stop()
	await create_timer(0.2).timeout
	return true

func _arrive(dest:int) -> bool:
	for tick in 1200:
		if m.atlas.caught: m.command("contact/2")
		if not m.game.march.moving: return m.game.march.site==dest
		if not m.atlas.running: m.command("play")
		m.atlas.advance(.25)
	return false
