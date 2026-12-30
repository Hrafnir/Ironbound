extends "res://canvas.gd"
const WORLD := preload("res://art/map.png")
const MAP := Rect2(0,78,1190,664)
const PLACES := [Vector2(571,469),Vector2(188,291),Vector2(167,596),Vector2(665,230),Vector2(874,649),Vector2(1037,259)]
const NAMES := ["Easy","Moderate","Hard","Dangerous","Deadly"]

func _draw():
	begin()
	draw_texture_rect(WORLD,MAP,false)
	draw_rect(MAP,Color("17150e0d"))
	grad(Rect2(0,77,1190,76),Color("080b10aa"),Color.TRANSPARENT)
	grad(Rect2(0,661,1190,81),Color.TRANSPARENT,Color("06090bc9"))
	grad(Rect2(1100,78,90,664),Color.TRANSPARENT,Color("07090799"),true)
	grad(Rect2(0,78,64,664),Color("05030282"),Color.TRANSPARENT,true)
	_wind()
	if ui.place != g.location or ui.travel_left > 0:
		_route()
	for i in PLACES.size():
		_pin(i)
	_compass(Vector2(1115,662))
	_roster()
	_info()

func _wind():
	# Smoke drifts from the chimneys, and ravens circle above the ridge.
	for chimney in [Vector2(488,337),Vector2(528,303),Vector2(184,182),Vector2(905,511),Vector2(151,472)]:
		for i in 8:
			var t := fmod(clock*0.24 + i/8.0 + chimney.x,1.0)
			var p:Vector2 = chimney + Vector2(25*t+sin(8*t+clock+chimney.y)*t*7,-54*t)
			draw_texture_rect(ui.glow,Rect2(p-Vector2.ONE*(8+18*t),Vector2.ONE*(16+36*t)),false,Color(0.98,0.96,0.9,(1-t)*0.4))
	for i in 6:
		var th := clock*0.25 + i*0.15
		var p := Vector2(857+cos(th)*111+i*5,173+sin(th)*44+sin(i*4.2)*14)
		var wing := 3*sin(clock*4.8+i*2.75)
		var v := Vector2(5,wing)
		draw_polyline(PackedVector2Array([p-v,p+Vector2(0,1.8),p+Vector2(5,-wing)]),Color("191912"),1.85,true)

func _route():
	var a:Vector2 = PLACES[ui.travel_from if ui.travel_left>0 else g.location]
	var b:Vector2 = PLACES[ui.place]
	var axis := (b-a).normalized().orthogonal()
	var steps := int(a.distance_to(b)/15)
	for i in range(1, steps):
		var t := (i+fmod(clock*1.1,1))/steps
		var point := a.lerp(b,t)+axis*sin(t*PI)*49
		draw_circle(point,4,Color("331e16cd"),true,-1,true)
		draw_circle(point,2.6,Color("ffe6a1"),true,-1,true)
	if ui.travel_left>0:
		var t:float = 1.0-ui.travel_left
		var pos := a.lerp(b,t)+axis*sin(t*PI)*49
		draw_texture_rect(WOLF,Rect2(pos-Vector2(23,45),Vector2(46,46)),false)

func _pin(i:int):
	var p:Vector2 = PLACES[i]
	var s:Dictionary = g.sites[i]
	var here := g.location==i
	var sel:bool = ui.place==i
	var locked := i==5 and g.fame<60
	var w := roundf(title.get_string_size(s.name,L,-1,22).x)+64
	var over := hot(Rect2(p.x-maxf(98,w/2),p.y-103,maxf(196,w),128),"site/%d"%i,s.desc)
	var edge := GOLD if sel or over else Color("af9265")
	var r := Rect2(p.x-w/2,p.y-20,w,40)
	if here and ui.travel_left<=0:
		var top:Vector2 = p+Vector2(0,-111 if i==0 else -89)
		line(top.x,top.y+14,p.x,p.y-22,INK,4)
		line(top.x,top.y+14,p.x,p.y-22,GOLD,1.6)
		draw_texture_rect(ui.glow,Rect2(top-Vector2(55,51),Vector2(110,110)),false,Color(1,.79,.3,0.54+0.23*sin(clock*2)))
		draw_texture_rect(WOLF,Rect2(top-Vector2(27,21),Vector2(54,54)),false)
	else:
		lozenge(p.x,p.y-23,9,INK)
		lozenge(p.x,p.y-23,6,edge)
	var bg := Color("131815f5")
	if sel: bg = Color("1c4040")
	if over: bg = bg.lightened(0.11)
	if sel:
		draw_rect(r.grow(4),Color("2b1c14"))
		draw_rect(r.grow(3),GOLD,false,1.5)
	draw_rect(Rect2(r.position+Vector2(0,3),r.size).grow(2),Color("170f0b96"))
	draw_rect(r,bg)
	frame(r,edge)
	for x in [r.position.x,r.end.x]: lozenge(x,p.y,4,edge)
	icon("lock" if locked else ("pin" if here else "battle"),r.position.x+23,p.y,21)
	tx(s.name,r.position.x+41,p.y+7,22,Color("ffe5a4") if sel else PALE,title,w-52,L,true)

func _compass(p:Vector2):
	draw_circle(p,34,Color("17171293"),true,-1,true)
	for n in [28,32]: draw_arc(p,n,0,TAU,80,Color("d9bc85"),1.1,true)
	for i in 32:
		var v := Vector2.UP.rotated(i*TAU/32.0)
		line(p.x+v.x*26,p.y+v.y*26,p.x+v.x*29,p.y+v.y*29,GOLD)
		if i%4==0:
			var end := p+v*(39 if i%8==0 else 22)
			var side := v.orthogonal()*6
			draw_colored_polygon(PackedVector2Array([end,p+side,p]),Color("472f1d"))
			draw_colored_polygon(PackedVector2Array([end,p-side,p]),PALE)
			draw_polyline(PackedVector2Array([p+side,end,p-side]),BRASS,1,true)
	draw_circle(p,4,GOLD)
	tx("N",p.x-15,p.y-44,17,PALE,title,30,C,true)

func _roster():
	panel(Rect2(0,742,1190,158))
	line(0,742,1190,742,BRASS,2)
	line(0,746,1190,746,EDGE)
	tx("The Grey Wolves",26,778,25,PALE,title)
	tx("%d / 6"%g.roster.size(),263,777,17,GOLD,strong)
	rule(331,769,145,true)
	button(Rect2(502,751,220,37),"inventory","Inventory    [ I ]","armor",false,true,"Compare gear, visit the merchant and equip the company.",17)
	rule(749,769,128,true)
	icon("coin",933,770,21)
	tx("Wages   %d gold per day"%g.wages(),954,777,17,MUTED,strong,215,R)
	var total := mini(g.roster.size()+1,6)
	var step := 1150.0/maxi(4,total)
	for i in total:
		var x := roundf(25+step*i)
		var r := Rect2(x,793,floorf(step)-11,90)
		if i==g.roster.size():
			var over := hot(r,"recruit","See who is available for hire in %s."%g.sites[g.location].name)
			draw_rect(r,Color("262b26") if over else Color("111514"))
			frame(r,GOLD if over else EDGE)
			icon("plus",r.get_center().x,822,25)
			tx("Recruit",x,863,19,GOLD if over else TEXT,strong,r.size.x,C)
			continue
		var member:Dictionary = g.roster[i]
		var over := hot(r,"hero/%d"%i,"Inspect %s, upgrade equipment and choose talents."%member.name)
		var show:bool = member.points>0
		panel(r,Color("3b433a") if over else Color("2c302b"),Color("171b1b"))
		frame(r,GOLD if over or show else EDGE)
		var size_px := 86 if total<6 else 75
		portrait(member.portrait,Rect2(x+2,795,size_px,86))
		line(x+size_px+2,795,x+size_px+2,881,EDGE)
		var left := x+size_px+12
		var width := r.end.x-left-10
		tx(member.name,left,822,22,PALE,title,width-12 if show else width)
		if show: icon("star",r.end.x-13,809,21)
		icon(member.weapon,left+9,845,19)
		tx("Level %d"%member.level,left+24,851,16,MUTED,strong,width-24)
		bar(left,863,width,7,member.hp,member.max_hp,Color("84b595") if member.hp>member.max_hp/3 else CORAL)

func _info():
	var i:int = ui.place
	var s:Dictionary = g.sites[i]
	var job := g.contract(i)
	var here := g.location==i
	var d := g.travel_days(i)
	var left := 1220
	panel(Rect2(1190,78,410,822),Color("252b29"),Color("121718"))
	scene_art(i,Rect2(1190,78,410,185))
	grad(Rect2(1190,135,410,131),Color.TRANSPARENT,Color("222826"))
	grad(Rect2(1190,263,410,64),Color("222826"),Color.TRANSPARENT)
	line(1190,78,1190,900,BRASS,2)
	line(1194,78,1194,900,Color("a57c4060"))
	icon("pin" if here else "move",left+9,229,21)
	tx("CURRENT LOCATION" if here else "%d %s AWAY"%[d,"DAY" if d==1 else "DAYS"],left+30,235,14,PALE,small,315,L,true)
	tx(s.name,left,281,42,PALE,title,350,L,true)
	tx("%s   ·   %s"%[s.type,s.faction],left,311,19,GOLD,strong)
	rule(left,332,350,true)
	icon("quill",left+10,361,23)
	tx("CONTRACT",left+33,367,14,GOLD,small)
	var diff:int = job.difficulty
	tx(NAMES[diff-1],1434,367,16,GOLD if diff<3 else CORAL,strong,135,R)
	tx(job.name,left,410,30,PALE,title,354)
	para(job.desc,left,445,352,19,TEXT)
	coins(left+14,540,job.reward)
	icon("fame",1405,533,24)
	tx("+%d renown"%job.fame,1426,540,19,GOLD,strong,149)
	if here:
		button(Rect2(left,564,350,60),"start","Take contract" if job.available else job.reason,"battle" if job.available else "lock",true,job.available,"Review the terms before battle. Fighting takes one day.",23)
	else:
		button(Rect2(left,564,350,60),"travel","Travel to "+s.name,"move",true,true,"A %d-day journey. Each mercenary can recover 4 health per day."%d,21)
	var days := maxi(d,1)
	var cost := "1 day" if days==1 else "2 days"
	var shortage := g.gold<g.wages()*days or g.food<g.roster.size()*days
	tx("%s    ·    %d gold    ·    %d rations"%[cost,g.wages()*days,g.roster.size()*days],left,655,17,CORAL if shortage else MUTED,strong,350,C)
	rule(left,676,350)
	tx("IN "+g.sites[g.location].name.to_upper(),left,709,14,GOLD,small)
	button(Rect2(left,725,169,52),"supplies","Trade","shop",false,true,"Buy rations or hire a mercenary.")
	button(Rect2(1401,725,169,52),"camp","Camp","camp",false,true,"Rest for a day and heal your wounds.")
	var goal_over := hot(Rect2(left,797,350,89),"log","Read the chronicle and check your faction bonuses.")
	rule(left,797,350)
	icon("fame",left+11,830,23)
	tx("CAMPAIGN",left+34,836,14,PALE if goal_over else GOLD,small)
	tx(g.goal(),left,868,18,PALE if goal_over else TEXT,strong,350)
