extends RefCounted
## One symmetric record for each pair. Councils use the same army strengths
## and estates as the map and never advance either of the world's dice.
const PAIRS := [[0,1],[0,2],[1,2]]
const NAMES := ["The Crown","The Commons","The Church"]
const HOMES := [0,0,1,2,1,0]
const CITIES := ["Stoneford","Iron Crag","Brookstead","Grey Abbey","Brinehaven","Wolfscar"]
const MIN_HOURS := {"war":72,"peace":48,"alliance":120}
const OPENING := [
	"The Commons refuse the Crown’s grain levy. Both sides have raised their banners.",
	"The Church claims the mines of Iron Crag. The Crown refuses to surrender them.",
	"The Commons have seized the abbey’s grain barges. The Church has sent troops to the coast."
]


static func fresh(w:Dictionary) -> Dictionary:
	var d := {"pairs":[],"next_review":w.hour+72,"news":[],"changes":0}
	for i in 3:
		d.pairs.append({"state":"war","since":w.hour,"until":w.hour+72,
			"reason":OPENING[i],"losses":[0,0]})
	return d


static func ensure(w:Dictionary) -> bool:
	if not w.get("hour") is int or w.hour<0 or w.hour>2147483647: return false
	if not w.has("diplomacy"): w.diplomacy = fresh(w)
	return valid(w)


static func index(a:int,b:int) -> int:
	return a+b-1 if a!=b and a>=0 and b>=0 and a<3 and b<3 else -1


static func relation(w:Dictionary,a:int,b:int) -> String:
	if a==b: return "alliance"
	if a<0 or b<0: return "war"
	return w.diplomacy.pairs[index(a,b)].state


static func at_war(w:Dictionary,a:int,b:int) -> bool:
	return a!=b and (a<0 or b<0 or w.diplomacy.pairs[a+b-1].state=="war")


static func allied(w:Dictionary,a:int,b:int) -> bool:
	return a==b or (a>=0 and b>=0 and w.diplomacy.pairs[a+b-1].state=="alliance")


static func loss(w:Dictionary,loser:int,winner:int,weight:int) -> void:
	var i := index(loser,winner)
	if i<0 or not at_war(w,loser,winner): return
	var losses:Array = w.diplomacy.pairs[i].losses
	var side := 0 if loser<winner else 1
	losses[side] = clampi(losses[side]+weight,0,30)


static func _announce(w:Dictionary,a:int,b:int,state:String,reason:String):
	var d:Dictionary = w.diplomacy
	var dissolution := state=="peace" and allied(w,a,b)
	d.pairs[index(a,b)] = {"state":state,"since":w.hour,"until":w.hour+MIN_HOURS[state],
		"reason":reason,"losses":[0,0]}
	d.changes += 1
	var verb:String = {"war":"declared war on","alliance":"formed an alliance with","peace":"made peace with"}[state]
	var line := "Day %d · %02d:00   %s %s %s."%[1+w.hour/24,w.hour%24,NAMES[a],verb,NAMES[b].replace("The ","the ")]
	if dissolution:
		line = "Day %d · %02d:00   %s and %s ended their alliance."%[1+w.hour/24,w.hour%24,NAMES[a],NAMES[b].replace("The ","the ")]
	d.news.push_front(line)
	if d.news.size()>10: d.news.pop_back()
	w.news.push_front(line)
	if w.news.size()>30: w.news.pop_back()


# A call to arms or a joint peace moves both fronts in one transaction.
# No half-updated alliance can reach AI movement, combat or the save file.
static func set_relation(w:Dictionary,a:int,b:int,state:String,reason:String) -> bool:
	if index(a,b)<0 or not state in MIN_HOURS or reason.is_empty() or reason.length()>140: return false
	var old := relation(w,a,b)
	if old==state or old=="alliance" and state=="war": return false
	var c := 3-a-b
	if state=="alliance":
		if old!="peace" or allied(w,a,c) or allied(w,b,c) or at_war(w,a,c)!=at_war(w,b,c): return false
	if old=="alliance":
		# A dissolved alliance leaves a peace, not an immediate war.
		_announce(w,a,b,state,reason)
		return true
	var partner := -1
	if allied(w,a,c): partner = a
	elif allied(w,b,c): partner = b
	if partner>=0:
		var other := b if partner==a else a
		var why := "Honouring the defensive pact with %s."%NAMES[partner]
		if state=="peace": why = "The peace signed by %s covers both allied armies."%NAMES[partner]
		_announce(w,c,other,state,why)
	_announce(w,a,b,state,reason)
	return true


static func valid(w:Dictionary) -> bool:
	var d = w.get("diplomacy")
	if not d is Dictionary or not d.get("pairs") is Array or d.pairs.size()!=3: return false
	if not d.get("next_review") is int or d.next_review<0 or d.next_review>w.hour+72: return false
	if not d.get("changes") is int or d.changes<0 or d.changes>2147483647: return false
	if not d.get("news") is Array or d.news.size()!=mini(10,d.changes): return false
	for message in d.news:
		if not message is String or message.is_empty() or message.length()>125: return false
	for p in d.pairs:
		if not p is Dictionary or not p.get("state") is String or not p.state in MIN_HOURS: return false
		if not p.get("since") is int or p.since<0 or p.since>w.hour: return false
		if not p.get("until") is int or p.until!=p.since+MIN_HOURS[p.state]: return false
		if not p.get("reason") is String or p.reason.is_empty() or p.reason.length()>140: return false
		if not p.get("losses") is Array or p.losses.size()!=2: return false
		for n in p.losses:
			if not n is int or n<0 or n>30 or (p.state!="war" and n): return false
	for pair in PAIRS:
		var a:int = pair[0]
		var b:int = pair[1]
		var c := 3-a-b
		if allied(w,a,b) and (allied(w,a,c) or allied(w,b,c) or at_war(w,a,c)!=at_war(w,b,c)): return false
	return true


static func _claim(w:Dictionary,a:int,b:int) -> String:
	for i in 6:
		if HOMES[i]==a and w.owners[i]==b: return CITIES[i]
	return ""


static func _power(w:Dictionary) -> Array:
	var power := [0,0,0]
	for p in w.parties:
		if p.kind in ["army","mercenary"]: power[p.faction] += p.strength
	for i in w.owners.size():
		power[w.owners[i]] += w.garrison[i]+20 if i<6 else 2
	return power


# Evaluate the strongest petition first. War losses accumulate at the
# front, while chances to reclaim land depend on who actually holds it.
static func _petition(w:Dictionary,i:int,power:Array) -> Dictionary:
	var pair:Dictionary = w.diplomacy.pairs[i]
	if pair.until>w.hour: return {}
	var a:int = PAIRS[i][0]
	var b:int = PAIRS[i][1]
	var c := 3-a-b
	var days:int = (w.hour-pair.since)/24
	var gap := absi(power[a]-power[b])
	var common := at_war(w,a,c) and at_war(w,b,c)
	var third:String = NAMES[c].replace("The ","the ")
	var joint := allied(w,a,c) or allied(w,b,c)
	var claim := _claim(w,a,b)
	var other := _claim(w,b,a)
	if joint:
		var partner:int = a if allied(w,b,c) else b
		if w.diplomacy.pairs[index(partner,c)].until>w.hour: return {}
	var state := ""
	var score := 0
	var reason := ""
	match pair.state:
		"war":
			var losses:int = pair.losses[0]+pair.losses[1]
			var weary:int = a if pair.losses[0]>pair.losses[1] else b
			if pair.losses[0]==pair.losses[1]: weary = a if power[a]<power[b] else b
			var pressure := 0
			for i_city in 6:
				if w.owners[i_city]==weary and w.sieges[i_city]: pressure += 1
			# A strained second front makes a settlement urgent. A coalition
			# can still fight on for longer while both armies are supplied.
			score = mini(losses,14) + days*3 + pressure*3 + (14 if common else 0) - (6 if joint else 0)
			if w.treasury[weary]<25: score+=6
			if score<26: return {}
			state = "peace"
			if common and (claim or other):
				reason = "%s remains in enemy hands, but both councils need their troops to face %s."%[claim if claim else other,third]
			elif common: reason = "Both armies need their troops to face %s on the other front."%third
			elif w.treasury[weary]<25: reason = "%s has less than 25 gold left to sustain the war."%NAMES[weary]
			elif pressure: reason = "%s seeks terms to protect its besieged towns."%NAMES[weary]
			elif losses: reason = "%s has asked for time to replace its losses after %d days of fighting."%[NAMES[weary],days]
			else: reason = "After %d days at war both councils have agreed to stand down."%days
		"peace":
			# An exposed weaker neighbour needs help, but a stronger rival
			# with two disputed homelands will rarely accept the bargain.
			var threat:int = power[c]-mini(power[a],power[b])
			var dispute := 90 if claim and other else (30 if claim or other else 0)
			if common and not joint and threat+mini(days*12,96)>=dispute:
				state = "alliance"
				score = 52 + days
				reason = "Facing %s on two fronts, the partners pledge troops to one another’s defence."%third
			else:
				if (other and (not claim or power[b]>power[a])) or (not claim and not other and power[b]>power[a]):
					var swap := a
					a = b
					b = swap
					claim = other
				if joint and allied(w,a,c):
					var swap := a
					a = b
					b = swap
					claim = _claim(w,a,b)
				var fronts := int(at_war(w,a,c))+int(at_war(w,b,c))
				score = days*3 + (5 if claim else 0) + clampi((power[a]-power[b])/40,-5,6) - fronts*5
				if power[a]<power[b] and not claim: score -= 4
				if w.treasury[a]>=90: score+=3
				if score<22 or days<4: return {}
				state = "war"
				if claim: reason = "%s demands the return of %s. Its current rulers refuse."%[NAMES[a],claim]
				else: reason = "%s has ordered its troops across the border to seize the toll roads."%NAMES[a]
		"alliance":
			if not common and (claim or other) and days>=6:
				score = 31 + days
				reason = "Neither partner will yield %s. The allies have recalled their troops and agreed to peace."%[claim if claim else other]
			elif not common and (days>=12 or power[c]+70<mini(power[a],power[b])):
				score = 27 + days
				reason = "The common war is over. The two councils have withdrawn their promise of mutual defence."
			elif days>=9 and gap>75:
				score = 23 + days
				reason = "The stronger partner demands command of both armies. Its ally refuses."
			else: return {}
			state = "peace"
	return {"score":score,"a":a,"b":b,"state":state,"reason":reason}


static func tick(w:Dictionary) -> bool:
	var d:Dictionary = w.diplomacy
	if w.hour<d.next_review: return false
	d.next_review = w.hour+24
	var power := _power(w)
	var best := {}
	for i in 3:
		var proposal := _petition(w,i,power)
		if proposal and (not best or proposal.score>best.score): best = proposal
	return not best.is_empty() and set_relation(w,best.a,best.b,best.state,best.reason)
