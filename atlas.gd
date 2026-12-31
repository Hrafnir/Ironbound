extends "res://canvas.gd"
const Strategy = preload("res://strategy.gd")
const WORLD := preload("res://art/map.png")
const MAPS := [WORLD,preload("res://art/highlands.png"),preload("res://art/tidelands.png")]
const MAP := Rect2(0,78,1190,664)
const PLACES := [
	Vector2(571,469),Vector2(188,291),Vector2(167,596),Vector2(665,230),Vector2(874,649),Vector2(1037,259),
	Vector2(238,327),Vector2(571,300),Vector2(928,373),Vector2(357,559),Vector2(916,620),
	Vector2(238,294),Vector2(643,354),Vector2(964,320),Vector2(309,599),Vector2(797,593)]
const NAMES := ["Easy","Moderate","Hard","Dangerous","Deadly"]
var pace := 0
var last_path := []

func default_site(region:int) -> int:
	var current:int = g.strategy.position
	if Strategy.province(current)==region: return current
	if region==0 and g.strategy.freight!=-1: return Strategy.POSTS[g.strategy.freight-6].delivery
	var nearest:int = Strategy.FIRST[region]
	for i in range(nearest+1, Strategy.FIRST[region+1]):
		if g.travel_days(i) < g.travel_days(nearest): nearest = i
	return nearest

func _draw():
	begin()
	var region := Strategy.province(ui.place)
	var plan := Strategy.route(g,ui.place,pace)
	draw_texture_rect(MAPS[region],MAP,false)
	draw_rect(MAP,Color("17150e0d"))
	grad(Rect2(0,77,1190,96),Color("080b10be"),Color.TRANSPARENT)
	grad(Rect2(0,631,1190,111),Color.TRANSPARENT,Color("06090bd0"))
	grad(Rect2(1100,78,90,664),Color.TRANSPARENT,Color("07090799"),true)
	grad(Rect2(0,78,64,664),Color("05030282"),Color.TRANSPARENT,true)
	_wind(region)
	if plan or ui.travel_left > 0:
		_route(last_path if ui.travel_left>0 else plan.path,region)
	for i in range(Strategy.FIRST[region],Strategy.FIRST[region+1]):
		_pin(i)
	_compass(Vector2(1115,662))
	_tabs(region)
	_ledger()
	_roster()
	_info(plan,region)

func _tabs(region:int):
	var current := Strategy.province(g.strategy.position)
	for i in 3:
		var x := 309+i*193
		var r := Rect2(x,91,186,42)
		var label:String = Strategy.PROVINCES[i]
		var tip := "Show "+label+"  ·  "
		tip += "Your company is here." if current==i else ("Six towns with paid contracts." if i==0 else "Five posts offer services and lasting pacts.")
		var over := hot(r,"province/%d"%i,tip)
		draw_rect(r.grow(2),INK)
		panel(r,Color("2d5047") if region==i else Color("373831"),Color("142f2d") if region==i else INK)
		frame(r,GOLD if over or region==i else BRASS)
		if region==i:
			line(x+7,130,x+179,130,GOLD)
			lozenge(x+93,133,5,GOLD)
		var offset := 0
		if i==current:
			draw_texture_rect(WOLF,Rect2(x+11,97,30,30),false)
			offset = 26
		tx(label,x+offset,119,21,PALE if region==i or over else TEXT,title,186-offset,C,true)

func _ledger():
	if ui.toast_left>0: return
	var s:Dictionary = g.strategy
	var r := Rect2(24,687,1007,41)
	draw_rect(r,Color("101613ef"))
	frame(r,BRASS)
	icon("crown",48,707,21)
	tx("PACTS  %d / 3"%s.pacts.size(),68,713,14,GOLD,small,110)
	var x := 195
	if not s.pacts:
		tx("Explore the Highlands and Tidelands to forge pacts.",x,714,17,TEXT,strong,413)
	for i in s.pacts:
		var post:Dictionary = Strategy.site(g,i)
		var over := hot(Rect2(x,688,137,39),"site/%d"%i,post.effect+". Visit to release this pact.")
		if over: draw_rect(Rect2(x,688,137,39),Color("394538"))
		line(x,696,x,719,EDGE)
		tx(post.name,x+7,714,17,PALE if over else MINT,strong,123,C)
		x += 137
	line(620,696,620,719,BRASS)
	if s.freight!=-1:
		var dest:int = Strategy.POSTS[s.freight-6].delivery
		var over := hot(Rect2(622,688,405,39),"site/%d"%dest,"Show the delivery town. Arrive on time to collect payment.")
		icon("shop",645,707,21)
		tx(Strategy.cargo(g),666,714,17,PALE if over else GOLD,strong,349)
	elif s.drill!=-1:
		icon("battle",645,707,21)
		tx(Strategy.POSTS[s.drill-6].benefit,666,714,17,MINT,strong,349)
	else:
		tx("Frontier posts discovered",640,714,17,MUTED,strong,285)
		tx("%d / 10"%s.seen.size(),922,714,17,GOLD,strong,89,R)

func _wind(region:int):
	var chimneys := [[Vector2(488,337),Vector2(528,303),Vector2(184,182),Vector2(905,511),Vector2(151,472)],
		[Vector2(571,217),Vector2(926,290),Vector2(357,476)],[Vector2(310,515),Vector2(960,242)]]
	for chimney in chimneys[region]:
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

# Draw every leg visible on this chart. A path from another province enters
# at the edge closest to its pass or harbour instead of crossing unrelated pins.
func _route(path:Array,region:int):
	if path.size()<2: return
	var points:Array[Vector2] = []
	for i in path:
		if Strategy.province(i)!=region: continue
		if points.is_empty() and i!=path[0]:
			var first:Vector2 = PLACES[i]
			var side := 14 if first.x<595 else 1176
			points.append(Vector2(side,clampf(first.y+98,220,649)))
		points.append(PLACES[i])
	var legs := points.size()-1
	for n in legs:
		var a := points[n]
		var b := points[n+1]
		var axis := (b-a).normalized().orthogonal()
		var steps := maxi(2,int(a.distance_to(b)/15))
		for i in range(1,steps):
			var t := (i+fmod(clock*1.1,1))/steps
			var point := a.lerp(b,t)+axis*sin(t*PI)*34
			draw_circle(point,4,Color("331e16cd"),true,-1,true)
			draw_circle(point,2.6,Color("ffe6a1"),true,-1,true)
	if ui.travel_left>0 and legs>0:
		var travel:float = (1.0-ui.travel_left)*legs
		var index := clampi(floori(travel),0,legs-1)
		var a := points[index]
		var b := points[index+1]
		var t := travel-index
		var pos := a.lerp(b,t)+(b-a).normalized().orthogonal()*sin(t*PI)*34
		draw_texture_rect(WOLF,Rect2(pos-Vector2(23,45),Vector2(46,46)),false)

func _pin(i:int):
	var p:Vector2 = PLACES[i]
	var s:Dictionary = Strategy.site(g,i)
	var here:bool = g.strategy.position==i
	var sel:bool = ui.place==i
	var locked := i==5 and g.fame<60
	var w := roundf(title.get_string_size(s.name,L,-1,22).x)+64
	var over := hot(Rect2(p.x-maxf(98,w/2),p.y-103,maxf(196,w),128),"site/%d"%i,s.desc)
	var edge := GOLD if sel or over else (MINT if i in g.strategy.pacts else Color("af9265"))
	var r := Rect2(p.x-w/2,p.y-20,w,40)
	if here and ui.travel_left<=0:
		var top:Vector2 = p+Vector2(0,-111 if i==0 else (-72 if i==3 else -89))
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
	var mark:String = "lock" if locked else ("pin" if here else s.get("icon","battle"))
	if i in g.strategy.pacts: mark = "crown"
	icon(mark,r.position.x+23,p.y,21)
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
			var over := hot(r,"recruit","See who is available for hire in %s."%Strategy.here(g))
			draw_rect(r,Color("262b26") if over else Color("111514"))
			frame(r,GOLD if over else EDGE)
			icon("plus",r.get_center().x,822,25)
			tx("Recruit",x,863,19,GOLD if over else TEXT,strong,r.size.x,C)
			continue
		var member:Dictionary = g.roster[i]
		var over := hot(r,"hero/%d"%i,"Inspect %s, upgrade equipment and choose talents."%member.name)
		var show:bool = member.points>0 or member.training.points>0 or member.training.origin<0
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

func _info(plan:Dictionary,region:int):
	var i:int = ui.place
	var s:Dictionary = Strategy.site(g,i)
	var here := plan.is_empty()
	var left := 1220
	panel(Rect2(1190,78,410,822),Color("252b29"),Color("121718"))
	var art := Rect2(1190,78,410,185 if here else 150)
	if i<6:
		scene_art(i,art)
	else:
		var scale_xy:Vector2 = MAPS[region].get_size()/MAP.size
		var center:Vector2 = PLACES[i]-Vector2(0,161)
		var size_px := art.size*0.82
		var src := Rect2((center-size_px*0.5)*scale_xy,size_px*scale_xy)
		draw_texture_rect_region(MAPS[region],art,src)
	var shift := 0 if here else -42
	grad(Rect2(1190,136+shift,410,132),Color.TRANSPARENT,Color("222826"))
	grad(Rect2(1190,264+shift,410,64),Color("222826"),Color.TRANSPARENT)
	line(1190,78,1190,900,BRASS,2)
	line(1194,78,1194,900,Color("a57c4060"))
	icon("pin" if here else "move",left+9,229+shift,21)
	var label := "CURRENT LOCATION" if here else "FROM "+Strategy.here(g).to_upper()
	tx(label,left+30,235+shift,14,PALE,small,315,L,true)
	tx(s.name,left,281+shift,42,PALE,title,350,L,true)
	var group:String = s.faction if i<6 else Strategy.PROVINCES[region]
	tx("%s   ·   %s"%[s.type,group],left,311+shift,19,GOLD,strong,350)
	rule(left,328+shift,350,true)
	if i<6: _contract(i,here)
	else: _post(i,s,here)
	if not here: _journey(s,plan)
	rule(left,676,350)
	tx("IN "+Strategy.here(g).to_upper(),left,709,14,GOLD,small,350)
	button(Rect2(left,725,169,52),"supplies","Trade","shop",false,true,"Buy rations or hire a mercenary.")
	button(Rect2(1401,725,169,52),"camp","Camp","camp",false,true,"Rest for a day and heal your wounds.")
	var goal_over := hot(Rect2(left,797,350,89),"log","Read the chronicle and check your faction bonuses.")
	rule(left,797,350)
	icon("fame",left+11,830,23)
	tx("CAMPAIGN",left+34,836,14,PALE if goal_over else GOLD,small)
	tx(g.goal(),left,868,18,PALE if goal_over else TEXT,strong,350)

func _contract(i:int,here:bool):
	var job := g.contract(i)
	var diff:int = job.difficulty
	var start := 365 if here else 312
	icon("quill",1230,start-6,23)
	tx("CONTRACT",1253,start,14,GOLD,small)
	tx(NAMES[diff-1],1434,start,16,GOLD if diff<3 else CORAL,strong,135,R)
	tx(job.name,1220,start+(43 if here else 35),30 if here else 27,PALE,title,354)
	para(job.desc,1220,start+(78 if here else 61),352,19 if here else 17,TEXT,body,1.23)
	var y := 540 if here else 446
	coins(1234,y,job.reward+(25 if 11 in g.strategy.pacts else 0))
	icon("fame",1405,y-7,24)
	tx("+%d renown"%job.fame,1426,y,19,GOLD,strong,149)
	if here:
		button(Rect2(1220,564,350,60),"start","Take contract" if job.available else job.reason,"battle" if job.available else "lock",true,job.available,"Review the terms before battle. Fighting takes one day.",23)
		var shortfall := g.gold<g.wages() or g.food<g.roster.size()
		tx("1 day    ·    %d gold    ·    %d rations"%[g.wages(),g.roster.size()],1220,655,17,CORAL if shortfall else MUTED,strong,350,C)
		if g.strategy.drill!=-1:
			tx(Strategy.POSTS[g.strategy.drill-6].benefit,1220,503,17,MINT,strong,350)

func _post(i:int,s:Dictionary,here:bool):
	var pledged:bool = i in g.strategy.pacts
	if not here:
		icon(s.icon,1231,306,22)
		var state := "PACT ACTIVE" if pledged else ("VISITED" if i in g.strategy.seen else "FIRST VISIT   +2 RENOWN")
		tx(state,1253,312,14,MINT if pledged else GOLD,small,314)
		tx(s.pledge,1220,345,22,PALE,title,266)
		if not pledged: tx("%d gold"%s.cost,1487,345,17,GOLD,strong,83,R)
		tx(s.effect,1220,370,17,TEXT,strong,350)
		tx(s.service,1220,409,22,PALE,title,266)
		tx("%d gold"%s.fee,1487,409,17,GOLD,strong,83,R)
		tx(s.benefit,1220,434,17,TEXT,strong,350)
		return
	para(s.desc,1220,359,350,17,TEXT,body,1.19)
	for choice in 2:
		var y := 425+choice*130
		var why := Strategy.reason(g,i,choice)
		var active := pledged and choice==0
		var cost:int = s.fee if choice else s.cost
		var name_text:String = s.service if choice else ("Release pact" if active else s.pledge)
		var head := "SERVICE" if choice else ("PACT ACTIVE" if active else "PACT   ·   %d / 3"%g.strategy.pacts.size())
		tx(head,1220,y,14,MINT if active else GOLD,small)
		if not active: tx("%d gold"%cost,1450,y,17,GOLD,strong,120,R)
		tx(s.benefit if choice else s.effect,1220,y+28,17,TEXT,strong,350)
		var tip := "Holds a pact slot until you return to release it. No daily fee."
		if active: tip = "End this benefit and free a slot. The original price is not refunded."
		if choice:
			tip = "Leave a bond and reach the town by the deadline. The listed payout includes your bond." if "delivery" in s else "Available once every four days. Only one preparation can be taken into battle."
		button(Rect2(1220,y+43,350,50),"post/%d"%choice,why if why else name_text,"crown" if not choice else s.icon,not choice and not active,not why,tip,20)

func _journey(s:Dictionary,plan:Dictionary):
	rule(1220,460,350)
	var days:int = plan.days
	tx("%d %s"%[days,"DAY" if days==1 else "DAYS"],1220,488,15,GOLD,small)
	tx("%d%% ambush"%plan.risk,1370,488,17,CORAL if plan.risk else MINT,strong,200,R)
	var tips := ["Normal march. Recover %d health each day with provisions."%(9 if 14 in g.strategy.pacts else 4),
		"Pay extra for safe passage. Includes the guide’s fee in the total below.",
		"March one day faster (minimum one), on half rations. No healing and higher ambush risk."]
	for m in 3:
		var r := Rect2(1220+119*m,501,112,38)
		button(r,"pace/%d"%m,Strategy.PACES[m],"",pace==m,true,tips[m],17)
	var cost := "%d gold   ·   %d rations"%[plan.gold,plan.food]
	if plan.short: cost += "   ·   Shortfall"
	tx(cost,1220,565,18,CORAL if plan.short else TEXT,strong,350,C)
	var via := PackedStringArray()
	for n in plan.path.slice(1,-1): via.append(Strategy.site(g,n).name)
	var detail := "Via "+", ".join(via) if via else ("No healing" if not plan.healing else "+%d health per day"%plan.healing)
	if plan.short: detail = "Short supplies or pay will cost morale"
	elif g.strategy.freight!=-1 and g.day+days>g.strategy.deadline: detail = "Cargo will expire during this journey"
	tx(detail,1220,589,16,MUTED if detail.begins_with("Via ") else GOLD,strong,350,C)
	var afford:bool = g.gold >= plan.toll
	var tip := "Ambushes cost 8 health each and 6 morale. Each day without food or pay costs 15 morale per shortage."
	button(Rect2(1220,603,350,56),"travel","Travel to "+s.name if afford else "Cannot afford escort","move",true,afford,tip,21)
