extends SceneTree
## godot --headless --path Ironbound -s res://tests/migration_test.gd
## Optional historical files in user:// are read only. The generated cases
## also run on a clean checkout or with -- --generated-only.
const Campaign = preload("res://campaign.gd")
const Combat = preload("res://combat.gd")
const March = preload("res://march.gd")
const Geo = preload("res://geography.gd")
const War = preload("res://war.gd")
const Strategy = preload("res://strategy.gd")
const Encounters = preload("res://encounters.gd")
const Winter = preload("res://winter.gd")
const HISTORICAL := ["test_old.sav","test_old_battle.sav",
	"v04-battle.sav","v04-outpost.sav","v04-valley.sav","v05-contract.sav","v05-march.sav",
	"v07-contract.sav","v07-field.sav","v07-march.sav","v07-paid.sav",
	"v07-bridge.sav","v07-wolfscar.sav","v07-won.sav"]
const WORLD_FIELDS := ["war", "march", "contacts"]
var scratch := "user://migration-run-%d-%d.sav" % [OS.get_process_id(), Time.get_ticks_usec()]
var files_checked := 0
var generated := 0
var checkpoints := 0


func _init() -> void:
	if not OS.is_debug_build() or DisplayServer.get_name() != "headless":
		quit(1)
		return
	var temporary := [scratch, scratch+".tmp"]
	for filename in temporary:
		if FileAccess.file_exists(filename):
			quit(1)
			return
	var passed = _historical() and _generated() and _journeys() and _malformed()
	for filename in temporary:
		if FileAccess.file_exists(filename):
			DirAccess.remove_absolute(filename)
	if passed:
		print("PASS  Migration · %d historical saves, %d generated, %d hourly checkpoints, battle continuity and rejected corrupt saves" % [files_checked, generated, checkpoints])
	quit(0 if passed else 1)


func _historical():
	if OS.get_cmdline_user_args().has("--generated-only"):
		return true
	for name in HISTORICAL:
		var filename:String = "user://"+name
		if not FileAccess.file_exists(filename):
			continue
		var original := FileAccess.get_file_as_bytes(filename)
		var source := FileAccess.open(filename, FileAccess.READ)
		assert(source != null)
		var old:Dictionary = source.get_var(false)
		source.close()
		assert(_check_legacy(filename, old), name)
		assert(original == FileAccess.get_file_as_bytes(filename))
		print("Verified %s · schema %d, day %d, %s" % [name,old.version,old.day,"battle" if old.battle else "overland"])
		files_checked += 1
	return true


func _store_copy(data:Dictionary) -> bool:
	var file := FileAccess.open(scratch,FileAccess.WRITE)
	if file==null: return false
	file.store_var(data,false)
	file.close()
	return true


func _check_legacy(filename:String, old:Dictionary):
	var g := Campaign.new()
	assert(g.load_game(filename), "Cannot read "+filename)
	var upgraded := g._save_data().duplicate(true)
	assert(upgraded.version==Campaign.SAVE_VERSION and g._valid_save(upgraded))
	# These are additive upgrades. Compare each previously saved field,
	# including inventory identity, rather than only checking the new types.
	for key in old:
		if key in ["roster","fallen"]:
			assert(upgraded[key].size()==old[key].size())
			for index in old[key].size():
				var soldier:Dictionary = old[key][index]
				var migrated:Dictionary = upgraded[key][index]
				for stat in soldier:
					assert(migrated[stat]==soldier[stat], "Changed soldier field "+stat)
				if not soldier.has("training"):
					assert(migrated.training==Campaign.Armory.Progression.fresh(soldier.level))
		elif key=="strategy":
			assert(_posts(old.strategy,upgraded.strategy))
		elif key=="war":
			assert(_war(old.war,upgraded.war))
		elif key!="version":
			assert(upgraded[key]==old[key], "Changed saved field "+key)
	var position:int = old.strategy.position if old.has("strategy") else old.location
	assert(g.strategy.position==position and g.location==old.location)
	if not old.has("war"):
		assert(g.march==March.fresh(position) and g.contacts==Encounters.fresh())
		var initial := War.fresh(old.seed)
		initial.hour = (old.day-1)*24
		initial.diplomacy = Campaign.Diplomacy.fresh(initial)
		initial.freed = old.wins[5]>0
		assert(g.war==initial)
	if not old.has("plot"):
		var step := 1 if old.wins[0]>0 else 0
		if old.wins[5]>0: step = Winter.DONE
		if old.battle.get("kind")=="final": step = Winter.FINAL
		var contract:bool = old.battle and old.battle.get("kind")!="field"
		assert(g.plot.step==step and g.plot.legacy_job==(old.location if contract else -1))
		assert(g.plot==Winter.migrate(old) and g.plot.deeds.is_empty())
	if not old.has("oath"):
		assert(g.oath=="none" and not g._sworn and g.oaths_kept==0 and g.oaths_broken==0)
	if old.version==1:
		assert(g.roster[0].gear.has("main") and g.stash and g.shop)
	if g.march.site>=6:
		assert(not g.contract(g.location).available and Strategy.here(g)==Strategy.site(g,position).name)
	if g.war.freed and g.status=="active":
		assert(g.contract(5).kind!="final")
	# A second serialization must never repeat gear, training or world migration.
	assert(g.save_game(scratch))
	var other := Campaign.new()
	assert(other.load_game(scratch) and other._save_data()==upgraded)
	if old.battle:
		assert(_continue_battle(g,other))
		assert(g.plot.legacy_job==-1)
		if old.wins[0]>=2 and old.location==0:
			assert(g.contract(0).kind=="cleared")
	elif g.march.moving:
		var destination:int = g.march.dest
		var cargo:int = g.strategy.freight
		for i in g.march.hours:
			assert(March.tick(g)==March.tick(other) and g._save_data()==other._save_data())
		assert(not g.march.moving and g.march.site==destination)
		if cargo>=6 and Strategy.POSTS[cargo-6].delivery==destination:
			assert(g.strategy.freight==-1 and Strategy.completed(g.strategy,cargo))
	elif filename.ends_with("v07-paid.sav"):
		assert(Strategy.completed(g.strategy,7) and g.strategy.freight==-1)
		g.travel(7)
		assert(Strategy.reason(g,7,1)=="Delivery complete")
		var gold := g.gold
		Strategy.act(g,7,1)
		assert(g.gold==gold and g.strategy.freight==-1)
	return true


func _posts(old:Dictionary,upgraded:Dictionary):
	for key in old:
		if key!="ready": assert(old[key]==upgraded[key])
	assert(upgraded.ready.size()==34)
	for i in upgraded.ready.size():
		var expected:int = old.ready[i] if i<old.ready.size() else 0
		if old.ready.size()==10 and expected>0 and "delivery" in Strategy.POSTS[i] and old.freight!=i+6:
			expected = Strategy.DELIVERED
		assert(upgraded.ready[i]==expected,"Changed service at "+War.NAMES[i+6])
	return true


func _war(old:Dictionary,upgraded:Dictionary):
	assert(War.valid(upgraded) and upgraded.owners.size()==40 and upgraded.parties.size()==38)
	for key in old:
		if key in ["parties","owners"]:
			assert(upgraded[key].slice(0,old[key].size())==old[key])
		else:
			assert(upgraded[key]==old[key],"Changed war field "+key)
	return true


func _continue_battle(g,other):
	var a := Combat.new()
	var b := Combat.new()
	assert(a.restore(g.battle) and b.restore(other.battle))
	assert(a.dump()==b.dump() and a.dump().rng==g.battle.rng)
	# Let the enemy spend its remaining AP. Normalized legacy equipment,
	# initiative, damage rolls and the subsequent campaign report must agree.
	if not a.result and a.turn==0:
		a.end_turn()
		b.end_turn()
	for i in 64:
		if a.result or a.turn==0: break
		a.enemy_step()
		b.enemy_step()
		assert(a.dump()==b.dump())
	if not a.result:
		a.retreat()
		b.retreat()
	assert(not a.result.is_empty() and a.report()==b.report())
	assert(g.finish_battle(a.report())==other.finish_battle(b.report()))
	assert(g.battle.is_empty() and g._save_data()==other._save_data())
	return true


func _snapshot(g,version:int,with_posts:bool):
	var data:Dictionary = g._save_data().duplicate(true)
	data.erase("plot")
	for key in WORLD_FIELDS: data.erase(key)
	if with_posts:
		data.strategy.ready.resize(10)
	else:
		data.erase("strategy")
		for s in data.roster+data.fallen: s.erase("training")
	if version==1:
		data.version = 1
		for key in Campaign.INVENTORY_FIELDS: data.erase(key)
		var schema:Dictionary = g._original_stats(0)
		for s in data.roster+data.fallen:
			for key in s.keys():
				if not schema.has(key): s.erase(key)
		for u in data.battle.get("units",[]):
			for key in ["weapon_name","crit","weight","piercing","mend","ward","hits"]:
				u.erase(key)
	return data


func _exercise(data:Dictionary):
	assert(_store_copy(data) and _check_legacy(scratch,data))
	generated += 1
	return true


func _generated():
	var g := Campaign.new()
	g.upgrade(1,"weapon")
	g.upgrade(2,"armor")
	var pioneer:Dictionary = _snapshot(g,1,false)
	for key in ["oath","oath_member","sworn","oaths_kept","oaths_broken"]:
		pioneer.erase(key)
	assert(_exercise(pioneer))
	var duel := Combat.new()
	duel.start(g.party(),g.contract(0))
	assert(g.take_oath("champion",2))
	duel.end_turn()
	duel.enemy_step()
	g.battle = duel.dump()
	assert(_exercise(_snapshot(g,1,false)))
	assert(_exercise(_snapshot(g,2,false)))
	assert(_exercise(_snapshot(g,2,true)))
	g.reset()
	g.gold = 3000
	g.food = 300
	g.travel(3,1)
	assert(_exercise(_snapshot(g,2,false)))
	g.travel(7,1)
	Strategy.act(g,7,0)
	Strategy.act(g,7,1)
	g.travel(9,1)
	Strategy.act(g,9,0)
	Strategy.act(g,9,1)
	assert(g.strategy.freight==7 and g.strategy.drill==9 and g.strategy.pacts==[7,9])
	assert(_exercise(_snapshot(g,2,true)))
	g.reset()
	g.fame = 60
	g.plot.step = Winter.FINAL
	g.travel(5)
	assert(g.contract(5).available)
	var finale := Combat.new()
	finale.start(g.party(),g.contract(5))
	g.battle = finale.dump()
	assert(_exercise(_snapshot(g,2,true)))
	g.battle = {}
	var units := []
	for member in g.roster: units.append({"id":member.id,"hp":member.hp,"kills":1})
	g.finish_battle({"result":"victory","rounds":4,"party":units})
	assert(g.status=="won" and g.plot.step==Winter.DONE and _exercise(_snapshot(g,2,true)))
	g.continue_company()
	assert(g.status=="active" and _exercise(_snapshot(g,2,true)))
	return _old_world()


func _v07(g) -> Dictionary:
	var old:Dictionary = g._save_data().duplicate(true)
	old.erase("plot")
	old.strategy.ready.resize(10)
	old.war.owners.resize(War.LEGACY_SITES)
	old.war.parties.resize(War.LEGACY_PARTIES)
	old.war.erase("frontier_rng")
	old.war.erase("writs")
	return old


# Recreate the last sixteen-site save layout even on a clean checkout.
func _old_world():
	var g := Campaign.new()
	g._seed = 441
	g.war = War.fresh(g._seed)
	g.food = 150
	g.gold = 1200
	g._wins[0] = 1
	g.strategy.seen = [7,9]
	g.strategy.ready[1] = g.day+3
	g.strategy.ready[3] = g.day+2
	g.strategy.pacts = [9]
	assert(not March.start(g,Geo.PLACES[13],2,13))
	for hour in 7: March.tick(g)
	var old := _v07(g)
	assert(old.war.sieges[2] and _exercise(old))
	# Exercise a frozen field battle with a live pair of opposing parties.
	g.reset()
	g._seed = 441
	g.war = War.fresh(g._seed)
	March.tick(g)
	var op:Dictionary = Campaign.Field.choices(g.war,11,g._seed)[0]
	g.march.site = -1
	g.march.pos = Campaign.Field.point(g.war,g.march.pos,op)
	var f := Combat.new()
	assert(op.mode=="clash" and g.begin_field(op,f))
	assert(_exercise(_v07(g)))
	# A repeat patrol deployed under the old rules can be finished once.
	g.reset()
	var job := g.contract(0)
	g._wins[0]=4
	job.seed+=4*191
	job.difficulty+=2
	f.start(g.party(),job)
	g.battle=f.dump()
	assert(_exercise(_v07(g)))
	return true


func _checkpoint(g):
	var data:Dictionary = g._save_data().duplicate(true)
	assert(g.save_game(scratch))
	var copy := Campaign.new()
	assert(copy.load_game(scratch) and copy._save_data()==data)
	checkpoints += 1
	return copy


func _journeys():
	for pace in 3:
		var g := Campaign.new()
		g.gold = 1500
		g.food = 180
		g._seed = 441
		g.war = War.fresh(g._seed)
		g.contacts.towns[0] = 24
		g.contacts.parties[7] = 19
		g.contacts.support = War.party(g.war,7).name
		var plan := March.plan(g,Geo.PLACES[13],pace,13)
		assert(plan.hours>25 and not March.start(g,Geo.PLACES[13],pace,13))
		var copy = _checkpoint(g)
		assert(copy)
		for elapsed in range(1,plan.hours+1):
			assert(March.tick(g)==March.tick(copy))
			assert(g._save_data()==copy._save_data())
			if elapsed in [1,7,17,23,24,25,plan.hours-1,plan.hours]:
				copy = _checkpoint(copy)
				assert(copy)
		assert(copy.march.site==13 and copy.war.hour==plan.hours)
		assert(copy.gold==1500-plan.gold and copy.food==180-plan.food)
		assert(not March.start(g,Geo.PLACES[3],pace,3))
		for i in 3: March.tick(g)
		March.stop(g)
		copy = _checkpoint(g)
		assert(copy and not copy.march.moving and copy.march.site==-1)
		assert(not March.redirect(copy,Geo.PLACES[13]))
		for i in copy.march.hours: March.tick(copy)
		assert(copy.march.site==13 and copy.fame==2)
	return true


func _malformed():
	# A partially missing world is damage, not a historical save. Failed
	# loads must leave an unrelated active march completely unchanged.
	var g := Campaign.new()
	assert(not March.start(g,Geo.PLACES[13],2,13))
	for i in 7: March.tick(g)
	var good := g._save_data().duplicate(true)
	for key in WORLD_FIELDS+["time","party","location","route","contacts_data","lost_city","bad_post",
			"partial_world","partial_posts","plot","frontier_order"]:
		var bad := good.duplicate(true)
		match key:
			"time": bad.war.hour += 24
			"party": bad.war.parties[0].target = Geo.PLACES.size()
			"partial_world":
				bad.erase("plot")
				bad.war.owners.resize(16)
			"partial_posts":
				bad = _v07(g)
				bad.strategy.ready.resize(11)
			"plot": bad.plot.step = 10
			"frontier_order":
				bad = _v07(g)
				bad.war.parties[7].home = 24
			"location": bad.march.site = 4
			"route": bad.march.steps[0] = 0
			"contacts_data": bad.contacts.towns[0] = -1
			"lost_city": bad.war.owners[5] = 2
			"bad_post":
				for field in WORLD_FIELDS: bad.erase(field)
				bad.strategy.position = 99
			_: bad.erase(key)
		assert(_store_copy(bad))
		assert(not g.load_game(scratch) and good==g._save_data(), "Accepted corrupted "+key)
	return true
