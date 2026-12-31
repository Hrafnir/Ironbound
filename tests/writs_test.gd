extends SceneTree
## Real campaign clock plus deliberately isolated incident boundaries.
const War=preload("res://war.gd")
const W=War.Writs

func _init():
	if not OS.is_debug_build() or DisplayServer.get_name()!="headless":
		quit(1)
		return
	var ok = _opening() and _escalation() and _supply() and _validation() and _simulation()
	if ok: print("PASS  Writs · deterministic incidents, expiry, closure, relief, plunder, resupply, recovery and migration")
	quit(0 if ok else 1)

func _lookup(w:Dictionary,kind:String,id:int):
	for row in w.writs.open:
		if row.kind==kind and (row.faction if kind=="supply" else row.target)==id: return row
	return {}

func _simulation():
	var totals := {"hunt":0,"supply":0,"siege":0}
	var active := 0
	var peak := 0
	var blank := 0
	for sample in 3:
		var w := War.fresh(441+sample*952)
		var seen := 0
		for h in 720:
			War.tick(w)
			assert(War.valid(w),"Invalid at %d, seed %d"%[w.hour,sample])
			if w.writs.open.is_empty(): blank+=1
			active+=w.writs.open.size()
			peak=maxi(peak,w.writs.open.size())
			for row in w.writs.open:
				if row.id>seen:
					totals[row.kind]+=1
					seen=row.id
			if h%39==0:
				var before := w.duplicate(true)
				W.refresh(w)
				assert(w==before)
				w=bytes_to_var(var_to_bytes(w))
				assert(W.ensure(w) and w==before)
	print("  3 x 30 days ",totals," · mean ",snappedf(float(active)/2160.0,0.01)," open · peak ",peak," · empty hours ",blank)
	for count in totals.values(): assert(count>0)
	return true

func _opening():
	var w := War.fresh(441)
	War.tick(w)
	var row:Dictionary = _lookup(w,"hunt",14)
	assert(row and row.faction==0 and row.source==11 and row.site==0)
	assert(row.reason.contains(War.party(w,14).name) and row.reason.contains(War.party(w,11).name))
	var saved := w.duplicate(true)
	assert(W.close(w,row.id) and not W.close(w,row.id))
	for i in 10: War.tick(w)
	assert(not _lookup(w,"hunt",14) and War.valid(w))
	w=saved.duplicate(true)
	assert(War.intervene(w,{"mode":"clash","enemy":11,"ally":14},"victory"))
	var robbery := W.find(w,row.id)
	assert(not War.party(w,11).strength and "plundered" in robbery.reason)
	assert(robbery.created==row.created and robbery.expires==row.expires and "attacked" in row.reason)
	w.hour=row.expires-1
	W.refresh(w)
	assert(W.find(w,row.id)==robbery)
	w.hour+=1
	W.refresh(w)
	assert(not W.find(w,row.id))
	w=saved.duplicate(true)
	War.scatter(w,14,12)
	assert(not W.find(w,row.id) and War.valid(w))
	w=saved.duplicate(true)
	for i in 6: War.tick(w)
	var besieged:Dictionary = _lookup(w,"siege",1)
	assert(besieged and not besieged.expires and besieged.site==2 and besieged.faction==1)
	saved=w.duplicate(true)
	assert(W.close(w,besieged.id))
	W.refresh(w)
	assert(not _lookup(w,"siege",1) and w.sieges[2])
	w=saved.duplicate(true)
	assert(War.dispatch(w,1,1) and not W.find(w,besieged.id))
	w=saved
	assert(War.intervene(w,{"mode":"siege","assault":false,"site":2,"ally":-1,"enemy":1},"victory"))
	assert(not W.find(w,besieged.id) and War.valid(w))
	return true

func _escalation():
	var w := War.fresh(441)
	var wolves := War.party(w,14)
	var grain := War.party(w,11)
	wolves.hunt=grain.id
	W.refresh(w)
	var before:Dictionary = _lookup(w,"hunt",14).duplicate()
	assert("stalked" in before.reason)
	War.tick(w)
	assert("attacked" in W.find(w,before.id).reason)
	assert(W.close(w,before.id))
	assert(War.intervene(w,{"mode":"clash","enemy":11,"ally":14},"victory"))
	assert(not _lookup(w,"hunt",14) and War.valid(w))
	# A locked pursuit remains the same event even if still underway at expiry.
	w = War.fresh(441)
	wolves=War.party(w,14)
	wolves.hunt=11
	W.refresh(w)
	before=_lookup(w,"hunt",14)
	w.hour=before.expires
	W.refresh(w)
	assert(not _lookup(w,"hunt",14))
	wolves.hunt=-1
	W.refresh(w)
	wolves.hunt=12
	W.refresh(w)
	var next:Dictionary = _lookup(w,"hunt",14)
	assert(next.id>before.id and next.source==12)
	wolves.hunt=-1
	W.refresh(w)
	assert(not _lookup(w,"hunt",14) and War.valid(w))
	return true

func _supply():
	var w := War.fresh(13)
	assert(not _lookup(w,"supply",2))
	w.owners[2]=0
	W.refresh(w)
	var aid:Dictionary = _lookup(w,"supply",1)
	assert(aid and aid.site==4 and aid.source==2 and aid.expires==W.SUPPLY_HOURS)
	var saved:=w.duplicate(true)
	assert(W.close(w,aid.id))
	w.hour=320
	W.refresh(w)
	assert(not _lookup(w,"supply",1))
	w=saved.duplicate(true)
	w.hour=aid.expires
	W.refresh(w)
	assert(not _lookup(w,"supply",1))
	w=saved.duplicate(true)
	w.owners[2]=1
	W.refresh(w)
	assert(not W.find(w,aid.id))
	w=saved
	w.owners[4]=2
	W.refresh(w)
	var exile:Dictionary = _lookup(w,"supply",1)
	assert(exile and exile.source==4 and exile.site>=6 and w.owners[exile.site]==1)
	w.owners[exile.site]=0
	W.refresh(w)
	assert(not _lookup(w,"supply",1))
	w=War.fresh(2)
	for p in w.parties:
		if p.faction==0 and p.kind in ["army","mercenary"]:
			assert(War.intervene(w,{"mode":"attack","enemy":p.id},"victory"))
	aid=_lookup(w,"supply",0)
	assert(aid and aid.source==-1 and w.owners[aid.site]==0 and War.valid(w))
	assert(W.close(w,aid.id))
	w.hour+=240
	W.refresh(w)
	assert(not _lookup(w,"supply",0))
	return true

func _validation():
	assert(not W.valid({"writs":{"next":1}}) and not W.ensure({}))
	var w := War.fresh(441)
	for h in 7: War.tick(w)
	var old:=w.duplicate(true)
	old.erase("writs")
	assert(not War.valid(old) and W.ensure(old) and War.valid(old))
	assert(_lookup(old,"siege",1) and old.rng==w.rng and old.frontier_rng==w.frontier_rng)
	for key in ["hour","parties","owners","stock","sieges","garrison"]:
		var bad:=old.duplicate(true)
		bad.erase("writs")
		bad.erase(key)
		assert(not W.ensure(bad))
	for field in [{"id":0},{"kind":"other"},{"site":99},{"target":99},{"source":-2},{"expires":77},{"reason":null}]:
		var bad:=w.duplicate(true)
		bad.writs.open.front().merge(field,true)
		assert(not War.valid(bad) and not W.ensure(bad))
	var duplicate:=w.duplicate(true)
	duplicate.writs.open.append(duplicate.writs.open.back().duplicate())
	assert(not War.valid(duplicate))
	return true
