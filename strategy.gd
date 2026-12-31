extends RefCounted
## The six towns keep their existing IDs and contract/merchant tables. The
## position in this ledger can also point to a frontier post (IDs 6–15).
const PROVINCES := ["The Valley", "Highlands", "Tidelands"]
const LIMIT := 3
const PACES := ["March", "Escort", "Forced"]
const POSTS := [
	{"name":"Crow Tower","type":"Watchtower","icon":"high","desc":"Ravens fly from the old tower. The watch knows every raider trail in the valley.",
		"pledge":"Hire outriders","cost":42,"effect":"Bandits must get 20 steps closer to attack",
		"service":"Scout the enemy","fee":10,"benefit":"+8 accuracy next battle","stat":"skill","bonus":8},
	{"name":"Pinefall","type":"Logging camp","icon":"axe","desc":"Winter timber lies stacked beside the road. The foresters need armed drovers.",
		"pledge":"Lease the sawmill","cost":42,"effect":"+6 gold at the end of each day",
		"service":"Haul timber","fee":20,"benefit":"Reach Brinehaven in 4 days for 155 gold","delivery":4,"time":4,"pay":155},
	{"name":"Ember Vein","type":"Iron mine","icon":"rock","desc":"A seam of red iron feeds a row of charcoal furnaces. The smiths work through the night.",
		"pledge":"Back the smiths","cost":75,"effect":"+1 damage for all mercenaries in battle",
		"service":"Hone weapons","fee":14,"benefit":"+30% armor penetration next battle","stat":"piercing","bonus":30},
	{"name":"Shield Hill","type":"Hillfort","icon":"armor","desc":"Retired guardsmen run drills in the old fort. They teach the shield wall for a price.",
		"pledge":"Retain the captain","cost":72,"effect":"+4 defense for all mercenaries in battle",
		"service":"Fit spare plates","fee":16,"benefit":"+8 armor next battle","stat":"armor","bonus":8},
	{"name":"The Narrows","type":"Mountain pass","icon":"move","desc":"Muleteers lead pack trains through a cleft in the ridge. Their paths bypass the toll road.",
		"pledge":"Secure the pass","cost":52,"effect":"Save up to 24 h when crossing regions",
		"service":"Drill with hunters","fee":12,"benefit":"+15% critical chance next battle","stat":"crit","bonus":15},
	{"name":"Lantern Rock","type":"Beacon","icon":"star","desc":"The beacon keeper records every sail entering the inlet. The port pays for proof of a kill.",
		"pledge":"Fly the port flag","cost":60,"effect":"+25 gold for each victorious battle",
		"service":"Buy signal flares","fee":12,"benefit":"+7 defense next battle","stat":"defense","bonus":7},
	{"name":"White Pools","type":"Salt pans","icon":"food","desc":"Salt workers cure fish in the sheltered shallows. Surplus catch sells for a handful of coins.",
		"pledge":"Sponsor the salters","cost":40,"effect":"+2 rations at the end of each day",
		"service":"Buy cured fish","fee":9,"benefit":"+24 rations immediately"},
	{"name":"Kestrel Quay","type":"Trading port","icon":"shop","desc":"Smugglers want their silk inland before the tax ships arrive. A bond seals the deal.",
		"pledge":"Join the guild","cost":48,"effect":"+50 gold on every cargo delivery",
		"service":"Carry silk","fee":20,"benefit":"Reach Grey Abbey in 3 days for 135 gold","delivery":3,"time":3,"pay":135},
	{"name":"Reedwick","type":"Fishing village","icon":"camp","desc":"Ferrymen and reed cutters gather here for hot broth and a little of the local ale.",
		"pledge":"Hire a field cook","cost":38,"effect":"+5 health per day of normal travel",
		"service":"Hold a feast","fee":16,"benefit":"+15 company morale immediately"},
	{"name":"Saint’s Rest","type":"Wayside shrine","icon":"hp","desc":"Healers in the shell of the old chapel still keep their vow to tend the wounded.",
		"pledge":"Fund the healers","cost":82,"effect":"+1 health per round for all in battle",
		"service":"Dress wounds","fee":19,"benefit":"Heal up to 24 health per mercenary"},
]

static func fresh(town:int = 0) -> Dictionary:
	return {"position":town, "pacts":[], "seen":[], "ready":[0,0,0,0,0,0,0,0,0,0],
		"drill":-1, "freight":-1, "deadline":0}

static func valid(s:Dictionary, town:int, day:int, fighting:bool) -> bool:
	var sample := fresh()
	for key in sample:
		if typeof(s.get(key)) != typeof(sample[key]): return false
	if s.position < 0 or s.position >= 16 or (s.position < 6 and s.position != town): return false
	if s.position >= 6 and (fighting or s.position not in s.seen): return false
	if s.pacts.size() > LIMIT or s.seen.size() > 10 or s.ready.size() != 10: return false
	for group in [s.seen, s.pacts]:
		for i in group:
			if not i is int or i < 6 or i >= 16 or group.count(i) != 1 or i not in s.seen: return false
	for d in s.ready:
		if not d is int or d < 0 or d > day + 6: return false
	if s.drill != -1 and (s.drill not in s.seen or not POSTS[s.drill-6].has("stat")): return false
	if s.freight == -1: return s.deadline == 0
	return s.freight in [7,13] and s.freight in s.seen and s.deadline >= day and s.deadline <= day + 4

static func province(i:int) -> int:
	return 0 if i < 6 else (1 if i < 11 else 2)

static func site(g, i:int) -> Dictionary:
	return g.sites[i] if i<6 else POSTS[i-6]

static func here(g) -> String:
	return site(g, g.march.site).name if g.march.site>=0 else "Open country"

# Campaign exposes March to avoid a circular preload. The map and synchronous
# callers use the same terrain path, fractional day, escort fee and ration rules.
static func route(g, dest:int, mode:int = 0) -> Dictionary:
	if dest<0 or dest>=g.March.Geo.PLACES.size(): return {}
	return g.March.plan(g,g.March.Geo.PLACES[dest],mode,dest)

static func daily(g) -> void:
	var s:Dictionary = g.strategy
	if 7 in s.pacts: g.gold += 6
	if 12 in s.pacts: g.food += 2
	if s.freight != -1 and g.day > s.deadline:
		g._note("Delivery overdue. The cargo and bond were forfeited.")
		s.freight = -1
		s.deadline = 0

static func cargo(g) -> String:
	var s:Dictionary = g.strategy
	if s.freight == -1: return ""
	var post:Dictionary = POSTS[s.freight-6]
	return "%s by day %d · %d gold"%[g.sites[post.delivery].name,s.deadline,post.pay+(50 if 13 in s.pacts else 0)]

# Resolve an uninterrupted journey for simulations. Interactive travel drives
# March.tick directly so it can pause for encounters and changes of orders.
static func travel(g, dest:int, mode:int = 0) -> String:
	if dest<0 or dest>=g.March.Geo.PLACES.size(): return "No journey selected."
	var reason:String = g.March.start(g,g.March.Geo.PLACES[dest],mode,dest)
	if reason: return reason
	var notices := PackedStringArray()
	for hour in g.march.hours:
		var message:String = g.March.tick(g)
		if message: notices.append(message)
		if not g.march.moving or g._blocked(): break
	return " ".join(notices)

static func arrive(g,dest:int)->String:
	var s:Dictionary = g.strategy
	var warnings := ""
	s.position = dest
	if dest < 6:
		g.location = dest
	elif dest not in s.seen:
		s.seen.append(dest)
		g.fame += 2
		warnings += " New post! +2 renown."
	g._restock()
	if s.freight != -1 and POSTS[s.freight-6].delivery == dest:
		var pay:int = POSTS[s.freight-6].pay+(50 if 13 in s.pacts else 0)
		g.gold += pay
		s.freight = -1
		s.deadline = 0
		warnings += " Cargo delivered! +%d gold."%pay
	return g._note("Reached %s."%site(g,dest).name+warnings)

# A pact binds one of three slots until released. Services are independent,
# with local cooldowns and only one special preparation per battle.
static func reason(g, i:int, choice:int) -> String:
	var s:Dictionary = g.strategy
	if not g._blocked().is_empty(): return g._blocked()
	if i != g.march.site or i < 6 or i >= 16 or choice not in [0,1]: return "Visit the post first"
	var post:Dictionary = POSTS[i-6]
	if choice == 0:
		if i in s.pacts: return ""
		if s.pacts.size() >= LIMIT: return "Release a pact first"
		if g.gold < post.cost: return "Not enough gold"
	else:
		if s.ready[i-6] > g.day: return "Available on day %d"%s.ready[i-6]
		if "stat" in post and s.drill != -1: return "Already prepared"
		if "delivery" in post and s.freight != -1: return "Cargo already aboard"
		if g.gold < post.fee: return "Not enough gold"
		if i==14 and g.morale>=100: return "Morale is full"
		if i==15 and not g.roster.any(func(member): return member.hp < member.max_hp): return "All wounds healed"
	return ""

static func act(g, i:int, choice:int) -> String:
	var why := reason(g,i,choice)
	if why: return why
	var s:Dictionary = g.strategy
	var post:Dictionary = POSTS[i-6]
	if choice == 0:
		if i in s.pacts:
			s.pacts.erase(i)
			return g._note("Released the pact with %s."%post.name)
		g.gold -= post.cost
		s.pacts.append(i)
		return g._note("%s · %s."%[post.name,post.effect])
	g.gold -= post.fee
	s.ready[i-6] = g.day + (6 if "delivery" in post else 4)
	if "stat" in post:
		s.drill = i
	elif "delivery" in post:
		s.freight = i
		s.deadline = g.day + post.time
		return g._note("Cargo for "+cargo(g)+".")
	elif i==12: g.food += 24
	elif i==14: g._spirits(15)
	elif i==15:
		for member in g.roster: member.hp = mini(member.max_hp,member.hp+24)
	return g._note("%s · %s."%[post.name,post.benefit])

static func prepare(g, soldiers:Array) -> Array:
	var s:Dictionary = g.strategy
	for member in soldiers:
		if 8 in s.pacts: member.power += 1
		if 9 in s.pacts: member.defense += 4
		if 15 in s.pacts: member.mend += 1
		if s.drill != -1:
			var drill:Dictionary = POSTS[s.drill-6]
			member[drill.stat] += drill.bonus
	return soldiers

static func settle(g, victory:bool) -> String:
	g.strategy.drill = -1
	if victory and 11 in g.strategy.pacts:
		g.gold += 25
		return " Port bounty +25 gold."
	return ""
