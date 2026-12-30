extends "res://canvas.gd"
const TILES := {
	"high":["High ground","3 AP to climb. +10 to hit targets below you."],
	"plain":["Open ground","2 AP per hex. Leaving an enemy’s reach costs 1 extra AP."],
	"rock":["Rocks","Impassable. Blocks arrows and spear thrusts."],
	"mud":["Mud","3 AP per hex of mud."],
	"cover":["Cover","Enemy archers take −20 to hit with standard shots."],
}

func _draw():
	begin()
	var u:Dictionary = f.units[ui.actor]
	var playing:bool = ui._can_order()
	panel(Rect2(1190,78,410,822))
	line(1190,78,1190,900,BRASS,2)
	line(1194,78,1194,900,EDGE)
	portrait(u.portrait,Rect2(1219,108,102,102))
	frame(Rect2(1219,108,102,102),GOLD)
	var enemy_turn := f.turn==1
	tx("ENEMY TURN" if enemy_turn else "YOUR TURN",1344,127,15,CORAL if enemy_turn else MINT,small)
	tx(u.name,1343,164,32,PALE,title,228)
	tx("%s   ·   Level %d"%[u.weapon_name,u.level],1344,197,18,MUTED,strong,231)
	hot(Rect2(1217,102,362,156),"battle_gear","",false)
	for i in 3:
		var x := 1233+123*i
		icon(["hp","armor","morale"][i],x,241,23)
		tx(["%d/%d"%[u.hp,u.max_hp],str(u.armor),str(u.morale)][i],x+20,248,19,PALE,strong)
	tx("ORDERS   ·   AP",1220,293,14,GOLD,small)
	hot(Rect2(1217,265,362,43),"battle_ap","",false)
	for i in 6:
		var x := 1403+30*i
		if i>=u.max_ap:
			line(x-5,287,x+5,287,CORAL,2)
			continue
		lozenge(x,287,11,EDGE)
		lozenge(x,287,8,GOLD if i<u.ap else INK)
	var actions := f.actions(ui.actor)
	for i in 3:
		var a:Dictionary = actions[i]
		var r := Rect2(1220,318+i*63,350,52)
		var enabled:bool = a.enabled and playing
		var over := hot(r,a.key,a.desc,enabled)
		var on:bool = ui.order==a.key and enabled
		panel(r,Color("305451") if on else (Color("3a4037") if over else Color("272c29")),Color("132423") if on else INK)
		frame(r,GOLD if on or over else EDGE)
		icon([u.weapon,"star","armor"][i],1246,r.position.y+26,25,Color.WHITE if enabled else Color("928a79"))
		tx(a.name,1272,r.position.y+33,20,PALE if enabled else MUTED,strong,175)
		tx("%d AP"%a.cost,1442,r.position.y+33,18,GOLD if enabled else MUTED,strong,64,R)
		tx(["Q","W","E"][i],1532,r.position.y+32,14,MUTED,small)
	_inspect(u)
	button(Rect2(1220,696,350,53),"retreat","Retreat","move",false,playing,"You lose 7 morale, plus the penalty for any oath you break.")
	rule(1219,769,350,true)
	button(Rect2(1220,793,350,81),"end","Enemy turn" if enemy_turn else "End turn","arrow",true,playing,"Let the enemy act. Unspent AP are lost.  [Space]",23)
	_lineup()

func _inspect(u:Dictionary):
	rule(1220,514,350,true)
	var cell:Vector2i = ui.board.hover_cell(ui.mouse)
	var target := f.unit_at(cell)
	if ui.order=="swap":
		tx("Swap positions",1220,553,22,GOLD,title)
		para("Click another ally to swap positions. Swap freely before your first order. Right-click to cancel.",1220,585,348,18)
	elif ui.hover in ["battle_gear","battle_ap","inspect"]:
		tx(u.weapon_name,1220,553,22,GOLD,title,350)
		tx("%d accuracy   ·   %d defense   ·   %d ward"%[u.skill,u.defense,u.ward],1220,585,17,TEXT,strong,350)
		tx("%d%% critical   ·   %d%% armor penetration"%[u.crit,f.penetration(u)],1220,613,17,TEXT,strong,350)
		tx("%d weight   ·   %d / %d AP   ·   +%d health per round"%[u.weight,u.ap,u.max_ap,u.mend],1220,641,17,TEXT,strong,350)
		tx("Over 25 weight costs 1 AP. Over 35 costs 2.",1220,671,16,MUTED,body,350)
	elif ui.hover in ["attack","skill","guard"]:
		var a := f.actions(u.id)[["attack","skill","guard"].find(ui.hover)]
		tx(a.name,1220,553,22,GOLD,title)
		para(a.desc,1220,585,348,18)
		if ui.hover=="guard" and u.ward>0:
			tx("Ward prevents up to %d more damage per hit."%u.ward,1220,674,16,MINT,strong,348)
		elif ui.hover!="guard":
			tx("%d%% critical   ·   %d%% armor penetration"%[u.crit,f.penetration(u,ui.hover=="skill")],1220,674,17,MINT,strong,348)
	elif f.turn==1:
		tx("Enemy orders",1220,555,22,CORAL,title)
		para(f.log.back(),1220,592,350,18)
	elif target>=0:
		var v := f.units[target]
		portrait(v.portrait,Rect2(1221,535,54,54))
		frame(Rect2(1221,535,54,54))
		tx(v.name+("   ·   Guard" if v.guard else ""),1291,556,21,CORAL if v.team else MINT,title,278)
		tx("%d health   ·   %d armor   ·   %d morale"%[v.hp,v.armor,v.morale],1291,585,17,TEXT,strong,283)
		if v.team:
			var info := f.preview(u.id,ui.order,cell)
			if info.ok:
				tx("%d%% to hit    ·    %d damage    ·    %d AP"%[info.chance,info.damage,info.cost],1220,616,19,GOLD,strong,354)
				var split := "%d health  ·  %d armor"%[info.hp_loss,info.armor_loss]
				if info.crit:
					split += "  ·  %d%% crit for %d"%[info.crit,info.critical.damage]
				tx(split,1220,640,17,TEXT,strong,354)
				para(info.desc,1220,663,354,15,MUTED,body,1.18)
			else: tx(info.reason,1220,626,19,CORAL,strong,350)
		else:
			var terrain:String = f.tiles[cell]
			tx("%s   ·   %s   ·   %d/%d AP"%[v.weapon_name,TILES[terrain][0],v.ap,v.max_ap],1220,622,18,GOLD,strong,350)
			tx("%d%% crit   ·   %d%% pierce   ·   %d ward   ·   %d mend"%[v.crit,f.penetration(v),v.ward,v.mend],1220,650,16,TEXT,strong,350)
			tx("Select with a click or press %d."%(v.id+1),1220,676,16,MUTED)
	elif cell in f.tiles:
		var terrain:String = f.tiles[cell]
		var data:Array = TILES[terrain]
		var info := f.preview(u.id,"move",cell)
		icon(terrain if terrain!="plain" else "move",1231,546,24)
		tx(data[0],1256,553,21,PALE,title)
		para(data[1],1220,587,350,18)
		tx(info.desc,1220,655,19,MINT if info.ok else MUTED,strong)
	else:
		var info := f.actions(u.id)[1 if ui.order=="skill" else 0]
		tx(info.name,1220,552,22,GOLD,title)
		para(info.desc,1220,583,350,18)
		para("Click a teal hex to move or an enemy outlined in red to attack.",1220,643,350,16,MUTED)

func _lineup():
	panel(Rect2(0,742,1190,158))
	line(0,742,1190,742,BRASS,2)
	line(0,746,1190,746,EDGE)
	tx("THE GREY WOLVES",26,778,15,GOLD,small,164)
	tx("Select with 1–6 or Tab",204,778,16,MUTED,strong,213)
	var current := f.units[ui.actor]
	button(Rect2(431,750,122,35),"inspect","Inspect","armor",false,ui._can_order() and current.alive,"View %s’s equipped gear."%current.name,17)
	if ui.replace_slot:
		button(Rect2(566,750,211,35),"swap","Cancel swap" if ui.order=="swap" else "Swap positions","move",false,ui._can_order(),"Swap two fighters before your first order.",17)
	var step := minf(141,754.0/g.roster.size())
	for i in g.roster.size():
		var u := f.units[i]
		var r := Rect2(27+i*step,795,step-12,86)
		var over := hot(r,"unit/%d"%i,"%s   ·   %s   ·   %d health   ·   %d/%d AP"%[u.name,u.weapon_name,u.hp,u.ap,u.max_ap],u.alive and ui._can_order())
		var active:bool = i==ui.actor
		draw_rect(r,Color("254441") if active else INK)
		portrait(u.portrait,Rect2(r.position+Vector2(2,2),Vector2(82,82)),Color.WHITE if u.alive and (u.ap>=2 or f.turn) else Color("75716a"))
		frame(r,GOLD if active or over else EDGE,active)
		if ui.board.rearmed(u):
			draw_circle(r.position+Vector2(14,14),11,GOLD,true,-1,true)
			tx(str(i+1),r.position.x+4,r.position.y+19,15,INK,strong,20,C)
		for j in u.max_ap:
			lozenge(r.end.x-15,r.position.y+12+j*12,4.7,GOLD if u.ap>j else Color("544c3d"))
		bar(r.position.x+3,872,80,6,u.hp,u.max_hp)
		if not u.alive: icon("skull",r.position.x+42,837,36)
	line(798,770,798,875,EDGE)
	if g.oath!="none":
		var oath := g.current_oath()
		icon("fame",834,777,21)
		var status := ""
		var broken := false
		match g.oath:
			"champion":
				for member in f.units:
					if member.team==0 and member.party_id==oath.member:
						status = "%s   ·   %d/1 kills"%[member.name,mini(1,member.kills)]
						if member.kills: status = member.name+"   ·   Keep alive"
						broken = not member.alive
			"swift":
				status = "Round %d/%d"%[f.round_no,oath.limit]
				broken = f.round_no>oath.limit
			"mercy":
				var alive := 0
				for member in f.units:
					if member.team==0 and member.alive: alive+=1
				status = "%d/%d standing"%[alive,g.roster.size()]
				broken = alive<g.roster.size()
		tx(oath.name,855,783,17,GOLD,strong,130)
		tx("Oath failed" if broken else status,986,783,16,CORAL if broken else PALE,strong,181,R)
	else:
		icon("book",835,778,23)
		tx("BATTLE LOG",859,784,14,GOLD,small)
	for i in mini(3,f.log.size()):
		tx(f.log[-i-1],826,816+i*28,17,TEXT if i==0 else MUTED,body,341)
	hot(Rect2(814,760,364,130),"log",g.current_oath().desc if g.oath!="none" else "Open the full battle log.")
