extends RefCounted
## The simulation issues offers. Only a company that accepted an offer before
## intervening can earn the extra pay. Reward numbers never come from the UI.
const War = preload("res://war.gd")
const Board = preload("res://writs.gd")
const Field = preload("res://field_orders.gd")
const Geo = preload("res://geography.gd")
const NEWS_LIMIT := 6
const TERMS := {
	"siege":{"gold":105,"fame":5,"food":0},
	"hunt":{"gold":65,"fame":3,"food":0},
	"supply":{"gold":125,"fame":4,"food":18}
}

static func valid(data:Dictionary) -> bool:
	if data.writ_news.size()>NEWS_LIMIT or data.signed_writs.size()>data.war.writs.open.size(): return false
	for line in data.writ_news:
		if not line is String or line.length()>240: return false
	for id in data.signed_writs:
		if not id is int or data.signed_writs.count(id)!=1 or not Board.find(data.war,id): return false
	return true

static func title(w:Dictionary,job:Dictionary) -> String:
	match job.kind:
		"siege": return "Relieve "+War.NAMES[job.site]
		"hunt": return "Hunt "+War.party(w,job.target).name
		_: return "Resupply "+War.NAMES[job.site]

static func _news(g,message:String) -> String:
	g.writ_news.push_front(message)
	if g.writ_news.size()>NEWS_LIMIT: g.writ_news.pop_back()
	return g._note(message)

static func _live(g,job:Dictionary) -> bool:
	if not job or job.expires>0 and job.expires<=g.war.hour: return false
	if job.kind=="hunt": return War.party(g.war,job.target).strength>0
	if g.war.owners[job.site]!=job.faction: return false
	return job.kind=="supply" or g.war.sieges[job.site].get("leader",-1)==job.target

static func _matches(job:Dictionary,op:Dictionary) -> bool:
	if job.kind=="supply" or job.target!=op.enemy: return false
	if job.kind=="hunt": return op.enemy_kind=="bandit" and op.mode in ["clash","attack"]
	# A relief force can also engage the besieger outside the walls.
	return op.mode=="clash" or op.mode=="siege" and not op.assault and op.site==job.site and op.ally_faction==job.faction

static func order(g,id:int) -> Dictionary:
	var job := Board.find(g.war,id)
	if not _live(g,job) or job.kind=="supply": return {}
	var target:int = -job.site-1 if job.kind=="siege" else job.target
	for op in Field.choices(g.war,target,g._seed):
		if _matches(job,op): return op
	return {}

static func _describe(g,job:Dictionary) -> Dictionary:
	var item := job.duplicate()
	item.merge(TERMS[job.kind],true)
	item.title = title(g.war,job)
	item.accepted = job.id in g.signed_writs
	item.blocked = g._blocked()
	item.forbidden = not g.Service.writ_allowed(g,job,g.Service.employer(g))
	item.position = Geo.PLACES[job.site]
	var place:String = War.NAMES[job.site]
	if job.kind=="supply":
		item.near = g.march.site==job.site and not g.march.moving
		item.objective = "Deliver %d rations from your stores to %s."%[item.food,place]
		item.effect = "Reinforce the garrison and refill its stores." if job.site<6 else "Fund the faction and reinforce its nearest company."
		if not item.near: item.blocked = "Travel to "+place
		elif g.food<item.food: item.blocked = "Need %d more rations"%(item.food-g.food)
	else:
		var target := War.party(g.war,job.target)
		var op := order(g,job.id)
		item.near = not op.is_empty() and Field.close(g.war,g.march.pos,op)
		if not op: item.blocked = "No longer in the field"
		if job.kind=="hunt":
			item.position = target.pos
			item.objective = "Defeat %s. Intercept the band or join a battle against it."%target.name
			item.effect = "Clear the road to %s of this band. An automatic win also counts."%place
		else:
			item.objective = "Defend %s against %s."%[place,target.name]
			item.effect = "Break the siege before the city falls."
	item.distance = g.march.pos.distance_to(item.position)
	if item.forbidden: item.blocked = "Military aid requires an alliance." if not g.Service.hostile(g,job.faction) else "Enemy commission"
	item.ready = item.blocked.is_empty()
	return item

static func offers(g) -> Array:
	var rows := []
	for job in g.war.writs.open:
		if _live(g,job): rows.append(_describe(g,job))
	rows.sort_custom(func(a,b):
		if a.accepted!=b.accepted: return a.accepted
		if a.distance!=b.distance: return a.distance<b.distance
		return a.id<b.id)
	return rows

static func sign(g,id:int) -> String:
	if g._blocked(): return g._blocked()
	var job := Board.find(g.war,id)
	if not _live(g,job): return "That offer has ended."
	if not g.Service.writ_allowed(g,job,g.Service.employer(g)): return "This commission conflicts with your allegiance."
	if id in g.signed_writs: return "Already accepted."
	g.signed_writs.append(id)
	return _news(g,"Accepted · "+title(g.war,job))

static func drop(g,id:int) -> String:
	if g._blocked(): return g._blocked()
	var job := Board.find(g.war,id)
	if not job or id not in g.signed_writs: return "No active contract."
	g.signed_writs.erase(id)
	return _news(g,"Released · "+title(g.war,job))

static func deliver(g,id:int) -> String:
	if g._blocked(): return g._blocked()
	var job := Board.find(g.war,id)
	if not _live(g,job) or id not in g.signed_writs or job.kind!="supply": return "No relief shipment is due."
	var item := _describe(g,job)
	if not item.ready: return item.blocked
	if not Board.close(g.war,id): return "That order has ended."
	g.food -= item.food
	var before := signed(g)
	var outcome := War.support(g.war,item.site,item.faction,15)
	reconcile(g,before)
	return _pay(g,item,-1)+" "+outcome

# Capture the identity of a job before settlement removes the defeated party.
static func for_battle(g,op:Dictionary) -> Dictionary:
	for job in g.war.writs.open:
		if g.Service.writ_allowed(g,job,g.Service.employer(g)) and _live(g,job) and _matches(job,op): return _describe(g,job)
	return {}

static func _pay(g,job:Dictionary,ally:int) -> String:
	if job.id not in g.signed_writs: return ""
	g.signed_writs.erase(job.id)
	Board.close(g.war,job.id)
	var pay:Dictionary = TERMS[job.kind]
	g.gold+=pay.gold
	g.fame+=pay.fame
	# Field settlement already awards one point for supporting an ally.
	if ally!=job.faction: g._repute(War.FACTIONS[job.faction],1)
	return _news(g,"%s fulfilled · +%d gold, +%d renown."%[title(g.war,job),pay.gold,pay.fame])

static func settle(g,op:Dictionary,report:Dictionary) -> String:
	var before := signed(g)
	var prize := for_battle(g,op) if report.result=="victory" else {}
	var message := Field.settle(g,op,report)
	if prize and prize.accepted:
		message+=" "+_pay(g,prize,op.ally_faction)
	reconcile(g,before)
	return message

static func skirmish(g,enemy:int) -> String:
	var before := signed(g)
	var bonus := ""
	for job in before:
		if job.kind=="hunt" and job.target==enemy: bonus=" "+_pay(g,job,-1)
	War.scatter(g.war,enemy,36)
	reconcile(g,before)
	return bonus

static func signed(g) -> Array:
	var jobs := []
	for id in g.signed_writs:
		var job := Board.find(g.war,id)
		if job: jobs.append(job)
	return jobs

static func reconcile(g,before:Array):
	for job in before:
		if job.id not in g.signed_writs or Board.find(g.war,job.id): continue
		g.signed_writs.erase(job.id)
		var why := "The deadline passed."
		if not job.expires or g.war.hour<job.expires:
			match job.kind:
				"siege": why = "The siege ended."
				"hunt": why = "The band is no longer a threat."
				"supply": why = "The front has shifted."
		_news(g,"Closed · "+title(g.war,job)+". "+why)
