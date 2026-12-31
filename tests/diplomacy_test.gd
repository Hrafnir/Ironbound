extends SceneTree
## Exercise the council's decisions independently, then let real armies
## change the balance of power. Never use the player's save directory.
const War = preload("res://war.gd")
const D = preload("res://diplomacy.gd")


func _init():
	if not OS.is_debug_build() or DisplayServer.get_name()!="headless":
		quit(1)
		return
	var ok := _alignment() and _pressure() and _persistence() and _campaign()
	if ok: print("PASS  Diplomacy · losses, shared fronts, council terms, symmetry, legitimacy and replay")
	quit(0 if ok else 1)


func _alignment() -> bool:
	for pair in D.PAIRS:
		var w := War.fresh(1821)
		var a:int = pair[0]
		var b:int = pair[1]
		var c := 3-a-b
		assert(D.at_war(w,a,b) and D.at_war(w,b,a) and D.allied(w,b,b))
		assert(not D.set_relation(w,b,a,"alliance","No peace yet."))
		assert(D.set_relation(w,b,a,"peace","End hostilities."))
		assert(D.set_relation(w,a,b,"alliance","Mutual defence."))
		assert(D.allied(w,b,a) and not D.at_war(w,a,b))
		assert(not D.set_relation(w,a,b,"war","Abandon the pact first."))
		assert(D.set_relation(w,c,a,"peace","Joint settlement."))
		assert(not D.at_war(w,b,c) and not D.at_war(w,a,c))
		assert(not D.set_relation(w,b,c,"alliance","Already pledged."))
		assert(D.set_relation(w,b,c,"war","A new war."))
		assert(D.at_war(w,a,c) and D.at_war(w,b,c) and D.valid(w))
		assert(D.set_relation(w,a,b,"peace","Both rulers withdraw."))
		assert(D.set_relation(w,a,c,"peace","Separate peace."))
		assert(not D.allied(w,a,b) and D.at_war(w,b,c) and not D.at_war(w,a,c))
		assert(D.at_war(w,-1,a) and not D.allied(w,a,-1))
		assert(not D.set_relation(w,b,b,"peace","Not a pair."))
	return true


func _pressure() -> bool:
	# Only the casualties differ. The first petition must concern that front.
	for i in 3:
		var w := War.fresh(26)
		var pair:Array = D.PAIRS[i]
		w.hour = 71
		D.loss(w,pair[1],pair[0],8)
		D.loss(w,-1,pair[0],10)
		assert(not D.tick(w))
		var rng_before := [w.rng,w.frontier_rng]
		w.hour = 72
		assert(D.tick(w) and w.diplomacy.pairs[i].state=="peace")
		assert(w.diplomacy.changes==1 and w.diplomacy.next_review==96)
		assert(not D.tick(w) and [w.rng,w.frontier_rng]==rng_before)
		assert(w.diplomacy.pairs[i].until==120)
		D.loss(w,pair[1],pair[0],4)
		assert(w.diplomacy.pairs[i].losses==[0,0])
	return true


func _persistence() -> bool:
	var w := War.fresh(946)
	w.erase("diplomacy")
	w.hour = 119
	assert(D.ensure(w) and w.diplomacy.next_review==191)
	assert(D.ensure(w) and D.valid(w))
	for field in ["state","since","until","reason","losses"]:
		var bad := w.duplicate(true)
		bad.diplomacy.pairs[0].erase(field)
		assert(not War.valid(bad))
	for field in ["pairs","changes","next_review","news"]:
		var bad := w.duplicate(true)
		bad.diplomacy[field] = null
		assert(not D.ensure(bad))
	var rogue := w.duplicate(true)
	rogue.diplomacy.pairs[1].state = "alliance"
	rogue.diplomacy.pairs[1].until = 239
	rogue.diplomacy.pairs[0].state = "peace"
	rogue.diplomacy.pairs[0].until = 167
	assert(not D.valid(rogue))
	return true


func _campaign() -> bool:
	var w := War.fresh(441)
	var copy := bytes_to_var(var_to_bytes(w)) as Dictionary
	var seen := {}
	var transitions := {}
	for hour in 24*45:
		var old:Dictionary = w.diplomacy.duplicate(true)
		War.tick(w)
		War.tick(copy)
		assert(D.valid(w))
		if w.diplomacy.changes!=old.changes:
			assert(w==copy and w.hour>=72 and w.hour%24==0)
			for i in 3:
				var current:Dictionary = w.diplomacy.pairs[i]
				var prior:Dictionary = old.pairs[i]
				if current.state==prior.state: continue
				assert(current.since==w.hour and w.hour>=prior.until)
				assert(current.until==w.hour+D.MIN_HOURS[current.state])
				seen[current.state]=true
				transitions[prior.state+" -> "+current.state]=true
			copy=bytes_to_var(var_to_bytes(w))
	assert(w==copy and seen.size()==3 and w.diplomacy.news.size()==10)
	assert("alliance -> peace" in transitions and "peace -> war" in transitions)
	print("  45 days · ",w.diplomacy.changes," diplomatic changes · ",transitions.keys())
	return true
