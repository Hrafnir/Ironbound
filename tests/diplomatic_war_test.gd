extends SceneTree
## Verify treaty enforcement against actual columns, siege reports, contracts
## and ordinary world ticks. No faction orders are mocked or rolled back.
const War = preload("res://war.gd")
const Game = preload("res://campaign.gd")
const Contact = preload("res://encounters.gd")
const D = War.Diplomacy
const Geo = War.Geo


func _init():
	if not OS.is_debug_build() or DisplayServer.get_name()!="headless":
		quit(1)
		return
	var ok = _peace() and _relief() and _aid() and _losses() and _campaign()
	if ok: print("PASS  Diplomatic war · ceasefires, allied relief, common enemies, treaty-safe trade, losses, AI and migration")
	quit(0 if ok else 1)


func _treaty(w:Dictionary,a:int,b:int,state:String):
	assert(D.set_relation(w,a,b,state,"A settlement at the ford."))
	War.realign(w)
	assert(War.valid(w))


func _front() -> Dictionary:
	var w := War.fresh(441)
	for i in 7: War.tick(w)
	assert(w.sieges[2].leader==1)
	return w


func _peace():
	var w := _front()
	var writ:int = -1
	for row in w.writs.open:
		if row.kind=="siege" and row.site==2: writ=row.id
	assert(writ>0)
	var before:int=w.battles
	var dice:=[w.rng,w.frontier_rng]
	assert(D.set_relation(w,0,1,"peace","The Crown accepts the Commons’ terms."))
	assert(not War.valid(w))
	War.realign(w)
	assert(War.valid(w) and not w.sieges[2] and not War.Writs.find(w,writ))
	assert(w.battles==before and [w.rng,w.frontier_rng]==dice)
	assert(War.party(w,1).action!="assault" and War.party(w,18).action!="claim")
	var saved:=w.duplicate(true)
	assert(not War.dispatch(w,1,2) and not War.dispatch(w,18,20))
	assert(not War.support(w,2,0,20) and not War.support(w,20,0,20) and saved==w)
	War._order(War.party(saved,18),20,"claim")
	assert(not War.valid(saved))
	War._arrive(saved,War.party(saved,18))
	assert(saved.owners[20]==1)
	for step in 30:
		War.tick(w)
		assert(w.owners[2]!=0 and w.owners[20]!=0 and War.valid(w))
	# A separate pair of armies remains engaged.
	w=War.fresh(441)
	for id in [1,3,2,5]:
		War.party(w,id).pos=Geo.PLACES[28 if id in [1,3] else 35]
	War._contacts(w)
	assert(War.party(w,1).enemy==3 and War.party(w,2).enemy==5)
	var ongoing:=War.party(w,2).duplicate(true)
	_treaty(w,0,1,"peace")
	assert(not War.party(w,1).fight and not War.party(w,3).fight)
	assert(War.party(w,2)==ongoing)
	War._contacts(w)
	assert(not War.party(w,1).fight and not War.party(w,3).fight)
	return true


func _relief():
	var w:=_front()
	_treaty(w,1,2,"peace")
	var guards:=War.party(w,6)
	guards.pos=Geo.PLACES[2]
	assert(not War.dispatch(w,guards.id,2))
	_treaty(w,1,2,"alliance")
	assert(War.dispatch(w,guards.id,2) and guards.action=="relief")
	var before:int=w.garrison[2]
	var men:int=guards.strength
	War._arrive(w,guards)
	assert(w.garrison[2]==before+7 and guards.strength==men-7)
	assert(War.dispatch(w,19,20) and War.party(w,19).action=="patrol")
	var field:=War.party(w,3)
	var king:=War.party(w,1)
	field.pos=king.pos
	War._contacts(w)
	assert(field.enemy==king.id)
	var unsupported:=w.duplicate(true)
	War.party(unsupported,guards.id).pos=Geo.PLACES[3]
	assert(War._force(w,field)>War._force(unsupported,War.party(unsupported,field.id)))
	_treaty(w,0,1,"peace")
	assert(not w.sieges[2] and not field.fight and not D.at_war(w,0,2))
	_treaty(w,1,2,"peace")
	assert(War.party(w,19).target!=20)
	for p in w.parties:
		if p.kind in ["army","mercenary"]:
			War._plan(w,p)
			assert(p.action not in ["claim","assault"])
	return true


func _aid():
	var g:=Game.new()
	g.Service.sign(g,0,0)
	_treaty(g.war,0,1,"peace")
	g.location=2
	var town:={"kind":"town","target":2}
	assert(not Contact.actions(g,town)[0].enabled)
	for id in [3,8,12]:
		var p:=War.party(g.war,id)
		p.pos=g.march.pos
		assert(Contact.actions(g,p)[0].enabled==(p.kind=="caravan"))
	assert(Contact._destination(g,War.party(g.war,8),false)==-1)
	var merc:=War.party(g.war,7)
	assert(Contact._destination(g,merc,false)==3)
	_treaty(g.war,0,1,"alliance")
	assert(Contact.actions(g,town)[0].enabled)
	assert(Contact.actions(g,War.party(g.war,8))[0].enabled)
	assert(Contact._destination(g,War.party(g.war,8),false)==3)
	_treaty(g.war,0,2,"peace")
	assert(Contact._destination(g,merc,false)==-1)
	return true


func _losses():
	var w:=_front()
	var losses:Array=w.diplomacy.pairs[0].losses
	assert(War.intervene(w,{"mode":"siege","site":2,"assault":true,"ally":1},"victory"))
	assert(losses==[0,4] and w.owners[2]==0 and War.valid(w))
	w=_front()
	assert(War.intervene(w,{"mode":"siege","site":2,"assault":false,"enemy":1},"victory"))
	assert(w.diplomacy.pairs[0].losses==[2,0])
	w=War.fresh(441)
	War.party(w,1).pos=War.party(w,3).pos
	War._contacts(w)
	assert(War.intervene(w,{"mode":"clash","ally":3,"enemy":1},"victory"))
	assert(w.diplomacy.pairs[0].losses==[2,0])
	return true


func _campaign():
	var w:=_front()
	w.erase("diplomacy")
	assert(not War.valid(w) and War.expand_legacy(w) and War.valid(w))
	var copy:Dictionary=bytes_to_var(var_to_bytes(w))
	for i in 24*15:
		War.tick(w)
		War.tick(copy)
		assert(w==copy and War.valid(w))
	assert(w.diplomacy.changes>=2)
	copy.diplomacy.pairs[0].state="broken"
	assert(not War.valid(copy) and not War.expand_legacy(copy))
	return true
