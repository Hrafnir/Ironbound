extends RefCounted
## Ironbound. All campaign mutations happen here, outside the tactical board.
## Pass party() by value into the battle. Only finish_battle() commits casualties.

const Winter = preload("res://winter.gd")
var plot:Dictionary
const Combat = preload("res://combat.gd")
const Catalog = preload("res://catalog.gd")
const Armory = preload("res://armory.gd")
const SETS := Armory.SETS
const SAVE_PATH := "user://ironbound.save"
const SAVE_VERSION := 2
const INVENTORY_FIELDS := ["stash", "shop", "last_loot", "last_loot_kept", "next_item_id", "discovered", "trophies"]
const MAX_ROSTER := 6
const REQUIRED_FAME := 60
const CROWN := "The Crown"
const COMMONS := "The Commons"
const CHURCH := "The Church"

const SITES := [
	{"name":"Stoneford", "type":"Walled Town", "faction":CROWN, "desc":"At the river gate the bailiff pays gold for loyalty. Half the watch posts on the walls stand empty."},
	{"name":"Iron Crag", "type":"Mine", "faction":CROWN, "desc":"The valley's smiths get their iron here. Deep in the tunnels, a hammer still rings at night."},
	{"name":"Brookstead", "type":"Village", "faction":COMMONS, "desc":"The valley's last full granaries stand here. A wolf's head is carved into every door."},
	{"name":"Grey Abbey", "type":"Abbey", "faction":CHURCH, "desc":"The sisters tend the wounded on both sides. In the crypt they guard a ledger of the missing."},
	{"name":"Brinehaven", "type":"Harbor", "faction":COMMONS, "desc":"Herring, salt and contraband change hands on the quay. The fishers know who pays the raiders."},
	{"name":"Wolfscar", "type":"Fortress", "faction":CROWN, "desc":"From his old border keep, the Jarl demands a son from every farm in the valley."},
]

# The victory count points at the next unwon job. Completed boards stay empty.
const JOBS := [
	[
		["Bridge Watch", "A grain cart came back empty. Drive the toll gang off the bridge and search their purse.", "hunt", 1],
		["The Last Watch", "Collectors came for the copied ledger. Hold the river gate while the bailiff hides it.", "hold", 2],
	],
	[
		["The Black Helms", "Soldiers took the miners who dug the prison channel. Kill their captain before he seals the shaft.", "raid", 4],
		["Under the Crag", "The missing watchmen forged prison shackles. Clear the forge and lead them home.", "hunt", 4],
	],
	[
		["The Last Harvest", "The farmers are fleeing with their seed grain. Hold for five rounds as the wagons escape.", "hold", 1],
		["The Tithe", "A false bailiff has come for the last of the cattle. Kill him before he reaches the farm.", "raid", 2],
	],
	[
		["Grave Robbers", "The sisters buried empty coffins for the tax collectors. Clear the graveyard so they can show you.", "hunt", 2],
		["The Vesper Bell", "The sisters are smuggling witnesses out in the laundry carts. Hold the gate for five rounds.", "hold", 3],
	],
	[
		["Salt in the Wound", "The winter catch sits chained in port. Kill the officer who commands the Jarl's blockade.", "raid", 2],
		["False Lights", "A grain ship ran aground under a false beacon. Stop the wreckers before they burn the cargo rolls.", "hunt", 2],
	],
	[
		["Siege of Wolfscar", "Cut a path to the prison tower. Kill the Jarl and his entire guard to free the valley.", "final", 5],
	],
]

# The siege is a one-time contract. Two final jobs open if the player
# chooses to keep the company together after freeing the prisoners.
const WOLFSCAR_PATROLS := [
	["Tracks in the Ash", "The Jarl's stragglers are hunting freed prisoners. Track them down in the pass.", "hunt", 4],
	["The Broken Gate", "The last of the Jarl's guard want the keep back. Hold the breach for five rounds.", "hold", 4],
]

# Portrait order is stable. Dead warriors never return to recruitment.
# name | origin | weapon | health | armor | skill | defense | power | spirit | wage | bio
const PEOPLE := [
	["Ivar", "Housecarl", "sword", 51, 20, 74, 13, 1, 4, 6, "He broke his oath when the Jarl ordered him to burn Brookstead."],
	["Runa", "Huntress", "bow", 42, 10, 77, 7, 2, 1, 5, "She learned the bow hunting reindeer with Egil. He vanished on the night the grain carts came."],
	["Torvald", "Shipwright", "axe", 55, 14, 69, 6, 4, 6, 6, "He hewed the keel of the Jarl's ship. Now he means to sink it."],
	["Leif", "Shepherd", "spear", 45, 12, 73, 10, 1, -5, 4, "He first raised a spear to save his sister from a wolf."],
	["Signe", "Gate Guard", "sword", 52, 20, 76, 12, 2, 4, 6, "She held the west gate alone all night. They dismissed her for letting refugees in."],
	["Aslak", "Poacher", "bow", 43, 10, 76, 8, 3, -2, 5, "He lost a fingertip for each deer he took. His bow hand is still steady."],
	["Eira", "Ferrywoman", "spear", 48, 15, 74, 11, 2, 2, 5, "She rowed the wounded across the strait under siege. She knows the current and her own strength."],
	["Hallvard", "Miner", "axe", 54, 16, 71, 8, 4, 5, 6, "He survived the cave-in at Iron Crag. Even in snow, he sleeps under open skies."],
]
const RECRUITS := [4, 7, 6, 5, 5, 7]
const TALENTS := [
	{"key":"stride", "name":"Lightfoot", "desc":"Each step costs 2 AP, even in mud, uphill or leaving melee."},
	{"key":"rally", "name":"Battle Cry", "desc":"Each kill restores 12 morale to the whole company."},
	{"key":"pierce", "name":"Mailbreaker", "desc":"Half of all damage bypasses armor."},
	{"key":"eagle", "name":"Hawkeye", "desc":"+7 accuracy."},
	{"key":"oak", "name":"Oakheart", "desc":"+12 maximum HP. Restores 12 HP at once."},
	{"key":"parry", "name":"Parry", "desc":"+5 defense."},
]

const Field = preload("res://field_orders.gd")
const War = preload("res://war.gd")
const March = preload("res://march.gd")
const Encounters = preload("res://encounters.gd")
const Geo = preload("res://geography.gd")
const Contracts = preload("res://war_contracts.gd")
var signed_writs:Array
var writ_news:Array
var war: Dictionary = {}
var march: Dictionary = {}
var contacts: Dictionary = {}
const Strategy = preload("res://strategy.gd")
var strategy: Dictionary = Strategy.fresh()
var sites := SITES
var day: int
var gold: int
var food: int
var fame: int
var morale: int
# Last town supplies the travelling merchant and defines the recruit pool.
var location: int:
	set(value):
		location = value
		strategy.position = value
		march = March.fresh(value)
var roster: Array
var fallen: Array
var journal: Array
var battle: Dictionary
var event: Dictionary
var status: String
const Diplomacy = preload("res://diplomacy.gd")
const Service = preload("res://service.gd")
const Envoy = preload("res://envoy.gd")
var envoy:Dictionary
var service:Dictionary
var service_until:int
var reputation: Dictionary
var _wins: Array
var _next_id: int
var _chapter: int
var _seed: int
var _banner: int
var _stories: Dictionary
var oath: String
var _oath_member: int
var _sworn: bool
var oaths_kept: int
var oaths_broken: int
var stash: Array
var shop: Array
var last_loot: Array
var last_loot_kept: bool
var discovered: Dictionary
var trophies: Dictionary
var _next_item_id: int


func _init() -> void:
	reset()


func reset() -> void:
	sites = SITES
	day = 1
	gold = 210
	food = 28
	fame = 0
	morale = 72
	plot = Winter.fresh()
	signed_writs = []
	writ_news = []
	strategy = Strategy.fresh()
	location = 0
	roster = []
	fallen = []
	journal = []
	battle = {}
	event = {}
	status = "active"
	envoy = Envoy.fresh()
	service = {}
	service_until = 0
	reputation = {CROWN: 0, COMMONS: 0, CHURCH: 0}
	_wins = [0, 0, 0, 0, 0, 0]
	_next_id = 1
	_chapter = 0
	_banner = 0
	_stories = {}
	oath = "none"
	_oath_member = -1
	_sworn = false
	oaths_kept = 0
	oaths_broken = 0
	_seed = randi_range(1, 999999)
	war = War.fresh(_seed)
	contacts = Encounters.fresh()
	_next_item_id = 1
	discovered = {}
	trophies = {}
	last_loot = []
	last_loot_kept = false
	for i in 4:
		_enlist(i)
	stash = _issue(Catalog.reserve())
	_restock()
	_note("The Grey Wolves swear to find Egil and the missing carters. Start with Bridge Watch at Stoneford.")


func _soldier(face: int) -> Dictionary:
	var soldier := _original_stats(face)
	soldier.training = Armory.Progression.fresh(soldier.level)
	Armory.outfit(soldier, morale, PEOPLE[face][8])
	_banner_buff(soldier)
	return soldier


func _original_stats(face: int) -> Dictionary:
	var p: Array = PEOPLE[face]
	var level_bonus := mini(2, fame / 30)
	var hp: int = p[3] + 2 * level_bonus
	var skills: Array[String] = []
	return {
		"id":_next_id, "portrait":face, "name":p[0], "background":p[1], "weapon":p[2],
		"hp":hp, "max_hp":hp, "armor":p[4], "skill":p[5] + 2 * level_bonus,
		"defense":p[6] + level_bonus, "power":p[7], "morale":clampi(morale + p[8], 0, 100),
		"wage":p[9] + level_bonus, "bio":p[10], "traits":skills, "level":1 + level_bonus,
		"xp":0, "xp_next":50 + 25 * level_bonus, "points":level_bonus, "kills":0,
		"weapon_level":1, "armor_level":1, "scars":0,
	}


func _enlist(face: int) -> void:
	var soldier := _soldier(face)
	_issue(soldier.gear.values())
	roster.append(soldier)
	_next_id += 1


func _discover(item: Dictionary) -> void:
	discovered[item.base_id] = true
	if item.trophy_id >= 0:
		trophies[item.trophy_id] = true


# IDs are consumed only when a physical object enters play, never for previews.
func _issue(items: Array, owned: bool = true) -> Array:
	for item in items:
		item.id = _next_item_id
		_next_item_id += 1
		if owned:
			_discover(item)
	return items


func _restock() -> void:
	shop = _issue(Catalog.stock(location, day, _seed), false)


func _member(id: int) -> Dictionary:
	for soldier in roster:
		if soldier.id == id:
			return soldier
	return {}


func party() -> Array:
	return Encounters.prepare(self, Strategy.prepare(self, roster.duplicate(true)))


func _note(text: String) -> String:
	journal.push_front("Day %d · %s" % [day, text])
	if journal.size() > 60:
		journal.pop_back()
	return text


func goal() -> String:
	if status == "won":
		return "Wolfscar has fallen. The prisoners are free."
	if status == "lost":
		return "The Grey Wolves have disbanded."
	if _wins[5] > 0:
		return "Relics recovered · %d / %d" % [trophies.size(), Catalog.TROPHIES.size() * 2]
	return Winter.goal(self)


func _update_wolfscar() -> void:
	sites = SITES
	if _wins[5] > 0 and status == "active":
		sites = SITES.duplicate(true)
		sites[5].desc = "The prison tower stands empty. Stragglers from the Jarl's guard still haunt the pass."


func continue_company() -> String:
	if status != "won":
		return "Only a victorious company can march on."
	status = "active"
	_update_wolfscar()
	return _note("The Grey Wolves ride on. The Jarl is dead, but his scattered guard still holds the high trails.")


func _blocked() -> String:
	if status != "active":
		return "The campaign is over."
	if not battle.is_empty() or _sworn:
		return "Finish the battle first."
	if not event.is_empty():
		return "Make your choice first."
	return ""


func open_writs() -> Array:
	return Contracts.offers(self)


func sign_writ(id:int) -> String:
	return Contracts.sign(self,id)


func drop_writ(id:int) -> String:
	return Contracts.drop(self,id)


func deliver_writ(id:int) -> String:
	return Contracts.deliver(self,id)


func writ_order(id:int) -> Dictionary:
	return Contracts.order(self,id)


func _war_hour() -> void:
	var before := Contracts.signed(self)
	var previous:int = war.diplomacy.changes
	War.tick(war,march.pos if march.site<0 else Vector2.INF,Service.enemies(self),contacts.parties)
	_reconcile_front(before,previous)
	Service.tick(self)
	Envoy.tick(self)


func _reconcile_front(before:Array,previous:int) -> void:
	Contracts.reconcile(self,before)
	if previous!=war.diplomacy.changes:
		Service.realign(self)
		for i in range(war.diplomacy.changes-previous-1,-1,-1):
			_note(war.diplomacy.news[i].get_slice("   ",1))


func current_job() -> Dictionary:
	if march.site>=6: return Winter.mission(self,march.site)
	return contract(location)


func contract(i: int) -> Dictionary:
	if i < 0 or i >= sites.size(): return {}
	var count:int = _wins[i]
	var jobs:Array = JOBS[i] if i!=5 else JOBS[i]+WOLFSCAR_PATROLS
	var pending:bool = plot.legacy_job==i
	# Grandfather an in-progress job on a pre-expansion save, even if it
	# was a repeated patrol. Once settled, the board stays cleared.
	if count>=jobs.size() and not pending:
		return {"name":"Work complete","kind":"cleared","desc":"Every commission here is settled. Check Quests for work elsewhere.",
			"difficulty":1,"site":i,"reward":0,"fame":0,"available":false,"reason":"All contracts complete",
			"faction":War.FACTIONS[war.owners[i]],"seed":0}
	var idx := count
	if pending and count>=jobs.size(): idx = 1+(count-1)%2 if i==5 else count%2
	var job:Array = jobs[idx]
	var finale:bool = job[2]=="final"
	var tier:int = job[3] if not pending else mini(4,job[3]+mini(2,count/2))
	if finale: tier = 5
	var reason := _blocked()
	if not pending and not reason:
		if finale and plot.step!=Winter.FINAL: reason = "Follow the Winter Tithe"
		elif i==0 and idx==1 and plot.step<3:
			reason = "Find the ledger in the west"
		elif idx==1 and i in [1,2,3,4] and _wins[0]==0:
			reason = "First secure Stoneford bridge"
	if not reason and i!=march.site: reason = "Travel to %s"%sites[i].name
	var data := {"name":job[0],"desc":job[1],"kind":job[2],"difficulty":tier,"site":i,
		"seed":_seed+10007*i+191*count,"reward":[0,125,165,215,275,500][tier],
		"fame":30 if finale else 6+3*tier+(3 if count==0 else 0),
		"faction":War.FACTIONS[war.owners[i]],"available":reason.is_empty(),"reason":reason}
	if i==1 and idx==0:
		data.leader = "Helm captain"
		data.order = "Slay the captain and free the miners"
	elif i==2 and idx==1:
		data.leader = "False bailiff"
		data.order = "Kill the false bailiff"
	elif i==4 and idx==0:
		data.leader = "Blockade officer"
		data.order = "Kill the blockade officer"
	if finale:
		data.household = plot.bell!=-1
		data.guards = -1 if plot.bell==0 else 0
		data.seal = plot.road==0
		data.dark = 33 in plot.deeds
	return data


func quest_party(site:int) -> Array:
	var soldiers := party()
	if site==5 and plot.step==Winter.FINAL:
		for s in soldiers:
			if 27 in plot.deeds: s.power+=2
			if 34 in plot.deeds: s.armor+=8
			if plot.road==1: s.skill+=7
	return soldiers


## Previewing an oath never changes the campaign. Member IDs persist across deaths.
func oaths(member: int = -1) -> Array:
	var choices := [
		{"key":"none", "name":"No Oath", "desc":"Fight for the agreed pay.", "member":-1, "gold":0, "fame":0, "penalty":0},
	]
	if (location == 5 and _wins[5] == 0) or roster.is_empty():
		return choices
	var hero := _member(member)
	if hero.is_empty():
		hero = roster[0]
		for s in roster:
			if s.kills > hero.kills:
				hero = s
	var job := contract(location)
	var defense: bool = job.kind == "hold"
	var risk: int = job.difficulty - 1
	choices.append({
		"key":"mercy", "name":"All Return", "desc":"Win without a single company member falling.",
		"member":-1, "gold":25 + 5 * risk, "fame":2 + int(risk >= 2), "penalty":7,
	})
	choices.append({
		"key":"swift", "name":"Swift Victory",
		"desc":"Kill every foe before round 5. Holding out alone won't count." if defense else "Win by the end of round 4.",
		"member":-1, "gold":25 + 5 * risk + (10 if defense else 0),
		"fame":2 + int(risk >= 2), "penalty":8, "limit":4,
	})
	choices.append({
		"key":"champion", "name":"The Champion", "desc":"Win the battle. %s must kill at least one foe and survive." % hero.name,
		"member":hero.id, "gold":30 + 3 * risk, "fame":2, "penalty":9,
	})
	return choices


func take_oath(key: String, member: int = -1) -> bool:
	if battle.get("kind")=="field" or march.site < 0 or march.site >= 6 or _sworn or status != "active" or not event.is_empty():
		return false
	if not contract(location).available: return false
	if key == "champion" and member != -1 and _member(member).is_empty():
		return false
	for option in oaths(member):
		if option.key == key:
			oath = key
			_oath_member = option.member
			_sworn = true
			last_loot = []
			last_loot_kept = false
			return true
	return false


func current_oath() -> Dictionary:
	var choices := oaths(_oath_member)
	for option in choices:
		if option.key == oath:
			return option
	return choices[0]


func _keep_oath(pledge: Dictionary, report: Dictionary) -> bool:
	if report.result != "victory":
		return false
	match pledge.key:
		"mercy":
			for u in report.party:
				if u.hp <= 0:
					return false
			return true
		"swift":
			return report.get("rounds", 0) > 0 and report.rounds <= pledge.limit
		"champion":
			for u in report.party:
				if u.id == pledge.member:
					return u.hp > 0 and u.kills > 0
	return false


func wages() -> int:
	var total := 0
	for s in roster:
		total += s.wage
	return total


func _spirits(change: int) -> void:
	morale = clampi(morale + change, 0, 100)
	for s in roster:
		Armory.refresh(s, morale)


func _end_check() -> void:
	if status == "active" and (roster.is_empty() or morale <= 0):
		status = "lost"
		event = {}
		_note("No one remains to carry the banner." if roster.is_empty() else "Morale broke. The last of the company went their separate ways.")


# One ration per warrior. Shortfalls cut spirit, and healing requires provisions.
func _day(healing: int, cheer: int, advance_world := true) -> String:
	# Rest and battles spend a full day. Hourly travel already advanced the war.
	if advance_world:
		for i in 24: _war_hour()
	var pay := wages()
	var hunger := food < roster.size()
	var debt := gold < pay
	gold = maxi(0, gold - pay)
	food = maxi(0, food - roster.size())
	day += 1
	Strategy.daily(self)
	if not hunger and healing > 0:
		for s in roster:
			s.hp = mini(s.max_hp, s.hp + healing)
	var loss := (15 if hunger else 0) + (15 if debt else 0)
	_spirits(-loss if loss else cheer)
	_end_check()
	if loss == 0:
		return ""
	var problem := "Hunger and unpaid wages" if hunger and debt else ("Hunger" if hunger else "Unpaid wages")
	return " %s (−%d morale)." % [problem, loss]


func travel_days(i: int, pace: int = 0) -> int:
	return Strategy.route(self, i, pace).get("days", 0)


func travel(i: int, pace: int = 0) -> String:
	return Strategy.travel(self, i, pace)


func rest_heal() -> int:
	return 18 + 4 * Service.rank(self,2)


func rest() -> String:
	if not _blocked().is_empty():
		return _blocked()
	var hungry := food < roster.size()
	var healing := rest_heal()
	var patron := Service.employer(self)
	var warning := _day(healing, 7)
	if patron>=0 and not service: warning += " Service to %s complete."%War.FACTIONS[patron]
	_restock()
	var text := "Without rations, wounds cannot heal." if hungry else "Made camp. Each warrior recovered up to %d HP." % healing
	return _note(text + warning)


func food_cost() -> int:
	return 27 - 4 * Service.rank(self,1) + (12 if Service.trade_block(self) else 0)


func buy_food() -> String:
	if not _blocked().is_empty():
		return _blocked()
	var price := food_cost()
	if gold < price:
		return "Not enough gold."
	gold -= price
	food += 18
	return _note("Bought 18 rations for %d gold." % price)


func recruit_offer(i: int) -> Dictionary:
	if i < 0 or i >= sites.size():
		return {}
	var face: int = RECRUITS[i]
	var present := []
	for s in roster + fallen:
		present.append(s.portrait)
	for n in 8:
		if face not in present:
			break
		face = (face + 1) % 8
	var candidate := _soldier(face)
	candidate.cost = 60 + 5 * candidate.wage + 15 * (candidate.level - 1)
	var site:int = march.site if i==location and march.site>=0 else i
	candidate.cost -= 5 * maxi(0,Service.rank(self,war.owners[site]))
	candidate.reason = _blocked()
	if Service.hostile(self,war.owners[site]):
		candidate.reason = "Enemy territory"
	elif roster.size() >= MAX_ROSTER:
		candidate.reason = "Company full"
	elif face in present:
		candidate.name = "No recruits"
		candidate.reason = "No recruits"
	elif gold < candidate.cost:
		candidate.reason = "Not enough gold"
	elif i != location:
		candidate.reason = "Travel to %s" % sites[i].name
	candidate.available = candidate.reason.is_empty()
	return candidate


func recruit() -> String:
	var recruit_data := recruit_offer(location)
	if not recruit_data.available:
		return recruit_data.reason
	gold -= recruit_data.cost
	_enlist(recruit_data.portrait)
	return _note("%s joined the Grey Wolves for %d gold." % [recruit_data.name, recruit_data.cost])


func _find_item(items: Array, item_id: int) -> Dictionary:
	for item in items:
		if item.id == item_id:
			return item
	return {}


func _owner(item_id: int) -> Dictionary:
	for s in roster:
		if not _find_item(s.gear.values(), item_id).is_empty():
			return s
	return {}


func preview_gear(id: int, item_id: int, remove_slot: String = "") -> Dictionary:
	var s := _member(id)
	if item_id == 0:
		return Armory.preview(s, {}, {}, remove_slot, morale)
	var item := _find_item(stash, item_id)
	var donor := {}
	if item.is_empty():
		item = _find_item(shop, item_id)
	if item.is_empty():
		donor = _owner(item_id)
		if donor.is_empty():
			return Armory.denied("Item unavailable.")
		item = _find_item(donor.gear.values(), item_id)
	return Armory.preview(s, donor, item, "", morale)


func _apply_plan(plan: Dictionary) -> void:
	for next in [plan.after, plan.source_after]:
		if not next.is_empty():
			# Preserve the member dictionary referenced by the UI.
			_member(next.id).merge(next, true)
	stash.append_array(plan.returned)


func equip(id: int, item_id: int) -> String:
	if not _blocked().is_empty():
		return _blocked()
	var plan := preview_gear(id, item_id)
	if not plan.ok:
		return plan.reason
	if plan.source_after.is_empty():
		var source := _find_item(stash, item_id)
		if source.is_empty():
			return "Buy this item first."
		stash.erase(source)
	var item := _find_item(plan.after.gear.values(), item_id)
	_apply_plan(plan)
	return _note("%s equipped %s." % [plan.after.name, item.name])


func unequip(id: int, slot: String) -> String:
	if not _blocked().is_empty():
		return _blocked()
	var plan := preview_gear(id, 0, slot)
	if not plan.ok:
		return plan.reason
	_apply_plan(plan)
	return _note("%s returned %s to the stash." % [plan.after.name, plan.returned[0].name])


func buy_price(item: Dictionary) -> int:
	if item.is_empty():
		return 0
	return maxi(ceili(item.price * 0.75), item.price - 5 * Service.rank(self,0))


func sell_price(item: Dictionary) -> int:
	if item.is_empty():
		return 0
	return maxi(1, item.price / 4) + [0, 0, 10, 25][item.level]


func buy_item(item_id: int) -> String:
	if Service.trade_block(self): return "Enemy merchants refuse to trade."
	if not _blocked().is_empty():
		return _blocked()
	var item := _find_item(shop, item_id)
	if item.is_empty():
		return "Item unavailable."
	var price := buy_price(item)
	if gold < price:
		return "Not enough gold."
	gold -= price
	shop.erase(item)
	stash.append(item)
	_discover(item)
	return _note("Bought %s for %d gold." % [item.name, price])


func sell_item(item_id: int) -> String:
	if Service.trade_block(self): return "Enemy merchants refuse to trade."
	if not _blocked().is_empty():
		return _blocked()
	var item := _find_item(stash, item_id)
	if item.is_empty():
		return "Only items in the stash can be sold."
	var price := sell_price(item)
	gold += price
	stash.erase(item)
	last_loot.erase(item_id)
	return _note("Sold %s for %d gold." % [item.name, price])


func _upgrade_item(id: int, slot: String) -> Dictionary:
	var s := _member(id)
	if s.is_empty():
		return {}
	match slot:
		"weapon", "main":
			return s.gear.get("main", {})
		"armor", "body":
			return s.gear.get("body", {})
	return {}


func upgrade_cost(id: int, slot: String) -> int:
	var item := _upgrade_item(id, slot)
	if item.is_empty() or item.level >= 3:
		return 0
	return (48 if item.level == 1 else 85) - 5 * Service.rank(self,0)


func upgrade(id: int, slot: String) -> String:
	if Service.trade_block(self): return "Enemy smiths refuse to work for us."
	if not _blocked().is_empty():
		return _blocked()
	var item := _upgrade_item(id, slot)
	if item.is_empty():
		return "Equip an item first."
	var price := upgrade_cost(id, slot)
	if price == 0:
		return "Fully upgraded."
	if gold < price:
		return "Not enough gold."
	gold -= price
	Armory.improve(item)
	Armory.refresh(_member(id), morale)
	return _note("Improved %s to tier %d." % [item.name, item.level])


func talents(id: int) -> Array:
	var choices := []
	var s := _member(id)
	if s.is_empty():
		return choices
	for talent in TALENTS:
		if talent.key not in s.traits:
			choices.append(talent)
	choices.append_array(Armory.Progression.available(s))
	return choices


func learn(id: int, key: String) -> String:
	if not _blocked().is_empty():
		return _blocked()
	var s := _member(id)
	if s.is_empty() or s.points <= 0:
		return "No talent points left."
	for t in talents(id):
		if key == t.key:
			s.traits.append(key)
			s.points -= 1
			match key:
				"eagle":
					s.base.skill += 7
				"oak":
					s.max_hp += 12
					s.hp += 12
				"parry":
					s.base.defense += 5
			Armory.refresh(s, morale)
			return _note("%s learned %s." % [s.name, t.name])
	return "This talent is unavailable."


func train(id: int, stat: String) -> String:
	if not _blocked().is_empty():
		return _blocked()
	var s := _member(id)
	if s.is_empty() or not Armory.Progression.train(s, stat):
		return "No training available."
	Armory.refresh(s, morale)
	return _note("%s raised %s to %d." % [s.name, Armory.Progression.ATTRIBUTES[stat].name, s.training.ranks[stat]])


func choose_origin(id: int, choice: int) -> String:
	if not _blocked().is_empty():
		return _blocked()
	var s := _member(id)
	if s.is_empty() or choice not in [0, 1] or s.training.origin != -1:
		return "This memory is unavailable."
	s.training.origin = choice
	Armory.refresh(s, morale)
	var story: Array = Armory.Progression.ORIGINS[s.portrait][choice + 1]
	return _note("%s remembers · %s (%s)." % [s.name, story[0], story[2]])


func _experience(s: Dictionary, amount: int) -> bool:
	s.xp += amount
	var old_level: int = s.level
	while s.xp >= s.xp_next and s.level < Armory.Progression.MAX_LEVEL:
		s.xp -= s.xp_next
		s.xp_next += 25
		s.level += 1
		s.points += 1
		s.training.points += 1
		s.base.skill += 2
		s.base.defense += 1
		s.hp += 2
		s.max_hp += 2
		s.wage += 1
	if s.level >= Armory.Progression.MAX_LEVEL:
		s.xp = mini(s.xp, s.xp_next)
	Armory.refresh(s, morale)
	return s.level != old_level


func _repute(faction: String, amount: int) -> void:
	var old:int = reputation[faction]
	reputation[faction] = clampi(old + amount, -3, 3)
	if old>-2 and reputation[faction]<=-2: Service.release_conflicts(self)


func _next_event() -> void:
	if plot.step == Winter.DONE: return
	if _chapter == 0 and _wins[0]>0:
		event = {
			"title":"The Stitched Purse",
			"desc":"Twenty-seven names in red thread. One is Egil, Runa’s brother. A widow knows the mark under his name. The cart came from Ashfield. She asks for the farmers’ money back.",
			"options":["Return the purse   The Commons +1, +10 morale", "Keep the gold   +75 gold, −6 morale"],
		}
	elif _chapter == 1 and fame >= 30:
		event = {
			"title":"At the Crossroads",
			"desc":"The convoy left wounded prisoners in a ditch. A royal envoy offers a purse for the tax seals in their pockets. The abbey needs your horses to carry the wounded.",
			"options":["Save the wounded   The Church +2, heal 25 HP", "Sell the seals   The Crown +2, +45 gold"],
		}
	elif _chapter == 2 and fame >= REQUIRED_FAME:
		event = {
			"title":"Oaths by Firelight",
			"desc":"Word of your deeds has reached the mountains. Two bands offer to follow your banner. A blood feud between them means only one can swear the oath.",
			"options":["Choose the smiths   +5 armor for all", "Choose the hunters   +3 accuracy, +1 damage for all"],
		}


func _banner_buff(s: Dictionary) -> void:
	if _banner == 1:
		s.base.armor += 5
	elif _banner == 2:
		s.base.skill += 3
		s.base.power += 1
	Armory.refresh(s, morale)


# A story beat takes priority. If one is pending, let the personal encounter
# surface the next time the company returns to camp. At most one per battle.
func _campfire() -> void:
	if status != "active" or not event.is_empty():
		return
	if not fallen.is_empty() and not _stories.has("loss"):
		event = {
			"kind":"loss",
			"title":"An Empty Place",
			"desc":"The drinking horn passes the spot where %s once sat by the fire. The company has reclaimed the gear. What should become of the silver brooch?" % fallen[0].name,
			"options":["Send it home   The Commons +1, +10 morale", "Sell it   +40 gold, +8 rations"],
		}
		return
	if not _stories.has("wound"):
		for s in roster:
			if s.scars > 0:
				event = {
					"kind":"wound", "member":s.id,
					"title":"The First Scar",
					"desc":"%s wants to rejoin the ranks. The next fall could be fatal. At dawn you take up wooden swords to train together. What will you teach?" % s.name,
					"options":["Guard the wound   +2 defense, heal 15 HP", "Strike first   +2 damage"],
				}
				return
	if not _stories.has("rune"):
		for s in roster:
			if s.weapon_level == 3:
				event = {
					"kind":"rune", "member":s.id,
					"title":"Singing Steel",
					"desc":"In the cold ashes, %s's weapon sings. The smith wants to strike the old death rune deeper into the steel. The priest begs you to wash it away." % s.name,
					"options":["Use holy water   The Church +2, +8 morale", "Deepen the rune   +2 damage, −8 morale"],
				}
				return


func _resolve_campfire(index: int) -> String:
	var text: String = event.options[index]
	if event.kind == "wound":
		var s := _member(event.member)
		text = s.name + " · " + text
		if index == 0:
			s.base.defense += 2
			s.hp = mini(s.max_hp, s.hp + 15)
		else:
			s.base.power += 2
		Armory.refresh(s, morale)
	elif event.kind == "rune":
		var s := _member(event.member)
		text = s.name + " · " + text
		if index == 0:
			_repute(CHURCH, 2)
			_spirits(8)
		else:
			var steel: Dictionary = s.gear.main
			steel.stats.power = steel.stats.get("power", 0) + 2
			steel.desc += " A death rune hums beneath the surface."
			_spirits(-8)
	elif index == 0:
		_repute(COMMONS, 1)
		_spirits(10)
	else:
		gold += 40
		food += 8
	_stories[event.kind] = true
	event = {}
	_end_check()
	return _note(text)


func resolve(index: int) -> String:
	if event.is_empty() or index not in [0, 1] or status != "active" or not battle.is_empty():
		return "No decision awaits you."
	if event.has("kind"):
		return _resolve_campfire(index)
	var log_entry: String = event.options[index]
	match _chapter:
		0:
			if index == 0:
				_repute(COMMONS, 1)
				_spirits(10)
			else:
				gold += 75
				_spirits(-6)
		1:
			if index == 0:
				_repute(CHURCH, 2)
				for s in roster:
					s.hp = mini(s.hp + 25, s.max_hp)
			else:
				_repute(CROWN, 2)
				gold += 45
		2:
			_banner = index + 1
			for s in roster:
				_banner_buff(s)
	event = {}
	_chapter += 1
	_end_check()
	if status == "active":
		_next_event()
	return _note(log_entry)


func _valid_report(report: Dictionary) -> bool:
	if report.get("result", "") not in ["victory", "defeat", "retreat"]:
		return false
	var units = report.get("party")
	if not units is Array or units.size() != roster.size():
		return false
	var seen := {}
	for u in units:
		if not u is Dictionary or not u.has_all(["id", "hp", "kills"]):
			return false
		if u.id in seen or _member(u.id).is_empty():
			return false
		seen[u.id] = true
	return true


# A duplicate relic can become its local counterpart, but never displace
# another reward or introduce a second item for the same slot.
func _prefer_new_relics(items: Array) -> void:
	var occupied := {}
	for item in items:
		occupied[item.slot] = true
	for i in items.size():
		var item: Dictionary = items[i]
		if item.trophy_id < 0 or not trophies.has(item.trophy_id):
			continue
		var partner: int = item.trophy_id ^ 1
		if trophies.has(partner):
			continue
		var replacement := Catalog._trophy(partner)
		if not occupied.has(replacement.slot):
			occupied.erase(item.slot)
			occupied[replacement.slot] = true
			items[i] = replacement


# Accept only a fresh choice against live participants. Only deployment
# interrupts the march. Reviewing either side is free, even in an ambush.
func begin_field(op:Dictionary, fight:Combat) -> bool:
	if _blocked() or not op.get("target") is int:
		return false
	if op not in Field.choices(war,op.target,_seed) or not Field.close(war,march.pos,op):
		return false
	if Service.field_block(self,op): return false
	March.stop(self)
	var troops := party()
	if contacts.support==op.enemy_name:
		# A hired company will not help us attack its own soldiers.
		troops = Strategy.prepare(self,roster.duplicate(true))
	fight.start(troops,op)
	battle = fight.dump()
	return true


func _field_hours() -> String:
	# The combat result has been committed. Only then may the world move
	# again. No travel healing when fighting through midnight.
	var warning := ""
	for hour in Field.HOURS:
		_war_hour()
		if war.hour%24 == 0:
			var cargo:bool = strategy.freight>=0
			food += March._discount(roster.size(),march.forced)
			march.forced = 0
			warning += _day(0,0,false)
			if cargo and strategy.freight<0: warning += " Cargo overdue."
			_restock()
	return warning


func finish_battle(report: Dictionary) -> String:
	if status != "active" or not event.is_empty() or not _valid_report(report):
		return "Invalid battle report."
	var field:bool = battle.get("kind")=="field"
	if report.has("field_seed") and (not field or report.field_seed!=battle.operation.seed):
		return "This battle is no longer active."
	if field and not Field.valid(war,march,_seed,battle.get("operation")):
		return "This battle is no longer active."
	var frontier:bool = not field and march.site>=6
	var mission:Dictionary = battle.operation if field else {}
	if frontier and (not battle or not Winter.mission(self,march.site)): return "No quest battle here."
	var pledge := current_oath()
	_sworn = false
	oath = "none"
	_oath_member = -1
	battle = {}
	if not field:
		mission = current_job()
		if not mission.available: return mission.reason
		plot.legacy_job = -1
	var victory: bool = report.result == "victory"
	var retreat: bool = report.result == "retreat"
	last_loot = []
	last_loot_kept = _keep_oath(pledge, report)
	var result := ""
	if victory:
		if not field:
			if not frontier: _wins[location] += 1
			# The prisoner trail stays open. Rescue civilians without
			# supplying the occupying force or earning its favour.
			if not Service.hostile(self,War.FACTIONS.find(mission.faction)):
				_repute(mission.faction, 1)
		gold += mission.reward
		fame += mission.fame
		_spirits(6 if not field else (0 if mission.penalty else 3))
		result = "Victory! +%d gold" % mission.reward
		if mission.fame: result += " and +%d renown"%mission.fame
		result += "."
	elif retreat:
		_spirits(-7)
		result = "Retreat. −7 morale."
	else:
		_spirits(-15)
		result = "Defeat. −15 morale."
	# Resolve before removing casualties or nursing survivors back to health.
	if pledge.key != "none":
		if last_loot_kept:
			oaths_kept += 1
			gold += pledge.gold
			fame += pledge.fame
			result += " Oath kept! +%d gold and +%d renown." % [pledge.gold, pledge.fame]
		else:
			oaths_broken += 1
			_spirits(-pledge.penalty)
			result += " Oath broken. −%d morale." % pledge.penalty
	Encounters.settle(self)
	if field:
		result += " " + Contracts.settle(self,mission,report)
		if victory: result += Service.victory(self,mission)
	elif victory:
		var accepted := Contracts.signed(self)
		if Service.can_aid(self,war.owners[mission.site]):
			War.support(war, mission.site, war.owners[mission.site], 9)
		Contracts.reconcile(self,accepted)
		if mission.kind == "final": war.freed = true
		if mission.site==0 and plot.step==0:
			food+=14
			result+=" The millers send 14 rations."
		result+=Winter.complete(self,mission.site)
	result += Strategy.settle(self, victory)
	# Pay the original muster, before wounds or promotion affect the payroll.
	var patron := Service.employer(self)
	if field:
		result += _field_hours()
	else:
		result += _day(0, 0)
		_restock()
	if patron>=0 and not service: result += " Service to %s complete."%War.FACTIONS[patron]
	if victory:
		# Reserve guaranteed Jarl relics for the story. Field loot belongs
		# to the nearest battlefield, never the last town we visited.
		var tier:int = mini(4,mission.difficulty) if field else mission.difficulty
		var spoils := Catalog.loot(mission.get("region",mission.site), tier, last_loot_kept, mission.seed)
		_prefer_new_relics(spoils)
		_issue(spoils)
		var names: PackedStringArray = []
		for item in spoils:
			stash.append(item)
			last_loot.append(item.id)
			names.append(item.name)
		_note("Spoils of battle · " + ", ".join(names))
	var promoted: PackedStringArray = []
	var survivors := []
	var deaths := 0
	for u in report.party:
		var s := _member(u.id)
		s.kills += u.kills
		s.hp = clampi(u.hp, 0, s.max_hp)
		if s.hp == 0:
			if s.scars > 0:
				deaths += 1
				stash.append_array(s.gear.values())
				s.gear.clear()
				fallen.append(s)
				result += " %s died." % s.name
				continue
			s.scars = 1
			s.max_hp -= 4
			s.hp = 6
			result += " %s gained a scar." % s.name
		if victory and u.get("hits") is int:
			Armory.Progression.practice(s, u.hits)
		if victory and _experience(s, (26 if field else 45) + 5 * mission.difficulty + u.kills * 14):
			promoted.append(s.name)
		survivors.append(s)
	roster = survivors
	if deaths > 0:
		_spirits(-5 * deaths)
		result += " Gear recovered."
	_end_check()
	if not promoted.is_empty():
		result += " New level for %s." % ", ".join(promoted)
	if status == "active" and victory:
		if mission.kind == "final":
			status = "won"
			result = Winter.ending(self)
		elif not field:
			_next_event()
	_campfire()
	return _note(result)


func _save_data() -> Dictionary:
	return {
		"signed_writs":signed_writs, "writ_news":writ_news,
		"march":march, "war":war, "contacts":contacts, "plot":plot,
		"version":SAVE_VERSION, "day":day, "gold":gold, "food":food, "fame":fame,
		"morale":morale, "location":location, "strategy":strategy, "roster":roster, "fallen":fallen,
		"journal":journal, "battle":battle, "event":event, "status":status,
		"service":service, "service_until":service_until, "envoy":envoy,
		"reputation":reputation, "wins":_wins, "next_id":_next_id,
		"chapter":_chapter, "seed":_seed, "banner":_banner, "stories":_stories,
		"oath":oath, "oath_member":_oath_member, "sworn":_sworn,
		"oaths_kept":oaths_kept, "oaths_broken":oaths_broken,
		"stash":stash, "shop":shop, "next_item_id":_next_item_id,
		"last_loot":last_loot, "last_loot_kept":last_loot_kept,
		"discovered":discovered, "trophies":trophies,
	}


func _valid_save(data: Dictionary, legacy: bool = false) -> bool:
	if data.get("version", 0) != (1 if legacy else SAVE_VERSION):
		return false
	var schema := _save_data()
	for key in schema:
		if legacy and key in INVENTORY_FIELDS:
			continue
		if not data.has(key) or typeof(data[key]) != typeof(schema[key]):
			return false
	if data.location < 0 or data.location >= sites.size() or data.wins.size() != sites.size():
		return false
	var field:bool = data.battle.get("kind")=="field"
	if not Winter.valid(data.plot): return false
	var post_battle:bool = not field and not data.battle.is_empty() and data.march.get("site",-1) is int and data.march.get("site",-1)>=6
	if post_battle:
		var q := Winter.lead(data.plot,data.march.site)
		if data.sworn or not q.has("kind") or q.kind!=data.battle.get("kind"): return false
	var contract_battle:bool = data.sworn or (not data.battle.is_empty() and not field and not post_battle)
	if not Strategy.valid(data.strategy, data.location, data.day, contract_battle):
		return false
	if not War.valid(data.war) or not March.valid(data.march) or not Encounters.valid(data.contacts):
		return false
	if not Contracts.valid(data): return false
	if data.march.forced > data.war.hour % 24 or data.war.hour / 24 != data.day - 1:
		return false
	if data.march.site >= 0 and data.march.site != data.strategy.position:
		return false
	if field and (data.sworn or not Field.valid(data.war,data.march,data.seed,data.battle.get("operation"))):
		return false
	if contract_battle and data.march.site != data.location:
		return false
	for victories in data.wins:
		if not victories is int or victories < 0:
			return false
	if data.day < 1 or data.food < 0 or data.gold < 0 or data.fame < 0 or data.morale < 0 or data.morale > 100:
		return false
	if data.status not in ["active","won","lost"] or data.roster.size() > MAX_ROSTER:
		return false
	if data.status == "active" and data.roster.is_empty():
		return false
	for faction in [CROWN, COMMONS, CHURCH]:
		if not data.reputation.get(faction) is int or data.reputation[faction] not in [-3,-2,-1,0,1,2,3]:
			return false
	if not Service.valid(data) or not Envoy.valid(data): return false
	if data.chapter not in [0,1,2,3] or data.banner not in [0,1,2]:
		return false
	if not data.event.is_empty():
		if not data.event.get("title") is String or not data.event.get("desc") is String:
			return false
		if not data.event.get("options") is Array or data.event.options.size() != 2:
			return false
	for line in data.journal + data.event.get("options", []):
		if not line is String:
			return false
	var pattern := _original_stats(0)
	var ids := {}
	for s in data.roster + data.fallen:
		if not s is Dictionary:
			return false
		for key in pattern:
			if not s.has(key) or typeof(s[key]) != typeof(pattern[key]):
				return false
		if s.portrait < 0 or s.portrait >= PEOPLE.size() or not Combat.WEAPONS.has(s.weapon):
			return false
		if s.id in ids or s.id < 1 or s.id >= data.next_id:
			return false
		if s.hp < 0 or s.hp > s.max_hp or (s.hp == 0) != (s in data.fallen) or s.xp_next <= 0:
			return false
		if legacy and (s.armor_level not in [1,2,3] or s.weapon_level not in [1,2,3]):
			return false
		# Older saves have no training record. Preserve every earned level.
		if not s.has("training") and s.level >= 1 and s.level <= Armory.Progression.MAX_LEVEL:
			s.training = Armory.Progression.fresh(s.level)
		if not s.has("training") or not Armory.Progression.validate(s, TALENTS):
			return false
		ids[s.id] = s.hp > 0
	if data.oath not in ["none","mercy","swift","champion"]:
		return false
	if data.oath == "champion" and not ids.get(data.oath_member, false):
		return false
	if data.oath != "none" and (not data.sworn or (data.location == 5 and data.wins[5] == 0)):
		return false
	if data.sworn and data.battle.is_empty():
		return false
	if data.event.has("kind"):
		if data.event.kind not in ["wound","loss","rune"]:
			return false
		if data.event.kind != "loss" and not ids.get(data.event.get("member"),false):
			return false
		if data.event.kind == "rune":
			for s in data.roster:
				if s.id == data.event.member and s.weapon_level != 3:
					return false
	if not data.battle.is_empty():
		if data.status!="active" or not data.event.is_empty() or not _valid_board(data.battle,data.roster,field):
			return false
		if data.battle.has("opening"):
			var first = data.battle.opening
			if not first is Dictionary or first.has("opening") or not _valid_board(first,data.roster,field):
				return false
			if not first.get("can_deploy",false) or first.kind!=data.battle.kind or first.get("operation")!=data.battle.get("operation"):
				return false
	return legacy or Armory.valid_inventory(data)


# Only the persistent mercenaries are selectable. Guests follow the roster.
func _valid_board(state:Dictionary, members:Array, field:bool) -> bool:
	if not Combat.valid_state(state): return false
	var actor = state.get("actor",0)
	if not actor is int or actor<0 or actor>=members.size(): return false
	if not state.get("can_deploy",false) is bool: return false
	if state.get("can_deploy",false) and (state.round_no!=1 or state.turn!=0 or state.result): return false
	var deployed := 0
	for u in state.units:
		if u.team != 0 or (field and u.party_id==-1): continue
		if u.id!=deployed or deployed>=members.size() or u.party_id!=members[deployed].id: return false
		deployed += 1
	return deployed==members.size()


# Migrate the decoded copy without touching the running game. Legacy saves
# stored gear upgrades as permanent stat increases. Rebuild each owned item
# and subtract those increases once, retaining the old tactical snapshot.
func _migrate_v1(data: Dictionary) -> bool:
	if not _valid_save(data, true):
		return false
	data.version = SAVE_VERSION
	data.stash = Catalog.reserve()
	data.shop = Catalog.stock(data.location, data.day, data.seed)
	data.last_loot = []
	data.last_loot_kept = false
	data.discovered = {}
	data.trophies = {}
	var items := []
	for s in data.roster + data.fallen:
		Armory.outfit(s, data.morale, PEOPLE[s.portrait][8])
		for item in s.gear.values():
			data.discovered[item.base_id] = true
		if s.hp <= 0:
			s.gear.clear()
		else:
			items.append_array(s.gear.values())
	for item in data.stash:
		data.discovered[item.base_id] = true
	items.append_array(data.stash)
	items.append_array(data.shop)
	data.next_item_id = 1
	for item in items:
		item.id = data.next_item_id
		data.next_item_id += 1
	return true


func save_game(path: String = SAVE_PATH) -> bool:
	# Preserve variant types, including the board's tactical RNG state.
	# Write next to the old save first, so interruption leaves the old one intact.
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return false
	file.store_var(_save_data(), false)
	file.flush()
	var ok := file.get_error() == OK
	file.close()
	if not ok:
		DirAccess.remove_absolute(temp)
		return false
	return DirAccess.rename_absolute(temp, path) == OK


func load_game(path: String = SAVE_PATH) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() < 8:
		return false
	var data = file.get_var(false)
	file.close()
	if data is Dictionary and not data.has("strategy") and data.get("location") is int:
		data.strategy = Strategy.fresh(data.location)
	# A pre-world campaign resumes at its last port, with the day preserved.
	if data is Dictionary and not data.has("war") and not data.has("march") and not data.has("contacts"):
		if not data.get("strategy") is Dictionary or not data.strategy.get("position") is int:
			return false
		if data.strategy.position < 0 or data.strategy.position >= 16 or not data.get("seed") is int or not data.get("day") is int:
			return false
		data.war = War.fresh(data.seed)
		data.war.hour = (data.day-1)*24
		data.war.diplomacy = Diplomacy.fresh(data.war)
		if data.get("wins") is Array and data.wins.size()==6: data.war.freed = data.wins[5] != 0
		data.march = March.fresh(data.strategy.position)
		data.contacts = Encounters.fresh()
	if data is Dictionary and data.get("war") is Dictionary and not Diplomacy.ensure(data.war): return false
	if data is Dictionary and not data.has("plot"):
		if not data.get("strategy") is Dictionary or not Strategy.expand_legacy(data.strategy): return false
		if not data.get("war") is Dictionary or not War.expand_legacy(data.war): return false
		data.plot = Winter.migrate(data)
	if data is Dictionary and data.get("war") is Dictionary and not data.war.has("writs"):
		if not War.Writs.ensure(data.war): return false
	if data is Dictionary and not data.has("signed_writs") and not data.has("writ_news"):
		data.signed_writs = []
		data.writ_news = []
	if data is Dictionary and not data.has("service") and not data.has("service_until"):
		data.service = {}
		data.service_until = 0
	if data is Dictionary and not data.has("envoy"): data.envoy = Envoy.fresh()
	if data is Dictionary and not data.has("oath"):
		data.merge({"oath":"none", "oath_member":-1, "sworn":false, "oaths_kept":0, "oaths_broken":0})
	if data is Dictionary and data.get("version") == 1 and not _migrate_v1(data):
		return false
	if not data is Dictionary or not _valid_save(data):
		return false
	plot = data.plot
	signed_writs = data.signed_writs
	writ_news = data.writ_news
	day = data.day
	gold = data.gold
	food = data.food
	fame = data.fame
	morale = data.morale
	location = data.location
	strategy = data.strategy
	march = data.march
	war = data.war
	contacts = data.contacts
	roster = data.roster
	fallen = data.fallen
	journal = data.journal
	battle = data.battle
	event = data.event
	status = data.status
	reputation = data.reputation
	envoy = data.envoy
	service = data.service
	service_until = data.service_until
	_wins = data.wins
	_update_wolfscar()
	_next_id = data.next_id
	_chapter = data.chapter
	_seed = data.seed
	_banner = data.banner
	_stories = data.stories
	oath = data.oath
	_oath_member = data.oath_member
	_sworn = data.sworn
	oaths_kept = data.oaths_kept
	oaths_broken = data.oaths_broken
	stash = data.stash
	shop = data.shop
	last_loot = data.last_loot
	last_loot_kept = data.last_loot_kept
	discovered = data.discovered
	trophies = data.trophies
	_next_item_id = data.next_item_id
	return true
