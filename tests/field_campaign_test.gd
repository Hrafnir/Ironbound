extends SceneTree
## Headless campaign integration. Every result comes from Combat.report()
## after ordinary player orders, guest AI and enemy AI, or an actual retreat.
## Old version 0.5 files are optional and always opened in read-only mode.
const Game = preload("res://campaign.gd")
const Combat = preload("res://combat.gd")
const Field = preload("res://field_orders.gd")
const War = preload("res://war.gd")
const March = preload("res://march.gd")
const Geo = preload("res://geography.gd")
var scratch := "user://field-campaign-%d-%d.sav" % [OS.get_process_id(),Time.get_ticks_usec()]
var archived := 0
var fights := 0


func _init():
	if not OS.is_debug_build() or DisplayServer.get_name()!="headless":
		quit(1)
		return
	if FileAccess.file_exists(scratch) or FileAccess.file_exists(scratch+".tmp"):
		quit(1)
		return
	var ok = _compatibility() and _validation() and _rewards() and _outpost() and _midnight() and _casualties()
	for filename in [scratch,scratch+".tmp"]:
		if FileAccess.file_exists(filename): DirAccess.remove_absolute(filename)
	if ok:
		print("PASS  Field campaign · %d real reports, guest restoration, raids, both sides of clashes and sieges, scars, payroll, %d optional 0.5 saves"%[fights,archived])
	quit(0 if ok else 1)


func _company(veterans:bool=false):
	var g := Game.new()
	g._seed = 441
	g.war = War.fresh(g._seed)
	g.gold = 4000
	g.food = 200
	for faction in g.reputation: g.reputation[faction] = 1
	if veterans:
		g.fame = 60
		g.recruit()
		g.recruit()
		for s in g.roster:
			g.choose_origin(s.id,1)
			for i in 2:
				g.upgrade(s.id,"weapon")
				g.upgrade(s.id,"armor")
				g.train(s.id,"finesse")
	return g


func _resume(g):
	assert(g._valid_save(g._save_data()) and g.save_game(scratch))
	var loaded := Game.new()
	assert(loaded.load_game(scratch))
	assert(loaded._save_data()==g._save_data())
	return loaded


func _compatibility():
	# Also exercise both workflows without local fixtures.
	for kind in ["contract","march"]:
		var g = _company()
		if kind=="contract":
			var f := Combat.new()
			f.start(g.party(),g.contract(0))
			assert(g.take_oath("champion",2))
			f.end_turn()
			f.enemy_step()
			g.battle = f.dump()
		else:
			assert(March.start(g,Geo.PLACES[13],2,13).is_empty())
			for hour in 7: March.tick(g)
		assert(_continue_old(g,kind))
		var filename:String = "user://v05-"+kind+".sav"
		if OS.get_cmdline_user_args().has("--generated-only") or not FileAccess.file_exists(filename):
			continue
		var original := FileAccess.get_file_as_bytes(filename)
		var source := FileAccess.open(filename,FileAccess.READ)
		assert(source!=null)
		var old:Dictionary = source.get_var(false)
		source.close()
		var loaded := Game.new()
		assert(loaded.load_game(filename),filename)
		assert(loaded.war.parties.slice(0,War.LEGACY_PARTIES)==old.war.parties)
		assert(loaded.war.owners.slice(0,War.LEGACY_SITES)==old.war.owners)
		assert(War.expand_legacy(old.war))
		assert(loaded.war==old.war and loaded.march==old.march and loaded.battle==old.battle)
		assert(loaded.roster==old.roster and loaded.stash==old.stash)
		assert(_continue_old(loaded,kind))
		assert(original==FileAccess.get_file_as_bytes(filename))
		archived += 1
	return true


func _continue_old(g,kind:String):
	var copy = _resume(g)
	assert(copy)
	if kind=="march":
		assert(g.march.moving and not g.battle)
		var dest:int = g.march.dest
		for i in g.march.hours:
			assert(March.tick(copy)==March.tick(g))
		assert(not g.march.moving and g.march.site==dest)
	else:
		assert(g.battle and g.battle.kind!="field")
		var a := Combat.new()
		var b := Combat.new()
		assert(a.restore(g.battle) and b.restore(copy.battle))
		for step in 96:
			if a.turn==0 or a.result: break
			a.enemy_step()
			b.enemy_step()
		a.retreat()
		b.retreat()
		assert(a.result and a.dump()==b.dump())
		assert(g.finish_battle(a.report())==copy.finish_battle(b.report()))
		assert(not g.battle and not g._sworn)
	assert(g._save_data()==copy._save_data())
	return true


func _near(g,op:Dictionary):
	g.march.pos = Field.point(g.war,g.march.pos,op)
	g.march.site = -1


func _validation():
	var g = _company()
	March.tick(g)
	var op:Dictionary = Field.choices(g.war,11,g._seed)[0]
	assert(op.mode=="clash")
	var f := Combat.new()
	g.march.pos = Geo.PLACES[5]
	g.march.site = -1
	var unchanged:Dictionary = g._save_data().duplicate(true)
	assert(not g.begin_field(op,f) and unchanged==g._save_data())
	_near(g,op)
	unchanged = g._save_data().duplicate(true)
	var forged := op.duplicate(true)
	forged.reward += 1
	assert(not g.begin_field(forged,f) and unchanged==g._save_data())
	assert(g.begin_field(op,f) and not g.begin_field(op,f))
	assert(not g._sworn and g.oath=="none" and not g.march.moving)
	assert(g._valid_save(g._save_data()))
	var saved:Dictionary = g._save_data().duplicate(true)
	for issue in ["reward","participant","far","missing","duplicate","leader","guest","sworn","seed","ended","deployment"]:
		var bad := saved.duplicate(true)
		match issue:
			"reward": bad.battle.operation.reward += 500
			"participant": bad.war.parties[op.enemy-1].strength += 1
			"far": bad.march.pos = Geo.PLACES[5]
			"missing": bad.battle.erase("operation")
			"duplicate": bad.battle.units[0].party_id = bad.roster[1].id
			"leader": bad.battle.units[0].leader = true
			"guest": bad.battle.units[bad.roster.size()].party_id = 999
			"sworn": bad.sworn = true
			"seed": bad.seed += 1
			"ended": War.scatter(bad.war,op.enemy)
			"deployment":
				bad.battle.units[0].party_id = bad.roster[1].id
				bad.battle.units[1].party_id = bad.roster[0].id
		assert(not g._valid_save(bad),"Accepted bad field data: "+issue)
	assert(g._save_data()==saved)
	return true


# Let the tactical planner issue legal orders for the mercenaries.
# End a round early when no legal attack or movement remains.
func _round(f:Combat):
	for unit in f.units:
		if not f.is_player(unit.id): continue
		for i in 4:
			if f.result or unit.ap<2 or not unit.alive: break
			var order := f._choose_order(unit)
			if not order: break
			assert(f.act(unit.id,order.key,order.pos))
	f.end_turn()
	return true


func _play(f:Combat,skip_orders:bool=false):
	for step in 640:
		if f.result: break
		if f.turn==1: f.enemy_step()
		elif skip_orders: f.end_turn()
		else: assert(_round(f))
	assert(f.result,"No decision reached in "+f.operation.name)
	return f.report()


func _settle_win(g,op:Dictionary):
	var f := Combat.new()
	var before:Dictionary = g._save_data().duplicate(true)
	var midnight:bool = before.war.hour%24+Field.HOURS>=24
	var pay:int = g.wages() if midnight else 0
	var meals:int = g.roster.size()-March._discount(g.roster.size(),g.march.forced) if midnight else 0
	assert(g.begin_field(op,f) and f.operation==op)
	assert(not g._sworn and g.battle==f.dump() and g._valid_save(g._save_data()))
	assert(_round(f))
	if op.ally_kind:
		assert(f.allies_acting and f.turn==1)
		assert(not f.is_player(g.roster.size()))
	# Save before the guest or enemy turn completes, then play both copies.
	f.enemy_step()
	g.battle = f.dump()
	assert(g.war==before.war)
	var loaded = _resume(g)
	var replay := Combat.new()
	assert(loaded and replay.restore(loaded.battle) and replay.dump()==f.dump())
	var report:Dictionary = _play(f)
	assert(report==_play(replay) and f.dump()==replay.dump())
	assert(report.result=="victory","Expected a win for "+op.name+" supporting "+op.ally_name)
	assert(report.party.size()==before.roster.size())
	var allies := 0
	var enemies := 0
	for u in f.units:
		if u.alive or f.is_player(u.id): continue
		if u.team==0: allies += 1
		else: enemies += 1
	assert(report.allied_losses==allies and report.enemy_losses==enemies)
	var expected:Dictionary = before.war.duplicate(true)
	assert(War.intervene(expected,op,report.result,allies,enemies))
	for i in Field.HOURS: War.tick(expected)
	g.battle = f.dump()
	loaded.battle = replay.dump()
	assert(g._valid_save(g._save_data()))
	var text:String = g.finish_battle(report)
	assert(text.begins_with("Victory") and loaded.finish_battle(replay.report())==text)
	assert(g._save_data()==loaded._save_data() and g.war==expected)
	assert(g.war.hour==before.war.hour+Field.HOURS and g.day==before.day+int(midnight))
	assert(not g.battle and not g._sworn and not g.last_loot_kept)
	assert(g._wins==before.wins and g._chapter==before.chapter and g.status=="active")
	assert(g.gold==before.gold+op.reward-pay and g.fame==before.fame+op.fame)
	assert(g.food==before.food+op.rations-meals)
	assert(g.morale==before.morale+(-5 if op.penalty else 3))
	if op.enemy_faction>=0: assert(g.reputation[War.FACTIONS[op.enemy_faction]]==0)
	if op.ally_faction>=0: assert(g.reputation[War.FACTIONS[op.ally_faction]]==2)
	if op.enemy>0: assert(g.contacts.parties[op.enemy]==before.war.hour+24)
	var loot := Game.Catalog.loot(op.site,mini(4,op.difficulty),false,op.seed)
	assert(g.last_loot.size()==loot.size() and g.stash.size()==before.stash.size()+loot.size())
	for i in loot.size():
		var item:Dictionary = g._find_item(g.stash,g.last_loot[i])
		assert(item.name==loot[i].name and item.region==loot[i].region)
	for unit in report.party:
		var member:Dictionary = g._member(unit.id)
		assert(member.kills==unit.kills and (member.level>1 or member.xp>0))
	assert(_resume(g))
	fights += 1
	return true


func _rewards():
	for target in [11,14]:
		var g = _company(true)
		var op:Dictionary = Field.choices(g.war,target,g._seed)[0]
		assert(op.mode=="attack")
		_near(g,op)
		assert(_settle_win(g,op))
		assert(not War.party(g.war,target).strength)
		assert(g.war.robberies==(1 if op.enemy_kind=="caravan" else 0))
	for side in 2:
		var g = _company(true)
		March.tick(g)
		var op:Dictionary = Field.choices(g.war,11,g._seed)[side]
		assert(op.mode=="clash")
		_near(g,op)
		assert(_settle_win(g,op))
		assert(not War.party(g.war,op.enemy).strength and War.party(g.war,op.ally).strength>0)
		assert(g.war.robberies==(1 if op.enemy_kind=="caravan" else 0))
	for side in 2:
		var g = _company(true)
		for i in 7: March.tick(g)
		var op:Dictionary = Field.choices(g.war,-3,g._seed)[side]
		assert(op.mode=="siege" and op.assault==(side==1))
		_near(g,op)
		assert(op.site!=g.location and _settle_win(g,op))
		assert(not g.war.sieges[2] and g.war.owners[2]==(0 if op.assault else 1))
	return true


func _outpost():
	var g = _company()
	g.travel(6,1)
	assert(g.march.site==6)
	Game.Strategy.act(g,6,1)
	assert(g.strategy.drill==6)
	var target:Dictionary = g.war.parties.filter(func(p):
		return p.kind=="mercenary" and not p.fight and p.strength>0 and Field.target_for(g.war,p)>0)[0]
	target.pos = g.march.pos
	g.contacts.support = target.name
	var op:Dictionary = Field.choices(g.war,target.id,g._seed)[0]
	var f := Combat.new()
	var prepared:Array = g.party()
	assert(g.begin_field(op,f) and g.march.site==6)
	# The scouts still help at the post. The hired company will not attack itself.
	assert(f.units[0].skill==g.roster[0].skill+8 and f.units[0].skill==prepared[0].skill-5)
	assert(f.units[0].defense==prepared[0].defense-3)
	assert(_resume(g))
	f.retreat()
	# A changed participant invalidates the operation before it can consume
	# the pledge, spend the scouts or advance time.
	target.strength += 1
	var stale:Dictionary = g._save_data().duplicate(true)
	g.finish_battle(f.report())
	assert(g._save_data()==stale)
	target.strength -= 1
	assert("Retreat" in g.finish_battle(f.report()))
	assert(g.strategy.drill==-1 and not g.contacts.support)
	assert(g.march.site==6 and g.strategy.position==6 and _resume(g))
	fights += 1
	return true


func _midnight():
	var g = _company()
	g.roster[0].hp = 19
	assert(March.start(g,Geo.PLACES[13],2,13).is_empty())
	for i in 22: March.tick(g)
	assert(g.march.moving and g.march.forced==22)
	var wage:int = g.wages()
	var meals:int = g.roster.size()-March._discount(g.roster.size(),g.march.forced)
	var target:Dictionary = g.war.parties.filter(func(p): return p.kind=="bandit" and not p.fight and p.strength>0)[0]
	target.pos = g.march.pos
	var op:Dictionary = Field.choices(g.war,target.id,g._seed)[0]
	var f := Combat.new()
	assert(g.begin_field(op,f) and not g.march.moving)
	assert(_resume(g))
	f.retreat()
	var old:Dictionary = g._save_data().duplicate(true)
	g.finish_battle(f.report())
	assert(g.war.hour==25 and g.day==2 and g.march.forced==0)
	assert(g.gold==old.gold-wage and g.food==old.food-meals)
	assert(g.morale==old.morale-7 and g.roster[0].hp==19)
	assert(not g.last_loot and g.fame==old.fame and not g.battle)
	assert(_resume(g))
	fights += 1
	# With a victory, midnight still pays the pre-promotion wages and uses
	# exactly the partial forced-march discount already earned on the road.
	g = _company(true)
	assert(March.start(g,Geo.PLACES[13],2,13).is_empty())
	for i in 22: March.tick(g)
	target = g.war.parties.filter(func(p): return p.kind=="bandit" and not p.fight and p.strength>0)[0]
	target.pos = g.march.pos
	op = Field.choices(g.war,target.id,g._seed)[0]
	assert(_settle_win(g,op))
	assert(g.day==2 and g.march.forced==0)
	return true


func _casualties():
	# Repeatedly send the same wounded company against an army. Real enemy
	# attacks first cause lasting scars and then permanent deaths.
	var g = _company()
	for s in g.roster: s.hp = 1
	var old:Dictionary = g._save_data().duplicate(true)
	for id in [1,3]:
		var f := Combat.new()
		var op:Dictionary = Field.choices(g.war,id,g._seed)[0]
		_near(g,op)
		assert(g.begin_field(op,f))
		var report:Dictionary = _play(f,true)
		assert(report.result=="defeat")
		for u in report.party: assert(u.hp==0)
		g.battle = f.dump()
		assert(g._valid_save(g._save_data()))
		assert("Defeat" in g.finish_battle(report))
		assert(g.gold==old.gold and g.fame==old.fame and not g.last_loot)
		if id==1:
			assert(g.roster.size()==4 and g.morale==old.morale-15)
			for i in g.roster.size():
				assert(g.roster[i].scars==1 and g.roster[i].hp==6)
				assert(g.roster[i].max_hp==old.roster[i].max_hp-4)
			assert(g.event.kind=="wound" and _resume(g))
			g.resolve(1)
		else:
			assert(g.status=="lost" and g.fallen.size()==4 and g.roster.is_empty())
			for s in old.roster:
				for item in s.gear.values(): assert(g._find_item(g.stash,item.id))
			assert(_resume(g))
		fights += 1
	return true
