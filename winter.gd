extends RefCounted
## The Winter Tithe. The road is free. Only evidence, not elapsed time or
## the number of skirmishes, opens the inner gate at Wolfscar.
const War = preload("res://war.gd")
const FINAL := 8
const DONE := 9
const ACTS := ["The names","The empty wagons","The witness","The last bell"]
const STEPS := [
	{"site":0,"act":0,"name":"Bridge Watch","task":"Break the toll at Stoneford",
	"text":"A cart came back from the Jarl’s granary with a child’s mitten nailed to its bed. The driver says he hauled only rye. A band at Stoneford bridge is stripping every wagon that tries to cross. Take the bridge and find out what they are looking for."},
	{"site":23,"act":1,"name":"A cart without grain","task":"Question the carter at Ashfield",
	"text":"Inside the toll keeper’s purse, twenty-seven names are stitched in red. One is Egil, Runa’s brother. Beside it is the brand of an Ashfield grain cart. Go west. The last driver to make that run lives by the burnt barn.",
	"scene":"Mara lifts the false floor. Tiny scratches score the wood. “I nailed her mitten to the cart so someone would ask. I heard her cough all the way to the scales.” She will show you the scales if you can get her children out tonight.",
	"options":["Hide them with the farmers  ·  +18 rations, Commons +1","Buy them a place in the convoy  ·  Take 85 gold from the toll box"],
	"after":["Mara’s children found shelter. Her neighbours packed bread for the road.","The family left with the convoy. The toll box paid for our escort."]},
	{"site":20,"act":1,"name":"The false measure","task":"Hold the scales at The Weighhouse",
	"text":"Every cart was weighed twice. The grain went east to feed the armies. The difference in weight was entered as spoilage. Give Mara five rounds to copy the second book before the Jarl’s collectors feed it to the stove.",
	"kind":"hold","tier":2,"pay":195,"region":2,"order":"Hold for 5 rounds while Mara copies the ledger"},
	{"site":30,"act":2,"name":"The clerk’s bargain","task":"Find the missing clerk at Mossgate",
	"text":"Mara has a page of weights, and every entry bears the same mark. A clerk named Oren signed for the missing cargo. Now he sleeps among the gate guards in Pine Moor. Follow his trail north.",
	"scene":"Oren unrolls a map. “We sold prisoners to the Jarl as dead weight. They dig the channel under Wolfscar. A rider carries orders to drown them when the thaw comes.” You can intercept the order or bring out the guides who know the channel.",
	"options":["Take the seal at Rookery  ·  Kill the courier captain","Save the guides at Hollow Oak  ·  Hold the forest path"],
	"after":["We took the long road to intercept the execution order.","We left the rider to the storm and went to fetch the guides."]},
	{"site":29,"act":2,"name":"The rider’s seal","task":"Intercept the captain at Rookery",
	"text":"A black mare waits under the tower. The rider has the Jarl’s seal on a thong round his neck. Kill the captain before his men can saddle up. A forged order will strip armor from the Jarl’s guard.",
	"kind":"raid","tier":3,"pay":320,"region":3,"order":"Slay the courier captain","leader":"Courier captain"},
	{"site":35,"act":3,"name":"A voice in the snow","task":"Meet the fugitive at The Refuge",
	"text":"A letter came down from a hospice in the Frostmarch. The writer knows the twenty-seven names and the tune Runa used to whistle to her brother. Take food for the crossing. A shipment north can pay the company’s wages.",
	"scene":"Egil escaped through an overflow grate. His palms are raw. “The prisoners can get out when the water stops. The tax rolls prove who sold us. If you print the names, the families will know. So will every man who bought us.”",
	"options":["Send copies to every parish  ·  Church +1, +10 morale","Burn the names and shelter Egil  ·  +28 rations, heal 18 HP"],
	"after":["The parishes have the names. Their bells will summon witnesses.","The informers saw only ash. Egil can take the survivors into hiding."]},
	{"site":38,"act":3,"name":"The bronze tongue","task":"Plan the signal at Bellfound",
	"text":"Three bells tell the prison crews when to open the sluices. Egil has scratched their pitches into the ledger’s wooden cover. The woman who cast them lives at Bellfound. Ask her how to keep the channel dry.",
	"scene":"“Two strokes call the guards down to the wheel. Three tell the diggers to run.” The caster hands you a bronze clapper. There is time to send one signal before the alarm.",
	"options":["Ring twice  ·  Draw one guard from Wolfscar to The Sluice","Ring three times  ·  Let the prisoners open a path at The Sluice"],
	"after":["Two strokes drew a guard away from the inner tower.","Three strokes sent the prisoners running. They left the grating unbarred."]},
	{"site":39,"act":3,"name":"Turn the wheel","task":"Seize the works at The Sluice",
	"text":"A team of oxen turns the iron wheel. Once the counterweight drops, the channel will fill in minutes. Kill the keeper and cut the harness. The prisoners will climb the dry culvert into the keep.",
	"kind":"raid","tier":4,"pay":335,"region":1,"order":"Kill the keeper to stop the flood","leader":"Sluice keeper"},
	{"site":5,"act":3,"name":"Siege of Wolfscar","task":"Free the prisoners at Wolfscar",
	"text":"For a moment the millrace is silent. From beneath the wall comes a tapping, three knocks at a time. The prisoners are under the courtyard. The Jarl has brought his household guard to seal the hatch. Break his guard and clear the yard. A child’s voice calls through the boards."},
	{"site":-1,"act":3,"name":"The morning after","task":"The prisoners are free","text":""}
]
const GUIDES := {"site":28,"act":2,"name":"Under the oak","task":"Cover the guides at Hollow Oak",
	"text":"The last guides out of the prison cut a path through the pines. Keep the Jarl’s men busy for five rounds while they get their wounded across the ford. They can show you high ground above Wolfscar.",
	"kind":"hold","tier":3,"pay":255,"region":0,"order":"Hold for 5 rounds while the guides escape"}
# Each lead exists in one place, once. Rewards are also applied at Wolfscar.
const LEADS := [
	{"site":22,"act":1,"from":1,"name":"The hidden rye","kind":"hold","tier":1,"pay":150,"region":2,
	"text":"Mara’s neighbours hid seed grain beneath the threshing floor. Keep the collectors away until the sacks have been carried out.","order":"Hold the barn for 5 rounds","perk":"The millers send 30 rations."},
	{"site":16,"act":1,"from":2,"name":"A measure of iron","kind":"raid","tier":2,"pay":225,"region":1,
	"text":"The bailiff of Dunmere uses a hollow weight to condemn families for short measure. His guards will scatter if the bailiff falls.","order":"Kill the bailiff","leader":"Bailiff","perk":"His forged weights buy a further 80 gold."},
	{"site":24,"act":2,"from":3,"name":"The unburied","kind":"hunt","tier":3,"pay":255,"region":3,
	"text":"The names at Black Cairn were cut into stone while their owners still lived. Destroy the paid mourners who guard the graves and take a rubbing to the abbey.","order":"Defeat the false mourners","perk":"Church +1 and 12 morale."},
	{"site":27,"act":2,"from":3,"name":"Slow fire","kind":"raid","tier":3,"pay":230,"region":4,
	"text":"The Jarl pays the tar burners to pitch the prison hatch shut. Their overseer stands by the kilns. Bring him down before his barrels leave the fen.","order":"Kill the overseer","leader":"Overseer","perk":"Gain +2 damage at Wolfscar."},
	{"site":33,"act":3,"from":5,"name":"A dark beacon","kind":"hold","tier":4,"pay":310,"region":0,
	"text":"A beacon at Icewatch can call the archers to the prison yard. Keep the fire out until the snow soaks the last of their tinder.","order":"Hold Icewatch for 5 rounds","perk":"The Jarl’s archers lose 12 accuracy."},
	{"site":34,"act":3,"from":5,"name":"The spare keys","kind":"hunt","tier":4,"pay":355,"region":5,
	"text":"A locksmith at Pale Hold forged a second set of cell keys. Clear the guardroom so he can lead the youngest captives straight out of the keep.","order":"Clear the guardroom","perk":"Gain +8 starting armor at Wolfscar."}
]

static func fresh() -> Dictionary:
	return {"step":0,"ash":-1,"road":-1,"truth":-1,"bell":-1,"deeds":[],"legacy_job":-1}

static func stage(p:Dictionary,n:int) -> Dictionary:
	return GUIDES if n==4 and p.road==1 else STEPS[n]

static func current(g) -> Dictionary:
	return stage(g.plot,g.plot.step)

static func goal(g) -> String:
	return current(g).task

static func lead(p:Dictionary,site:int) -> Dictionary:
	var stage_now := stage(p,p.step)
	if stage_now.site==site and p.step<DONE: return stage_now
	for job in LEADS:
		if job.site==site and p.step>=job.from and p.step<DONE and site not in p.deeds:
			return job
	return {}

static func valid(p:Dictionary) -> bool:
	if not p.get("step") is int or p.step<0 or p.step>DONE or not p.get("deeds") is Array: return false
	if not p.get("legacy_job") is int or p.legacy_job < -1 or p.legacy_job>5: return false
	for key in ["ash","road","truth","bell"]:
		if not p.get(key) is int or p[key] not in [-1,0,1]: return false
	for i in p.deeds:
		if not i is int or i not in [16,22,24,27,33,34] or p.deeds.count(i)!=1: return false
	return true

static func migrate(data:Dictionary) -> Dictionary:
	var p := fresh()
	if data.get("wins") is Array and data.wins.size()==6 and data.wins[0] is int and data.wins[5] is int:
		if data.wins[0]>0: p.step=1
		if data.wins[5]>0: p.step=DONE
		if data.get("battle") is Dictionary and data.battle and data.battle.get("kind")!="field":
			p.legacy_job = data.get("location",-1)
			if data.battle.get("kind")=="final": p.step=FINAL
	return p

static func choice(g,index:int) -> String:
	var q := current(g)
	if g._blocked() or g.march.site!=q.site or not q.has("options") or index not in [0,1]: return ""
	var p:Dictionary = g.plot
	match p.step:
		1:
			p.ash=index
			if index==0:
				g.food+=18
				g._repute(g.COMMONS,1)
			else: g.gold+=85
		3:
			p.road=index
			g.gold+=95
			g.food+=12
		5:
			p.truth=index
			if index==0:
				g._repute(g.CHURCH,1)
				g._spirits(10)
			else:
				g.food+=28
				for s in g.roster: s.hp=mini(s.max_hp,s.hp+18)
		6:
			p.bell=index
			g.gold+=110
		_: return ""
	p.step+=1
	g._note(q.after[index])
	return g._note("Next · "+goal(g)+".")

static func mission(g,site:int) -> Dictionary:
	var q := lead(g.plot,site)
	if not q.has("kind"): return {}
	var task := q.duplicate()
	task.reward=q.pay
	task.fame = 5+q.tier*2
	task.difficulty=q.tier
	task.seed=g._seed+7169*site
	task.faction=War.FACTIONS[g.war.owners[site]]
	task.available=site==g.march.site and not g._blocked()
	task.reason="Reach "+War.NAMES[site]
	task.desc=q.text
	if site==39: task.guards=1 if g.plot.bell==0 else -1
	return task

static func complete(g,site:int) -> String:
	var p:Dictionary = g.plot
	var q := lead(p,site)
	if not q: return ""
	if site==current(g).site:
		if site not in [0,5] and not q.has("kind"): return ""
		p.step+=1
		return " Next · "+goal(g)+"."
	p.deeds.append(site)
	match site:
		22: g.food+=30
		16: g.gold+=80
		24:
			g._repute(g.CHURCH,1)
			g._spirits(12)
	return " "+q.perk

static func ending(g) -> String:
	var p:Dictionary = g.plot
	if p.truth==-1: return "The prison tower stands empty. The Wolves ride on under a free sky."
	var words := "Egil reads out the names in the market square. The families demand a trial." if p.truth==0 else "Egil leads the survivors over the winter pass. The Jarl’s buyers never learn who escaped."
	if 34 in p.deeds: words += " The locksmith brought the little girl home before dawn."
	else: words += " At the gate a girl holds out her bare hand. The mitten fits."
	if p.ash==0: words += " Mara’s children make room at the farm."
	elif p.ash==1: words += " Mara waits in the convoy with a blanket."
	return words
