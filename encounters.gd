extends RefCounted
## Actions at a settlement or within speaking distance of a moving party.
## The preview is free of side effects. A click resolves against the live map.

const War = preload("res://war.gd")
const Combat = preload("res://combat.gd")
const Geo = preload("res://geography.gd")
const RANGE := 70.0
const INTERCEPT := 42.0
const CROW_TOWER := 6
const OUTRIDER_WARNING := 20.0
const TOWN_COOLDOWN := 24
const PARTY_COOLDOWN := 24
const EVADE_COST := 4
const EVADE_HOURS := 12


static func fresh() -> Dictionary:
	return {"towns":[0, 0, 0, 0, 0, 0], "parties":{}, "support":""}


static func valid(state: Variant) -> bool:
	if not state is Dictionary or not state.get("support") is String:
		return false
	if not state.get("towns") is Array or state.towns.size() != 6 or not state.get("parties") is Dictionary:
		return false
	var hired: bool = state.support.is_empty()
	for column in War.COLUMNS:
		if column[0] == "mercenary" and column[1] == state.support:
			hired = true
	if not hired:
		return false
	for id in state.parties:
		if not id is int or id < 1 or id > War.COLUMNS.size():
			return false
	for stamp in state.towns + state.parties.values():
		if not stamp is int or stamp < 0:
			return false
	return true


# A hired company may sign with an enemy before we deploy.
static func _available(g) -> bool:
	if not g.contacts.support: return false
	for p in g.war.parties:
		if p.name==g.contacts.support: return g.Service.can_aid(g,p.faction)
	return false


# The battle receives copies of the roster. Never write hired bonuses back
# to permanent equipment or spend a contract on a roadside skirmish.
static func prepare(g, soldiers: Array) -> Array:
	if _available(g):
		for s in soldiers:
			s.skill += 5
			s.defense += 3
	return soldiers


static func settle(g) -> String:
	if g.contacts.support.is_empty():
		return ""
	var name: String = g.contacts.support
	var helped := _available(g)
	g.contacts.support = ""
	return (" %s have earned their pay." if helped else " %s withdrew their support under the new terms.") % name


static func strength(g) -> int:
	# A healthy starting company is roughly a match for a large bandit camp.
	var total := 0.0
	for s in g.roster:
		var damage: int = Combat.WEAPONS[s.weapon].damage + s.power
		var offense := damage * clampf(s.skill / 100.0, 0.3, 1.0)
		offense *= 0.36 + s.crit * 0.0018 + s.total_piercing * 0.0009
		var cover: float = s.hp * 0.065 + s.armor * 0.075 + s.defense * 0.09 + s.ward * 0.45 + s.mend * 0.4
		var readiness: float = (0.45 + 0.55 * s.hp / s.max_hp) * (0.64 + 0.06 * s.max_ap)
		total += (offense + cover) * readiness * (0.82 + s.morale * 0.003)
	return roundi(total)


static func _live(g, target: Dictionary) -> Dictionary:
	if target.get("kind") == "town":
		var site = target.get("target")
		return target if site is int and site >= 0 and site < 6 else {}
	for party in g.war.parties:
		if party.id == target.get("id") and party.kind == target.get("kind") and party.strength > 0:
			return party
	return {}


static func _blocked(g, t: Dictionary) -> String:
	var reason: String = g._blocked()
	if reason:
		return reason
	var until: int
	if t.kind == "town":
		if g.march.site != t.target:
			return "Visit %s first." % g.sites[t.target].name
		until = g.contacts.towns[t.target]
	else:
		if g.Service.hostile(g,t.faction):
			return "You cannot aid or trade with an enemy."
		if t.kind in ["army","mercenary"] and not g.Service.can_aid(g,t.faction):
			return "Your contract forbids military aid to a neutral faction."
		if g.march.pos.distance_to(t.pos) > RANGE:
			return "Move closer to this party."
		if t.fight > 0:
			return "They are already fighting."
		until = g.contacts.parties.get(t.id, 0)
	if until > g.war.hour:
		return "Available again in %d h." % (until - g.war.hour)
	return ""


static func interceptor(g) -> Dictionary:
	if g.march.site >= 0 or g._blocked():
		return {}
	var nearest := {}
	# The outriders at Crow Tower warn us before the raiders close in.
	var distance := INTERCEPT - (OUTRIDER_WARNING if CROW_TOWER in g.strategy.pacts else 0.0)
	for p in g.war.parties:
		if p.strength <= 0 or p.fight > 0 or g.contacts.parties.get(p.id,0) > g.war.hour:
			continue
		var d: float = g.march.pos.distance_to(p.pos)
		if d > distance: continue
		if p.kind == "bandit":
			if not g.march.moving: continue
		elif not War.free_patrol(g.war,p) or not g.Service.hostile(g,p.faction):
			continue
		nearest = p
		distance = d
	return nearest


# A fighting withdrawal protects the march from nearby allies of the patrol
# too. It never shortens the longer truce earned by actually fighting.
static func evade(g,p:Dictionary) -> String:
	var guard := interceptor(g)
	if not guard or guard.kind=="bandit" or guard.id!=p.get("id") or guard.kind!=p.get("kind"):
		return "No enemy patrol is blocking the road."
	if g.morale<=EVADE_COST:
		return "You need at least %d morale to slip away."%(EVADE_COST+1)
	g._spirits(-EVADE_COST)
	var until:int = g.war.hour+EVADE_HOURS
	for q in g.war.parties:
		if q.kind in ["army","mercenary"] and g.Service.hostile(g,q.faction):
			g.contacts.parties[q.id] = maxi(until,g.contacts.parties.get(q.id,0))
	return g._note("Slipped past %s. −%d morale. Safe from enemy patrols for %d h."%[guard.name,EVADE_COST,EVADE_HOURS])


static func _offer(key: String, title: String, desc: String, gold := 0, food := 0, reason := "") -> Dictionary:
	return {"key":key, "name":title, "desc":desc, "gold":gold, "food":food, "reason":reason}


static func _standing(g, ally: int, rival := -1) -> String:
	var text: String = War.FACTIONS[ally].trim_prefix("The ")
	if g.reputation[War.FACTIONS[ally]] < 3:
		text += " +1"
	if rival >= 0 and g.reputation[War.FACTIONS[rival]] > -3:
		text += " / %s −1" % War.FACTIONS[rival].trim_prefix("The ")
	return text


static func _town(g, site: int) -> Array:
	var owner: int = g.war.owners[site]
	var siege: Dictionary = g.war.sieges[site]
	var gain := mini(12, 120 - g.war.garrison[site])
	var orders := []
	if owner >= 0:
		var effect := "+%d garrison · %s" % [gain, _standing(g, owner, siege.get("faction", -1))]
		orders.append(_offer("fortify", "Fortify · 32 gold", effect, 32, 0,
			"Garrison at full strength." if gain <= 0 else ""))
	if not siege.is_empty() and siege.faction >= 0:
		var effect := "+16 siege aid · %s" % _standing(g, siege.faction, owner)
		var full: bool = siege.strength >= 120 and siege.progress >= 99
		orders.append(_offer("invade", "Aid siege · 36 gold", effect, 36, 0,
			"Siege at full strength." if full else ""))
	for order in orders:
		var beneficiary:int = owner if order.key=="fortify" else siege.faction
		if g.Service.hostile(g,beneficiary):
			order.reason = "You cannot aid an enemy."
		elif not g.Service.can_aid(g,beneficiary):
			order.reason = "Your contract forbids military aid to a neutral faction."
		elif siege and g.Service.employer(g)>=0 and not g.Service.hostile(g,siege.faction if order.key=="fortify" else owner):
			order.reason = "Your employer is not at war with the opposing side."
	return orders


static func _caravan(g) -> Array:
	var hurt: bool = g.roster.any(func(s): return s.hp < s.max_hp)
	return [
		_offer("buy", "Buy provisions", "13 gold for 12 rations", 13),
		_offer("sell", "Sell supplies", "8 rations for 7 gold", 0, 8),
		_offer("heal", "Pay the surgeon", "18 gold · Heal up to 14 HP each", 18, 0,
			"Everyone is healthy." if not hurt else ""),
	]


static func _army(g, t: Dictionary) -> Array:
	var gain := mini(9, 120 - t.strength)
	var effect := "6 rations · +%d strength · %s" % [gain, _standing(g, t.faction)]
	return [_offer("supply", "Supply the army", effect, 0, 6,
		"Army at full strength." if gain <= 0 else "")]


# Defend the town most at risk or join an existing attack. When the front
# is quiet, the closest friendly or hostile town becomes the destination.
# Border companies can be hired to patrol or occupy a local post instead.
static func _destination(g, party: Dictionary, defend: bool) -> int:
	if not g.Service.can_aid(g,party.faction): return -1
	var site := -1
	var best := -INF
	var area := War.district(party)
	var targets := War.posts(area) if area else range(6)
	var patron:int = g.Service.employer(g)
	for i in targets:
		var siege: Dictionary = g.war.sieges[i] if i < 6 else {}
		if defend:
			if not War.can_defend(g.war,party.faction,i) or not g.Service.can_aid(g,g.war.owners[i]): continue
		else:
			if not War.can_attack(g.war,party.faction,i): continue
			if patron>=0 and not War.can_attack(g.war,patron,i): continue
			if siege and not War.Diplomacy.allied(g.war,siege.faction,party.faction): continue
		var score: float = -party.pos.distance_to(Geo.PLACES[i])
		if siege:
			score += 4000 + 40 * siege.progress
		if score > best:
			site = i
			best = score
	return site


static func _mercenaries(g, party: Dictionary) -> Array:
	var fee: int = 24 + party.strength / 3
	var result := [
		_offer("hire", "Hire · %d gold" % fee, "Next battle · +5 accuracy, +3 defense", fee, 0,
			"Already hired %s." % g.contacts.support if g.contacts.support else ""),
	]
	for defend in [true, false]:
		var site := _destination(g, party, defend)
		if site < 0:
			continue
		var task := "Defend" if defend else "Attack"
		if site >= 6:
			task = "Patrol" if defend else "Occupy"
		var cost := 23 if defend else 31
		var order := _offer("dispatch", "%s %s" % [task, War.NAMES[site]],
			"%d gold · March for %s" % [cost, War.FACTIONS[party.faction]], cost)
		order.site = site
		result.append(order)
	return result


static func _bandits(g, party: Dictionary) -> Array:
	var escort: bool = g.march.pace == 1 and g.march.moving
	var ours := strength(g)
	var odds := 55 + roundi(50.0 * (ours - party.strength) / maxi(ours, party.strength))
	if escort:
		odds += 10
	var drive := clampi(odds + 12, 10, 96)
	var raid := clampi(odds - 10, 5, 90)
	var spoils: int = party.strength + 23
	var food: int = 0 if escort else g.roster.size()
	var loss := 0
	if g.food < food:
		food = 0
		loss = clampi(g.morale - 1, 0, 3)
	var cost := "Free under escort"
	if food:
		cost = "%d %s" % [food, "ration" if food == 1 else "rations"]
	elif not escort:
		cost = "−%d morale" % loss if loss else "No cost"
	var push := _offer("drive", "Drive off · %d%%" % drive, "2 rations · +2 renown or −6 HP each, −5 morale", 0, 2)
	var rob := _offer("rob", "Rob camp · %d%%" % raid, "+%d gold or −9 HP each, −8 morale" % spoils)
	var avoid := _offer("avoid", "Slip away", "%s · Safe passage for 24 h" % cost, 0, food)
	push.chance = drive
	rob.chance = raid
	rob.prize = spoils
	avoid.loss = loss
	return [push, rob, avoid]


static func actions(g, target: Dictionary) -> Array:
	var t := _live(g, target)
	if t.is_empty():
		return []
	var options := []
	match t.kind:
		"town": options = _town(g, t.target)
		"caravan": options = _caravan(g)
		"army": options = _army(g, t)
		"mercenary": options = _mercenaries(g, t)
		"bandit": options = _bandits(g, t)
	var reason := _blocked(g, t)
	for o in options:
		if reason:
			o.reason = reason
		elif not o.reason:
			if g.gold < o.gold:
				o.reason = "Not enough gold."
			elif g.food < o.food:
				o.reason = "Not enough rations."
		o.enabled = o.reason.is_empty()
		if o.reason.begins_with("Available again"):
			o.desc = o.reason
	return options


static func _skirmish(g, p: Dictionary, order: Dictionary) -> String:
	# The same party on the same day gives the same roll after a reload.
	var rng := RandomNumberGenerator.new()
	rng.seed = g._seed * 65537 + p.id * 1009 + (g.war.hour / 24) * 191
	var raid: bool = order.key == "rob"
	if rng.randi_range(1, 100) <= order.chance:
		var bonus:String = g.Contracts.skirmish(g,p.id)
		if raid:
			g.gold += order.prize
			return "Stripped the camp of %s for %d gold." % [p.name, order.prize]+bonus
		g.fame += 2
		return "Drove off %s for 2 rations. +2 renown." % p.name+bonus
	var wound := 9 if raid else 6
	var fear := 8 if raid else 5
	for s in g.roster:
		s.hp = maxi(1, s.hp - wound)
	g._spirits(-fear)
	g._end_check()
	return "%s held the road. −%d HP each, −%d morale." % [p.name, wound, fear]


static func _support(g, site: int, attack: bool) -> String:
	var owner: int = g.war.owners[site]
	var siege: Dictionary = g.war.sieges[site]
	var side: int = siege.faction if attack else owner
	var result: String = War.support(g.war, site, side, 16 if attack else 12)
	g._repute(War.FACTIONS[side], 1)
	if siege:
		var enemy: int = owner if attack else siege.faction
		if enemy >= 0 and enemy != side:
			g._repute(War.FACTIONS[enemy], -1)
	return result


static func act(g, target: Dictionary, index: int) -> String:
	var options := actions(g, target)
	if index < 0 or index >= options.size():
		return "No such opportunity."
	var order: Dictionary = options[index]
	if not order.enabled:
		return order.reason
	var t := _live(g, target)
	var accepted:Array = g.Contracts.signed(g)
	if order.key == "dispatch" and not War.dispatch(g.war, t.id, order.site):
		return "The company cannot march there."
	g.gold -= order.gold
	g.food -= order.food
	if t.kind == "town":
		g.contacts.towns[t.target] = g.war.hour + TOWN_COOLDOWN
	else:
		g.contacts.parties[t.id] = g.war.hour + PARTY_COOLDOWN
	var message := ""
	match order.key:
		"fortify", "invade":
			message = _support(g, t.target, order.key == "invade")
		"buy":
			g.food += 12
			message = "Paid %s 13 gold for 12 rations." % t.name
		"sell":
			g.gold += 7
			message = "Sold 8 rations to %s for 7 gold." % t.name
		"heal":
			for s in g.roster:
				s.hp = mini(s.max_hp, s.hp + 14)
			message = "Paid the caravan surgeon 18 gold to tend the wounded."
		"supply":
			t.strength = mini(120, t.strength + 9)
			for siege in g.war.sieges:
				if siege and siege.leader == t.id:
					siege.strength = t.strength
			g._repute(War.FACTIONS[t.faction], 1)
			message = "Supplied %s. Standing with %s improved." % [t.name, War.FACTIONS[t.faction]]
		"hire":
			g.contacts.support = t.name
			message = "%s will cover the next battle. +5 accuracy, +3 defense." % t.name
		"dispatch":
			message = "%s · %s · %d gold." % [t.name, order.name, order.gold]
		"drive", "rob":
			message = _skirmish(g, t, order)
		"avoid":
			if order.loss:
				g._spirits(-order.loss)
			message = "Slipped past %s. They will leave you alone for a day." % t.name
	War.Writs.refresh(g.war)
	g.Contracts.reconcile(g,accepted)
	return g._note(message)
