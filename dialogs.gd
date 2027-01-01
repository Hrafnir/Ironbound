extends "res://canvas.gd"

const Briefing = preload("res://briefing.gd")
const WarContracts = preload("res://war_contracts_panel.gd")
const Quests = preload("res://quests.gd")
const SavePanel = preload("res://save_panel.gd")
const EnvoyPanel = preload("res://envoy_panel.gd")
const DiplomacyPanel = preload("res://diplomacy_panel.gd")
const ServicePanel = preload("res://service_panel.gd")
const WarRoom = preload("res://war_room.gd")

func _draw():
	begin()
	if ui.modal and ui.modal!="inventory":
		draw_rect(Rect2(0,0,1600,900),Color("040709c6"))
		match ui.modal:
			"inspect": _inspect_kit()
			"hero": _hero()
			"writs": WarContracts.render(self)
			"quests": Quests.render(self)
			"war": WarRoom.render(self)
			"service": ServicePanel.render(self)
			"diplomacy": DiplomacyPanel.render(self)
			"envoy": EnvoyPanel.render(self)
			"engage": Briefing.render(self)
			"oath": _oath()
			"recruit": _market()
			"camp","event": _fire()
			"log": _log()
			"report","ending": _result()
			"menu": _menu()
			"save_game","load_game","save_confirm","load_confirm": SavePanel.render(self)
			"help": _help()
			"confirm","retreat","corrupt": _confirm()
	if ui.transition>0:
		draw_rect(Rect2(0,0,1600,900),Color(0,0,0,ui.transition*2.5))
	if ui.toast_left>0 and ui.modal not in ["event","report","ending","inventory","inspect"]:
		var w := minf(1040,strong.get_string_size(ui.toast,L,-1,19).x+66)
		var y := 24 if ui.modal else 677
		var r := Rect2(800-w/2 if ui.modal else 599-w/2,y,w,47)
		draw_rect(r,Color("101615f7"))
		frame(r)
		tx(ui.toast,r.position.x+13,y+30,19,PALE,strong,w-26,C)
	if ui.hint and ui.hover_time>0.6 and ui.hover not in ["attack","skill","guard"]:
		var w := minf(775,body.get_string_size(ui.hint,L,-1,17).x+34)
		var p:Vector2 = ui.mouse+Vector2(16,24)
		p.x = clampf(p.x,12,1585-w)
		if p.y>822: p.y-=84
		draw_rect(Rect2(p.x,p.y,w,40),INK)
		frame(Rect2(p.x,p.y,w,40))
		tx(ui.hint,p.x+12,p.y+26,17,PALE,body,w-24,C)
	if ui.save_failed:
		draw_rect(Rect2(465,846,670,43),RUST)
		tx("Could not save. Check your available disk space.",470,874,18,PALE,strong,660,C)

func _box(r:Rect2,closable:=true):
	draw_rect(Rect2(r.position+Vector2(0,10),r.size).grow(4),Color("00000073"))
	panel(r,Color("262c29"))
	frame(r,GOLD,true)
	if closable:
		button(Rect2(r.end.x-60,r.position.y+20,39,39),"back","","close",false,true,"Close  [Esc]")

func _inspect_kit():
	# This view receives the exact outfit or proposed outfit. It never reads
	# the selected inventory cell or changes the fighter's actual equipment.
	var s:Dictionary = ui.inspected
	_box(Rect2(170,35,1260,830))
	var stage := Rect2(546,46,508,808)
	draw_texture_rect_region(CAMP,stage,Rect2(327,0,515,819),Color(1,1,1,0.47))
	# A diffuse pool of amber light separates dark mail from the ridgeline.
	draw_texture_rect(ui.glow,Rect2(546,70,508,656),false,Color("e2b97b48"))
	draw_texture_rect(ui.glow,Rect2(584,121,432,427),false,Color("f4d6a72a"))
	grad(Rect2(546,46,508,85),Color("0d1213fc"),Color("101615e3"))
	grad(Rect2(546,131,508,151),Color("101615e3"),Color.TRANSPARENT)
	grad(Rect2(546,586,508,268),Color.TRANSPARENT,Color("090e0fd0"))
	grad(Rect2(546,46,148,808),Color("0b1012da"),Color.TRANSPARENT,true)
	grad(Rect2(906,46,148,808),Color.TRANSPARENT,Color("0b1012da"),true)
	draw_texture_rect(ui.glow,Rect2(574,764,452,88),false,Color("030506e6"))
	for x in [713,885]:
		var sole_y := 808 if x==713 else 794
		draw_texture_rect(ui.glow,Rect2(x-99,sole_y-18,198,38),false,Color("030404ff"))
		draw_texture_rect(ui.glow,Rect2(x-71,sole_y-8,142,16),false,Color("010202fa"))
	for x in [546,1054]:
		line(x,55,x,845,EDGE)
		for y in [58,842]:
			lozenge(x,y,4,BRASS)
	tx(s.name,561,85,34,PALE,title,478,C)
	tx("Level %d   ·   %s   ·   %s"%[s.level,s.background,ROLE[s.weapon]],561,112,16,Color("d6bf94"),strong,478,C)
	# Recessed brass fillet with a hollow central diamond.
	for side in [-1,1]:
		var end_x:int = 800+side*179
		line(800+side*9,136,end_x,136,Color("070907"))
		line(800+side*9,135,end_x,135,Color("997548"))
		line(800+side*19,133,800+side*65,133,Color("c897505c"))
		lozenge(end_x,135,2.5,BRASS)
		lozenge(800+side*15,135,2.5,GOLD)
	lozenge(800,135,7,Color("c29c60"))
	lozenge(800,135,5,INK)
	lozenge(800,135,2,GOLD)
	warrior(s,Rect2(566,153,468,687))
	icon("armor",215,78,30)
	tx("TRY-ON PREVIEW" if ui.trying else "EQUIPPED GEAR",243,85,15,MINT if ui.trying else GOLD,small,192)
	tx("%d / 16"%s.gear.size(),438,85,18,TEXT,strong,87,R)
	tx("%d weight   ·   %d AP per turn"%[s.weight,s.max_ap],1074,85,18,TEXT,strong,270)
	rule(196,106,329,true)
	rule(1074,106,330,true)
	# Empty slots use the same faded silhouettes as the quartermaster.
	var slots := [
		["head",14],["shoulders",16],["body",26],["under",28],
		["arms",30],["hands",32],["legs",36],["feet",38],
		["main",1],["off",8],["cloak",18],["neck",23],
		["belt",34],["ring",41],["charm",43],["pouch",46],
	]
	var hovered := {}
	var anchor := Rect2()
	for i in slots.size():
		var left := i<8
		var slot:String = slots[i][0]
		var worn:Dictionary = s.gear.get(slot,{})
		var row := Rect2(196 if left else 1074,120+90*(i%8),330,81)
		var art := Rect2(row.end.x-74 if left else row.position.x+6,row.position.y+6,68,68)
		var over := not worn.is_empty() and row.has_point(ui.mouse)
		var tint:Color = TINT[worn.rarity] if worn else MUTED
		if over:
			hovered = worn
			anchor = row
		var glow := Color(tint,0.19 if over else (0.09 if worn else 0.017))
		grad(row,Color.TRANSPARENT if left else glow,glow if left else Color.TRANSPARENT,true)
		draw_rect(art,Color("121615"))
		if worn:
			gear_art(worn,art.grow(-1))
		else:
			gear_art({"icon":slots[i][1]},art.grow(-3),Color(0.9,0.87,0.75,0.18))
		frame(art,tint if over else (tint.darkened(0.3) if worn else EDGE))
		var x := row.position.x+4 if left else art.end.x+15
		var alignment := R if left else L
		var label:String = SLOT[slot].to_upper()
		if worn and slot in ["main","body"]:
			label += "   ·   TIER %d"%worn.level
		tx(label,x,row.position.y+30,13,MUTED,small,236,alignment)
		var empty := "Empty · Belt knife" if slot=="main" else "Empty"
		tx(worn.name if worn else empty,x,row.position.y+58,20 if worn else 17,tint if worn else MUTED.darkened(0.23),title if worn else body,236,alignment)
	if hovered:
		_kit_hint(hovered,anchor)

func _kit_hint(item:Dictionary,anchor:Rect2):
	# Stay on the hovered side so no tooltip obscures the warrior.
	var y := anchor.end.y+4 if anchor.get_center().y<450 else anchor.position.y-203
	var r := Rect2(anchor.position.x,y,330,199)
	var tint:Color = TINT[item.rarity]
	var x := r.position.x+16
	draw_rect(r.grow(4),Color("080909a0"))
	panel(r,Color("202925"),INK)
	frame(r,tint)
	tx(RARITY[item.rarity].to_upper(),x,y+28,14,tint,small,101)
	if item.region>=0:
		tx(Campaign.SETS[item.region].name,x+105,y+28,15,GOLD,strong,193,R)
	var values:Dictionary = item.stats.duplicate()
	if item.weapon:
		var weapon:Dictionary = Combat.WEAPONS[item.weapon]
		values.damage = weapon.damage+values.get("power",0)
		values.reach = weapon.reach
		values.erase("power")
	var bottom := para(effects_text(values),x,y+56,298,16,PALE,strong,1.14)
	rule(x,bottom-5,298)
	para(item.desc,x,bottom+19,298,15,TEXT,body,1.14)

func _hero():
	preload("res://character_sheet.gd").render(self)

func _market():
	var candidate := g.recruit_offer(g.location)
	_box(Rect2(356,134,888,632))
	tx("Trade in "+Campaign.Strategy.here(g),395,200,35,PALE,title,390)
	var closed := Campaign.Service.trade_block(g)
	button(Rect2(802,166,182,47),"inventory/merchant","Equipment","lock" if closed else "armor",false,not closed,closed)
	if closed: tx("Enemy territory    ·    Smugglers charge 12 extra gold. No recruits or equipment.",395,259,17,CORAL,strong,810)
	coins(1018,199,g.gold)
	rule(395,228,810,true)
	icon("food",428,305,47)
	tx("18 rations",481,298,24,GOLD,title)
	tx("In stock   %d     ·     Daily use   %d"%[g.food,g.roster.size()],481,331,18,TEXT,body,412)
	button(Rect2(923,276,277,58),"food","Buy for %d gold"%g.food_cost(),"coin",false,g.gold>=g.food_cost())
	rule(395,374,810,true)
	tx("MERCENARY",396,416,16,GOLD,small)
	if candidate.reason=="No recruits":
		tx("There are no more recruits in the valley.",395,487,23,PALE,title)
		return
	portrait(candidate.portrait,Rect2(396,440,202,202))
	frame(Rect2(396,440,202,202),GOLD,true)
	tx(candidate.name,631,478,34,PALE,title)
	tx("%s    ·    %s    ·    Level %d"%[candidate.background,ROLE[candidate.weapon],candidate.level],632,513,20,GOLD,strong)
	para(candidate.bio,632,552,546)
	tx("%d health    ·    %d armor    ·    %d accuracy    ·    %d defense"%[candidate.hp,candidate.armor,candidate.skill,candidate.defense],632,628,18,TEXT,strong,558)
	coins(412,715,candidate.cost)
	tx("%d gold per day in wages"%candidate.wage,568,715,18,MUTED,strong)
	button(Rect2(923,677,277,58),"hire","Hire "+candidate.name if candidate.available else candidate.reason,"plus",true,candidate.available,"",22)

func _fire():
	var event:bool = ui.modal=="event"
	var r := Rect2(397,106,806,688)
	_box(r,false)
	draw_texture_rect(CAMP,Rect2(403,112,794,324),false)
	grad(Rect2(403,335,794,101),Color.TRANSPARENT,Color("202522"))
	for i in 23:
		var t := fmod(clock*0.26+i*0.37,1)
		var pos := Vector2(878+sin(i*12+clock*1.8)*23-27*t,350-148*t)
		draw_circle(pos,1.7,Color(1,0.68,0.2,1.0-t))
	if event:
		button(Rect2(985,135,187,50),"load_game","Load game","book")
		tx("BY THE FIRE",440,449,15,GOLD,small)
		tx(g.event.title,439,498,35,PALE,title,701)
		para(g.event.desc,440,542,713,20,TEXT)
		for i in 2:
			button(Rect2(440,633+69*i,720,56),"resolve/%d"%i,g.event.options[i])
	else:
		tx("CAMP NEAR "+Campaign.Strategy.here(g).to_upper(),440,449,15,GOLD,small)
		tx("Rest until dawn",439,498,35,PALE,title)
		var cost := "One day costs %d gold in wages and %d %s."%[g.wages(),g.roster.size(),"ration" if g.roster.size()==1 else "rations"]
		para(cost,440,543,715,20,TEXT)
		var available:int = g.gold + Campaign.Service.income(g,g.war.hour,g.war.hour+24)
		var warn := g.food<g.roster.size() or available<g.wages()
		var result := "Each mercenary recovers up to %d health. The company gains 7 morale."%g.rest_heal()
		if warn:
			var lost := (15 if g.food<g.roster.size() else 0)+(15 if available<g.wages() else 0)
			result = "Short on supplies. You lose %d morale. "%lost+("Without food, wounds will not heal." if g.food<g.roster.size() else "")
		para(result,440,582,715,20,CORAL if warn else MINT)
		rule(440,641,720,true)
		button(Rect2(440,681,277,64),"back","Back")
		button(Rect2(741,681,419,64),"rest","Rest for one day","camp",true,true,"",23)

func _log():
	_box(Rect2(321,86,958,728))
	var battle:bool = ui.in_battle
	tx("Battle log" if battle else "Chronicle of the Grey Wolves",366,151,35,PALE,title)
	rule(365,179,870,true)
	if not battle:
		button(Rect2(366,192,231,40),"service","Factions   [R]","crown",false,true,"Review standings and sworn service.",18)
		tx("Oaths kept   %d     ·     Oaths broken   %d"%[g.oaths_kept,g.oaths_broken],777,223,17,MUTED,strong,452,R)
		var i := 0
		for faction in [Campaign.CROWN,Campaign.COMMONS,Campaign.CHURCH]:
			var x := 367+i*296
			tx(faction,x,264,22,PALE,title)
			var rank:int = g.reputation[faction]
			var title_text := Campaign.Service.status(g,i)+"  %+d"%rank
			tx(title_text,x+145,264,16,CORAL if Campaign.Service.hostile(g,i) else MINT,strong,133,R)
			tx(["−5 gold on gear","−4 gold on rations","+4 health in camp"][i]+" per rank",x,294,16,MUTED,strong,278)
			i+=1
		rule(365,322,870)
	else:
		tx(f.objective,366,232,25,GOLD,title,841)
		tx("Round %d   ·   %s"%[f.round_no,f.operation.name if f.kind=="field" else Campaign.Strategy.here(g)],366,272,21,TEXT)
		if f.kind=="field":
			tx("Against "+f.operation.enemy_name,366,311,18,GOLD,strong,848)
		if g.oath!="none":
			var oath := g.current_oath()
			tx(oath.name+"   ·   "+oath.desc,366,311,18,GOLD,strong,848)
	var entries:Array = f.log.duplicate() if battle else g.journal
	if battle: entries.reverse()
	for i in 7:
		var n:int = ui.page*7+i
		if n>=entries.size(): break
		var y := 361+i*52
		lozenge(371,y-5,4,GOLD if n==0 else EDGE)
		var entry:String = entries[n]
		var scale := 16 if entry.length()<172 else 14
		para(entry,393,y,841,scale,PALE if i==0 else TEXT,body,1.11)
	rule(365,714,870,true)
	button(Rect2(365,742,164,45),"prev","Newer","",false,ui.page>0)
	button(Rect2(1070,742,164,45),"next","Older","",false,ui.page+1<ui._pages())
	tx("%d / %d"%[ui.page+1,ui._pages()],690,773,18,GOLD,strong,220,C)

func _result():
	var ending:bool = ui.modal=="ending"
	var win:bool = g.status=="won" if ending else ui.last_won
	if win and not ending and not g.last_loot.is_empty():
		_victory_report()
		return
	_box(Rect2(377,109,846,682),false)
	var heading:String = g.goal() if ending else ("Victory at "+Campaign.Strategy.here(g) if win else ("Retreat" if f.result=="retreat" else "Defeat"))
	if not ending and f.kind=="field": heading += "   ·   "+f.operation.name
	icon("crown" if win else "skull",439,174,45)
	tx(heading,487,186,34,PALE,title,685)
	rule(421,220,759,true)
	if ending:
		var note := Campaign.Winter.ending(g) if win else "No one remains to carry the wolf banner. The valley still waits for freedom."
		para(note,422,270,750,21)
		tx("Day %d    ·    %d renown    ·    %d %s    ·    %d fallen"%[g.day,g.fame,g.roster.size(),"survivor" if g.roster.size()==1 else "survivors",g.fallen.size()],422,376,22,GOLD,strong)
		draw_texture_rect(CAMP,Rect2(422,405,757,240),false)
		button(Rect2(422,690,125,60),"quit","Quit")
		button(Rect2(560,690,202,60),"load_game","Load game","book",not win)
		button(Rect2(775,690,191 if win else 403,60),"confirm","New campaign")
		if win:
			button(Rect2(979,690,199,60),"continue_company","Keep playing","armor",true,true,"Keep the company, equip your spoils and hunt for missing relics.")
		return
	para(ui.report_text,422,257,749,18,TEXT,body,1.22)
	tx("AFTER %d %s"%[ui.last_round,"ROUND" if ui.last_round==1 else "ROUNDS"],422,362,15,GOLD,small)
	for i in ui.casualties.size():
		var u:Dictionary = ui.casualties[i]
		var y:int = 404+i*46
		portrait(u.portrait,Rect2(423,y-25,36,36))
		tx(u.name,478,y,20,PALE,title)
		var label := "Fallen"
		for m in g.roster:
			if m.id==u.party_id: label = "%d / %d health"%[m.hp,m.max_hp] if u.alive else "Scarred"
		tx(label,674,y,19,MINT if u.alive else CORAL,strong)
		tx("%d enemies slain"%u.kills if u.kills!=1 else "1 enemy slain",970,y,18,TEXT,strong,201,R)
	button(Rect2(421,693,227,58),"load_game","Load game","book")
	if not win and ui.saves.can_retry:
		button(Rect2(661,693,245,58),"retry_battle","Retry battle","battle",false,true,"Return to deployment before the first turn.")
		button(Rect2(919,693,259,58),"accept","Continue","arrow",true)
	else:
		button(Rect2(661,693,517,58),"accept","Continue","arrow",true)

func _victory_report():
	_box(Rect2(162,73,1276,754),false)
	icon("crown",226,139,44)
	tx("Victory   ·   "+f.operation.name if f.kind=="field" else "Victory at "+Campaign.Strategy.here(g),268,151,34,PALE,title,451)
	rule(205,183,514,true)
	var note_end := para(ui.report_text,206,222,510,16 if ui.report_text.length()>230 else 18,TEXT,body,1.23)
	var heading_y := maxi(295,note_end+26)
	tx("AFTER %d %s"%[ui.last_round,"ROUND" if ui.last_round==1 else "ROUNDS"],206,heading_y,15,GOLD,small)
	tx("THE GREY WOLVES",478,heading_y,14,MUTED,small,238,R)
	rule(206,heading_y+14,511)
	var start_y := heading_y+20
	var step := mini(92,(701-start_y)/maxi(1,ui.casualties.size()))
	var face_size := mini(59,step-10)
	for i in ui.casualties.size():
		var u:Dictionary = ui.casualties[i]
		var y:int = start_y+i*step+step/2
		var member := g._member(u.party_id)
		var state := "Fallen"
		if not member.is_empty():
			state = "%d / %d health"%[member.hp,member.max_hp] if u.alive else "Scarred"
		var face := Rect2(207,y-face_size/2,face_size,face_size)
		portrait(u.portrait,face)
		frame(face,BRASS if u.alive else CORAL)
		tx(u.name,face.end.x+14,y+7,20,PALE,title,93)
		if not member.is_empty() and member.level>u.level:
			icon("star",face.end.x-1,face.position.y+3,20)
		tx(state,379,y+6,17,MINT if u.alive else CORAL,strong,150)
		tx("%d enemies slain"%u.kills if u.kills!=1 else "1 enemy slain",534,y+6,17,TEXT,strong,181,R)
	line(748,108,748,698,EDGE)
	_spoils()
	rule(205,716,1190,true)
	button(Rect2(205,742,228,55),"load_game","Load game","book")
	if g.status=="active":
		button(Rect2(447,742,272,55),"accept","Continue","arrow",true)
		var tip := "Resolve the pending event, then inspect your spoils." if g.event else "Inspect the new gear in your inventory."
		button(Rect2(778,742,617,55),"spoils","Open inventory","shop",false,true,tip)
	else:
		button(Rect2(447,742,948,55),"accept","Continue","arrow",true)

func _spoils():
	# Keep the chest in view as a fourth reward shortens the banner.
	var count := g.last_loot.size()
	var banner := Rect2(778,107,617,196 if count==4 else 254)
	var source_height := BOOTY.get_width()*banner.size.y/banner.size.x
	var src := Rect2(0,(BOOTY.get_height()-source_height)*0.43,BOOTY.get_width(),source_height)
	draw_texture_rect_region(BOOTY,banner,src)
	var elapsed := maxf(0,clock-ui.report_at)
	var light := 0.28+sin(clock*6.7)*0.06+sin(clock*13.0)*0.03
	draw_texture_rect(ui.glow,Rect2(1112,banner.get_center().y-86,178,174),false,Color(1,0.66,0.23,light))
	grad(Rect2(banner.position.x,banner.end.y-130,banner.size.x,130),Color.TRANSPARENT,Color("080908f8"))
	tx("Spoils of battle",802,banner.end.y-53,32,PALE,title,542,L,true)
	tx("%d items added to your stash"%count,804,banner.end.y-22,18,GOLD,strong,516,L,true)
	frame(banner,BRASS,true)
	var top := banner.end.y+14
	var step := (706-top)/count
	for i in count:
		var item := g._find_item(g.stash,g.last_loot[i])
		if item.is_empty(): continue
		var phase := smoothstep(0.0,0.29,elapsed-0.13*i)
		var r := Rect2(778,top+step*i,617,step-8)
		var bonus:bool = g.last_loot_kept and i==count-1
		_loot_row(r,item,phase,bonus)

func _loot_row(r:Rect2,item:Dictionary,phase:float,bonus:bool):
	var hue:Color = TINT[item.rarity]
	var center := r.get_center()
	var size := minf(r.size.y-12,112)
	var tile := Rect2(r.position.x+6,center.y-size/2,size,size)
	var x := tile.end.x+17
	var width := r.end.x-x-17
	panel(r,Color("252a27"),Color("151816"))
	var hovered := r.has_point(ui.mouse)
	frame(r,GOLD if hovered else EDGE)
	hot(r,"loot/%d"%item.id,item.desc,false)
	if phase<=0: return
	grad(r.grow(-1),Color(hue,0.13*phase),Color.TRANSPARENT,true)
	draw_rect(Rect2(r.position.x+1,r.position.y+1,3,r.size.y-2),Color(hue,phase))
	tile.position.y += (1-phase)*8
	draw_rect(tile,Color(INK,phase))
	gear_art(item,tile,Color(1,1,1,phase))
	draw_rect(tile,Color(hue,phase*0.65),false)
	# An extra line of provenance is visible on short lists. The same text
	# is available on hover for densely packed three- and four-item drops.
	var spacious := r.size.y>125
	var y := center.y+(1-phase)*8-(14 if spacious else 0)
	tx(RARITY[item.rarity].to_upper()+"   ·   "+SLOT[item.slot].to_upper(),x,y-18,13,Color(hue,phase),small,width-145)
	if bonus:
		icon("fame",r.end.x-135,y-23,18,Color(1,1,1,phase))
		tx("OATH REWARD",r.end.x-121,y-18,12,Color(GOLD,phase),small,104,R)
	tx(item.name,x,y+8,22,Color(PALE,phase),title,width)
	var stats:Dictionary = item.stats.duplicate()
	if item.slot=="main":
		var spec:Dictionary = Combat.WEAPONS[item.weapon]
		stats.damage = spec.damage+stats.get("power",0)
		stats.erase("power")
		stats.reach = spec.reach
	var effects := effects_text(stats).replace("   ·   ","  ·  ")
	if strong.get_string_size(effects,L,-1,14).x>width:
		effects = effects.replace("Accuracy","Acc").replace("Defense","Def").replace("Damage","Dmg").replace("Critical","Crit").replace("Weight","Wt").replace("  ·  ","  ")
	tx(effects,x,y+32,16,Color(TEXT,phase),strong,width)
	if spacious:
		para(item.desc,x,y+58,width,15,Color(MUTED,phase),body,1.15)

func _menu():
	var retry:bool = ui.in_battle and ui.saves.can_retry
	var y := 67 if retry else 98
	_box(Rect2(504,y,592,900-2*y))
	draw_texture_rect(WOLF,Rect2(763,y+31,74,74),false)
	tx("IRONBOUND",568,y+150,35,PALE,title,464,C)
	tx("Day %d   ·   %s"%[g.day,Campaign.Strategy.here(g)],567,y+186,19,GOLD,strong,466,C)
	button(Rect2(554,y+211,492,54),"back","Resume","",true)
	button(Rect2(554,y+279,239,52),"save_game","Save game","quill",false,not (ui.in_battle and f.result),"Choose a manual save slot  [Shift + S]")
	button(Rect2(807,y+279,239,52),"load_game","Load game","book",false,true,"Return to an earlier save  [Shift + L]")
	var top := y+345
	if retry:
		button(Rect2(554,top,492,49),"retry_battle","Retry battle","battle",false,true,"Return to deployment before the first turn.")
		top += 62
	for i in 5:
		button(Rect2(554,top+i*58,492,46),["help","log","full","confirm","quit"][i],["How to play","Battle log" if ui.in_battle else "Chronicle","Toggle fullscreen","New campaign","Quit"][i])
	var persistent := OS.is_userfs_persistent()
	tx("Autosaving is on. Manual saves are kept separately." if persistent else "Storage unavailable. Saves may only last this session.",529,900-y-35,17,MUTED if persistent else CORAL,body,542,C)

func _help():
	_box(Rect2(310,91,980,718))
	tx("The battlefield" if ui.in_battle else "Captain’s handbook",358,156,34,PALE,title)
	rule(356,184,888,true)
	var guide := [
		["fame","Free the prisoners","Press J to follow The Winter Tithe. Start at Stoneford. Show on map selects the next destination. Contracts and deliveries pay once."],
		["move","On the road","Click land to march or a banner to meet a party. Right-click to halt. Space pauses time. Drag to pan, scroll to zoom. F finds your company. G opens the war room."],
		["shop","Gear and talents","Press I to equip loot. Click a portrait to choose a memory and train. Learn core talents to unlock disciplines. Hits in victories build weapon mastery."],
		["battle","Choose a banner","P shows treaties. N opens missions to broker peace, break alliances or start wars. R opens faction service. K opens war contracts."],
		["book","Save and load","Open the menu to save (Shift + S) or load (Shift + L). Battle start lets you try again after a loss. Autosaves never replace your six manual saves."]]
	if g.status=="active" and g._wins[5]>0:
		guide[0] = ["fame","The free valley","You freed the prisoners. Finish outstanding contracts and fight on the roads to find relics. Harder fights and kept oaths improve your chances."]
	if ui.in_battle:
		guide = [
			["move","Give orders","Select a mercenary by clicking, pressing 1–6 or using Tab. Click a teal hex to move or a red-ringed enemy to attack. Hover to see hit chance and damage."],
			["battle","Action points","Carry up to 25 weight for 6 AP, up to 35 for 5 AP, or more for 4 AP. Attack (Q) costs 3, a skill (W) 4 or 2 and Guard (E) 2. Space ends the turn."],
			["armor","Flanking and Guard","A melee attack gains +12 accuracy and +3 damage if an ally is next to the target. Guard reduces damage and can trigger a counterattack on a miss."],
			["high","Use the terrain","High ground grants +10 accuracy against lower targets. Cover shields you from arrows. Mud and uphill moves cost 3 AP. Leaving melee costs 1 extra AP."],
			["morale","Morale and reach","At 75 morale or more, gain +5 accuracy. Below 35, lose 12 accuracy and 2 damage. Bows struggle in melee. Spears reach two hexes."]]
	if ui.in_battle and f.kind=="field":
		guide[4] = ["crown","Field orders",f.objective+". Allied troops have gold rings and act after you. If all the Wolves fall, you lose."]
	for i in guide.size():
		var y := 232+i*111
		icon(guide[i][0],385,y+15,40)
		tx(guide[i][1],435,y,22,GOLD,title)
		para(guide[i][2],435,y+32,797,18)

func _confirm():
	var flee:bool = ui.modal=="retreat"
	var corrupt:bool = ui.modal=="corrupt"
	_box(Rect2(461,283,678,334),false)
	tx("Retreat?" if flee else ("Cannot load save" if corrupt else "New campaign?"),509,356,33,PALE,title)
	var msg := "Starting over replaces your current autosave. Your manual saves will stay intact."
	if flee:
		var penalty:int = 7+g.current_oath().penalty
		msg = "Your wounds remain. You lose %d morale, spend a day’s wages and rations, and forfeit the reward."%penalty
		if g.oath!="none": msg += " This includes the penalty for breaking your oath."
		if f.kind=="field":
			msg = "Keep your wounds, lose %d morale and forfeit the reward. Three hours pass."%[7+f.operation.penalty]
			if f.operation.enemy_faction>=0:
				var enemy:String = Campaign.Field.faction(f.operation.enemy_faction)
				if g.reputation[enemy]>-3: msg += " Lose 1 standing with "+enemy+"."
	if corrupt:
		para("The autosave could not be read. Load another save, quit to keep the file or start a new campaign to replace it.",511,408,578,20)
		button(Rect2(509,515,130,61),"quit","Quit")
		button(Rect2(650,515,199,61),"new","New campaign")
		button(Rect2(860,515,227,61),"load_game","Load game","book",true)
		return
	para(msg,511,408,578,20)
	button(Rect2(509,515,261,61),"back","Cancel")
	button(Rect2(795,515,292,61),"flee" if flee else "new","Retreat" if flee else "New campaign","",true)

func _oath():
	var job := g.contract(g.location)
	var options := g.oaths(ui.champion)
	var current:Dictionary = options[ui.pledge]
	_box(Rect2(250,92,1100,716))
	tx("Before battle",293,160,36,PALE,title)
	tx("DAY  %d"%g.day,1078,155,15,GOLD,small,170,R)
	rule(293,185,1013,true)
	scene_art(g.location,Rect2(295,215,416,183))
	frame(Rect2(295,215,416,183))
	tx(job.name,294,454,31,PALE,title,415)
	para(job.desc,295,493,410,19)
	var instruction:String = {"hunt":"Defeat all enemies","raid":"Slay the chieftain","hold":"Hold for five rounds or defeat all foes"}[job.kind]
	icon("battle",307,607,24)
	tx(instruction,334,615,20,GOLD,strong,369)
	tx(("%d mercenaries" if g.roster.size()!=1 else "%d mercenary")%g.roster.size()+" against %d enemies"%mini(6,job.difficulty+2),294,653,19,TEXT)
	line(744,214,744,670,EDGE)
	tx("OPTIONAL OATH",778,229,15,GOLD,small)
	for i in options.size():
		var o:Dictionary = options[i]
		var y := 252+i*87
		var r := Rect2(778,y,528,75)
		var chosen:bool = ui.pledge==i
		var over := hot(r,"oath/%d"%i,("Breaking this oath costs %d morale."%o.penalty) if i else "")
		panel(r,Color("36544d") if chosen else (Color("363d35") if over else Color("252a27")),Color("142824") if chosen else INK)
		frame(r,GOLD if chosen or over else EDGE)
		lozenge(804,y+26,9,BRASS)
		lozenge(804,y+26,6,GOLD if chosen else INK)
		tx(o.name,826,y+33,22,PALE,title,211)
		if i:
			tx("+%d gold   ·   +%d renown"%[o.gold,o.fame],1048,y+32,17,GOLD,strong,241,R)
		tx(o.desc,826,y+59,17,TEXT,body,465)
	tx("Pick a champion",778,640,18,MUTED,strong,159)
	for i in g.roster.size():
		var m:Dictionary = g.roster[i]
		var r := Rect2(951+60*i,609,49,49)
		var over := hot(r,"champion/%d"%m.id,m.name)
		portrait(m.portrait,r)
		frame(r,GOLD if over or current.member==m.id else EDGE,current.member==m.id)
	rule(294,686,1012,true)
	var note := "With no oath, you risk no extra morale."
	if ui.pledge:
		note = "Breaking your oath costs %d morale, even on retreat."%current.penalty
	tx(note,294,749,19,CORAL if ui.pledge else MUTED,strong,547)
	button(Rect2(872,711,434,65),"sign","Swear oath and fight" if ui.pledge else "Fight without an oath","battle",true,true,"",23)
