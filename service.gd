extends RefCounted
## A retainer changes who the company serves. Permanent standing is a
## separate ledger, so a temporary war never overwrites an old friendship.
const War = preload("res://war.gd")
const Diplomacy = preload("res://diplomacy.gd")
const DAYS := [7,14,28]
const BASE := [10,13,16]
const BONUS := 25
const NOTICE := 72
const REPARATIONS := 45


static func employer(g) -> int:
	return g.service.get("faction",-1)


static func hostile(g, faction:int) -> bool:
	if faction not in [0,1,2]: return false
	var patron := employer(g)
	if patron>=0: return Diplomacy.at_war(g.war,patron,faction)
	return g.reputation[War.FACTIONS[faction]]<=-2


# A peace guarantees safe passage. Military support is reserved for
# the employer and its allies. Civilian bounties remain open in peacetime.
static func can_aid(g,faction:int) -> bool:
	if faction not in [0,1,2]: return false
	var patron := employer(g)
	if patron<0: return not hostile(g,faction)
	return Diplomacy.allied(g.war,patron,faction)


static func writ_allowed(g,job:Dictionary,patron:int) -> bool:
	if patron<0: return g.reputation[War.FACTIONS[job.faction]]>-2
	if job.kind=="hunt": return not Diplomacy.at_war(g.war,patron,job.faction)
	return Diplomacy.allied(g.war,patron,job.faction)


static func enemies(g) -> Array:
	var rivals := []
	for faction in 3:
		if hostile(g,faction): rivals.append(faction)
	return rivals


static func rank(g, faction:int) -> int:
	var score:int = g.reputation[War.FACTIONS[faction]]
	return mini(score,0) if hostile(g,faction) else score


static func status(g, faction:int) -> String:
	if employer(g)==faction: return "Employer"
	if hostile(g,faction): return "Enemy" if g.service else "Hostile"
	if g.service: return "Ally" if can_aid(g,faction) else "At peace"
	return ["Wary","Neutral","Friendly","Trusted","Honoured"][rank(g,faction)+1]


static func offer(g, faction:int, term:int) -> Dictionary:
	if faction not in [0,1,2] or term not in [0,1,2]: return {}
	var score:int = g.reputation[War.FACTIONS[faction]]
	var reason:String = g._blocked()
	if not reason:
		if g.service: reason = "Already under contract"
		elif g.service_until>g.war.hour: reason = "No new offers for %d h" % (g.service_until-g.war.hour)
		elif score<0: reason = "Restore neutral standing first"
		elif score<term: reason = "Requires +%d standing" % term
	return {"days":DAYS[term],"need":term,"rate":BASE[term]+maxi(0,score),"blocked":reason}


static func amends_cost(g,faction:int) -> int:
	if faction not in [0,1,2]: return 0
	return REPARATIONS*maxi(0,-g.reputation[War.FACTIONS[faction]])


static func amends_block(g,faction:int) -> String:
	if g._blocked(): return g._blocked()
	if g.service: return "Leave service first"
	var amount := amends_cost(g,faction)
	if not amount: return "No debt of honour"
	if g.gold<amount: return "Need %d more gold" % (amount-g.gold)
	return ""


static func amends(g,faction:int) -> String:
	var why := amends_block(g,faction)
	if why: return why
	var price := amends_cost(g,faction)
	g.gold -= price
	g.reputation[War.FACTIONS[faction]] = 0
	return g._note("Paid %d gold in reparations. %s now regards us as neutral." % [price,War.FACTIONS[faction]])


# Cancel competing promises immediately, including hired support. The
# original offer stays on the board as long as the incident is still live.
static func release_conflicts(g) -> int:
	var released := 0
	for job in g.Contracts.signed(g):
		if not writ_allowed(g,job,employer(g)):
			g.signed_writs.erase(job.id)
			g.Contracts._news(g,"Released · "+g.Contracts.title(g.war,job))
			released += 1
	if g.contacts.support:
		for p in g.war.parties:
			if p.name==g.contacts.support and not can_aid(g,p.faction):
				g._note("%s withdrew their support."%p.name)
				g.contacts.support = ""
				break
	return released


static func realign(g) -> int:
	var released := release_conflicts(g)
	var intent:Dictionary = g.march.get("intent",{})
	if not intent: return released
	var options:Array = g.Field.choices(g.war,intent.target,g._seed)
	var side:int = maxi(0,intent.side)
	if side>=options.size() or options[side].mode!=intent.mode or field_block(g,options[side]):
		g.March.stop(g)
		g._note("Field orders cancelled. The front has changed.")
	return released


static func sign(g,faction:int,term:int) -> String:
	var terms := offer(g,faction,term)
	if not terms: return "No such contract."
	if terms.blocked: return terms.blocked
	g.service = {"faction":faction,"term":term,"rate":terms.rate,"start":g.war.hour,
		"end":g.war.hour+24*terms.days,"wins":0,"paid":0}
	g.service_until = 0
	var released := realign(g)
	var message := "Entered the service of %s for %d days at %d gold a day." % [War.FACTIONS[faction],terms.days,terms.rate]
	if released: message += " Released %d rival orders." % released
	return g._note(message)


static func break_contract(g) -> String:
	if g._blocked(): return g._blocked()
	if not g.service: return "You owe no service."
	var name:String = War.FACTIONS[employer(g)]
	g.service = {}
	g.service_until = g.war.hour+NOTICE
	g._repute(name,-2)
	release_conflicts(g)
	g._spirits(-8)
	var message:String = g._note("Broke faith with %s. −2 standing, −8 morale. No new contracts for three days."%name)
	g._end_check()
	return message


static func field_block(g,op:Dictionary) -> String:
	if not g.service: return ""
	if op.enemy_faction not in [-1,0,1,2] or op.ally_faction not in [-1,0,1,2]: return "Invalid field orders."
	if op.enemy_faction==employer(g): return "You cannot attack your employer."
	if op.enemy_faction>=0 and not hostile(g,op.enemy_faction):
		if can_aid(g,op.enemy_faction): return "You cannot attack your employer’s ally."
		return "Your employer is at peace with "+War.FACTIONS[op.enemy_faction]+"."
	if hostile(g,op.ally_faction): return "Your contract forbids fighting for "+War.FACTIONS[op.ally_faction]+"."
	if op.enemy_faction>=0 and op.ally_faction>=0 and not can_aid(g,op.ally_faction):
		return "You may only join your employer or an ally in a faction war."
	return ""


static func trade_block(g) -> String:
	var site:int = g.march.site if g.march.site>=0 else g.location
	if hostile(g,g.war.owners[site]): return "Enemy territory"
	return ""


static func victory_bonus(g,op:Dictionary) -> int:
	if g.service and hostile(g,op.enemy_faction) and not field_block(g,op): return BONUS
	return 0


static func victory(g,op:Dictionary) -> String:
	var bonus := victory_bonus(g,op)
	if not bonus: return ""
	g.gold += bonus
	g.service.paid += bonus
	g.service.wins += 1
	return " %s pays a %d gold victory bonus."%[War.FACTIONS[employer(g)],bonus]


# The same boundary is used for marching forecasts and real payroll.
static func income(g,from_hour:int,to_hour:int) -> int:
	if not g.service: return 0
	var s:Dictionary = g.service
	var first:int = clampi(from_hour,s.start,s.end)-s.start
	var last:int = clampi(to_hour,s.start,s.end)-s.start
	return maxi(0,last/24-first/24)*s.rate


static func tick(g) -> void:
	if not g.service: return
	var s:Dictionary = g.service
	var pay := income(g,g.war.hour-1,g.war.hour)
	if pay==0: return
	s.paid += pay
	g.gold += pay
	var patron:String = War.FACTIONS[s.faction]
	if g.war.hour<s.end:
		g._note("%s paid %d gold for another day of service."%[patron,pay])
		return
	g.service = {}
	release_conflicts(g)
	var recognition := ""
	if s.wins>0 and g.reputation[patron]<3:
		g._repute(patron,1)
		recognition = " +1 standing."
	g._note("Service to %s complete. %d gold earned in %d days.%s"%[patron,s.paid,DAYS[s.term],recognition])


static func valid(data:Dictionary) -> bool:
	var now:int = data.war.hour
	if data.service_until<0 or data.service_until>now+NOTICE: return false
	var s:Dictionary = data.service
	if not s: return true
	if data.service_until!=0 or s.size()!=7: return false
	for k in ["faction","term","start","end","rate","wins","paid"]:
		if not s.get(k) is int: return false
	if s.faction not in [0,1,2] or s.term not in [0,1,2]: return false
	if s.start<0 or s.start>now or s.end<=now or s.end!=s.start+24*DAYS[s.term]: return false
	if s.rate<BASE[s.term]+s.term or s.rate>BASE[s.term]+3: return false
	if s.wins<0 or s.wins>(now-s.start)/3: return false
	if s.paid!=((now-s.start)/24)*s.rate+s.wins*BONUS: return false
	if data.battle.get("kind")=="field":
		var op = data.battle.get("operation")
		if not op is Dictionary or not op.get("ally_faction") is int or not op.get("enemy_faction") is int: return false
		if field_block(data,op): return false
	for id in data.signed_writs:
		if not writ_allowed(data,War.Writs.find(data.war,id),s.faction): return false
	return true
