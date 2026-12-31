extends RefCounted
## A single public board. Incident records outlive a closed writ while the
## underlying siege, raid or military collapse is still in progress.
const Geo = preload("res://geography.gd")
const NAMES := ["Stoneford","Iron Crag","Brookstead","Grey Abbey","Brinehaven","Wolfscar",
	"Crow Tower","Pinefall","Ember Vein","Shield Hill","The Narrows",
	"Lantern Rock","White Pools","Kestrel Quay","Reedwick","Saint’s Rest",
	"Dunmere","Cinder Hall","Barrow Cross","Oakfast","The Weighhouse","Stag Hollow","Harvest End","Ashfield",
	"Black Cairn","Rimebeck","High Tarn","Pitch Fen","Hollow Oak","Rookery","Mossgate","Farrier’s Ford",
	"Wintermarket","Icewatch","Pale Hold","The Refuge","Split Pine","Snowmill","Bellfound","The Sluice"]
const HUNT_HOURS := 72
const SUPPLY_HOURS := 120

# Older saves have no board. Inspect only fields needed for observation here.
# War.valid checks the entire world, including the newly created board.
static func _readable(w:Dictionary) -> bool:
	if not _number(w,"hour",0,2147483647): return false
	if not _array(w.get("owners"),NAMES.size(),0,2): return false
	if not _array(w.get("stock"),6,0,60) or not _array(w.get("garrison"),6,0,120): return false
	if not w.get("parties") is Array or not w.parties or w.parties.size()>512: return false
	var count:int = w.parties.size()
	for i in count:
		var p = w.parties[i]
		if not p is Dictionary or not _number(p,"id",i+1,i+1): return false
		if p.get("kind") not in ["army","mercenary","bandit","caravan"] or not p.get("name") is String: return false
		if not _number(p,"faction",-1,2) or (p.faction==-1)!=(p.kind=="bandit"): return false
		if not _number(p,"strength",0,120) or not _number(p,"target",0,NAMES.size()-1): return false
		if not _number(p,"hunt",-1,count) or not _number(p,"enemy",-1,count): return false
	if not w.get("sieges") is Array or w.sieges.size()!=6: return false
	for siege in w.sieges:
		if not siege is Dictionary or (siege and not _number(siege,"leader",1,count)): return false
	return true

static func ensure(w:Dictionary) -> bool:
	if not w.has("writs"):
		if not _readable(w): return false
		refresh(w)
	return valid(w)

static func find(w:Dictionary,id:int) -> Dictionary:
	for row in w.writs.open:
		if row.id==id: return row
	return {}

static func close(w:Dictionary,id:int) -> bool:
	var row := find(w,id)
	if not row: return false
	w.writs.open.erase(row)
	return true

static func _post(w:Dictionary,kind:String,site:int,faction:int,target:int,source:int,reason:String):
	var board:Dictionary = w.writs
	var end:int = 0 if kind=="siege" else w.hour+(HUNT_HOURS if kind=="hunt" else SUPPLY_HOURS)
	board.open.append({"id":board.next,"kind":kind,"site":site,"faction":faction,
		"target":target,"source":source,"created":w.hour,"expires":end,"reason":reason})
	board.next += 1

static func _quarry(w:Dictionary,p:Dictionary) -> Dictionary:
	if not p.strength: return {}
	for id in [p.enemy,p.hunt]:
		if id<=0: continue
		var q:Dictionary = w.parties[id-1]
		if q.kind=="caravan" and q.strength: return q
	return {}

# A caravan may be destroyed before the next hour. Preserve its actual road
# and patron, even after its wagons reform and leave on a different journey.
static func plunder(w:Dictionary,bandit:Dictionary,caravan:Dictionary):
	if bandit.kind=="bandit": _raid(w,bandit,caravan,2)

static func _raid_reason(p:Dictionary,q:Dictionary,site:int,stage:int) -> String:
	var verb:String = ["stalked","attacked","plundered"][stage]
	return "%s %s %s bound for %s."%[p.name,verb,q.name,NAMES[site]]

static func _raid(w:Dictionary,p:Dictionary,q:Dictionary,stage:int):
	var raids:Dictionary = w.writs.raids
	if raids.has(p.id):
		var old:Dictionary = raids[p.id]
		if old.source==q.id and old.site==q.target and stage>old.stage:
			# Escalation is news about this same incident, never another bounty.
			old.stage = stage
			for row in w.writs.open:
				if row.kind=="hunt" and row.target==p.id:
					row.reason = _raid_reason(p,q,q.target,stage)
					break
		return
	raids[p.id] = {"source":q.id,"site":q.target,"owner":w.owners[q.target],
		"stage":stage,"until":w.hour+HUNT_HOURS}
	_post(w,"hunt",q.target,q.faction,p.id,q.id,_raid_reason(p,q,q.target,stage))

static func _roads(w:Dictionary):
	var raids:Dictionary = w.writs.raids
	for p in w.parties:
		if p.kind!="bandit": continue
		var q := _quarry(w,p)
		if raids.has(p.id):
			var last:Dictionary = raids[p.id]
			var same:bool = q and last.source==q.id and last.site==q.target
			# Keep the incident locked past its deadline if pursuit continues.
			if w.hour>=last.until and not same: raids.erase(p.id)
		if q: _raid(w,p,q,1 if p.enemy==q.id else 0)

# Only a real military defeat can start a shortage based on relative strength.
# State 1 is pending assessment after the loser scatters. State 2 latches
# when strength falls below 60% of the largest army and clears at 75%.
static func routed(w:Dictionary,loser:Dictionary):
	if loser.kind in ["army","mercenary"] and not w.writs.weak[loser.faction]:
		w.writs.weak[loser.faction] = 1

static func _strength(w:Dictionary) -> Array:
	var armies := [0,0,0]
	for p in w.parties:
		if p.kind in ["army","mercenary"]: armies[p.faction] += p.strength
	for i in 6: armies[w.owners[i]] += w.garrison[i]
	return armies

static func _depot(w:Dictionary,faction:int,lost:int) -> int:
	var best := INF
	var site := -1
	for i in 6:
		if w.owners[i]!=faction: continue
		var score:float = w.stock[i]+w.garrison[i]*0.4
		if score<best:
			best = score
			site = i
	if site!=-1: return site
	# An exiled house routes supplies to a loyal outpost near the lost gate.
	for i in range(6,NAMES.size()):
		if w.owners[i]!=faction: continue
		var score:float = Geo.PLACES[i].distance_squared_to(Geo.PLACES[maxi(lost,0)])
		if score<best:
			best = score
			site = i
	return site

static func _relief(w:Dictionary):
	var b:Dictionary = w.writs
	var losses := [-1,-1,-1]
	for i in 6:
		var owner:int = w.owners[i]
		if owner!=b.owners[i]:
			losses[b.owners[i]] = i
			b.owners[i] = owner
		var id:int = w.sieges[i].get("leader",0)
		if id and b.sieges[i]!=id:
			_post(w,"siege",i,owner,id,-1,"%s is under siege by %s."%[NAMES[i],w.parties[id-1].name])
		b.sieges[i] = id
	var total := _strength(w)
	var strongest:int = total.max()
	for faction in 3:
		var force:int = total[faction]
		if force*4>=strongest*3: b.weak[faction]=0
		var lost:int = losses[faction]
		var collapse:bool = b.weak[faction]==1 and force*5<strongest*3
		if b.weak[faction]==1: b.weak[faction] = 2 if collapse else 0
		if lost<0 and not collapse: continue
		if lost<0 and b.cool[faction]>w.hour: continue
		var site := _depot(w,faction,lost)
		if site<0: continue
		var pending := false
		for row in b.open:
			if row.kind=="supply" and row.faction==faction and _live(w,row): pending=true
		if pending: continue
		var cause:String = "A rout left the army outnumbered" if lost<0 else NAMES[lost]+" has fallen"
		_post(w,"supply",site,faction,0,lost,"%s. Bring provisions to %s."%[cause,NAMES[site]])
		b.cool[faction]=w.hour+SUPPLY_HOURS

static func _live(w:Dictionary,r:Dictionary) -> bool:
	if r.expires and w.hour>=r.expires: return false
	match r.kind:
		"siege":
			return w.owners[r.site]==r.faction and w.sieges[r.site].get("leader",0)==r.target
		"hunt":
			var mark:Dictionary = w.writs.raids.get(r.target,{})
			var p:Dictionary = w.parties[r.target-1]
			if not mark or not p.strength or mark.owner!=w.owners[r.site]: return false
			if mark.source!=r.source or mark.site!=r.site or mark.until!=r.expires: return false
			if mark.stage>0: return true
			return _quarry(w,p).get("id",0)==r.source and w.parties[r.source-1].target==r.site
		"supply":
			if w.owners[r.site]!=r.faction: return false
			if r.site>=6 and r.faction in w.owners.slice(0,6): return false
			return w.writs.weak[r.faction]==2 if r.source<0 else w.owners[r.source]!=r.faction
	return false

static func refresh(w:Dictionary) -> void:
	if not w.has("writs"):
		w.writs = {"next":1,"open":[],"owners":w.owners.slice(0,6),"sieges":[0,0,0,0,0,0],
			"raids":{},"weak":[0,0,0],"cool":[0,0,0]}
	_relief(w)
	_roads(w)
	var rows:Array = w.writs.open
	for i in range(rows.size()-1,-1,-1):
		if not _live(w,rows[i]): rows.remove_at(i)

static func _number(d:Dictionary,key:String,low:int,high:int) -> bool:
	var n=d.get(key)
	return n is int and n>=low and n<=high

static func _array(a,size:int,low:int,high:int) -> bool:
	if not a is Array or a.size()!=size: return false
	for n in a:
		if not n is int or n<low or n>high: return false
	return true

static func valid(w:Dictionary) -> bool:
	if not _readable(w): return false
	var b=w.get("writs")
	if not b is Dictionary or not _number(b,"next",1,2147483647): return false
	var count:int = w.parties.size()
	if not _array(b.get("owners"),6,0,2) or b.owners!=w.owners.slice(0,6): return false
	if not _array(b.get("sieges"),6,0,count) or not _array(b.get("weak"),3,0,2): return false
	if not _array(b.get("cool"),3,0,w.hour+SUPPLY_HOURS): return false
	if not b.get("raids") is Dictionary or b.raids.size()>count: return false
	if not b.get("open") is Array or b.open.size()>9+count: return false
	for i in 6:
		if b.sieges[i]!=w.sieges[i].get("leader",0): return false
	for id in b.raids:
		var m=b.raids[id]
		if not id is int or id<1 or id>count or w.parties[id-1].kind!="bandit": return false
		if not m is Dictionary or not _number(m,"source",1,count) or w.parties[m.source-1].kind!="caravan": return false
		if not _number(m,"site",0,NAMES.size()-1) or not _number(m,"owner",0,2): return false
		if not _number(m,"stage",0,2) or not _number(m,"until",HUNT_HOURS,w.hour+HUNT_HOURS): return false
	var last := 0
	var keys := {}
	for r in b.open:
		if not r is Dictionary or not _number(r,"id",last+1,b.next-1): return false
		if not _number(r,"site",0,NAMES.size()-1) or not _number(r,"faction",0,2): return false
		if not _number(r,"created",0,w.hour) or not _number(r,"expires",0,w.hour+SUPPLY_HOURS): return false
		if not r.get("reason") is String or r.reason.is_empty() or r.reason.length()>180: return false
		var key:String
		match r.get("kind"):
			"siege":
				if r.site>=6 or not _number(r,"target",1,count) or not _number(r,"source",-1,-1) or r.expires: return false
				key="s%d"%r.site
			"hunt":
				if not _number(r,"target",1,count) or not _number(r,"source",1,count): return false
				if r.expires!=r.created+HUNT_HOURS or w.parties[r.source-1].faction!=r.faction: return false
				if not b.raids.has(r.target): return false
				if r.reason!=_raid_reason(w.parties[r.target-1],w.parties[r.source-1],r.site,b.raids[r.target].stage): return false
				key="h%d"%r.target
			"supply":
				if not _number(r,"target",0,0) or not _number(r,"source",-1,5): return false
				if r.expires!=r.created+SUPPLY_HOURS or b.cool[r.faction]!=r.expires: return false
				key="a%d"%r.faction
			_: return false
		if keys.has(key) or not _live(w,r): return false
		keys[key]=true
		last=r.id
	return true
