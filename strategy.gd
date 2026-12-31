extends RefCounted
## The six towns keep their existing IDs and contract/merchant tables. The
## position in this ledger can also point to a frontier post (IDs 6–39).
const PROVINCES := ["The Valley", "Highlands", "Tidelands", "The Westroad", "Pine Moor", "Frostmarch"]
const LIMIT := 3
const PACES := ["March", "Escort", "Forced"]
const POSTS := [
	{"name":"Crow Tower","type":"Watchtower","icon":"high","desc":"Ravens fly from the old tower. The watch knows every raider trail in the valley.",
		"pledge":"Hire outriders","cost":42,"effect":"Bandits must get 20 steps closer to attack",
		"service":"Scout the enemy","fee":10,"benefit":"+8 accuracy next battle","stat":"skill","bonus":8},
	{"name":"Pinefall","type":"Logging camp","icon":"axe","desc":"Winter timber lies stacked beside the road. The foresters need armed drovers.",
		"pledge":"Lease the sawmill","cost":42,"effect":"Recover up to 6 gold in wages per day","wages":6,
		"service":"Haul timber","fee":20,"benefit":"Reach Brinehaven in 4 days for 155 gold","delivery":4,"time":4,"pay":155},
	{"name":"Ember Vein","type":"Iron mine","icon":"rock","desc":"A seam of red iron feeds a row of charcoal furnaces. The smiths work through the night.",
		"pledge":"Back the smiths","cost":75,"effect":"+1 damage for all mercenaries in battle","buffs":{"power":1},
		"service":"Hone weapons","fee":14,"benefit":"+30% armor penetration next battle","stat":"piercing","bonus":30},
	{"name":"Shield Hill","type":"Hillfort","icon":"armor","desc":"Retired guardsmen run drills in the old fort. They teach the shield wall for a price.",
		"pledge":"Retain the captain","cost":72,"effect":"+4 defense for all mercenaries in battle","buffs":{"defense":4},
		"service":"Fit spare plates","fee":16,"benefit":"+8 armor next battle","stat":"armor","bonus":8},
	{"name":"The Narrows","type":"Mountain pass","icon":"move","desc":"Muleteers lead pack trains through a cleft in the ridge. Their paths bypass the toll road.",
		"pledge":"Secure the pass","cost":52,"effect":"Save up to 24 h when crossing regions",
		"service":"Drill with hunters","fee":12,"benefit":"+15% critical chance next battle","stat":"crit","bonus":15},
	{"name":"Lantern Rock","type":"Beacon","icon":"star","desc":"The beacon keeper records every sail entering the inlet. The port pays for proof of a kill.",
		"pledge":"Fly the port flag","cost":60,"effect":"+25 gold for each victorious battle",
		"service":"Buy signal flares","fee":12,"benefit":"+7 defense next battle","stat":"defense","bonus":7},
	{"name":"White Pools","type":"Salt pans","icon":"food","desc":"Salt workers cure fish in the sheltered shallows. Surplus catch sells for a handful of coins.",
		"pledge":"Sponsor the salters","cost":40,"effect":"Recover up to 2 rations per day","meals":2,
		"service":"Buy cured fish","fee":9,"benefit":"+24 rations immediately","food":24},
	{"name":"Kestrel Quay","type":"Trading port","icon":"shop","desc":"Smugglers want their silk inland before the tax ships arrive. A bond seals the deal.",
		"pledge":"Join the guild","cost":48,"effect":"+50 gold on every cargo delivery",
		"service":"Carry silk","fee":20,"benefit":"Reach Grey Abbey in 3 days for 135 gold","delivery":3,"time":3,"pay":135},
	{"name":"Reedwick","type":"Fishing village","icon":"camp","desc":"Ferrymen and reed cutters gather here for hot broth and a little of the local ale.",
		"pledge":"Hire a field cook","cost":38,"effect":"+5 health per day of normal travel",
		"service":"Hold a feast","fee":16,"benefit":"+15 company morale immediately","boost":15},
	{"name":"Saint’s Rest","type":"Wayside shrine","icon":"hp","desc":"Healers in the shell of the old chapel still keep their vow to tend the wounded.",
		"pledge":"Fund the healers","cost":82,"effect":"+1 health per round for all in battle","buffs":{"mend":1},
		"service":"Dress wounds","fee":19,"benefit":"Heal up to 24 health per mercenary","heal":24},
	# The Westroad
	{"name":"Dunmere","type":"Walled borough","icon":"crown","desc":"Even the dead pay rent inside these walls. A widow offers a cut of the gate toll for armed company.",
		"pledge":"Keep the west gate","cost":84,"effect":"Recover up to 10 gold in wages per day","wages":10,
		"service":"Carry the salt tax","fee":20,"benefit":"Reach Stag Hollow in 4 days for 150 gold","delivery":21,"time":4,"pay":150},
	{"name":"Cinder Hall","type":"Foundry","icon":"armor","desc":"The casters pour old ploughshares into molds. A thin church cross still shows on one shoulder plate.",
		"pledge":"Sponsor a furnace","cost":73,"effect":"+5 armor at the start of every battle","buffs":{"armor":5},
		"service":"Rivet breastplates","fee":19,"benefit":"Take 2 less damage per hit next battle","stat":"ward","bonus":2},
	{"name":"Barrow Cross","type":"Coaching inn","icon":"camp","desc":"Road crews sleep above the kitchen. A chalk line by the door marks the height of last winter’s snow.",
		"pledge":"Rent the hayloft","cost":39,"effect":"Recover up to 3 gold and 1 ration daily","wages":3,"meals":1,
		"service":"Share a hot pie","fee":13,"benefit":"+16 rations and +8 company morale","food":16,"boost":8},
	{"name":"Oakfast","type":"Stockade","icon":"spear","desc":"Spears jut through a double fence of green oak. A veteran has set a straw horse on wheels for drill.",
		"pledge":"Retain the pikemen","cost":55,"effect":"Spears gain +2 damage and +5 accuracy","weapon":"spear","buffs":{"power":2,"skill":5},
		"service":"Brace for the charge","fee":15,"benefit":"+10 armor next battle","stat":"armor","bonus":10},
	{"name":"The Weighhouse","type":"Customs house","icon":"book","desc":"Each sack goes on the brass scales twice. Two ledgers lie open on the desk. The figures disagree.",
		"pledge":"Lease the scales","cost":58,"effect":"Recover up to 8 gold in wages per day","wages":8,
		"service":"Haul levy grain","fee":12,"benefit":"Reach Mossgate in 4 days for 180 gold","delivery":30,"time":4,"pay":180},
	{"name":"Stag Hollow","type":"Hunting lodge","icon":"bow","desc":"Antlers hang from the rafters. The keeper tests recruits with a shot through a swinging iron hoop.",
		"pledge":"Hire a bowyer","cost":62,"effect":"Bows gain +8 accuracy and +10% crit","weapon":"bow","buffs":{"skill":8,"crit":10},
		"service":"Buy smoked haunches","fee":14,"benefit":"+36 rations immediately","food":36},
	{"name":"Harvest End","type":"Granary","icon":"food","desc":"The last sheaves hang over the doors for luck. Behind them the miller guards a winter’s worth of rye.",
		"pledge":"Buy a grain share","cost":55,"effect":"Recover up to 3 rations per day","meals":3,
		"service":"Guard the rye carts","fee":18,"benefit":"Reach Dunmere in 4 days for 175 gold","delivery":16,"time":4,"pay":175},
	{"name":"Ashfield","type":"Burnt farmstead","icon":"food","desc":"Fresh rafters rise above the soot. The farmers pay in barley and what little coin survived the fire.",
		"pledge":"Rebuild the barn","cost":36,"effect":"Recover up to 4 gold and 1 ration daily","wages":4,"meals":1,
		"service":"Buy barley cakes","fee":10,"benefit":"+24 rations immediately","food":24},
	# Pine Moor
	{"name":"Black Cairn","type":"Burial mound","icon":"skull","desc":"A blade stands in the peat at every grave. The keeper recites the names of the dead before a fight.",
		"pledge":"Keep the vigil","cost":64,"effect":"+12 starting morale and +3% crit in battle","buffs":{"morale":12,"crit":3},
		"service":"Honor the fallen","fee":17,"benefit":"+18 company morale immediately","boost":18},
	{"name":"Rimebeck","type":"Mining town","icon":"rock","desc":"Water freezes on the pit ladders. The miners need a guard for a sledge piled with iron arrowheads.",
		"pledge":"Stake a claim","cost":88,"effect":"Recover up to 9 gold daily and gain +2 armor","wages":9,"buffs":{"armor":2},
		"service":"Guard the sledge","fee":15,"benefit":"Reach Hollow Oak in 3 days for 125 gold","delivery":28,"time":3,"pay":125},
	{"name":"High Tarn","type":"Mountain shrine","icon":"star","desc":"Pilgrims wash their hands in a lake of snowmelt. The shrine keeper steeps willow bark for the climb.",
		"pledge":"Tend the shrine","cost":66,"effect":"+8 starting morale and +3 defense in battle","buffs":{"morale":8,"defense":3},
		"service":"Drink willow tea","fee":16,"benefit":"Heal 16 HP each and gain 8 morale","heal":16,"boost":8},
	{"name":"Pitch Fen","type":"Tar kilns","icon":"mud","desc":"Tar runs in black threads down the kiln wall. The burners trade in lamp oil, boot grease and old mail.",
		"pledge":"Back the burners","cost":63,"effect":"+15% armor penetration in battle","buffs":{"piercing":15},
		"service":"Buy lamp oil","fee":17,"benefit":"+3 damage next battle","stat":"power","bonus":3},
	{"name":"Hollow Oak","type":"Ranger camp","icon":"bow","desc":"No fires burn here. Bundles of dried fern hang from the branches, ready for the hospice beds.",
		"pledge":"Hire a pathfinder","cost":74,"effect":"+4 accuracy and +1 ration per day","buffs":{"skill":4},"meals":1,
		"service":"Carry the bedding","fee":20,"benefit":"The Refuge · 6 days · 235 gold + 16 rations","delivery":35,"time":6,"pay":235,"provisions":16},
	{"name":"Rookery","type":"Courier tower","icon":"quill","desc":"Ice has grounded the birds. The keeper needs a rider to take a satchel of letters across the moor.",
		"pledge":"Take the mail run","cost":82,"effect":"Recover up to 7 gold and 1 ration daily","wages":7,"meals":1,
		"service":"Ride the winter mail","fee":26,"benefit":"The Refuge · 10 days · 390 gold + 30 rations","delivery":35,"time":10,"pay":390,"provisions":30},
	{"name":"Mossgate","type":"Old fort","icon":"armor","desc":"The outer wall has sunk into the bog. In the dry gatehouse the old guard keep their shields bright.",
		"pledge":"Pay the old guard","cost":92,"effect":"+2 defense and take 1 less damage per hit","buffs":{"defense":2,"ward":1},
		"service":"Open the stores","fee":15,"benefit":"+28 rations and heal 10 HP each","food":28,"heal":10},
	{"name":"Farrier’s Ford","type":"Smithy","icon":"sword","desc":"A forge glows under the bridge. The smith offers a true edge to anyone who will turn her grindstone.",
		"pledge":"Lease the grindstone","cost":52,"effect":"Swords gain +2 damage and +3 defense","weapon":"sword","buffs":{"power":2,"defense":3},
		"service":"Grind narrow points","fee":15,"benefit":"+40% armor penetration next battle","stat":"piercing","bonus":40},
	# Frostmarch
	{"name":"Wintermarket","type":"Winter fair","icon":"shop","desc":"A hundred stalls ring the frozen pond. Under the ice, a few fat trout still rise to a baited hook.",
		"pledge":"Rent a fish stall","cost":65,"effect":"Recover up to 4 gold and 2 rations daily","wages":4,"meals":2,
		"service":"Buy pickled trout","fee":19,"benefit":"+40 rations and +5 company morale","food":40,"boost":5},
	{"name":"Icewatch","type":"Signal tower","icon":"high","desc":"Blue flags snap in the gale. From this height the watch can count helmets on the road to Pale Hold.",
		"pledge":"Learn the signals","cost":72,"effect":"+6 accuracy in battle","buffs":{"skill":6},
		"service":"Chart enemy lines","fee":18,"benefit":"+12 accuracy next battle","stat":"skill","bonus":12},
	{"name":"Pale Hold","type":"Fortress","icon":"armor","desc":"The white battlements look out over empty fields. Each winter a dozen soldiers lose toes to the cold.",
		"pledge":"Retain the armorer","cost":98,"effect":"+4 armor and take 1 less damage per hit","buffs":{"armor":4,"ward":1},
		"service":"Draw winter kit","fee":20,"benefit":"+14 armor next battle","stat":"armor","bonus":14},
	{"name":"The Refuge","type":"Hospice","icon":"hp","desc":"The sisters keep a bed for every banner. Their last cart of clean bandages must reach the foundry.",
		"pledge":"Endow a sickbed","cost":99,"effect":"+1 HP per battle round and +1 ration daily","buffs":{"mend":1},"meals":1,
		"service":"Escort the linen cart","fee":15,"benefit":"Reach Bellfound in 3 days for 145 gold","delivery":38,"time":3,"pay":145},
	{"name":"Split Pine","type":"Lumber camp","icon":"axe","desc":"A lightning strike split the tallest pine from crown to root. Its two halves will shore up the keep.",
		"pledge":"Hire an axemaster","cost":58,"effect":"Axes gain +6 accuracy and +12% crit","weapon":"axe","buffs":{"skill":6,"crit":12},
		"service":"Lead the log train","fee":16,"benefit":"Reach Pale Hold in 3 days for 130 gold","delivery":34,"time":3,"pay":130},
	{"name":"Snowmill","type":"Timber mill","icon":"camp","desc":"A wheel taller than the miller’s house drives three saws. The crews eat as well as a lord’s table.",
		"pledge":"Buy the offcuts","cost":61,"effect":"Recover up to 5 gold daily and gain +2 defense","wages":5,"buffs":{"defense":2},
		"service":"Join the sawyers","fee":14,"benefit":"+20 rations and +10 company morale","food":20,"boost":10},
	{"name":"Bellfound","type":"Bell foundry","icon":"morale","desc":"The casters hammer a red-hot hoop round a great oak wheel. The prison has ordered three of them.",
		"pledge":"Cast a war bell","cost":87,"effect":"+1 damage and +10 starting morale in battle","buffs":{"power":1,"morale":10},
		"service":"Haul the iron hoops","fee":19,"benefit":"Reach The Sluice in 5 days for 195 gold","delivery":39,"time":5,"pay":195},
	{"name":"The Sluice","type":"Prison waterworks","icon":"lock","desc":"Ice jams the weir. Under the grating, prisoners trade scraps of cloth for a word from home.",
		"pledge":"Bribe the jailer","cost":81,"effect":"+7% crit and +10% armor penetration","buffs":{"crit":7,"piercing":10},
		"service":"Hire the surgeon","fee":25,"benefit":"Heal 32 HP each and gain 10 morale","heal":32,"boost":10},
]

# Positive dates are cooldowns. Only a successful delivery closes the job.
const DELIVERED := -1

static func fresh(town:int = 0) -> Dictionary:
	var ready := []
	ready.resize(POSTS.size())
	ready.fill(0)
	return {"position":town, "pacts":[], "seen":[], "ready":ready,
		"drill":-1, "freight":-1, "deadline":0}

# Older saves record the date a service was booked, but not how it ended.
# Close previously booked inactive routes and honor cargo still in transit.
static func expand_legacy(s:Dictionary) -> bool:
	if not s.get("ready") is Array or not s.get("freight") is int: return false
	if s.ready.size() == POSTS.size(): return true
	if s.ready.size() != 10: return false
	var ready:Array = fresh().ready
	for index in s.ready.size():
		var date = s.ready[index]
		if not date is int or date < 0: return false
		ready[index] = DELIVERED if date > 0 and "delivery" in POSTS[index] and s.freight != index+6 else date
	s.ready = ready
	return true

static func completed(s:Dictionary, i:int) -> bool:
	return i >= 6 and i < 6 + POSTS.size() and s.ready[i-6] == DELIVERED

static func valid(s:Dictionary, town:int, day:int, fighting:bool) -> bool:
	var sample := fresh()
	for key in sample:
		if typeof(s.get(key)) != typeof(sample[key]): return false
	if s.position < 0 or s.position >= 6+POSTS.size() or (s.position < 6 and s.position != town): return false
	if s.position >= 6 and (fighting or s.position not in s.seen): return false
	if s.pacts.size() > LIMIT or s.seen.size() > POSTS.size() or s.ready.size() != POSTS.size(): return false
	for group in [s.seen, s.pacts]:
		for i in group:
			if not i is int or i < 6 or i >= 6+POSTS.size() or group.count(i) != 1 or i not in s.seen: return false
	for index in s.ready.size():
		var date = s.ready[index]
		if not date is int or date < DELIVERED or date > day + 6: return false
		if date != 0 and index+6 not in s.seen: return false
		if date == DELIVERED and "delivery" not in POSTS[index]: return false
	if s.drill != -1 and (s.drill not in s.seen or not POSTS[s.drill-6].has("stat")): return false
	if s.freight == -1: return s.deadline == 0
	if s.freight not in s.seen or s.ready[s.freight-6] <= 0: return false
	var post:Dictionary = POSTS[s.freight-6]
	return "delivery" in post and s.deadline >= day and s.deadline <= day + post.time

static func province(i:int) -> int:
	if i >= 16: return 3 + (i-16)/8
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

# Pacts help a company stay on the road. Even a skeleton crew cannot
# turn waiting into free gold or stockpile food by marching in circles.
static func daily_gold(g) -> int:
	var subsidy := 0
	for i in g.strategy.pacts:
		subsidy += POSTS[i-6].get("wages",0)
	return mini(subsidy, maxi(0,g.wages()-1))

static func daily_food(g) -> int:
	var stores := 0
	for i in g.strategy.pacts:
		stores += POSTS[i-6].get("meals",0)
	return mini(stores,ceili(g.roster.size()*0.5))

static func daily(g) -> void:
	var s:Dictionary = g.strategy
	g.gold += daily_gold(g)
	g.food += daily_food(g)
	if s.freight != -1 and g.day > s.deadline:
		g._note("Delivery overdue. The cargo and bond were forfeited.")
		s.freight = -1
		s.deadline = 0

static func _delivery_pay(s:Dictionary, post:Dictionary) -> int:
	return post.pay + (50 if 13 in s.pacts else 0)

static func cargo(g) -> String:
	var s:Dictionary = g.strategy
	if s.freight == -1: return ""
	var post:Dictionary = POSTS[s.freight-6]
	var reward := "%d gold"%_delivery_pay(s,post)
	if "provisions" in post: reward += " + %d rations"%post.provisions
	return "%s by day %d · %s"%[site(g,post.delivery).name,s.deadline,reward]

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
	if s.freight != -1 and POSTS[s.freight-6].delivery == dest and not completed(s,s.freight):
		s.ready[s.freight-6] = DELIVERED
		var post:Dictionary = POSTS[s.freight-6]
		var pay := _delivery_pay(s,post)
		g.gold += pay
		s.freight = -1
		s.deadline = 0
		warnings += " Cargo delivered! +%d gold"%pay
		if "provisions" in post:
			g.food += post.provisions
			warnings += " and +%d rations"%post.provisions
		warnings += "."
	return g._note("Reached %s."%site(g,dest).name+warnings)

# A pact binds one of three slots until released. Services are independent,
# with local cooldowns and only one special preparation per battle.
static func reason(g, i:int, choice:int) -> String:
	var s:Dictionary = g.strategy
	if not g._blocked().is_empty(): return g._blocked()
	if i != g.march.site or i < 6 or i >= 6+POSTS.size() or choice not in [0,1]: return "Visit the post first"
	var post:Dictionary = POSTS[i-6]
	if choice==0 and i in s.pacts: return ""
	if g.Service.hostile(g,g.war.owners[i]): return "Enemy territory"
	if choice == 0:
		if s.pacts.size() >= LIMIT: return "Release a pact first"
		if g.gold < post.cost: return "Not enough gold"
	else:
		if completed(s,i): return "Delivery complete"
		if s.freight == i: return "Cargo aboard"
		if s.ready[i-6] > g.day: return "Available on day %d"%s.ready[i-6]
		if "stat" in post and s.drill != -1: return "Already prepared"
		if "delivery" in post and s.freight != -1: return "Cargo already aboard"
		if g.gold < post.fee: return "Not enough gold"
		if "food" not in post and ("heal" in post or "boost" in post):
			if "boost" in post and g.morale < 100: return ""
			if "heal" in post and g.roster.any(func(member): return member.hp < member.max_hp): return ""
			if "boost" in post and "heal" in post: return "Healthy and in good spirits"
			return "Morale is full" if "boost" in post else "All wounds healed"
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
	if "food" in post: g.food += post.food
	if "boost" in post: g._spirits(post.boost)
	if "heal" in post:
		for member in g.roster: member.hp = mini(member.max_hp,member.hp+post.heal)
	return g._note("%s · %s."%[post.name,post.benefit])

static func prepare(g, soldiers:Array) -> Array:
	var s:Dictionary = g.strategy
	for member in soldiers:
		for i in s.pacts:
			var post:Dictionary = POSTS[i-6]
			if "buffs" not in post or ("weapon" in post and post.weapon != member.weapon): continue
			for stat in post.buffs:
				member[stat] += post.buffs[stat]
		member.morale = mini(100,member.morale)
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
