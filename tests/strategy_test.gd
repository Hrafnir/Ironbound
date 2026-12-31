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
	var ok = _roads() and _posts() and _freight() and _battle() and _saves()
	if ok: ok = await _atlas()
	if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	if ok: print("PASS  Strategy · 720 journeys, ten pacts and services, cargo, combat, migration and %d map clicks"%checks)
	quit(0 if ok else 1)

func _roads():
	var g := Campaign.new()
	g._seed = 9
	g.food = 5000
	g.gold = 50000
	for start in 16:
		g.strategy.position = start
		for dest in 16:
			if start==dest: continue
			for mode in 3:
				var p := Strategy.route(g,dest,mode)
				assert(p.path.front()==start and p.path.back()==dest)
				assert(p.days>=1 and p.days<=6 and p.food>0 and p.gold>0 and p.risk<=65)
				if mode==1: assert(p.risk==0 and p.toll>0)
				if mode==2: assert(p.healing==0 and p.meals==2)
	g.strategy.position = 0
	var base := Strategy.route(g,7)
	assert(base.days==3 and base.risk>0)
	var forced := Strategy.route(g,7,2)
	assert(forced.days==2 and forced.food==4 and forced.risk>base.risk)
	var day := g.day
	var gold := g.gold
	var food := g.food
	g.roster[0].hp = 20
	g.travel(7,2)
	assert(g.day==day+forced.days and g.food==food-forced.food and g.gold==gold-forced.gold)
	assert(g.roster[0].hp<=20)
	g.gold = 0
	var before := g._save_data().duplicate(true)
	g.travel(0,1)
	assert(before==g._save_data())
	var hit := false
	for n in 32:
		g.reset()
		g._seed = 1+n
		g.travel(7,2)
		if g.morale==66:
			assert(g.roster[0].hp==g.roster[0].max_hp-8)
			hit = true
			break
	assert(hit)
	return true

func _posts():
	var g := Campaign.new()
	for i in range(6,16):
		g.reset()
		g.gold = 999
		g.travel(i,1)
		assert(g.location==0 and g.strategy.position==i and g.fame==2)
		assert(not g.contract(0).available and not g.take_oath("none"))
		assert(not Strategy.reason(g,i,0))
		var post := Strategy.site(g,i)
		var old := g.gold
		Strategy.act(g,i,0)
		assert(g.strategy.pacts==[i] and g.gold==old-post.cost)
		g.roster[0].hp = 10
		assert(not Strategy.reason(g,i,1))
		var amount := g.food
		Strategy.act(g,i,1)
		assert(g.gold==old-post.cost-post.fee and Strategy.reason(g,i,1))
		match i:
			6: assert(Strategy.route(g,9).risk==0)
			7,13: assert(g.strategy.freight==i)
			10: assert(g.travel_days(0)==1)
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
	g.travel(4,1)
	assert(g.strategy.freight==-1 and g.gold==start-p.gold+p.days*6+155+50)
	assert(g.food==rations-p.food+p.days*2)
	g.travel(13,1)
	Strategy.act(g,13,1)
	assert(g.strategy.freight==13 and g.strategy.deadline==g.day+3)
	for i in 4: g.rest()
	assert(g.strategy.freight==-1 and g.strategy.deadline==0)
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
	for region in m.atlas.regions:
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
	for region in 3:
		assert(await _click("province/%d"%region))
		for site in range(Strategy.FIRST[region],Strategy.FIRST[region+1]):
			assert(await _click("site/%d"%site))
			assert(m.place==site)
	assert(await _click("site/13"))
	assert(await _click("pace/2"))
	assert(await _click("pace/1"))
	assert(await _click("travel"))
	await create_timer(1.1).timeout
	assert(m.game.strategy.position==13)
	assert(await _click("post/0"))
	assert(await _click("post/1"))
	assert(m.game.strategy.freight==13)
	assert(await _click("province/0"))
	assert(m.place==3)
	assert(await _click("travel"))
	assert(m.game.strategy.freight==-1 and m.game.location==3)
	m.mixer.stop()
	await create_timer(0.2).timeout
	return true
