extends RefCounted
## The quest journal reads the same leads as the map and the battle launcher.
const Winter = preload("res://winter.gd")
const War = preload("res://war.gd")
const Strategy = preload("res://strategy.gd")
const BANNERS = preload("res://art/tithe.png")
const ACT := ["I","II","III","IV"]

static func render(h):
	var p:Dictionary = h.g.plot
	var main := Winter.current(h.g)
	var q := Winter.lead(p,h.ui.quest_site)
	if not q: q = main
	var side:bool = q.has("from")
	var banner := Rect2(200,60,1200,196)
	h._box(Rect2(193,53,1214,794),false)
	h.draw_texture_rect_region(BANNERS,banner,Rect2(0,q.act*256+2,1536,252))
	h.grad(banner,Color("060c0ff7"),Color("060c0f00"),true)
	h.grad(banner,Color.TRANSPARENT,Color("0c1215a0"))
	h.tx("QUESTS    /    ACT "+ACT[q.act]+"    ·    "+Winter.ACTS[q.act].to_upper(),237,125,16,h.GOLD,h.small,640,h.L,true)
	h.tx("The Winter Tithe",235,185,49,h.PALE,h.title,680,h.L,true)
	h.button(Rect2(1103,80,220,40),"writs","War contracts   %d"%h.g.war.writs.open.size(),"quill",false,true,"Respond to the war  [K]",17)
	h.button(Rect2(1340,80,40,40),"back","","close",false,true,"Close  [Esc]")
	if p.step==1 or p.step>1 and p.ash!=-1:
		h.button(Rect2(1160,187,209,46),"quest_history","Current quest" if h.ui.show_history else "Story so far","book",false,true,"Review the trail and your decisions.",18)
	h.rule(200,256,1200,true)
	h.line(633,278,633,815,h.EDGE)
	h.tx("MAIN STORY",234,299,15,h.GOLD,h.small)
	h.tx("%d / %d"%[p.step,Winter.DONE],486,299,17,h.TEXT,h.strong,111,h.R)
	_entry(h,315,main,not side,p.step==Winter.DONE,true)
	h.tx("SIDE QUESTS",234,431,15,h.GOLD,h.small)
	h.tx("%d / 6"%p.deeds.size(),486,431,17,h.TEXT,h.strong,111,h.R)
	for i in Winter.LEADS.size():
		var job:Dictionary = Winter.LEADS[i]
		_entry(h,448+i*61,job,q.site==job.site,job.site in p.deeds,false)
	if h.ui.show_history:
		_history(h,p)
		return
	if q.site<0:
		h.tx("EPILOGUE",675,303,15,h.MINT,h.small)
		h.tx(q.name,673,363,39,h.PALE,h.title)
		h.para(Winter.ending(h.g),675,423,665,23,h.TEXT,h.body)
		h.tx("The valley is free. Unfinished contracts and field battles remain.",675,676,19,h.MINT,h.strong,674)
		h.button(Rect2(676,740,676,59),"back","Return to the map","move",true)
		return
	var here:bool = h.g.march.site==q.site
	var scene:bool = here and q.has("options")
	var province:String = Strategy.PROVINCES[Strategy.province(q.site)]
	h.icon("pin",687,296,24)
	h.tx(War.NAMES[q.site].to_upper()+"   ·   "+province.to_upper(),711,302,15,h.GOLD,h.small,477)
	h.tx("HERE" if here else "DESTINATION",1194,302,14,h.MINT if here else h.MUTED,h.small,156,h.R)
	h.tx(q.name,673,357,38,h.PALE,h.title,675)
	h.para(q.scene if scene else q.text,675,403,675,21,h.TEXT,h.body,1.39)
	h.rule(676,570,675,true)
	if scene:
		var bonus:String = {3:"Oren offers 95 gold and 12 rations.",6:"The bell founder offers 110 gold."}.get(p.step,"")
		h.tx("YOUR DECISION",676,617,15,h.GOLD,h.small)
		h.tx(bonus,886,617,18,h.MINT,h.strong,465,h.R)
		for k in 2:
			h.button(Rect2(676,650+k*79,675,63),"quest_choice/%d"%k,q.options[k],"quill",false,true,"Your decision will be recorded in the chronicle.",19)
		return
	var battle:bool = not q.has("options")
	h.tx("OBJECTIVE",676,614,15,h.GOLD,h.small)
	h.tx(q.get("order",q.get("task","")),676,650,23,h.PALE,h.strong,675)
	if battle:
		var job:Dictionary = h.g.contract(q.site) if q.site<6 else Winter.mission(h.g,q.site)
		var info := "%d gold   ·   %d renown"%[job.reward+(25 if 11 in h.g.strategy.pacts else 0),job.fame]
		if side: info+="    ·    "+q.perk
		elif p.step==0: info+="   ·   14 rations"
		elif p.step==Winter.FINAL:
			info+="   ·   "+("Guides   +7 accuracy" if p.road==1 else ("Seal   ·   Weakened guard" if p.road==0 else "The last stand"))
		else: info+="   ·   Tier %d"%job.difficulty
		h.tx(info,676,690,18,h.MINT,h.strong,675)
	else:
		h.tx("Travel there and open this quest to make your choice.",676,690,18,h.MUTED,h.strong,675)
	if here:
		h.button(Rect2(676,740,675,60),"quest_fight/%d"%q.site,"Take contract" if q.site==0 else "Begin battle","battle",true,true,"One day in the field costs %d gold and %d rations."%[h.g.wages(),h.g.roster.size()],23)
	else:
		var origin:int = h.g.march.site
		var post:Dictionary = Strategy.site(h.g,origin) if origin>=6 else {}
		var delivery:bool = post.get("delivery",-1)==q.site and not Strategy.reason(h.g,origin,1)
		h.button(Rect2(676,740,303 if delivery else 675,60),"quest_focus/%d"%q.site,"Show on map","pin",true,true,"Select "+War.NAMES[q.site]+" and plan your march.",23)
		if delivery:
			var label := "Take cargo   ·   %d gold bond"%post.fee
			var tip := "%s   ·   %s. Forfeit the bond if late."%[post.service,post.benefit]
			h.button(Rect2(993,740,358,60),"quest_cargo/%d"%q.site,label,"move",false,true,tip,18)
			h.tx("Optional cargo   ·   "+post.benefit,676,722,16,h.GOLD,h.strong,675)

static func _history(h,p:Dictionary):
	h.tx("THE TRAIL",676,300,15,h.GOLD,h.small)
	h.rule(676,314,675,true)
	for n in p.step:
		var q := Winter.stage(p,n)
		var y:int = 344+n*55
		var note := ""
		match n:
			0: note = "Twenty-seven names were sewn into the toll keeper’s purse."
			2: note = "Mara copied the hidden weights and found Oren’s mark."
			4: note = "The guides showed us a way above the wall." if p.road==1 else "We took the seal. A forged order will weaken the guard."
			7: note = "We cut the harness. The channel ran dry."
			8: note = "The Jarl is dead. The prisoners walked out of the keep."
			_:
				var answer:int = p[{1:"ash",3:"road",5:"truth",6:"bell"}[n]]
				if answer>=0: note = q.after[answer]
		h.lozenge(683,y-6,5,h.GOLD)
		h.tx(q.name+"    ·    "+War.NAMES[q.site],701,y,18,h.PALE,h.strong,645)
		h.tx(note,701,y+22,17,h.TEXT,h.body,645)

static func _entry(h,y:int,q:Dictionary,selected:bool,done:bool,main:bool):
	var p:Dictionary = h.g.plot
	var locked:bool = not main and (p.step<q.from or p.step>=Winter.DONE and not done)
	var r := Rect2(233,y,365,78 if main else 54)
	var over:bool = false
	if not locked and (not done or main):
		over = h.hot(r,"quest_at/%d"%q.site,"Read "+q.name)
	if selected or over:
		h.panel(r,Color("444438"),Color("262c28"))
		h.frame(r,h.GOLD if over else h.BRASS)
		h.lozenge(r.position.x,r.get_center().y,5,h.GOLD)
	else: h.line(237,r.end.y+2,595,r.end.y+2,Color("66533588"))
	var yy := r.get_center().y
	h.icon("lock" if locked else ("star" if done else ("book" if main else "quill")),259,yy,23,Color("888580") if locked else Color.WHITE)
	var label:String = q.name
	if locked: label = "Act "+ACT[q.act]+"   ·   "+War.NAMES[q.site] if p.step<Winter.DONE else "Closed   ·   "+War.NAMES[q.site]
	h.tx(label,284,yy+(0 if main else 7),22 if main else 18,h.MUTED if locked else (h.MINT if done else h.PALE),h.title if main else h.strong,236 if done else 299)
	if main: h.tx("Complete" if done else War.NAMES[q.site],284,yy+23,16,h.GOLD,h.strong,290)
	elif done: h.tx("Done",522,yy+6,15,h.MINT,h.strong,63,h.R)
