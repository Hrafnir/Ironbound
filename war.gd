extends RefCounted
## A clockwork campaign independent of the player, the frame rate and Godot's
## global random stream. All state, including next waypoints, survives a save.
const Geo = preload("res://geography.gd")
const FACTIONS := ["The Crown","The Commons","The Church"]
const Diplomacy = preload("res://diplomacy.gd")
const Writs = preload("res://writs.gd")
const NAMES := Writs.NAMES
const ORIGINS := [0,0,1,2,1,0,0,1,0,0,2,1,1,1,1,2,
	2,0,0,2,1,2,1,1, 2,1,0,2,0,1,1,0, 1,0,0,1,2,1,2,2]
const LEGACY_SITES := 16
const LEGACY_PARTIES := 17
const REFUGE := [6,14,15]
const MODULUS := 2147483647
const SPEED := {"army":29.0,"mercenary":39.0,"caravan":25.0,"bandit":36.0}
const OBJECTIVES := {"assault":"Besiege", "relief":"Defend", "patrol":"Patrol near",
	"muster":"Recruit at", "claim":"Occupy", "raid":"Plunder", "escort":"Guard",
	"collect":"Buy provisions at", "deliver":"Deliver supplies to"}
# Initial orders only. The first column of each faction is already campaigning
# and its reserve is somewhere else on the map. No outcome is scripted.
# Type, name, allegiance, strength, starting point, target, order, road fraction.
const COLUMNS := [
	["army","King’s Lances",0,90,1,2,"assault",0.73],
	["army","Stoneford Guard",0,57,0,3,"assault",0.17],
	["army","Freemen’s Host",1,82,4,0,"assault",0.39],
	["army","Salt Coast Levy",1,52,11,4,"patrol",0.19],
	["army","Order of the Thorn",2,87,3,1,"assault",0.61],
	["army","Abbey Wardens",2,49,15,3,"patrol",0.26],
	["mercenary","Red Kites",0,43,0,9,"patrol",0.24],
	["mercenary","The Ashen Oars",1,38,13,12,"escort",0.31],
	["mercenary","Vesper Company",2,48,10,3,"patrol",0.46],
	["mercenary","Blackthorn Riders",1,41,2,7,"patrol",0.21],
	["caravan","Royal Grain Train",0,18,8,0,"deliver",0.71],
	["caravan","Brinehaven Factors",1,15,4,13,"collect",0.52],
	["caravan","Pilgrims’ Carts",2,12,3,15,"collect",0.28],
	["bandit","The Ragged Sons",-1,31,0,8,"raid",0.13],
	["bandit","Mire Knives",-1,25,14,11,"raid",0.47],
	["bandit","Gallows Men",-1,34,10,5,"raid",0.33],
	["bandit","Pine Reavers",-1,27,7,6,"raid",0.51],
	# The downs. A royal push to control the scales and a monastic counterstroke.
	["army","Cinder Lancers",0,62,17,20,"claim",0.66],
	["army","Vowkeepers",2,57,19,17,"claim",0.34],
	["mercenary","Green Jackets",1,44,22,21,"claim",0.39],
	["caravan","Dunmere Drovers",2,16,16,19,"deliver",0.24],
	["caravan","Sheaf Wagons",1,14,23,22,"deliver",0.22],
	["bandit","Rowan Gang",-1,24,22,23,"raid",0.18],
	["bandit","Hollow Men",-1,33,21,16,"raid",0.32],
	# The moors. Rival companies working the northern trade road.
	["army","Mossgate Pikes",1,66,30,28,"claim",0.43],
	["mercenary","The Copper Keys",0,46,26,25,"claim",0.32],
	["mercenary","Grey Friars",2,43,27,29,"claim",0.28],
	["caravan","Cairn Pilgrims",2,15,24,27,"deliver",0.51],
	["caravan","Ford Traders",0,18,31,28,"deliver",0.33],
	["bandit","Bog Wolves",-1,28,28,31,"raid",0.12],
	["bandit","Wren’s Outlaws",-1,31,29,24,"raid",0.39],
	# The frostmarch. Two rival expeditions contest the east pass.
	["army","White Mantles",2,65,36,34,"claim",0.42],
	["army","March Wardens",0,54,33,35,"claim",0.47],
	["mercenary","The Wick Blades",1,41,37,38,"claim",0.31],
	["caravan","Winter Factors",1,17,32,35,"deliver",0.38],
	["caravan","Bellfound Guild",2,18,39,38,"deliver",0.34],
	["bandit","The Red Teeth",-1,32,35,32,"raid",0.06],
	["bandit","Pale Foxes",-1,26,34,39,"raid",0.22],
]

static func fresh(seed_value:int) -> Dictionary:
	var w := {"hour":0,"rng":posmod(seed_value,MODULUS-1)+1,"freed":false,
		"owners":ORIGINS.duplicate(),"garrison":[48,29,21,45,38,67],
		"stock":[26,19,14,30,28,32],"treasury":[92,76,82],"truce":[0,0,0,0,0,0],
		"parties":[],"sieges":[{},{},{},{},{},{}],"news":[],
		"captures":0,"battles":0,"deliveries":0,"robberies":0}
	w.diplomacy = Diplomacy.fresh(w)
	_append_columns(w,0,LEGACY_PARTIES)
	_frontier(w)
	_news(w,"The Freemen’s Host is marching on Stoneford.")
	_news(w,"The Church sends the Order of the Thorn against Iron Crag.")
	_news(w,"The King’s Lances approach Brookstead. The village calls for aid.")
	Writs.refresh(w)
	return w

## Resume existing orders and battles verbatim. Reject malformed old saves
## before appending anything, including references to troops that didn't exist.
static func expand_legacy(w:Dictionary) -> bool:
	if not _number(w,"hour",0) or not _number(w,"rng",1,MODULUS-1) or not Diplomacy.ensure(w): return false
	if w.get("owners") is Array and w.owners.size()==NAMES.size():
		return _valid(w,false) and Writs.ensure(w)
	if not _valid(w,true): return false
	w.owners.append_array(ORIGINS.slice(LEGACY_SITES))
	_frontier(w)
	return Writs.ensure(w)

static func _frontier(w:Dictionary):
	# Separate dice keep the first seventeen companies' opening orders intact.
	w.frontier_rng = posmod(w.rng+96017,MODULUS-1)+1
	_append_columns(w,LEGACY_PARTIES,COLUMNS.size())

static func _append_columns(w:Dictionary,first:int,end:int):
	for index in range(first,end):
		var row:Array = COLUMNS[index]
		var p := {"id":index+1,"kind":row[0],"name":row[1],"faction":row[2],
			"strength":row[3],"home":row[4],"pos":Geo.PLACES[row[4]],"target":row[5],
			"route":PackedVector2Array(),"action":"","goal":"","wait":0,"fight":0,"enemy":-1,
			"next_order":0,"contract":w.hour+64+_roll(w,48,index+1),"cargo":row[6]=="deliver","hunt":-1}
		_order(p,row[5],row[6])
		var length := 0.0
		var last:Vector2 = p.pos
		for point in p.route:
			length += last.distance_to(point)
			last = point
		_walk(p,length*row[7])
		w.parties.append(p)

static func _roll(w:Dictionary,limit:int,id:int) -> int:
	var key := "frontier_rng" if id>LEGACY_PARTIES else "rng"
	w[key] = (w[key]*48271)%MODULUS
	return w[key]%limit

# A company may pursue raiders or be dispatched across its border. When
# scattered it reforms in the district which originally raised that column.
static func district(p:Dictionary) -> int:
	var first:int = COLUMNS[p.id-1][4]
	return 0 if first<LEGACY_SITES else 1+(first-LEGACY_SITES)/8

static func posts(area:int) -> Array:
	return range(6,LEGACY_SITES) if area==0 else range(8+area*8,16+area*8)

static func _news(w:Dictionary, text:String):
	w.news.push_front("Day %d · %02d:00   %s" % [1+w.hour/24,w.hour%24,text])
	if w.news.size()>30: w.news.pop_back()

static func party(w:Dictionary, id:int) -> Dictionary:
	return w.parties[id-1] if id>0 and id<=w.parties.size() else {}

static func _order(p:Dictionary, site:int, action:String):
	p.action = action
	p.target = site
	p.goal = OBJECTIVES[action]+" "+NAMES[site]
	p.hunt = -1
	p.wait = 0
	p.route = Geo.path(p.pos,Geo.PLACES[site])

static func _walk(p:Dictionary, distance:float):
	var path:PackedVector2Array = p.route
	var next := 0
	while next<path.size():
		var point := path[next]
		var length:float = p.pos.distance_to(point)
		if length>distance:
			p.pos = p.pos.move_toward(point,distance)
			break
		p.pos = point
		distance -= length
		next += 1
	if next: p.route = path.slice(next)

static func nearest(pos:Vector2,w:Dictionary={},faction:int=-1,start:int=0,end:int=NAMES.size()) -> int:
	var nearest := -1
	var distance := INF
	for i in range(start,end):
		if faction!=-1 and w.owners[i]!=faction: continue
		var d := pos.distance_squared_to(Geo.PLACES[i])
		if d<distance:
			nearest = i
			distance = d
	return nearest

static func _base(w:Dictionary, p:Dictionary) -> int:
	var area := district(p)
	if area==0:
		var town := nearest(p.pos,w,p.faction,0,6)
		if town>=0: return town
	var local := posts(area)
	var site := nearest(p.pos,w,p.faction,local.front(),local.back()+1)
	if site>=0: return site
	return REFUGE[p.faction] if area==0 else COLUMNS[p.id-1][4]

static func _owned(w:Dictionary, faction:int) -> int:
	var count := 0
	for i in 6:
		if w.owners[i]==faction: count += 1
	return count

# Merchant guilds, parishes and overseas patrons keep an exiled army in play.
# Holdings pay taxes, but retaining many garrisons consumes those extra taxes.
static func _accounts(w:Dictionary):
	for faction in 3:
		var towns := _owned(w,faction)
		# Frontier posts retain most of their tithes to pay local levies.
		var estates:int = w.owners.slice(6,LEGACY_SITES).count(faction)
		var tithes:int = w.owners.slice(LEGACY_SITES).count(faction)/4
		var income:int = 10 + 3*towns + 2*estates + tithes + (20 if towns==0 else 0)
		w.treasury[faction] = mini(350,w.treasury[faction]+income)
	for i in 6:
		var owner:int = w.owners[i]
		var besieged:bool = not w.sieges[i].is_empty()
		if not besieged:
			w.stock[i] = mini(60,w.stock[i]+2)
		var upkeep:int = 1+w.garrison[i]/25
		w.stock[i] = maxi(0,w.stock[i]-upkeep)
		if w.stock[i]<=0:
			w.garrison[i] = maxi(1,w.garrison[i]-3)
		elif not besieged and w.garrison[i]<55 and w.treasury[owner]>=4:
			w.treasury[owner] -= 4
			w.garrison[i] += 3

static func _enlist(w:Dictionary, p:Dictionary, routed:bool):
	var faction:int = p.faction
	if faction<0:
		p.strength = 18+_roll(w,18,p.id)
		return
	var towns := _owned(w,faction)
	var cost:int = mini(w.treasury[faction],34 if p.kind=="army" else 12)
	if district(p):
		cost = mini(cost,10 if p.kind=="army" else 4)
		w.treasury[faction] -= cost
		p.strength = {"army":40,"mercenary":26,"caravan":9}[p.kind]+cost+_roll(w,8,p.id)
		return
	w.treasury[faction] -= cost
	match p.kind:
		"army":
			var muster := 24+cost+_roll(w,15,p.id)+maxi(0,2-towns)*13
			p.strength = mini(103,muster+(0 if routed else p.strength/2))
		"mercenary": p.strength = 24+cost+_roll(w,15,p.id)
		"caravan": p.strength = 8+cost/2+_roll(w,6,p.id)

# A fixed party ID follows its captain even while the company is dispersed.
# Parties of zero strength reappear only after their muster timer expires.
static func scatter(w:Dictionary,id:int,hours:int=36) -> void:
	var p := party(w,id)
	if p.is_empty(): return
	var enemy := party(w,p.enemy)
	if not enemy.is_empty() and enemy.enemy==id:
		enemy.enemy = -1
		enemy.fight = 0
		enemy.wait = 2
	p.fight = 0
	p.enemy = -1
	p.strength = 0
	p.hunt = -1
	p.wait = clampi(hours,1,720)
	p.goal = "Regrouping"
	p.route = PackedVector2Array()
	p.cargo = false
	for i in 6:
		if w.sieges[i].get("leader",-1)==id:
			w.sieges[i] = {}
			_news(w,"The siege of %s has been broken."%NAMES[i])
	Writs.refresh(w)

static func _reform(w:Dictionary,p:Dictionary):
	var local := posts(district(p))
	var site:int = _base(w,p) if p.faction>=0 else local[_roll(w,local.size(),p.id)]
	if p.faction>=0 and not district(p) and _owned(w,p.faction)==0 and can_attack(w,p.faction,site):
		w.owners[site] = p.faction
		_news(w,"%s rallies at %s."%[FACTIONS[p.faction],NAMES[site]])
	p.home = site
	p.pos = Geo.PLACES[site]
	_enlist(w,p,true)
	_plan(w,p)

static func _bid(w:Dictionary,p:Dictionary):
	if w.hour<p.contract: return
	var winner:int = p.faction
	var highest := -1
	for i in 3:
		var demand := 16*maxi(0,2-_owned(w,i))
		for town in 6:
			if w.owners[town]==i and w.sieges[town]: demand += 11
		var bid := mini(w.treasury[i],24)+demand+_roll(w,45,p.id)
		if bid>highest:
			winner = i
			highest = bid
	w.treasury[winner] = maxi(0,w.treasury[winner]-(5 if district(p) else 16))
	p.contract = w.hour+60+_roll(w,60,p.id)
	if p.faction!=winner:
		p.faction = winner
		_news(w,"%s signed with %s."%[p.name,FACTIONS[winner].replace("The ","the ")])

static func _trade(w:Dictionary,p:Dictionary):
	var area := district(p)
	var destination := _base(w,p)
	if area:
		# Deliver at home. Empty wagons may take a short trip over a border
		# to collect goods. Even an exiled guild can pay tolls and sell locally.
		var markets := posts(area)
		if not p.cargo and _roll(w,4,p.id)==0:
			for i in range(LEGACY_SITES,NAMES.size()):
				if i not in markets and p.pos.distance_to(Geo.PLACES[i])<1150:
					markets.append(i)
		var price := INF
		for i in markets:
			var distance:float = p.pos.distance_to(Geo.PLACES[i])
			if distance<80: continue
			var score:float = distance+_roll(w,1300,p.id)
			if p.cargo and w.owners[i]==p.faction: score -= 1600
			if score<price:
				price = score
				destination = i
		_order(p,destination,"deliver" if p.cargo else "collect")
		return
	if p.cargo and destination<6:
		# Deliver to the neediest town rather than always returning to the same quay.
		var best := INF
		for i in 6:
			if w.owners[i]!=p.faction: continue
			var score:float = w.stock[i]+p.pos.distance_to(Geo.PLACES[i])*0.02+_roll(w,12,p.id)
			if w.sieges[i]: score -= 27
			if score<best:
				best = score
				destination = i
		_order(p,destination,"deliver")
	else:
		# Even exiled factions can sell goods to a local estate.
		var best := INF
		for i in posts(district(p)):
			if p.pos.distance_to(Geo.PLACES[i])<80: continue
			var score:float = p.pos.distance_to(Geo.PLACES[i])+_roll(w,950,p.id)
			if w.owners[i]==p.faction: score -= 350
			if score<best:
				best = score
				destination = i
		_order(p,destination,"deliver" if p.cargo else "collect")

# Alliances share forces against common enemies. A pact with the third
# faction never commits a neutral ally to an attack or a relief expedition.
static func _backs(w:Dictionary,helper:int,side:int,foe:int) -> bool:
	return helper>=0 and Diplomacy.allied(w,helper,side) and Diplomacy.at_war(w,helper,foe)

static func can_defend(w:Dictionary,faction:int,site:int) -> bool:
	if not Diplomacy.allied(w,faction,w.owners[site]): return false
	return site>=6 or not w.sieges[site] or Diplomacy.at_war(w,faction,w.sieges[site].faction)

static func can_attack(w:Dictionary,faction:int,site:int) -> bool:
	return Diplomacy.at_war(w,faction,w.owners[site])

static func _relief(w:Dictionary,p:Dictionary) -> int:
	var nearest := -1
	var distance := 1550.0
	for i in 6:
		if not w.sieges[i] or not can_defend(w,p.faction,i): continue
		var d:float = p.pos.distance_to(Geo.PLACES[i])
		if d>=distance: continue
		var sent := 0
		for q in w.parties:
			if q.strength>0 and q.action=="relief" and q.target==i and q.id!=p.id and can_defend(w,q.faction,i):
				sent += q.strength
		if sent<w.sieges[i].strength:
			nearest = i
			distance = d
	return nearest

static func _objective(w:Dictionary,p:Dictionary):
	var best := INF
	var destination := -1
	var towns := _owned(w,p.faction)
	for i in 6:
		if not can_attack(w,p.faction,i) or w.truce[i]>w.hour: continue
		var cost:float = p.pos.distance_to(Geo.PLACES[i])*0.034+w.garrison[i]*0.75+_roll(w,34,p.id)
		if ORIGINS[i]==p.faction: cost -= 29
		if _owned(w,w.owners[i])>=3: cost -= 18
		if i==5 and not w.freed: cost += 42
		if w.sieges[i]:
			cost += -25 if Diplomacy.allied(w,w.sieges[i].faction,p.faction) else 30
		for q in w.parties:
			if q.id!=p.id and q.strength and q.faction==p.faction and q.target==i and q.action=="assault":
				cost += 32
		if cost<best:
			best = cost
			destination = i
	if destination>=0 and (towns==0 or p.kind=="army" or best<85):
		_order(p,destination,"assault")
	else:
		_patrol(w,p)

static func _patrol(w:Dictionary,p:Dictionary):
	var best := INF
	var destination := -1
	for i in posts(district(p)):
		if p.kind!="bandit" and not can_defend(w,p.faction,i) and not can_attack(w,p.faction,i): continue
		var d:float = p.pos.distance_to(Geo.PLACES[i])
		if d<100: continue
		var score:float = d+_roll(w,1100,p.id)
		if p.faction>=0 and can_attack(w,p.faction,i):
			if ORIGINS[i]==p.faction: score -= 330
			if p.kind=="army" and i>=LEGACY_SITES: score -= 330
		for q in w.parties:
			if q.target==i and q.kind==p.kind and q.id!=p.id: score += 550
		if score<best:
			best = score
			destination = i
	if p.kind=="bandit":
		_order(p,p.home if destination<0 else destination,"raid")
	elif destination<0:
		_recall(w,p)
	elif can_defend(w,p.faction,destination):
		_order(p,destination,"patrol")
	else:
		_order(p,destination,"claim")

static func _plan(w:Dictionary,p:Dictionary):
	p.next_order = w.hour+8
	if p.kind=="caravan":
		_trade(w,p)
		return
	if p.kind=="bandit":
		_patrol(w,p)
		return
	if p.kind=="mercenary": _bid(w,p)
	if p.strength<(39 if p.kind=="army" else 22):
		_order(p,_base(w,p),"muster")
		return
	if district(p):
		if p.kind=="mercenary" and _roll(w,100,p.id)<32:
			for q in w.parties:
				if q.kind=="caravan" and q.strength and Diplomacy.allied(w,p.faction,q.faction) and district(q)==district(p):
					_order(p,q.target,"escort")
					return
		_patrol(w,p)
		return
	var site := _relief(w,p)
	if site>=0:
		_order(p,site,"relief")
		return
	if _owned(w,p.faction)>0:
		if p.kind=="mercenary":
			var roll := _roll(w,100,p.id)
			if roll<28:
				for q in w.parties:
					if q.kind=="caravan" and Diplomacy.allied(w,p.faction,q.faction) and q.strength>0 and not district(q):
						_order(p,q.target,"escort")
						return
			if roll<76:
				_patrol(w,p)
				return
		elif p.id%2==0 and _roll(w,100,p.id)<45:
			_patrol(w,p)
			return
	_objective(w,p)

static func dispatch(w:Dictionary,id:int,site:int) -> bool:
	var p := party(w,id)
	if not p or site<0 or site>=NAMES.size() or p.kind not in ["army","mercenary"] or p.strength<=0 or p.fight:
		return false
	var own := can_defend(w,p.faction,site)
	if not own and not can_attack(w,p.faction,site): return false
	for i in 6:
		if i!=site and w.sieges[i].get("leader",-1)==id:
			w.sieges[i] = {}
			_news(w,"%s abandoned the siege of %s."%[p.name,NAMES[i]])
	var action := "relief" if own else "assault"
	if site>=6: action = "patrol" if own else "claim"
	_order(p,site,action)
	p.next_order = w.hour+72
	Writs.refresh(w)
	return true

static func _arrive(w:Dictionary,p:Dictionary):
	var site:int = p.target
	var owner:int = w.owners[site]
	var faction:int = p.faction
	var remote := site>=LEGACY_SITES
	match p.action:
		"assault":
			if site<6 and can_attack(w,faction,site) and w.truce[site]<=w.hour:
				p.goal = "Besieging "+NAMES[site]
				return
		"collect":
			p.cargo = true
			w.treasury[owner] = mini(350,w.treasury[owner]+(2 if remote else 5))
		"deliver":
			if owner!=faction and not remote:
				_trade(w,p)
				return
			p.cargo = false
			w.deliveries += 1
			if remote:
				w.treasury[owner] = mini(350,w.treasury[owner]+3)
				w.treasury[faction] = mini(350,w.treasury[faction]+6)
				_news(w,"%s traded at %s."%[p.name,NAMES[site]])
			else:
				w.treasury[owner] = mini(350,w.treasury[owner]+25)
			if site<6:
				w.stock[site] = mini(60,w.stock[site]+18)
				w.garrison[site] = mini(120,w.garrison[site]+8)
				_news(w,"%s resupplied %s."%[p.name,NAMES[site]])
		"raid":
			w.treasury[owner] = maxi(0,w.treasury[owner]-(3 if remote else 7))
			if site<6: w.stock[site] = maxi(0,w.stock[site]-6)
			p.strength = mini(46,p.strength+4)
		"claim":
			if site>=6 and can_attack(w,faction,site):
				w.owners[site] = faction
				w.treasury[faction] = mini(350,w.treasury[faction]+(2 if remote else 8))
				_news(w,"%s took %s for %s."%[p.name,NAMES[site],FACTIONS[faction].replace("The ","the ")])
		"muster":
			if remote or faction==owner or _owned(w,faction)==0:
				_enlist(w,p,false)
		"relief","patrol":
			if site<6 and can_defend(w,faction,site) and p.strength>33:
				w.garrison[site] = mini(120,w.garrison[site]+7)
				p.strength -= 7
	p.wait = 3+_roll(w,5,p.id)
	p.goal = "Resting at "+NAMES[site]

# A hunter follows the quarry along legal roads, never across an inlet. The
# original order is resumed when the target disperses or moves out of range.
static func _pursue(w:Dictionary,p:Dictionary):
	var bandit:bool = p.kind=="bandit"
	if not bandit and p.kind!="mercenary": return
	if p.action in ["relief","muster","assault"]: return
	var range_px := 620.0 if bandit else 410.0
	var prey := {}
	for q in w.parties:
		if not q.strength or q.fight: continue
		if (bandit and q.kind!="caravan") or (not bandit and q.kind!="bandit"): continue
		var d:float = p.pos.distance_to(q.pos)
		if d<range_px and p.strength*1.25>q.strength:
			prey = q
			range_px = d
	if prey:
		p.hunt = prey.id
		p.goal = ("Ambush " if bandit else "Hunt ")+prey.name
		p.route = Geo.path(p.pos,prey.pos)
	elif p.hunt!=-1:
		_order(p,p.target,p.action)

static func _advance(w:Dictionary,p:Dictionary):
	if p.fight: return
	if p.wait:
		p.wait -= 1
		if p.wait==0:
			if p.strength==0: _reform(w,p)
			else: _plan(w,p)
		return
	if p.action in ["assault","relief"] and p.pos.distance_to(Geo.PLACES[p.target])<1.0:
		_arrive(w,p)
		return
	if (w.hour+p.id)%4==0:
		if not district(p) and p.next_order<=w.hour and p.kind in ["army","mercenary"] and p.action not in ["relief","muster"]:
			var relief := _relief(w,p)
			if relief>=0 and (p.id%2==0 or p.action!="assault"):
				_order(p,relief,"relief")
		_pursue(w,p)
	_walk(p,SPEED[p.kind]*Geo.speed(p.pos))
	if p.route.is_empty():
		if p.hunt!=-1:
			_pursue(w,p)
		elif p.pos.distance_to(Geo.PLACES[p.target])<1.0:
			_arrive(w,p)
		else:
			p.route = Geo.path(p.pos,Geo.PLACES[p.target])

static func _hostile(w:Dictionary,p:Dictionary,q:Dictionary) -> bool:
	if not Diplomacy.at_war(w,p.faction,q.faction): return false
	if p.kind=="caravan" or q.kind=="caravan": return p.kind=="bandit" or q.kind=="bandit"
	return true

static func _contacts(w:Dictionary):
	for p in w.parties:
		if p.fight or not p.strength: continue
		var other := {}
		var nearest := 79.0*79.0
		for j in range(p.id,w.parties.size()):
			var q:Dictionary = w.parties[j]
			if q.fight or not q.strength: continue
			var d:float = q.pos.distance_squared_to(p.pos)
			if d<nearest and _hostile(w,p,q):
				nearest = d
				other = q
		if not other: continue
		p.enemy = other.id
		other.enemy = p.id
		p.fight = 4+_roll(w,4,p.id)
		other.fight = p.fight
		var site := nearest(p.pos.lerp(other.pos,0.5))
		_news(w,"%s and %s clash near %s."%[p.name,other.name,NAMES[site]])

static func _force(w:Dictionary,p:Dictionary) -> int:
	var total:int = p.strength
	if p.faction>=0:
		var foe:int = party(w,p.enemy).get("faction",-1)
		for q in w.parties:
			if q.id==p.id or q.fight or q.kind=="caravan" or not q.strength: continue
			if q.pos.distance_to(p.pos)<158.0 and _backs(w,q.faction,p.faction,foe): total += q.strength/3
		for i in 6:
			if p.pos.distance_to(Geo.PLACES[i])<125 and _backs(w,w.owners[i],p.faction,foe):
				total += w.garrison[i]/3
				break
	return total*(73+_roll(w,56,p.id))

static func _spoils(w:Dictionary,winner:Dictionary,loser:Dictionary) -> String:
	var verb := "routed"
	if loser.kind=="caravan":
		verb = "plundered"
		w.robberies += 1
		if winner:
			winner.strength = mini(50,winner.strength+9)
			Writs.plunder(w,winner,loser)
		w.treasury[loser.faction] = maxi(0,w.treasury[loser.faction]-(5 if district(loser) else 12))
	elif loser.kind=="bandit":
		verb = "scattered"
		if winner: w.treasury[winner.faction] = mini(350,w.treasury[winner.faction]+(4 if district(loser) else 10))
	else:
		if winner and winner.kind in ["army","mercenary"]:
			Diplomacy.loss(w,loser.faction,winner.faction,2)
		Writs.routed(w,loser)
	return verb

static func _disengage(a:Dictionary,b:Dictionary):
	a.enemy = -1
	a.fight = 0
	b.enemy = -1
	b.fight = 0

static func _resolve(w:Dictionary,winner:Dictionary,loser:Dictionary):
	w.battles += 1
	_disengage(winner,loser)
	var loss:int = maxi(1,loser.strength*(24+_roll(w,24,winner.id))/100)
	winner.strength = maxi(4,winner.strength-loss)
	var verb := _spoils(w,winner,loser)
	_news(w,"%s %s %s."%[winner.name,verb,loser.name])
	var recovery := 15+_roll(w,25,winner.id)
	if loser.kind=="army":
		recovery += 6*_owned(w,loser.faction)
	scatter(w,loser.id,recovery)
	if winner.hunt!=-1: _order(winner,winner.target,winner.action)

static func _battles(w:Dictionary):
	for p in w.parties:
		if not p.fight or p.id>p.enemy: continue
		var q := party(w,p.enemy)
		if not _hostile(w,p,q):
			_disengage(p,q)
			continue
		p.fight -= 1
		q.fight -= 1
		if p.fight==0:
			if _force(w,p)>=_force(w,q): _resolve(w,p,q)
			else: _resolve(w,q,p)

static func _capture(w:Dictionary,i:int,p:Dictionary):
	if not can_attack(w,p.faction,i): return
	w.sieges[i] = {}
	w.truce[i] = w.hour+30
	p.wait = 8
	if i==5 and not w.freed:
		# The outer wall can fall, but only the player can free the prisoners.
		w.garrison[i] = 37
		w.stock[i] = 18
		w.truce[i] = w.hour+72
		p.strength = maxi(5,p.strength-17)
		p.goal = "Withdrawing from Wolfscar"
		_news(w,"The Jarl held Wolfscar’s inner keep. %s withdrew."%p.name)
		return
	var old:int = w.owners[i]
	Diplomacy.loss(w,old,p.faction,4)
	w.captures += 1
	w.owners[i] = p.faction
	w.garrison[i] = clampi(p.strength/3,12,35)
	p.strength = maxi(4,p.strength-w.garrison[i])
	p.goal = "Occupying "+NAMES[i]
	w.stock[i] = 11
	w.treasury[old] = maxi(0,w.treasury[old]-15)
	w.treasury[p.faction] = mini(350,w.treasury[p.faction]+15)
	_news(w,"%s captured %s from %s."%[FACTIONS[p.faction],NAMES[i],FACTIONS[old].replace("The ","the ")])

static func _siege(w:Dictionary,i:int):
	var siege:Dictionary = w.sieges[i]
	var leader := {}
	var allies := 0
	for p in w.parties:
		if p.target!=i or p.action!="assault" or p.wait or not can_attack(w,p.faction,i): continue
		if p.strength<=0 or p.pos.distance_to(Geo.PLACES[i])>5: continue
		if p.id==siege.get("leader",-1) or not leader:
			leader = p
	if not leader or w.truce[i]>w.hour:
		if siege:
			_news(w,"The siege of %s has been lifted."%NAMES[i])
			w.sieges[i] = {}
		return
	if not siege or siege.faction!=leader.faction:
		siege = {"faction":leader.faction,"leader":leader.id,"strength":leader.strength,"progress":1}
		w.sieges[i] = siege
		_news(w,"%s laid siege to %s."%[leader.name,NAMES[i]])
	siege.leader = leader.id
	siege.strength = leader.strength
	if leader.fight: return
	if leader.strength<14:
		_order(leader,_base(w,leader),"muster")
		w.sieges[i] = {}
		_news(w,"%s abandoned the siege of %s."%[leader.name,NAMES[i]])
		return
	var defense:int = w.garrison[i]
	for q in w.parties:
		if q.id==leader.id or q.fight or q.kind=="caravan" or not q.strength: continue
		if q.pos.distance_to(leader.pos)>=145: continue
		if _backs(w,q.faction,leader.faction,w.owners[i]):
			allies += q.strength/2
		elif q.faction!=w.owners[i] and _backs(w,q.faction,w.owners[i],leader.faction):
			defense += q.strength/3
	var power:int = leader.strength+allies
	var advance := clampi(3+(power-defense)/17,1,8)
	if w.stock[i]==0: advance += 2
	siege.progress += advance
	if w.hour%2==0:
		w.garrison[i] = maxi(0,w.garrison[i]-maxi(1,power/32))
		w.stock[i] = maxi(0,w.stock[i]-1)
	if w.hour%3==0:
		leader.strength = maxi(1,leader.strength-maxi(1,defense/16))
		siege.strength = leader.strength
	if siege.progress>=100 or (w.garrison[i]==0 and siege.progress>=40):
		_capture(w,i,leader)

# Each fallen guest fighter represents five troops on the campaign map.
# Only a decisive result can disperse a party. A withdrawn company leaves
# the surviving forces to finish their fight on the regular world clock.
static func _casualties(w:Dictionary,p:Dictionary,losses:int):
	p.strength = maxi(1,p.strength-losses*5)
	for siege in w.sieges:
		if siege.get("leader",-1)==p.id: siege.strength = p.strength

static func _rout(w:Dictionary,p:Dictionary,losses:int):
	for i in 6:
		if w.sieges[i].get("leader",-1)==p.id:
			# The relief should last even if another column is already at the gate.
			w.truce[i] = w.hour+24
	scatter(w,p.id,36+4*losses)

static func _field_result(w:Dictionary,ally:Dictionary,enemy:Dictionary,result:String,allied_losses:int,enemy_losses:int) -> String:
	if ally: _casualties(w,ally,allied_losses)
	_casualties(w,enemy,enemy_losses)
	if result=="retreat":
		return "The Grey Wolves withdrew. The clash continues." if ally else "The Grey Wolves broke off the attack."
	w.battles += 1
	if not ally and result=="defeat":
		return "%s held the field."%enemy.name
	var winner := ally if result=="victory" else enemy
	var loser := enemy if result=="victory" else ally
	if ally: _disengage(ally,enemy)
	var verb := _spoils(w,winner,loser)
	_rout(w,loser,enemy_losses if result=="victory" else allied_losses)
	if winner and winner.hunt!=-1: _order(winner,winner.target,winner.action)
	var name_text:String = winner.name if winner else "The Grey Wolves"
	return "%s %s %s."%[name_text,verb,loser.name.replace("The ","the ")]

static func _siege_result(w:Dictionary,site:int,leader:Dictionary,assault:bool,result:String,attack_losses:int,guard_losses:int) -> String:
	_casualties(w,leader,attack_losses)
	if w.garrison[site]>0:
		w.garrison[site] = maxi(1,w.garrison[site]-guard_losses*5)
	if result=="retreat":
		return "The Grey Wolves withdrew from the siege of %s."%NAMES[site]
	w.battles += 1
	if (result=="victory")==assault:
		# A separate field engagement may still be in progress outside the
		# walls. It is not a second tactical victory over that relief force.
		_capture(w,site,leader)
		if site==5 and not w.freed: return "Wolfscar’s outer wall fell. The Jarl still holds the keep."
		return "%s captured %s."%[FACTIONS[leader.faction],NAMES[site]]
	Diplomacy.loss(w,leader.faction,w.owners[site],2)
	Writs.routed(w,leader)
	_rout(w,leader,attack_losses)
	return "The siege of %s was lifted."%NAMES[site]

## Commit a tactical report to the frozen world. No clock advance, player
## payments or standing changes here. Ignore stale or mismatched operations.
static func intervene(w:Dictionary, op:Dictionary, result:String, allied_losses:int = 0, enemy_losses:int = 0) -> String:
	if result not in ["victory","defeat","retreat"]: return ""
	if not op.get("ally",-1) is int or not op.get("enemy",-1) is int: return ""
	var ally := party(w,op.get("ally",-1))
	var enemy := party(w,op.get("enemy",-1))
	allied_losses = clampi(allied_losses,0,24)
	enemy_losses = clampi(enemy_losses,0,24)
	var text := ""
	match op.get("mode"):
		"attack","clash":
			if not enemy or not enemy.strength: return ""
			if op.mode=="clash":
				if not ally or not ally.strength or not ally.fight or not enemy.fight: return ""
				if ally.enemy!=enemy.id or enemy.enemy!=ally.id or not _hostile(w,ally,enemy): return ""
			elif op.get("ally",-1)!=-1 or enemy.fight:
				return ""
			text = _field_result(w,ally,enemy,result,allied_losses,enemy_losses)
			_news(w,text)
		"siege":
			if not _number(op,"site",0,5) or not op.get("assault") is bool: return ""
			var siege:Dictionary = w.sieges[op.site]
			if not siege or not can_attack(w,siege.faction,op.site): return ""
			var leader := ally if op.assault else enemy
			if not leader or not leader.strength or leader.id!=siege.leader: return ""
			if op.get("enemy" if op.assault else "ally",-1)!=-1: return ""
			text = _siege_result(w,op.site,leader,op.assault,result,
				allied_losses if op.assault else enemy_losses,enemy_losses if op.assault else allied_losses)
			# _capture and scatter each write their own detailed dispatch.
			if result=="retreat": _news(w,text)
	if text: realign(w)
	return text

## Public action for contracts, humanitarian aid and rival companies.
static func support(w:Dictionary,site:int,faction:int,amount:int) -> String:
	if site<0 or site>=NAMES.size() or faction<0 or faction>=3 or amount<=0: return ""
	if not can_defend(w,faction,site) and not can_attack(w,faction,site): return ""
	amount = mini(amount,120)
	var text := ""
	if site>=6:
		var nearest := {}
		var range_px := INF
		for p in w.parties:
			if p.faction!=faction or not p.strength or p.kind=="caravan": continue
			var d:float = p.pos.distance_to(Geo.PLACES[site])
			if d<range_px:
				nearest = p
				range_px = d
		w.treasury[faction] = mini(350,w.treasury[faction]+amount)
		if nearest:
			var gain := mini(amount,120-nearest.strength)
			nearest.strength += gain
			for siege in w.sieges:
				if siege.get("leader",-1)==nearest.id: siege.strength = nearest.strength
			text = "%s sends supplies to %s (+%d strength)." % [NAMES[site],nearest.name,gain]
		else: text = "%s funded %s."%[NAMES[site],FACTIONS[faction].replace("The ","the ")]
	elif can_defend(w,faction,site):
		var gain := mini(amount,120-w.garrison[site])
		w.garrison[site] += gain
		w.stock[site] = mini(60,w.stock[site]+amount)
		if w.sieges[site]:
			w.sieges[site].progress = maxi(1,w.sieges[site].progress-amount)
		text = "%s reinforced (+%d garrison)."%[NAMES[site],gain]
	elif w.sieges[site] and Diplomacy.allied(w,w.sieges[site].faction,faction):
		var siege:Dictionary = w.sieges[site]
		var leader := party(w,siege.leader)
		leader.strength = mini(120,leader.strength+amount)
		siege.strength = leader.strength
		siege.progress = mini(99,siege.progress+amount)
		text = "The siege of %s advances to %d%%."%[NAMES[site],siege.progress]
	else:
		var loss := clampi(w.garrison[site]-1,0,amount)
		w.garrison[site] -= loss
		w.stock[site] = maxi(0,w.stock[site]-amount)
		text = "%s loses %d guards to sabotage."%[NAMES[site],loss]
	_news(w,text)
	Writs.refresh(w)
	return text

# Columns committed at a siege cannot also intercept a passing company.
static func free_patrol(w:Dictionary,p:Dictionary) -> bool:
	if p.kind not in ["army","mercenary"] or not p.strength or p.fight: return false
	if p.action=="assault" and p.target<6:
		if w.sieges[p.target].get("leader",-1)==p.id: return false
		if p.pos.distance_to(Geo.PLACES[p.target])<=125: return false
	return true

# Spend exactly this hour's movement on the company, keeping the military
# order and a valid route back to the objective even on a mid-pursuit save.
static func _intercept(w:Dictionary,p:Dictionary,company:Vector2) -> bool:
	if not free_patrol(w,p) or p.wait or p.hunt>0 or p.action in ["relief","muster"]: return false
	if p.strength<14 or p.next_order>w.hour+8: return false
	var reach := 270.0 if p.kind=="mercenary" else 225.0
	if p.pos.distance_squared_to(company)>reach*reach: return false
	var path := Geo.path(p.pos,company)
	if path.is_empty(): return false
	p.route = path
	_walk(p,SPEED[p.kind]*Geo.speed(p.pos))
	p.route = Geo.path(p.pos,Geo.PLACES[p.target])
	return true

# The ordinary ownership changes at the end of a march can invalidate
# another column's destination just as surely as a treaty can.
static func _legal_order(w:Dictionary,p:Dictionary) -> bool:
	if p.action in ["assault","claim"]:
		return can_attack(w,p.faction,p.target)
	if p.action=="relief":
		return can_defend(w,p.faction,p.target)
	if p.action=="patrol":
		# Do not keep defending a former ally after the pact lapses.
		return Diplomacy.allied(w,p.faction,w.owners[p.target]) or can_attack(w,p.faction,p.target)
	return true

static func _recall(w:Dictionary,p:Dictionary):
	var base := _base(w,p)
	_order(p,base,"patrol" if can_defend(w,p.faction,base) else "muster")
	p.next_order = w.hour

static func _stand_down(w:Dictionary):
	for p in w.parties:
		if _legal_order(w,p): continue
		if p.wait:
			# Occupation, rest and muster timers must survive a council vote.
			p.action = "patrol" if can_defend(w,p.faction,p.target) else "muster"
			continue
		_recall(w,p)

## Reconcile only incompatible military action. Peace costs neither side
## a battle, a casualty, or a new roll of the campaign dice.
static func realign(w:Dictionary):
	for p in w.parties:
		if not p.fight or p.id>p.enemy: continue
		var q := party(w,p.enemy)
		if not _hostile(w,p,q): _disengage(p,q)
	for i in 6:
		if w.sieges[i] and not can_attack(w,w.sieges[i].faction,i):
			w.sieges[i] = {}
			_news(w,"The siege of %s ended by treaty."%NAMES[i])
	_stand_down(w)
	Writs.refresh(w)

## One call advances one hour. The world is autonomous when no enemies are
## specified, in a settlement, or while the company is outside patrol reach.
static func tick(w:Dictionary,company:=Vector2.INF,enemies:Array=[],cooldowns:Dictionary={}) -> void:
	w.hour += 1
	if w.hour%12==0: _accounts(w)
	_battles(w)
	var exposed := not enemies.is_empty() and company.is_finite()
	for p in w.parties:
		if exposed and p.faction in enemies and cooldowns.get(p.id,0)<=w.hour and _intercept(w,p,company):
			continue
		_advance(w,p)
	_contacts(w)
	for site in 6: _siege(w,site)
	if Diplomacy.tick(w):
		realign(w)
	else:
		_stand_down(w)
		Writs.refresh(w)

static func _number(record:Dictionary,key:String,low:int,high:int=2147483647) -> bool:
	var x = record.get(key)
	return x is int and x>=low and x<=high

static func _numbers(items, count:int, low:int, high:int) -> bool:
	if not items is Array or items.size()!=count: return false
	for n in items:
		if not n is int or n<low or n>high: return false
	return true

static func _point(v,legacy:bool) -> bool:
	return v is Vector2 and (not legacy or (v.x>=0 and v.y>=0)) and Geo.speed(v)>0

static func valid(w:Dictionary) -> bool:
	return _valid(w,false) and Writs.valid(w)

static func _valid(w:Dictionary,legacy:bool) -> bool:
	var sites := LEGACY_SITES if legacy else NAMES.size()
	var columns := LEGACY_PARTIES if legacy else COLUMNS.size()
	if not legacy and not _number(w,"frontier_rng",1,MODULUS-1): return false
	for key in ["hour","captures","battles","deliveries","robberies"]:
		if not _number(w,key,0): return false
	if not _number(w,"rng",1,MODULUS-1) or not w.get("freed") is bool: return false
	if not Diplomacy.valid(w): return false
	if not _numbers(w.get("owners"),sites,0,2) or (not w.freed and w.owners[5]!=0): return false
	if not _numbers(w.get("garrison"),6,0,120) or not _numbers(w.get("stock"),6,0,60): return false
	if not _numbers(w.get("treasury"),3,0,350) or not _numbers(w.get("truce"),6,0,w.hour+72): return false
	if not w.get("sieges") is Array or w.sieges.size()!=6: return false
	if not w.get("parties") is Array or w.parties.size()!=columns: return false
	if not w.get("news") is Array or w.news.size()>30: return false
	for entry in w.news:
		if not entry is String or entry.length()>320: return false
	for n in w.parties.size():
		var p = w.parties[n]
		if not p is Dictionary or not _number(p,"id",n+1,n+1): return false
		if p.get("kind")!=COLUMNS[n][0] or p.get("name")!=COLUMNS[n][1]: return false
		if not _number(p,"faction",-1,2) or (p.faction==-1)!=(p.kind=="bandit"): return false
		if not _number(p,"strength",0,120) or not _number(p,"wait",0,720): return false
		if not _number(p,"home",0,sites-1) or not _number(p,"target",0,sites-1): return false
		if not _number(p,"fight",0,7) or not _number(p,"enemy",-1,columns): return false
		if not _number(p,"hunt",-1,columns) or not p.get("cargo") is bool: return false
		if not _number(p,"next_order",0) or not _number(p,"contract",0): return false
		if not p.get("goal") is String or p.goal.length()>120 or not p.get("action") in OBJECTIVES: return false
		if p.kind=="bandit" and p.action!="raid": return false
		if p.kind=="caravan" and p.action not in ["collect","deliver"]: return false
		if p.kind in ["army","mercenary"] and p.action in ["raid","collect","deliver"]: return false
		if p.action in ["relief","assault"] and p.target>=6: return false
		if p.action=="claim" and p.target<6: return false
		if not _point(p.get("pos"),legacy) or not p.get("route") is PackedVector2Array or p.route.size()>500: return false
		for point in p.route:
			if not _point(point,legacy): return false
		if p.hunt==0 or p.hunt==p.id: return false
		if p.hunt==-1 and not p.route.is_empty() and p.route[-1]!=Geo.PLACES[p.target]: return false
		if p.strength==0 and (p.fight or not p.wait): return false
		if (p.fight>0)!=(p.enemy>0) or p.enemy==0 or p.enemy==p.id: return false
	for p in w.parties:
		if p.fight:
			var q := party(w,p.enemy)
			if q.enemy!=p.id or q.fight!=p.fight or not _hostile(w,p,q): return false
	for i in 6:
		var siege = w.sieges[i]
		if not siege is Dictionary: return false
		if siege.is_empty(): continue
		if not _number(siege,"leader",1,columns) or not _number(siege,"faction",0,2): return false
		if not _number(siege,"strength",1,120) or not _number(siege,"progress",1,99): return false
		var p := party(w,siege.leader)
		if p.strength==0 or p.faction!=siege.faction or not can_attack(w,p.faction,i) or p.target!=i or p.action!="assault": return false
	# Older all-war saves can contain obsolete orders after an ownership
	# change. New diplomatic states must never send troops across a truce.
	for p in w.parties:
		if _legal_order(w,p): continue
		if w.diplomacy.changes>0: return false
		if p.faction!=w.owners[p.target] and not can_attack(w,p.faction,p.target): return false
	return true
