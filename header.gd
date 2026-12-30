extends "res://canvas.gd"

func _draw():
	begin()
	panel(Rect2(0,0,1600,78),Color("242825"),Color("121716"))
	rule(0,74,1600)
	line(0,77,1600,77,BRASS,1.5)
	grad(Rect2(0,78,1600,12),Color("0b08087f"),Color.TRANSPARENT)
	var banner := PackedVector2Array([Vector2(22,-3),Vector2(91,-3),Vector2(91,64),Vector2(57,94),Vector2(22,64),Vector2(22,-3)])
	draw_colored_polygon(banner,Color("152f32"))
	draw_polyline(banner,BRASS,2,true)
	draw_texture_rect(WOLF,Rect2(25,6,63,64),false)
	tx("IRONBOUND",111,48,31,PALE,title,235,L,true)
	if ui.in_battle:
		var job := g.contract(g.location)
		tx(job.name,400,47,27,PALE,title,300)
		icon("battle",371,38,28)
		tx("ROUND  %d"%f.round_no,735,45,18,GOLD,small)
		tx(f.objective,914,45,19,TEXT,strong,389)
	else:
		var stats := [
			["day","DAY",str(g.day),"Travel, rest and battles all use time, gold and rations."],
			["coin","GOLD",str(g.gold),"You pay the company %d gold in wages each day."%g.wages()],
			["food","RATIONS",str(g.food),"One ration per mercenary each day. Days of food left · %d"%(g.food/maxi(g.roster.size(),1))],
			["morale","MORALE",str(g.morale),"Morale affects accuracy. The company disbands if morale reaches zero."],
			["fame","RENOWN",str(g.fame)+" / 60" if g.fame < 60 else str(g.fame),g.goal()+"."]]
		for i in stats.size():
			var x := 355+i*186
			var stat = stats[i]
			var over := hot(Rect2(x,4,179,68),["log","supplies","supplies","help","log"][i],stat[3])
			if over: grad(Rect2(x,0,179,74), Color.TRANSPARENT,Color("d8ab5b22"))
			line(x,18,x,56,Color("625543"))
			icon(stat[0],x+47,37,35)
			tx(stat[1],x+77,27,13,GOLD,small)
			var low:bool = (i==1 and g.gold < g.wages()) or (i==2 and g.food < g.roster.size()) or (i==3 and g.morale<25)
			tx(stat[2],x+77,57,26,CORAL if low else PALE,title)
	for i in 4:
		var x := 1354+i*62
		var k:String = ["log","audio","help","menu"][i]
		var a := hot(Rect2(x-25,10,50,55),k,["Battle log" if ui.in_battle else "Chronicle and reputation","Toggle sound  [M]","How to play  [H]","Game menu  [Esc]"][i])
		if a: draw_circle(Vector2(x,37),22,Color("4c4130"))
		if i==2:
			draw_arc(Vector2(x,37),12,0,TAU,40,GOLD,1.8,true)
			tx("?",x-13,44,20,GOLD,title,26,C)
		else:
			icon(["book","silent" if ui.muted else "sound","","menu"][i],x,37,28)
	line(1307,18,1307,56,EDGE)
