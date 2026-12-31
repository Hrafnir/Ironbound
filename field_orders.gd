extends RefCounted
## Reconstruct every choice from the frozen world snapshot. A positive target
## is a moving party. A negative target encodes a besieged town as -(site+1).
const War = preload("res://war.gd")
const Geo = preload("res://geography.gd")
const HOURS := 3
const ATTACK_REACH := 95.0
const BATTLE_REACH := 140.0
const TROOPS := {"army":"Field army","mercenary":"Mercenary company","caravan":"Trade caravan","bandit":"Bandits","garrison":"Garrison"}
const DIRECT := {"bandit":"Attack bandits","caravan":"Raid caravan","mercenary":"Attack company","army":"Attack army"}
const DIFFICULTY := ["Easy","Moderate","Hard","Dangerous","Deadly"]

static func target_for(w:Dictionary, p:Dictionary) -> int:
	if not p.fight:
		for i in 6:
			if w.sieges[i].get("leader",-1) == p.id: return -i-1
	return p.id

static func nearby_town(pos:Vector2) -> int:
	var site := 0
	for i in range(1,6):
		if pos.distance_squared_to(Geo.PLACES[i]) < pos.distance_squared_to(Geo.PLACES[site]): site = i
	return site

static func faction(id:int) -> String:
	return War.FACTIONS[id] if id >= 0 else "Outlaws"

static func choices(w:Dictionary, target:int, seed_value:int) -> Array:
	if target < 0 and target >= -6:
		var i := -target-1
		var siege:Dictionary = w.sieges[i]
		if not siege: return []
		var host := War.party(w,siege.leader)
		var guards := {"id":-1,"kind":"garrison","name":War.NAMES[i]+" Guard","strength":w.garrison[i],"faction":w.owners[i]}
		return [_order(w,seed_value,target,i,"siege",guards,host), _order(w,seed_value,target,i,"siege",host,guards)]
	var p := War.party(w,target)
	if not p or not p.strength: return []
	if p.fight:
		var other := War.party(w,p.enemy)
		if not other or other.enemy!=target or not other.strength: return []
		var site := nearby_town(p.pos.lerp(other.pos,0.5))
		return [_order(w,seed_value,target,site,"clash",p,other), _order(w,seed_value,target,site,"clash",other,p)]
	if target_for(w,p)<0: return choices(w,target_for(w,p),seed_value)
	return [_order(w,seed_value,target,nearby_town(p.pos),"attack",{},p)]

static func _order(w:Dictionary, seed_value:int, target:int, site:int, mode:String, ally:Dictionary, enemy:Dictionary) -> Dictionary:
	var rating:int = enemy.strength
	if enemy.kind=="mercenary": rating += 8
	if enemy.kind=="garrison": rating += 14
	var difficulty:int = clampi(1+maxi(0,rating-21)/18,1,5)
	if mode=="siege": difficulty = maxi(2,difficulty)
	var assault:bool = mode=="siege" and enemy.kind=="garrison"
	var title:String = "Attack on "+enemy.name
	if mode=="clash":
		# Keep the original six loot pools, seeds and saved operation titles.
		# New battles across the border take their names from local landmarks.
		var at:Vector2 = ally.pos.lerp(enemy.pos,0.5)
		var landmark := War.nearest(at) if at.x<0 or at.y<0 else site
		title = "Battle near "+War.NAMES[landmark]
	if mode=="siege": title = ("Assault on " if assault else "Defense of ")+War.NAMES[site]
	var pay:int = 28 + difficulty*14
	var fame:int = 2 + difficulty
	if mode=="siege":
		pay += 48
		fame += 4
	elif mode=="clash":
		pay += 16
		fame += 2
	var plunder:bool = enemy.kind=="caravan"
	if plunder:
		pay += 45
		fame = 0
	return {
		"kind":"field", "name":title, "site":site, "mode":mode, "target":target, "assault":assault,
		"seed":seed_value*10007+w.hour*101+enemy.id*23+site, "difficulty":difficulty,
		"ally":ally.get("id",-1), "ally_kind":ally.get("kind",""), "ally_name":ally.get("name",""),
		"ally_strength":ally.get("strength",0), "ally_faction":ally.get("faction",-1),
		"enemy":enemy.id, "enemy_kind":enemy.kind, "enemy_name":enemy.name,
		"enemy_strength":enemy.strength, "enemy_faction":enemy.faction,
		"reward":pay, "fame":fame, "rations":12 if plunder else 0, "penalty":5 if plunder else 0
	}

static func point(w:Dictionary, pos:Vector2, op:Dictionary) -> Vector2:
	if op.mode=="siege": return Geo.PLACES[op.site]
	var dest:Vector2 = War.party(w,op.enemy).pos
	if op.mode=="clash":
		var other:Vector2 = War.party(w,op.ally).pos
		if pos.distance_to(other)<pos.distance_to(dest): return other
	return dest

static func reach(op:Dictionary) -> float:
	return ATTACK_REACH if op.mode=="attack" else BATTLE_REACH

static func close(w:Dictionary, pos:Vector2, op:Dictionary) -> bool:
	return pos.distance_to(point(w,pos,op)) <= reach(op)

static func valid(w:Dictionary, m:Dictionary, seed_value:int, op:Variant) -> bool:
	if m.moving or not op is Dictionary or not op.get("target") is int: return false
	return op in choices(w,op.target,seed_value) and close(w,m.pos,op)

static func active(w:Dictionary, pos:Vector2) -> Array:
	var rows := []
	for p in w.parties:
		if p.fight and p.id < p.enemy:
			var q := War.party(w,p.enemy)
			rows.append({"id":p.id, "first":p.name, "second":q.name, "time":"%d h left"%p.fight,
				"distance":minf(pos.distance_to(p.pos),pos.distance_to(q.pos))})
	for i in 6:
		if w.sieges[i]:
			var siege:Dictionary = w.sieges[i]
			rows.append({"id":-i-1, "first":War.NAMES[i]+" Guard", "second":War.party(w,siege.leader).name,
				"time":"%d%% siege"%siege.progress, "distance":pos.distance_to(Geo.PLACES[i])})
	rows.sort_custom(func(a,b): return a.distance<b.distance)
	return rows

static func field_standing(g, op:Dictionary) -> String:
	var terms := PackedStringArray()
	if op.penalty: terms.append("−%d morale"%op.penalty)
	if op.enemy_faction>=0:
		var enemy := faction(op.enemy_faction)
		if g.reputation[enemy]>-3: terms.append("−1 with "+enemy)
	if op.ally_faction>=0:
		var ally := faction(op.ally_faction)
		if g.reputation[ally]<3: terms.append("+1 with "+ally+" on victory")
	return "   ·   ".join(terms) if terms else "No change in standing"

static func settle(g, op:Dictionary, report:Dictionary) -> String:
	var message := War.intervene(g.war,op,report.result,report.get("allied_losses",0),report.get("enemy_losses",0))
	var changes := PackedStringArray()
	if op.enemy_faction>=0:
		var enemy := faction(op.enemy_faction)
		if g.reputation[enemy]>-3:
			g._repute(enemy,-1)
			changes.append(enemy+" −1")
	if op.penalty:
		g._spirits(-op.penalty)
		changes.append("−%d morale for raiding traders"%op.penalty)
	if report.result=="victory":
		if op.ally_faction>=0:
			var ally := faction(op.ally_faction)
			if g.reputation[ally]<3:
				g._repute(ally,1)
				changes.append(ally+" +1")
		if op.rations:
			g.food += op.rations
			changes.append("+%d rations"%op.rations)
	if op.enemy>0:
		g.contacts.parties[op.enemy] = g.war.hour+24
	if changes: message += " "+" · ".join(changes)+"."
	return message
