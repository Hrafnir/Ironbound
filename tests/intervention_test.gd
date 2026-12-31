extends SceneTree
## Headless tests for committing a tactical report to a frozen campaign.
## All snapshots stay in memory. No user save is required or touched.
const War = preload("res://war.gd")
const Geo = preload("res://geography.gd")
const OUTCOMES := ["victory","defeat","retreat"]
var reports := 0

func _init():
	if not OS.is_debug_build() or DisplayServer.get_name()!="headless":
		quit(1)
		return
	var ok = _attacks() and _clashes() and _sieges() and _overlap() and _invalid()
	if ok:
		print("PASS  Intervention · %d tactical reports, both sides of clashes and sieges, simultaneous relief, Wolfscar, losses, retreat, save continuity and stale orders" % reports)
	quit(0 if ok else 1)


func _commit(w:Dictionary,op:Dictionary,outcome:String,allied:int=1,enemy:int=2):
	var frozen := op.duplicate(true)
	var hour:int = w.hour
	var rng:int = w.rng
	var initial:int = w.battles
	var previous:String = w.news[0]
	var text := War.intervene(w,op,outcome,allied,enemy)
	assert(text and text.length()<100 and op==frozen)
	assert(w.hour==hour and w.rng==rng and War.valid(w))
	assert(w.battles==initial+(0 if outcome=="retreat" else 1))
	assert(w.news[0]!=previous)
	# The campaign advances another three hours after paying the company.
	# Check both an in-memory snapshot and a restored Variant on each hour.
	var copy:Dictionary = bytes_to_var(var_to_bytes(w))
	var uninterrupted := w.duplicate(true)
	for tick in 3:
		War.tick(copy)
		War.tick(uninterrupted)
		assert(copy==uninterrupted and War.valid(copy))
	reports += 1
	return true


func _attacks():
	for id in [1,7,11,14]:
		for outcome in OUTCOMES:
			var w := War.fresh(441)
			var op := {"mode":"attack","ally":-1,"enemy":id}
			var target := War.party(w,id)
			var strength:int = target.strength
			var treasury:Array = w.treasury.duplicate()
			assert(_commit(w,op,outcome))
			if outcome=="victory":
				assert(target.strength==0 and target.wait>36 and not target.cargo)
				if id==11:
					assert(w.robberies==1 and w.treasury[0]==treasury[0]-12)
				else:
					assert(w.robberies==0 and w.treasury==treasury)
				var settled := w.duplicate(true)
				assert(not War.intervene(w,op,outcome) and settled==w)
			else:
				assert(target.strength==maxi(1,strength-10) and target.wait==0)
				assert(w.treasury==treasury and w.robberies==0)
	var w := War.fresh(2)
	assert(_commit(w,{"mode":"attack","enemy":11},"retreat",0,99))
	assert(War.party(w,11).strength==1 and War.party(w,11).cargo)
	return true


func _clashes():
	for escort in [true,false]:
		for outcome in OUTCOMES:
			var w := War.fresh(441)
			War.tick(w)
			var ally := War.party(w,11 if escort else 14)
			var enemy := War.party(w,ally.enemy)
			assert(enemy.id==(14 if escort else 11))
			var op := {"mode":"clash","ally":ally.id,"enemy":enemy.id}
			var duration:int = ally.fight
			var original:Array = [ally.strength,enemy.strength]
			var funds:Array = w.treasury.duplicate()
			assert(_commit(w,op,outcome))
			if outcome=="retreat":
				assert(ally.fight==duration and enemy.fight==duration)
				assert(ally.enemy==enemy.id and enemy.enemy==ally.id)
				assert(ally.strength==original[0]-5 and enemy.strength==original[1]-10)
				assert(w.treasury==funds and w.robberies==0)
				for hour in duration: War.tick(w)
				assert(w.battles==1 and War.valid(w))
			else:
				var winner := ally if outcome=="victory" else enemy
				var loser := enemy if outcome=="victory" else ally
				assert(winner.strength>0 and loser.strength==0)
				assert(winner.enemy==-1 and loser.enemy==-1 and not winner.fight and not loser.fight)
				if winner.kind=="bandit":
					assert(w.robberies==1 and not loser.cargo and w.treasury[0]==funds[0]-12)
				else:
					assert(w.robberies==0 and winner.cargo and w.treasury[0]==funds[0]+10)
				var settled := w.duplicate(true)
				assert(not War.intervene(w,op,outcome) and settled==w)
	return true


func _front(site:int,relief:bool=false) -> Dictionary:
	var w := War.fresh(413)
	var id := 3 if site==5 else 1
	for p in w.parties:
		if p.id==id or (relief and p.id==3):
			p.pos = Geo.PLACES[site]
			War.dispatch(w,p.id,site)
		else:
			War.scatter(w,p.id,120)
	War.tick(w)
	return w


func _order(w:Dictionary,site:int,assault:bool) -> Dictionary:
	var id:int = w.sieges[site].leader
	return {"mode":"siege","site":site,"assault":assault,
		"ally":id if assault else -1,"enemy":-1 if assault else id}


func _sieges():
	for assault in [true,false]:
		for outcome in OUTCOMES:
			var w := _front(2)
			var op := _order(w,2,assault)
			var leader := War.party(w,1)
			var guards:int = w.garrison[2]
			var army:int = leader.strength
			var progress:int = w.sieges[2].progress
			assert(_commit(w,op,outcome))
			if outcome=="retreat":
				assert(w.sieges[2].progress==progress and w.owners[2]==1)
				assert(leader.strength==army-(5 if assault else 10))
				assert(w.garrison[2]==guards-(10 if assault else 5))
				assert(w.sieges[2].strength==leader.strength and w.captures==0)
			elif (outcome=="victory")==assault:
				assert(not w.sieges[2] and w.owners[2]==0 and w.captures==1)
				assert(leader.strength+w.garrison[2]==army-(5 if assault else 10))
				assert(w.truce[2]>w.hour+3)
			else:
				assert(not w.sieges[2] and w.owners[2]==1 and not leader.strength)
				assert(w.garrison[2]==guards-(10 if assault else 5))
				assert(not w.captures and w.truce[2]>w.hour+3)
			if outcome!="retreat":
				var settled := w.duplicate(true)
				assert(not War.intervene(w,op,outcome) and settled==w)
	for freed in [true,false]:
		for assault in [true,false]:
			var w := _front(5)
			w.freed = freed
			assert(_commit(w,_order(w,5,assault),"victory" if assault else "defeat"))
			assert(not w.sieges[5] and w.owners[5]==(1 if freed else 0))
			assert(w.captures==(1 if freed else 0) and w.freed==freed)
	return true


func _overlap():
	for outcome in OUTCOMES:
		for assault in [true,false]:
			var w := _front(2,true)
			var invader := War.party(w,1)
			var relief := War.party(w,3)
			assert(w.sieges[2].leader==1 and invader.enemy==3 and relief.enemy==1)
			assert(_commit(w,_order(w,2,assault),outcome))
			if outcome!="retreat" and (outcome=="victory")!=assault:
				assert(not invader.strength and relief.enemy==-1 and not relief.fight)
			else:
				assert(invader.enemy==3 and relief.enemy==1)
			w = _front(2,true)
			var op := {"mode":"clash","ally":1 if assault else 3,"enemy":3 if assault else 1}
			assert(_commit(w,op,outcome))
			assert(w.owners[2]==1 and w.captures==0)
			if outcome!="retreat" and (outcome=="victory")!=assault:
				assert(not w.sieges[2])
			else:
				assert(w.sieges[2].strength==War.party(w,1).strength)
	return true


func _invalid():
	var w := _front(2,true)
	var original := w.duplicate(true)
	for op in [{},{"mode":"attack","enemy":999},{"mode":"attack","enemy":1},
			{"mode":"attack","enemy":7},{"mode":"clash","enemy":1,"ally":11},
			{"mode":"siege","site":2,"assault":true,"ally":3,"enemy":-1},
			{"mode":"siege","site":2,"assault":false,"enemy":1,"ally":3},
			{"mode":"siege","site":6,"assault":false,"enemy":1}]:
		assert(not War.intervene(w,op,"victory") and w==original)
	assert(not War.intervene(w,_order(w,2,true),"win") and w==original)
	return true
