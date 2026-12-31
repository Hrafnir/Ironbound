extends SceneTree
## godot --headless --path Ironbound -s res://tests/war_test.gd
## Add -- --long to sample twenty more 30-day campaigns.
const War = preload("res://war.gd")
const Geo = preload("res://geography.gd")
var battles := 0
var captures := 0
var deliveries := 0
var raids := 0
var reversals := 0
var returns := 0

func _init():
	if not OS.is_debug_build() or DisplayServer.get_name()!="headless":
		quit(1)
		return
	var success = _opening() and _orders() and _fortress() and _integrity() and _migration() and _territories()
	var cases := 24 if OS.get_cmdline_user_args().has("--long") else 4
	for i in cases:
		if not success: break
		success = _campaign(441+i*37019)
	if success:
		print("PASS  War · %d x 30 days, %d battles, %d captures, %d reconquests, %d returns from exile, %d deliveries, %d raids. Siege aid, prisoners, frontier trade and claims, routing and save migration verified."%[cases,battles,captures,reversals,returns,deliveries,raids])
	quit(0 if success else 1)

func _opening():
	var w := War.fresh(441)
	assert(w.hour==0 and War.valid(w) and w.owners.slice(0,6)==[0,0,1,2,1,0])
	var names := []
	var positions := []
	for p in w.parties:
		assert(p.name not in names and not p.route.is_empty())
		names.append(p.name)
		if p.kind=="mercenary":
			for pos in positions: assert(p.pos.distance_to(pos)>170.0)
			positions.append(p.pos)
	assert(positions.size()>=3)
	var wear := false
	var clashes := [false,false]
	var first := []
	for i in 96:
		War.tick(w)
		assert(w.hour==i+1)
		for p in w.parties:
			if p.fight:
				var q := War.party(w,p.enemy)
				if 0 in [p.faction,q.faction]:
					if 1 in [p.faction,q.faction]: clashes[0] = true
					if 2 in [p.faction,q.faction]: clashes[1] = true
		if w.sieges[2] and w.garrison[2]<21: wear = true
		if w.owners[2]==0 and 2 not in first: first.append(2)
		if w.owners[1]==2 and 1 not in first: first.append(1)
	assert(wear and first.size()==2 and w.captures>=2 and w.battles>=4)
	assert(clashes==[true,true] and w.robberies>0)
	return true

func _orders():
	var w := War.fresh(333)
	while w.hour<32 and not w.sieges[2]: War.tick(w)
	assert(w.sieges[2])
	var siege:Dictionary = w.sieges[2]
	var leader := War.party(w,siege.leader)
	var before:int = leader.strength
	var old:int = w.garrison[2]
	assert(War.support(w,2,0,16)!="" and leader.strength==before+16)
	var progress:int = siege.progress
	War.support(w,2,1,12)
	assert(siege.progress<progress and w.garrison[2]==old+12)
	War.support(w,2,2,7)
	assert(w.garrison[2]==old+5)
	assert(War.dispatch(w,leader.id,3) and not w.sieges[2] and leader.target==3)
	assert(War.valid(w))
	var money:int = w.treasury[2]
	War.support(w,7,2,9)
	assert(w.treasury[2]==money+9)
	var p := War.party(w,7)
	assert(War.dispatch(w,p.id,0) and p.action=="relief")
	assert(War.dispatch(w,p.id,3) and p.action=="assault")
	assert(not War.dispatch(w,War.COLUMNS.size()+1,1) and not War.dispatch(w,11,0))
	War.scatter(w,p.id,8)
	assert(not War.dispatch(w,p.id,0) and p.strength==0)
	for i in 7:
		War.tick(w)
		assert(not p.strength)
	War.tick(w)
	assert(p.strength>0 and War.valid(w))
	var interrupted := War.fresh(171)
	War.tick(interrupted)
	var bandit := War.party(interrupted,14)
	assert(bandit.fight>0)
	var convoy := War.party(interrupted,bandit.enemy)
	War.scatter(interrupted,14)
	assert(not convoy.fight and convoy.enemy==-1 and War.valid(interrupted))
	return true

func _fortress():
	# Give a powerful company an uncontested assault on the outer wall.
	for freed in [false,true]:
		var w := War.fresh(7)
		w.freed = freed
		for p in w.parties:
			if p.id!=3: War.scatter(w,p.id,120)
		var force := War.party(w,3)
		force.pos = Geo.PLACES[5]
		force.strength = 110
		w.garrison[5] = 4
		assert(War.dispatch(w,3,5))
		for i in 20:
			War.tick(w)
			assert(War.valid(w))
		assert(w.owners[5]==(1 if freed else 0))
	return true

func _integrity():
	var w := War.fresh(90210)
	var other := War.fresh(90210)
	for i in 95:
		War.tick(w)
		War.tick(other)
		assert(w==other)
		if i==17:
			other = bytes_to_var(var_to_bytes(w))
			assert(War.valid(other))
	for key in ["hour","rng","frontier_rng","news","owners","parties","stock","sieges","garrison","treasury"]:
		var broken := w.duplicate(true)
		broken.erase(key)
		assert(not War.valid(broken))
	for bad in [{"strength":-1},{"target":40},{"home":40},{"hunt":0},{"pos":Geo.ORIGIN-Vector2.ONE},{"route":PackedVector2Array([Geo.LIMIT+Vector2.ONE])},{"enemy":400},{"pos":Vector2(NAN,NAN)},{"route":[]},{"action":"bogus"},{"id":77},{"fight":12},{"faction":-1}]:
		var broken := w.duplicate(true)
		broken.parties[0].merge(bad,true)
		assert(not War.valid(broken))
	w.sieges[0] = {"progress":-1}
	assert(not War.valid(w))
	return true

func _migration():
	# Import before and during the Stoneford clash and Brookstead siege.
	for elapsed in [0,1,7,27]:
		var old := War.fresh(441)
		for tick in elapsed: War.tick(old)
		old.parties.resize(War.LEGACY_PARTIES)
		old.owners.resize(War.LEGACY_SITES)
		old.erase("frontier_rng")
		old.erase("writs")
		var expanded:Dictionary = bytes_to_var(var_to_bytes(old))
		assert(not War.valid(old) and War.expand_legacy(expanded) and War.valid(expanded))
		assert(expanded.parties.slice(0,17)==old.parties and expanded.owners.slice(0,16)==old.owners)
		for key in old:
			if key not in ["parties","owners"]: assert(old[key]==expanded[key])
		var saved := expanded.duplicate(true)
		assert(War.expand_legacy(expanded) and saved==expanded)
		if elapsed==0: assert(expanded==War.fresh(441))
		for invalid in [{"target":19},{"pos":Vector2(-320,300)},{"hunt":18}]:
			var broken := old.duplicate(true)
			broken.parties[7].merge(invalid,true)
			assert(not War.expand_legacy(broken) and broken.owners.size()==16 and broken.parties.size()==17)
	return true

func _territories():
	var w := War.fresh(441)
	assert(w.owners.size()==40 and w.parties.size()==38 and War.NAMES.size()==Geo.PLACES.size())
	for area in range(1,4):
		var kinds := {}
		for p in w.parties:
			if War.district(p)!=area: continue
			assert(p.home in War.posts(area) and p.target in War.posts(area))
			kinds[p.kind] = true
		assert(kinds.size()==4)
	# The twenty-four border posts yield at most six extra coins each cycle.
	var books := w.duplicate(true)
	War._accounts(books)
	var tax := 0
	for faction in 3: tax += books.treasury[faction]-w.treasury[faction]
	var upkeep := 0
	for site in 6:
		if books.garrison[site]>w.garrison[site]: upkeep += 4
	assert(tax+upkeep in range(69,75))
	var flags := [0,0,0,0]
	var changes := {}
	for hour in 360:
		var previous:Array = w.owners.duplicate()
		War.tick(w)
		for p in w.parties:
			var area := War.district(p)
			if not area: continue
			if p.fight: flags[area] |= 1
			if p.action=="deliver" and p.strength and not p.cargo and p.wait: flags[area] |= 2
			if p.action=="raid" and p.hunt>0: flags[area] |= 4
			if p.target>=16 and w.owners[p.target]!=previous[p.target]:
				flags[area] |= 8
				changes[p.target] = true
	assert(flags==[0,15,15,15] and changes.size()>=12,"Frontier activity: %s, %d claims"%[flags,changes.size()])
	# Player orders, supply and occupation beyond the original boundaries.
	w = War.fresh(11)
	var company := War.party(w,34)
	assert(War.dispatch(w,company.id,39) and company.action=="claim")
	assert(not War.dispatch(w,company.id,40) and not War.support(w,40,company.faction,1))
	var money:int = w.treasury[company.faction]
	assert(War.support(w,39,company.faction,9) and w.treasury[company.faction]==money+9)
	for p in w.parties:
		if p.id!=company.id: War.scatter(w,p.id,120)
	for hour in 115:
		War.tick(w)
		if w.owners[39]==company.faction: break
	assert(w.owners[39]==company.faction and War.valid(w))
	return true

func _campaign(seed_value:int):
	var w := War.fresh(seed_value)
	var last:Array = w.owners.duplicate()
	var held := []
	for owner in last: held.append([owner])
	var absent := [false,false,false]
	var stationary := []
	var previous := []
	var mercenary_work := {}
	var changed_banner := false
	var seen_end := false
	for p in w.parties:
		stationary.append(0)
		previous.append(p.pos)
	var initial_captures := 0
	for h in 720:
		var active := []
		for p in w.parties: active.append(p.strength>0)
		War.tick(w)
		assert(War.valid(w),"Invalid hour %d in war %d"%[w.hour,seed_value])
		assert(w.hour==h+1 and w.owners[5]==0)
		if h==95:
			initial_captures = w.captures
			assert(initial_captures>0 and w.battles>0)
		for i in 6:
			if last[i]!=w.owners[i]:
				last[i] = w.owners[i]
				if last[i] in held[i]: reversals += 1
				else: held[i].append(last[i])
				if h>420: seen_end = true
		for faction in 3:
			var none:bool = faction not in w.owners.slice(0,6)
			if absent[faction] and not none: returns += 1
			absent[faction] = none
		for i in w.parties.size():
			var p:Dictionary = w.parties[i]
			if p.kind=="mercenary":
				mercenary_work[p.action] = true
				if p.faction!=War.COLUMNS[i][2]: changed_banner = true
			var distance:float = p.pos.distance_to(previous[i])
			assert(Geo.speed(p.pos)>0,"Stranded party %d at %s"%[p.id,p.pos])
			if active[i]: assert(distance<War.SPEED[p.kind]+0.1)
			if distance<0.01 and p.strength and not p.wait and not p.fight and p.action!="assault":
				stationary[i] += 1
				assert(stationary[i]<12,"Stuck %s at %s, goal %s"%[p.name,p.pos,p.goal])
			else: stationary[i] = 0
			previous[i] = p.pos
	assert(changed_banner and mercenary_work.size()>=4 and seen_end)
	assert(w.captures>initial_captures and w.deliveries and w.robberies and w.battles>20)
	battles += w.battles
	captures += w.captures
	deliveries += w.deliveries
	raids += w.robberies
	return true
