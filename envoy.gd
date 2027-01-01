extends RefCounted
## Two delegations make appointments when a mission is accepted. They stay
## at those sites even if the garrison changes, but cannot outlive their treaty.
const War = preload("res://war.gd")
const Diplomacy = preload("res://diplomacy.gd")
const Geo = preload("res://geography.gd")
const March = preload("res://march.gd")
const HOURS := 96
const SETTLED := 168
const LAPSED := 48
const KINDS := {"war":"broker","alliance":"sabotage","peace":"provoke"}
const TITLES := {
	"war":["The Price of Grain","Iron for Blood","The Ferryman’s List"],
	"alliance":["The Hidden Levy","The Second Deed","A Toll in Silver"],
	"peace":["Ash in the Granary","The Miners’ Wake","A Flag on the River"]
}
const OPENINGS := {
	"war":["Prisoners from the grain riots are wasting away in the guardhouse.",
		"Miners taken at Iron Crag have sent their names out on scraps of linen.",
		"Both sides hold boatmen seized on the abbey’s grain run."],
	"alliance":["The grain pact hides a second levy that only one ally will collect.",
		"Two deeds grant the same iron seam to different banners.",
		"A private toll on the abbey barges has lined one ally’s pockets."],
	"peace":["The levy barns burned last night. The watch found no tracks.",
		"Three miners lie dead outside Iron Crag. No one saw the killers.",
		"A grain barge lies gutted on the riverbank. The crew have fled."]
}


static func fresh() -> Dictionary:
	return {"active":{}, "locks":[0,0,0], "news":[]}


static func _nearest(w:Dictionary, faction:int, pos:Vector2, skip := -1) -> int:
	var best := -1
	var dist := INF
	for i in Geo.PLACES.size():
		if i==skip or (faction>=0 and w.owners[i]!=faction): continue
		var d := pos.distance_squared_to(Geo.PLACES[i])
		if d<dist:
			dist = d
			best = i
	# A landless faction sends its exiles to the nearest other settlement.
	return best if best>=0 else _nearest(w,-1,pos,skip)


# The journal redraws every frame. Cache terrain costs only, never company
# orders, standing or the political map. A faster pace remains a player choice.
static var _legs := {}


static func _hours(pos:Vector2,site:int) -> int:
	if pos==Geo.PLACES[site]: return 0
	var key := Vector3(pos.x,pos.y,site)
	if not _legs.has(key):
		if _legs.size()>=128: _legs.clear()
		_legs[key] = March.route_between(pos,Geo.PLACES[site],0,site).get("hours",-1)
	return _legs[key]


static func _duration(origin:Vector2,first:int,second:int) -> int:
	var a := _hours(origin,first)
	var b := _hours(Geo.PLACES[first],second)
	if a<0 or b<0: return 0
	return maxi(HOURS,ceili((a+b+12)/24.0)*24)


static func _offer(g,i:int) -> Dictionary:
	var w:Dictionary = g.war
	var p:Dictionary = w.diplomacy.pairs[i]
	var lead:int = Diplomacy.PAIRS[i][0]
	var other:int = Diplomacy.PAIRS[i][1]
	var pos:Vector2 = g.march.pos
	var first := _nearest(w,lead,pos)
	var alt := _nearest(w,other,pos)
	if pos.distance_squared_to(Geo.PLACES[alt])<pos.distance_squared_to(Geo.PLACES[first]):
		first = alt
		other = lead
		lead = Diplomacy.PAIRS[i][1]
	var second := _nearest(w,other,Geo.PLACES[first],first)
	return {"pair":i,"state":p.state,"since":p.since,"lead":lead,"first":first,"second":second,
		"site":first,"step":0,"method":-1,"started":w.hour,"origin":pos,"expires":w.hour+_duration(pos,first,second)}


static func _partner_front(w:Dictionary,i:int) -> int:
	var a:int = Diplomacy.PAIRS[i][0]
	var b:int = Diplomacy.PAIRS[i][1]
	var c := 3-a-b
	if Diplomacy.allied(w,a,c): return Diplomacy.index(b,c)
	if Diplomacy.allied(w,b,c): return Diplomacy.index(a,c)
	return -1


static func _cost(g,label:String,text:String,gold:=0,food:=0,morale:=0) -> Dictionary:
	var reason := ""
	if g.gold<gold: reason = "Need %d gold"%gold
	elif g.food<food: reason = "Need %d rations"%food
	elif g.morale<=morale and morale>0: reason = "Need %d morale"%(morale+1)
	return {"label":label,"effect":text,"blocked":reason,"gold":gold,"food":food,"morale":morale}


static func _parts(g,j:Dictionary) -> Dictionary:
	var i:int = j.pair
	var x:String = War.FACTIONS[j.lead].trim_prefix("The ")
	var y:String = War.FACTIONS[i+1-j.lead].trim_prefix("The ")
	var brief:String = OPENINGS[j.state][i]
	var outcome := ""
	var start := []
	var end := []
	match j.state:
		"war":
			brief += " Bring the %s captives home and secure a truce."%y
			start = [_cost(g,"Feed the prisoners","6 rations for the march. The guards will let them walk.",0,6),
				_cost(g,"Buy safe conduct","30 gold for a sealed pass. The prisoners travel by cart.",30)]
			if j.step:
				brief = ("The prisoners break bread at the gates." if j.method==0 else "The cart rolls in under a white flag.")
				brief += " The %s council will sign if you guarantee the return of the %s prisoners."%[y,x]
			end = [_cost(g,"Post a bond","35 gold to cover the return journey.",35),
				_cost(g,"Stand as hostages","Your officers stay until the exchange. Lose 8 morale.",0,0,8)]
			outcome = "Peace. +8 renown and +1 standing with both sides."
		"alliance":
			brief += " Get the %s copy to the %s council."%[x,y]
			start = [_cost(g,"Bribe the clerk","30 gold for a copy bearing the clerk’s seal.",30),
				_cost(g,"Steal the original","A night in the archives costs 5 morale.",0,0,5)]
			if j.step:
				brief = ("The clerk’s seal checks out." if j.method==0 else "A torn binding betrays the theft.")
				brief += " The %s delegation wants out of the pact. Whose name goes on the accusation?"%y
			end = [_cost(g,"Testify in open court","+1 %s standing and −1 %s standing."%[y,x]),
				_cost(g,"Use a paid witness","40 gold to keep your name out of the record.",40)]
			outcome = "Alliance ends in peace. +65 gold from the opposition."
		"peace":
			brief += " Plant evidence and give one side a reason to strike."
			start = [_cost(g,"Buy a torn standard","30 gold buys the colours of both armies.",30),
				_cost(g,"Recruit false witnesses","Feed the deserters. Lose 5 rations and 4 morale.",0,5,4)]
			if j.step:
				brief = ("A strip of dyed cloth is all the proof the watch needs." if j.method==0 else "The deserters have rehearsed their lies.")
				brief += " Choose which council gets the report and declares war."
			end = [_cost(g,"Warn the "+y,"War order from the %s. +1 %s standing and −2 %s standing."%[y,y,x]),
				_cost(g,"Send word to the "+x,"War order from the %s. +1 %s standing and −2 %s standing."%[x,x,y])]
			outcome = "War. +50 gold from the war party."
	var front := _partner_front(g.war,i)
	if front>=0:
		outcome += " %s joins the %s."%[War.FACTIONS[2-i],"peace" if j.state=="war" else "war"]
	# Show changes to the company's orders before taking the final step.
	var patron:int = g.Service.employer(g)
	if patron>=0 and (front>=0 or patron in Diplomacy.PAIRS[i]):
		if j.state=="alliance": outcome += " Your employer loses an ally."
		else:
			var rivals := []
			for side in 3:
				if side==patron: continue
				var side_pair := Diplomacy.index(side,patron)
				if side_pair==i or side_pair==front:
					rivals.append(War.FACTIONS[side].trim_prefix("The "))
			outcome += (" You stop fighting the " if j.state=="war" else " You now fight the ")+ " and the ".join(rivals)+"."
	return {"brief":brief,"effect":outcome,"choices":start if j.step==0 else end,"second_choices":end}


static func view(g,i:int) -> Dictionary:
	if i not in [0,1,2]: return {}
	var e:Dictionary = g.envoy
	var active:bool = e.active.get("pair",-1)==i
	var j:Dictionary = e.active.duplicate() if active else _offer(g,i)
	var finished:bool = e.locks[i]>g.war.hour
	var blocked:String = g._blocked()
	var front := _partner_front(g.war,i)
	if not blocked:
		if finished: blocked = "These councils will receive you again in %d h."%(e.locks[i]-g.war.hour)
		elif j.expires<=g.war.hour: blocked = "Move to a reachable road before accepting."
		elif e.active: blocked = "Finish or abandon your current mission first."
		elif front>=0 and e.locks[front]>g.war.hour: blocked = "The allied council is unavailable for %d h."%(e.locks[front]-g.war.hour)
	j.merge({"active":active,"finished":finished,"title":TITLES[j.state][i],"kind":KINDS[j.state],
		"here":g.march.site==j.site and not g.march.moving,"blocked":blocked})
	j.merge(_parts(g,j))
	return j


static func _note(g,s:String) -> String:
	g.envoy.news.push_front(s)
	if g.envoy.news.size()>6: g.envoy.news.pop_back()
	return g._note(s)


static func accept(g,i:int) -> String:
	var row := view(g,i)
	if not row: return "Unknown delegation."
	if row.blocked: return row.blocked
	g.envoy.active = _offer(g,i)
	return _note(g,"%s · Meet the %s delegation at %s, then travel to %s."%[
		row.title,War.FACTIONS[row.lead].trim_prefix("The "),War.NAMES[row.first],War.NAMES[row.second]])


static func _close(g,reason:String) -> String:
	var j:Dictionary = g.envoy.active
	g.envoy.locks[j.pair] = g.war.hour+LAPSED
	g.envoy.active = {}
	return _note(g,"%s · %s Costs are not refunded."%[TITLES[j.state][j.pair],reason])


static func abandon(g) -> String:
	if not g.envoy.active or g._blocked(): return "No mission can be abandoned now."
	return _close(g,"Mission abandoned.")


static func tick(g) -> String:
	var j:Dictionary = g.envoy.active
	if not j: return ""
	if g.war.hour>=j.expires: return _close(g,"The envoys have gone home.")
	var p:Dictionary = g.war.diplomacy.pairs[j.pair]
	if p.since!=j.since or p.state!=j.state: return _close(g,"A council vote overtook your mission.")
	var front := _partner_front(g.war,j.pair)
	if front>=0 and g.envoy.locks[front]>g.war.hour: return _close(g,"A new ally refuses talks.")
	return ""


static func _pay(g,c:Dictionary):
	g.gold -= c.gold
	g.food -= c.food
	if c.morale: g._spirits(-c.morale)


static func choose(g,which:int,receipt:Dictionary={}) -> String:
	if which not in [0,1] or not g.envoy.active or g._blocked(): return "No decision is available."
	var lapsed := tick(g)
	if lapsed: return lapsed
	var j:Dictionary = g.envoy.active
	var row := view(g,j.pair)
	if not row.here: return "Meet the delegation at %s."%War.NAMES[j.site]
	var c:Dictionary = row.choices[which]
	if c.blocked: return c.blocked
	if j.step==0:
		_pay(g,c)
		j.method = which
		j.step = 1
		j.site = j.second
		return _note(g,"%s · %s. Meet the second delegation at %s."%[row.title,c.label,War.NAMES[j.site]])
	var a:int = j.lead
	var b:int = j.pair+1-a
	var w:Dictionary = g.war
	var previous:int = w.diplomacy.changes
	var before:Array = g.Contracts.signed(g)
	var front := _partner_front(w,j.pair)
	var prior := {"standing":g.reputation.duplicate(),"sieges":w.sieges.duplicate(),
		"orders":before.size(),"enemies":g.Service.enemies(g),"support":g.contacts.support,
		"front":front,"gold":g.gold,"food":g.food,"morale":g.morale,"fame":g.fame}
	var reason := "The Grey Wolves guaranteed a prisoner exchange at %s."%War.NAMES[j.site]
	if j.state=="alliance": reason = "The Grey Wolves exposed secret terms at %s."%War.NAMES[j.site]
	if j.state=="peace":
		reason = "The Grey Wolves delivered a false report to %s."%War.NAMES[j.site if which==0 else j.first]
		if which==0:
			a = b
			b = j.lead
	var target := "war" if j.state=="peace" else "peace"
	if not Diplomacy.set_relation(w,a,b,target,reason): return "The councils refused."
	_pay(g,c)
	g.envoy.locks[j.pair] = w.hour+SETTLED
	if front>=0: g.envoy.locks[front] = w.hour+SETTLED
	g.envoy.active = {}
	War.realign(w)
	g._reconcile_front(before,previous)
	match j.state:
		"war":
			g.fame += 8
			g._repute(War.FACTIONS[a],1)
			g._repute(War.FACTIONS[b],1)
		"alliance":
			g.gold += 65
			if which==0:
				g._repute(War.FACTIONS[a],-1)
				g._repute(War.FACTIONS[b],1)
		"peace":
			g.gold += 50
			g._repute(War.FACTIONS[a],1)
			g._repute(War.FACTIONS[b],-2)
	return _report(g,receipt,row,which,a,b,prior)


static func _report(g,receipt:Dictionary,j:Dictionary,which:int,a:int,b:int,prior:Dictionary) -> String:
	# Combine both mission decisions, excluding wages, supplies and other
	# transactions made between them. Standing may already be at its cap.
	var start := j.duplicate()
	start.step = 0
	var costs:Dictionary = _parts(g,start).choices[j.method]
	var account := []
	for stat in ["gold","food","morale"]:
		var value:int = g.get(stat)-prior[stat]-costs[stat]
		if value: account.append("%+d %s"%[value,"rations" if stat=="food" else stat])
	if g.fame!=prior.fame: account.append("%+d renown"%(g.fame-prior.fame))
	var lifted := []
	for town in prior.sieges.size():
		if prior.sieges[town] and not g.war.sieges[town]: lifted.append(War.NAMES[town])
	var released:int = prior.orders-g.signed_writs.size()
	var impact := []
	for banner in [War.FACTIONS[a],War.FACTIONS[b]]:
		var delta:int = g.reputation[banner]-prior.standing[banner]
		if delta: account.append("%s %+d"%[banner.trim_prefix("The "),delta])
	if lifted.size()==1: impact.append("The siege of %s ends."%lifted[0])
	elif lifted: impact.append("%d sieges lifted"%lifted.size())
	if released: impact.append("1 order closed" if released==1 else "%d orders closed"%released)
	if prior.support and not g.contacts.support: impact.append("Support withdrawn")
	var enemies:Array = g.Service.enemies(g)
	for side in 3:
		if (side in enemies)!=(side in prior.enemies):
			impact.append(("New enemy · " if side in enemies else "Stood down · ")+War.FACTIONS[side].trim_prefix("The "))
	if prior.front>=0: impact.append(War.FACTIONS[2-j.pair]+" joins the "+("peace" if j.state=="war" else "war"))
	if not impact:
		impact.append({"war":"Both armies have orders to stand down.","peace":"Both armies may now attack each other.",
			"alliance":"Neither army will answer the other’s call to arms."}[j.state])
	var story:String
	var outcome:String
	var x:String = War.FACTIONS[a].replace("The ","the ")
	var y:String = War.FACTIONS[b].replace("The ","the ")
	if j.state=="war":
		outcome = "Peace signed"
		story = "The last prisoners cross under a white flag. Delegates from %s and %s seal the peace at %s."%[x,y,War.NAMES[j.site]]
	elif j.state=="alliance":
		outcome = "Alliance broken"
		story = ("Your testimony" if which==0 else "The paid witness") + " breaks the pact between %s and %s. The banners part without a fight."%[x,y]
	else:
		outcome = "War declared"
		story = ("The torn colours" if j.method==0 else "The deserters’ lies") + " convince the council at %s. The heralds of %s declare war on %s."%[War.NAMES[j.site if which==0 else j.first],x,y]
	receipt.clear()
	receipt.merge({"pair":j.pair,"title":j.title,"outcome":outcome,"story":story,
		"reward":"   ·   ".join(account),"impact":"   ·   ".join(impact)})
	return _note(g,"%s · %s. %s"%[j.title,outcome," · ".join(account)])


static func valid(data:Dictionary) -> bool:
	var e = data.get("envoy")
	if not e is Dictionary or not e.get("active") is Dictionary: return false
	if not e.get("locks") is Array or e.locks.size()!=3: return false
	var now:int = data.war.hour
	for lock in e.locks:
		if not lock is int or lock<0 or lock>now+SETTLED: return false
	if not e.get("news") is Array or e.news.size()>6: return false
	for line in e.news:
		if not line is String or not line or line.length()>136: return false
	var j:Dictionary = e.active
	if not j: return true
	if j.size()!=12: return false
	for k in ["pair","lead","first","second","site","step","method","since","started","expires"]:
		if not j.get(k) is int: return false
	if j.pair not in [0,1,2] or j.lead not in Diplomacy.PAIRS[j.pair] or e.locks[j.pair]>j.started: return false
	if j.step not in [0,1] or (j.method not in [0,1] if j.step else j.method!=-1): return false
	if j.first<0 or j.first>=Geo.PLACES.size() or j.second<0 or j.second>=Geo.PLACES.size(): return false
	if j.first==j.second or j.site!=(j.second if j.step else j.first): return false
	if not j.get("origin") is Vector2 or Geo.speed(j.origin)<=0: return false
	if j.started>now or j.started<j.since or j.expires<=now: return false
	if j.expires!=j.started+_duration(j.origin,j.first,j.second): return false
	var p:Dictionary = data.war.diplomacy.pairs[j.pair]
	if j.get("state")!=p.state or j.since!=p.since: return false
	var front := _partner_front(data.war,j.pair)
	return front<0 or e.locks[front]<=now
