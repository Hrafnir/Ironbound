extends "res://overland.gd"
## One projection and one coordinate system for all six regions.
const FRONTIERS = preload("res://art/frontiers.png")
const TOWNS = preload("res://art/towns.png")
const RIDERS = preload("res://art/travelers.png")
const NAMES := ["Easy","Moderate","Hard","Dangerous","Deadly"]
const LIVERY := [Color("bc4135"),Color("437ebd"),Color("d39b37")]
const LIGHT := [Color("ffa18a"),Color("8acfff"),Color("ffd983")]
const KINDS := {"mercenary":"Mercenary company","bandit":"Bandits","caravan":"Trade caravan","army":"Field army"}
const CUTS := [Rect2(5,1,418,438),Rect2(449,1,400,438),Rect2(900,1,409,438),Rect2(1357,1,403,437),
	Rect2(4,465,411,413),Rect2(429,471,402,403),Rect2(835,464,534,411),Rect2(1371,504,398,372)]
var occupied := []
var names := []

func _draw():
	begin()
	occupied.assign([Rect2(16,87,1167,61),Rect2(13,679,1164,55)])
	names.clear()
	var shape := Rect2(world(MAP.position),MAP.size/zoom)
	_terrain(MAP,shape)
	draw_rect(MAP,Color("0c131a32" if zoom>=0.32 else "0c131a52"))
	if zoom<0.32: _provinces()
	var dusk := cos(TAU*(g.war.hour+fraction)/24.0)
	draw_rect(MAP,Color(0.04,0.10,0.22,0.16*maxf(0,dusk)))
	var plan := _plan() if not g.march.moving or not running else {}
	if g.march.moving: _road(g.march.path,GOLD)
	if plan and not (g.march.moving and g.march.dest==ui.place): _road(plan.path,PALE)
	var watched := _target()
	if watched and watched.route: _road(watched.route,Color("e98266"),watched.pos)
	for i in range(Geo.PLACES.size()-1,-1,-1): _town(i)
	_player()
	if _envoy_site()>=0: _place_dispatch(_envoy_site())
	for p in g.war.parties:
		if p.strength>0: _traveler(p)
	for item in names: _label(item)
	grad(Rect2(0,78,1190,112),Color("050a11b5"),Color.TRANSPARENT)
	grad(Rect2(0,629,1190,113),Color.TRANSPARENT,Color("070d10cf"))
	_controls()
	_roster()
	_sidebar(plan,watched)

# The names sit in gaps between settlements on the world view.
func _provinces():
	for pair in [[Vector2(-1600,-1140),"PINE MOOR"],[Vector2(1620,-1130),"FROSTMARCH"],
			[Vector2(-1620,638),"THE WESTROAD"],[Vector2(1450,654),"THE VALLEY"]]:
		var at := screen(pair[0])
		if not MAP.grow(-90).has_point(at): continue
		var w := small.get_string_size(pair[1],L,-1,19).x
		var a := Rect2(at-Vector2(w*0.5+30,18),Vector2(w+60,36))
		grad(Rect2(a.position,Vector2(a.size.x/2,36)),Color.TRANSPARENT,Color("081110d0"),true)
		grad(Rect2(at.x,at.y-18,a.size.x/2,36),Color("081110d0"),Color.TRANSPARENT,true)
		tx(pair[1],at.x-140,at.y+7,19,PALE,small,280,C,true)
		for x in [a.position.x+13,a.end.x-13]: lozenge(x,at.y,3,GOLD)
		occupied.append(a)

func _road(path:PackedVector2Array,c:Color,from:=Vector2.INF):
	if path.is_empty(): return
	var trail := PackedVector2Array()
	if from.is_finite(): trail.append(screen(from))
	for pos in path: trail.append(screen(pos))
	if trail.size()<2: return
	draw_polyline(trail,Color("211911a8"),4,true)
	draw_polyline(trail,Color(c,0.62),1.4,true)
	var carry := 8.0+fmod(clock*9,11)
	for n in range(1,trail.size()):
		var a := trail[n-1]
		var b := trail[n]
		var length := a.distance_to(b)
		while carry<length:
			var point := a.move_toward(b,carry)
			draw_circle(point,3.5,Color("281f13eb"),true,-1,true)
			draw_circle(point,2.3,c,true,-1,true)
			carry += 13
		carry -= length
	if not from.is_finite():
		for r in [6,13]: draw_arc(trail[-1],r,0,TAU,40,c,2,true)

func _shadow(p:Vector2,w:float):
	draw_texture_rect(ui.glow,Rect2(p-Vector2(w*0.83,w*0.28),Vector2(w*1.66,w*0.56)),false,Color(0.03,0.015,0.01,0.93))

func _town(i:int):
	var p := screen(Geo.PLACES[i])
	if not MAP.grow(160).has_point(p): return
	var active:bool = ui.place==i and selected<0
	var owner:int = g.war.owners[i]
	var quest := Campaign.Winter.lead(g.plot,i)
	var main:bool = quest and not quest.has("from")
	var size := clampf(zoom*183,52,254) if i<6 else clampf(zoom*134,38,196)
	if i in [0,5]: size *= 1.17
	var dst := Rect2(p-Vector2(size*0.5,size*0.57),Vector2(size,size*0.66))
	_shadow(p,size)
	_building(i,Rect2(dst.position+Vector2(3,5),dst.size),Color("190d0a97"))
	_building(i,dst)
	if quest:
		var tip := p-Vector2(0,size*0.50+9+sin(clock*2)*2)
		draw_circle(tip,15,INK)
		draw_arc(tip,14,0,TAU,32,GOLD if main else MINT,2,true)
		icon("book" if main else "quill",tip.x,tip.y,21)
		occupied.append(Rect2(tip-Vector2(14,14),Vector2(28,28)))
		hot(Rect2(tip-Vector2(14,14),Vector2(28,28)).intersection(MAP),"quest_at/%d"%i,quest.name)
	var siege:Dictionary = g.war.sieges[i] if i<6 else {}
	if siege:
		for k in 3:
			var origin := p+Vector2((k-1)*size*0.27,-size*0.22)
			var glow := 16+sin(clock*9+k)*4
			draw_texture_rect(ui.glow,Rect2(origin-Vector2.ONE*glow,Vector2.ONE*glow*2),false,Color(1,0.29,0.035,1))
			for j in 6:
				var t := fmod(clock*0.45+j/6.0+k*0.3,1)
				var a := origin+Vector2(t*(sin(t*7+k)*8+22),-65*t)
				var extent := Vector2.ONE*(9+t*21)
				draw_texture_rect(ui.glow,Rect2(a-extent,2*extent),false,Color(0.095,0.077,0.065,1-t))
	if not MAP.has_point(p):
		hot(dst.intersection(MAP),"site/%d"%i,War.NAMES[i])
		return
	var face := title if i<6 else strong
	var font_size := (20 if i<6 else 17) if zoom>=0.47 else (17 if i<6 else 15)
	var width := ceilf(face.get_string_size(War.NAMES[i],L,-1,font_size).x)+43
	var r := Rect2(roundf(p.x-width/2),roundf(p.y+size*0.06),width,font_size+14)
	if r.position.y>646 and p.y<=MAP.end.y+10:
		r.position.y = minf(668-r.size.y,roundf(p.y-size*0.38-r.size.y-4))
	elif r.position.y<145 and p.y>=MAP.position.y :
		r.position.y = 149
	if r.position.x<0 and p.x>0: r.position.x = 3
	if r.end.x>MAP.end.x and p.x<MAP.end.x: r.position.x = MAP.end.x-r.size.x-3
	var dispatch := i==_envoy_site()
	var hovertext := "%s  ·  %s  ·  %s"%[War.NAMES[i],War.FACTIONS[owner],Campaign.Service.status(g,owner)]
	if i<6: hovertext += "  ·  %d defenders"%g.war.garrison[i]
	if siege: hovertext += "  ·  Siege %d%%"%siege.progress
	var key := "site/%d"%i
	if dispatch: hovertext = _envoy_tip()
	hot(dst.intersection(MAP),key,hovertext)
	var marked:bool = g.war.writs.open.any(func(j): return j.kind=="supply" and j.site==i and j.id in g.signed_writs)
	if zoom<0.32 and not dispatch and not active and not quest and not siege and not marked and ui.hover!=key:
		lozenge(p.x,p.y+1,7,INK)
		lozenge(p.x,p.y+1,5,LIGHT[owner])
		occupied.append(dst)
		return
	names.append([r,key,hovertext,i,owner,font_size,active,siege])
	if not dispatch: occupied.append(r.grow(4))
	if i<6: occupied.append(Rect2(p-Vector2(23,35),Vector2(46,37)))

# Reserve the entire destination tag before placing moving troops. Give
# the sealed letter priority over other names on the kingdom overview.
func _place_dispatch(site:int):
	for item in names:
		if item[3]!=site: continue
		var r:Rect2 = item[0]
		r.size.x += 34
		r.position.x = clampf(r.position.x-17,29,MAP.end.x-r.size.x-29)
		r.position.y = clampf(r.position.y,150,665-r.size.y)
		var best := INF
		var origin := r.position
		for offset in [0,1,-1,2,-2]:
			var candidate := Rect2(origin+Vector2(0,offset*(r.size.y+10)),r.size)
			if candidate.position.y<149 or candidate.end.y>666: continue
			var padded := candidate.grow_individual(24,3,24,6)
			var cost:float = absf(offset)*85
			for taken in occupied:
				cost += padded.intersection(taken).get_area()
			if cost<best:
				r = candidate
				best = cost
		item[0] = r
		occupied.append(r.grow_individual(25,5,25,9))
		occupied.append(Rect2(screen(Geo.PLACES[site])-Vector2(14,14),Vector2(28,28)))
		names.erase(item)
		names.append(item)
		return

# Folded vellum and a small wax seal distinguish diplomatic missions from
# the book on story quests and quill markers on military contracts.
func _letter(x:float,y:float):
	var paper := Rect2(x-11,y-7,22,14)
	draw_rect(paper.grow(1),INK)
	grad(paper,PALE,GOLD)
	line(x-11,y-7,x,y+1,BRASS)
	line(x+11,y-7,x,y+1,BRASS)
	draw_circle(Vector2(x,y+2),4,RUST,true,-1,true)
	draw_circle(Vector2(x-1,y+1),2,Color("dc7049"),true,-1,true)

func _label(item:Array):
	var r:Rect2 = item[0]
	var i:int = item[3]
	var owner:int = item[4]
	var siege:Dictionary = item[7]
	var dispatch := i==_envoy_site()
	var over := hot(r.intersection(MAP),item[1],item[2])
	var color:Color = LIVERY[owner]
	var big := bool(item[6]) or over
	var active:bool = i in g.strategy.pacts
	var tint := _envoy_tint() if dispatch else GOLD
	if dispatch:
		var point := screen(Geo.PLACES[i])
		hot(Rect2(point-Vector2(13,13),Vector2(26,26)).intersection(MAP),item[1],item[2])
		var anchor := point.clamp(r.position,r.end)
		if anchor.distance_to(point)>8:
			draw_line(point,anchor,INK,3.0,true)
			draw_line(point,anchor,tint,1.3,true)
		var pulse := 0.67+0.23*sin(clock*3.0)
		draw_arc(point,11+3*pulse,0,TAU,32,Color(tint,pulse),1.8,true)
		lozenge(point.x,point.y,5,INK)
		lozenge(point.x,point.y,3,tint)
	draw_rect(r.grow(2),Color("130f0ceb"))
	panel(r,Color("36514a") if big else Color("292b28"),Color("142123") if big else Color("101312"))
	var enemy := Campaign.Service.hostile(g,owner)
	var frame_color := CORAL if enemy else (MINT if active or (g.service and Campaign.Service.can_aid(g,owner)) else BRASS)
	frame(r,PALE if big else frame_color)
	if enemy: draw_line(Vector2(r.position.x+2,r.position.y+2),Vector2(r.end.x-2,r.position.y+2),CORAL,1.7,true)
	var x := r.position.x+16
	var y := r.get_center().y
	if dispatch:
		frame(r.grow(2),PALE if over else tint)
		draw_rect(Rect2(r.position+Vector2.ONE,Vector2(31,r.size.y-2)),Color("193f3a"))
		line(x+16,r.position.y+1,x+16,r.end.y-1,tint)
		_letter(x,y)
		x += 34
	var flag := PackedVector2Array([Vector2(x-9,y-10),Vector2(x+9,y-10),Vector2(x+9,y+6),Vector2(x,y+11),Vector2(x-9,y+6),Vector2(x-9,y-10)])
	draw_colored_polygon(flag,color)
	draw_polyline(flag,LIGHT[owner],1.0,true)
	icon("lock" if i==5 and g.plot.step<Campaign.Winter.FINAL else ("crown" if active else ["crown","axe","day"][owner]),x,y-1,14)
	tx(War.NAMES[i],x+15,y+item[5]*0.36,item[5],Color("ffdd93") if big else PALE,title if i<6 else strong,r.end.x-x-20,L,true)
	if siege:
		bar(r.position.x,r.end.y+2,r.size.x,5,siege.progress,100,CORAL)
		var stamp := Rect2(r.end.x-10,y-15,30,30)
		var highlight := hot(stamp.intersection(MAP),"engage/%d"%(-i-1),"Choose a side in the siege of "+War.NAMES[i])
		draw_circle(stamp.get_center(),15,Color("782719"))
		draw_arc(stamp.get_center(),15,0,TAU,32,PALE if highlight else GOLD,1.7,true)
		icon("battle",stamp.get_center().x,y,23)
	for job in g.war.writs.open:
		if job.kind!="hunt" and job.site==i:
			_seal(Vector2(r.position.x-11,y),job)
			break
	if big:
		for xx in [r.position.x,r.end.x]: lozenge(xx,y,3,GOLD)

func _mounted(idx:int,at:Vector2,scale_px:float,flip:bool) -> Rect2:
	var size:Vector2 = CUTS[idx].size*scale_px/430
	var src:Rect2 = CUTS[idx]
	var rect := Rect2(at-Vector2(size.x*0.5,size.y),size)
	_shadow(at,size.x*0.9)
	if flip: rect.size.x *= -1
	draw_texture_rect_region(RIDERS,Rect2(rect.position+Vector2(2,3),rect.size),src,Color("160f08bb"))
	draw_texture_rect_region(RIDERS,rect,src)
	return Rect2(at-Vector2(size.x*0.5,size.y),size)

func _player():
	var pos := screen(player_pos())
	var docked:bool = g.march.site>=0
	var size := clampf(zoom*138,64,124)
	if docked:
		var offset := clampf(zoom*128,60,180)
		pos.x -= offset if pos.x>130 else -offset
		pos.y -= 10
	if not MAP.grow(160).has_point(pos): return
	var halo := Vector2.ONE*(size*0.95+sin(clock*2)*3)
	draw_texture_rect(ui.glow,Rect2(pos-halo-Vector2(0,0.45*size),halo*2),false,Color(1,0.83,0.56,0.88))
	var ring := PackedVector2Array()
	for j in 41: ring.append(pos+Vector2.from_angle(j*TAU/40.0)*Vector2(size*0.47,size*0.16))
	draw_polyline(ring,Color("242017"),5,true)
	draw_polyline(ring,Color("ffdfa1"),2.6,true)
	var flip:bool = g.march.moving and g.march.path[-1].x<g.march.pos.x
	var hit := _mounted(3,pos,size,flip)
	var x := pos.x
	var y := pos.y+1
	var pennant := PackedVector2Array([Vector2(x-17,y-14),Vector2(x+17,y-14),Vector2(x+17,y+10),Vector2(x,y+22),Vector2(x-17,y+10),Vector2(x-17,y-14)])
	draw_colored_polygon(pennant,Color("0d3636"))
	draw_polyline(pennant,INK,5,true)
	draw_polyline(pennant,Color("ffe5a2"),2,true)
	draw_texture_rect(WOLF,Rect2(x-15,y-14,30,30),false)
	hit.size.y += 20
	hot(hit.intersection(MAP),"home_map","The Grey Wolves  ·  Follow your company  [F]")
	occupied.append(hit.grow(5))

func _traveler(p:Dictionary):
	var point := screen(interpolated(p))
	if not MAP.grow(2).has_point(point): return
	var alliance:int = p.faction
	var color:Color = LIVERY[alliance] if alliance>=0 else Color("34312f")
	var size := clampf(zoom*99,28,99)
	if p.kind=="caravan": size *= 1.08
	var idx:int = {"bandit":5,"mercenary":4,"army":alliance,"caravan":6}[p.kind]
	var at := point
	var compact:bool = zoom<0.32 and not p.fight
	# Spread counters at sieges so stacked troops can still be picked.
	var margin := maxf(28,size*0.88)
	for n in 25:
		if n:
			var angle:float = (n+p.id)*2.4
			at = point+Vector2.from_angle(angle)*(size*0.55*sqrt(n))
		var box := Rect2(at-Vector2(margin/2,margin),Vector2(margin,margin+12))
		if compact: box = Rect2(at-Vector2(10,10),Vector2(20,20))
		var clear := MAP.encloses(box)
		for taken in occupied:
			if box.intersects(taken):
				clear = false
				break
		if clear: break
	# Ease displaced counters into place as moving groups pass each other.
	var offset := at-point
	if running and shifts.has(p.id):
		var previous:Vector2 = shifts[p.id]
		offset = previous.lerp(offset,1.0-exp(-get_process_delta_time()*12))
		at = point+offset
	shifts[p.id] = offset
	if compact:
		var mark := Rect2(at-Vector2(10,10),Vector2(20,20))
		occupied.append(mark)
		var relation := Campaign.Service.status(g,alliance) if alliance>=0 else "Outlaw"
		var hovered := hot(mark.intersection(MAP),"party/%d"%p.id,"%s  ·  %s  ·  %d strength  ·  %s"%[p.name,KINDS[p.kind],p.strength,relation])
		if Campaign.Service.hostile(g,alliance) or relation in ["Employer","Ally"]:
			draw_arc(at,10.5,0,TAU,32,MINT if relation in ["Employer","Ally"] else CORAL,2.0,true)
		for job in g.war.writs.open:
			if job.kind=="hunt" and job.target==p.id and job.id in g.signed_writs:
				draw_arc(at,12,0,TAU,32,MINT,2.0,true)
		if hovered or selected==p.id:
			draw_line(point,at,PALE,1.3,true)
			draw_circle(at,10,GOLD)
		draw_circle(at,9,INK)
		draw_circle(at,8,color)
		icon({4:"armor",5:"skull",6:"coin"}.get(idx,"sword"),at.x,at.y,15)
		return
	if at.distance_to(point)>size*0.65:
		draw_line(point,at,Color("efe4bd78"),1.0,true)
		draw_circle(point,2,PALE)
	var flip:bool = not p.route.is_empty() and p.route[-1].x<p.pos.x
	var hit := _mounted(idx,at,size,flip)
	occupied.append(hit.grow(1))
	var who:String = War.FACTIONS[alliance] if alliance>=0 else "Outlaws"
	var tip:String = "%s  ·  %s  ·  %s  ·  %d strength  ·  %s"%[p.name,KINDS[p.kind],who,p.strength,p.goal]
	var hostile := Campaign.Service.hostile(g,alliance)
	if alliance>=0: tip = Campaign.Service.status(g,alliance)+"   ·   "+tip
	var key := "party/%d"%p.id
	if p.fight:
		key = "engage/%d"%p.id
		tip = "Join %s or %s   ·   %d h left"%[p.name,War.party(g.war,p.enemy).name,p.fight]
	var over := hot(hit.grow(3).intersection(MAP),key,tip)
	var r := Rect2(at+Vector2(-17,-6),Vector2(34,18))
	draw_rect(r.grow(2),INK)
	draw_rect(r,color.darkened(0.30))
	frame(r,PALE if over or selected==p.id else (LIGHT[alliance] if alliance>=0 else MUTED))
	if hostile or (alliance>=0 and g.service and Campaign.Service.can_aid(g,alliance)):
		var border := CORAL if hostile else MINT
		frame(r.grow(2),border)
		lozenge(at.x,at.y+15,4,border)
	if p.fight:
		r = r.grow(5)
		draw_rect(r,Color("74231b"))
		frame(r,PALE if over else GOLD)
		icon("battle",at.x-9,at.y+3,23)
		tx("%dh"%p.fight,at.x+2,at.y+8,13,PALE,strong,18,C)
	else:
		icon({4:"armor",5:"skull",6:"coin"}.get(idx,"sword"),at.x-8,at.y+3,13)
		tx(p.strength,at.x-1,at.y+8,14,PALE,strong,17,C)
	hot(r.intersection(MAP),key,tip)
	if p.kind=="bandit":
		for job in g.war.writs.open:
			if job.kind=="hunt" and job.target==p.id:
				var pin := Vector2(r.end.x+10,r.position.y-4)
				_seal(pin,job)
				occupied.append(Rect2(pin-Vector2(13,13),Vector2(26,26)))
				break
	if over or selected==p.id:
		frame(r.grow(3),GOLD)
		var mark := PackedVector2Array([at+Vector2(-6,17),at+Vector2(0,24),at+Vector2(6,17)])
		draw_colored_polygon(mark,PALE)

# The pin follows a specific party after it leaves a merchant road.
func _seal(at:Vector2, job:Dictionary):
	if not MAP.grow(-14).has_point(at): return
	var accepted:bool = job.id in g.signed_writs
	var tip := Campaign.Contracts.title(g.war,job)+"   ·   "+("Signed" if accepted else "View contract")
	var over := hot(Rect2(at-Vector2(13,13),Vector2(26,26)),"writ_at/%d"%job.id,tip)
	var rim := PALE if over else (MINT if accepted else GOLD)
	draw_circle(at,14,INK)
	draw_circle(at,12,Color("235247") if accepted else Color("4b321f"))
	draw_arc(at,12,0,TAU,30,rim,1.6,true)
	icon("quill",at.x,at.y,17)

func _controls():
	var a := Rect2(20,94,324,46)
	draw_rect(a.grow(3),Color("120d0bd7"))
	panel(a)
	frame(a)
	var h:int = g.war.hour%24
	tx("%02d:00"%h,32,124,21,PALE,title,64,C)
	button(Rect2(107,98,87,38),"play","Pause" if running else "Play","",not running,true,"Advance time or pause  [Space]",18)
	for i in 3:
		button(Rect2(198+47*i,98,44,38),"map_speed/%d"%i,["1×","2×","4×"][i],"",rate==i and running,true,"Run the clock at this speed",16)
	button(Rect2(356,94,164,44),"quests","Quests  [J]","book",false,true,"The Winter Tithe and side quests",18)
	var count:int = g.war.writs.open.size()
	var posted:bool = count>0 and g.war.hour-g.war.writs.open[-1].created<2
	button(Rect2(529,94,175,44),"writs","Contracts   %d"%count,"quill",posted,true,"War contracts   [K]   ·   %d signed"%g.signed_writs.size(),18)
	var battles := Field.active(g.war,g.march.pos)
	var within:bool = not battles.is_empty() and battles[0].distance<=Field.BATTLE_REACH
	button(Rect2(713,94,152,44),"fronts","Battles  %d"%battles.size(),"battle",within,true,"Find live battles and sieges. Choose a side to fight for.",18)
	button(Rect2(874,94,143,44),"war","War room","quill",false,true,"Factions, sieges and dispatches  [G]")
	button(Rect2(1026,94,42,44),"zoom/-1","−","",false,true,"Zoom out",25)
	button(Rect2(1071,94,52,44),"zoom/0","%d%%"%roundi(100*zoom/MIN_ZOOM),"",false,true,"See the entire realm",16)
	button(Rect2(1126,94,42,44),"zoom/1","+","",false,true,"Zoom in",25)
	if ui.toast_left>0: return
	draw_rect(Rect2(19,685,1151,43),Color("101616f6"))
	frame(Rect2(19,685,1151,43))
	button(Rect2(21,687,149,39),"home_map","Find company","pin",false,true,"Follow the Grey Wolves  [F]",16)
	button(Rect2(174,687,121,39),"ledger","Pacts %d/3"%g.strategy.pacts.size(),"crown",ledger,true,"Pacts, orders and cargo",16)
	var cargo := Strategy.cargo(g)
	if cargo and not ledger:
		var id:int = Strategy.POSTS[g.strategy.freight-6].delivery
		var over := hot(Rect2(302,686,649,40),"site/%d"%id,"Select the delivery town.")
		tx("Cargo   ·   "+cargo,315,713,17,PALE if over else GOLD,strong,631)
	elif g.signed_writs and not ledger:
		var job := War.Writs.find(g.war,g.signed_writs[-1])
		if job:
			var over := hot(Rect2(302,686,649,40),"writ_at/%d"%job.id,"Review signed orders and deadlines  [K]")
			var left := "%d h left"%(job.expires-g.war.hour) if job.expires else "Siege %d%%"%g.war.sieges[job.site].progress
			if job.kind=="supply" and job.site==g.march.site: left="Hand over provisions"
			icon("quill",324,706,22)
			tx("Signed   ·   "+Campaign.Contracts.title(g.war,job)+"   ·   "+left,346,713,17,PALE if over else MINT,strong,600)
	elif ledger:
		var list := PackedStringArray()
		for i in g.strategy.pacts: list.append(War.NAMES[i])
		if g.strategy.drill>=0: list.append(Strategy.POSTS[g.strategy.drill-6].benefit)
		if g.contacts.support: list.append(g.contacts.support)
		if cargo: list.append(cargo)
		if g.signed_writs: list.append("%d war contracts"%g.signed_writs.size())
		tx("   ·   ".join(list) if list else "Visit a frontier post to secure a pact or prepare for battle.",313,713,17,MINT,strong,635)
	else:
		var over := hot(Rect2(302,686,649,40),"war","Read the latest dispatches.")
		icon("quill",324,706,22)
		tx(g.war.news[0] if g.war.news else "The roads are quiet.",346,713,17,GOLD if over else TEXT,strong,600)
	if g.march.moving:
		button(Rect2(955,687,213,39),"halt","Halt  ·  %d h left"%g.march.hours,"",false,not caught,"Cancel the march  [Right click]")
	else: tx("Drag to pan   ·   Scroll to zoom",957,713,16,MUTED,strong,199,R)

func _envoy_tint() -> Color:
	var late:bool = g.march.moving and g.march.dest==_envoy_site() and g.march.hours>=_envoy_left()
	return CORAL if _envoy_left()<=24 or late else MINT

func _mission_button():
	var r := Rect2(765,751,149,37)
	if not g.envoy.active:
		button(r,"envoy","Missions  [N]","book",false,not caught,"Carry messages between the warring factions.",17)
		return
	var over := hot(r,"envoy",_envoy_tip(),not caught)
	var tint := _envoy_tint() if not caught else MUTED
	var here:bool = g.march.site==_envoy_site()
	var label := "Here" if here else "Envoy"
	draw_rect(Rect2(r.position+Vector2(0,3),r.size),Color("07070882"))
	panel(r,Color("385954") if over else Color("273f39"),Color("12211f"))
	frame(r,PALE if over else tint)
	_letter(784,769)
	tx(War.NAMES[_envoy_site()],799,767,16,PALE,strong,109,C)
	tx("%s · %d h"%[label,_envoy_left()],799,783,14,tint,strong,109,C)

func _roster():
	panel(Rect2(0,742,1190,158))
	line(0,742,1190,742,BRASS,2)
	line(0,746,1190,746,EDGE)
	tx("The Grey Wolves",24,778,25,PALE,title,202)
	tx("%d / 6"%g.roster.size(),232,777,17,GOLD,strong,46,C)
	button(Rect2(289,751,142,37),"service","Factions   [R]","crown",false,not caught,"Standing, pay and military service.",17)
	button(Rect2(440,751,149,37),"inventory","Inventory   [I]","armor",false,true,"Compare gear, visit the merchant and equip the company.",17)
	var news:bool = g.war.diplomacy.pairs.any(func(t): return t.since>0 and t.since+3>g.war.hour)
	button(Rect2(598,751,158,37),"diplomacy","Diplomacy  [P]","quill",news,not caught,"Wars, peace and alliances. Inspect each treaty.",17)
	_mission_button()
	if g.service:
		var days := ceili((g.service.end-g.war.hour)/24.0)
		var badge:String = War.FACTIONS[g.service.faction]+"   ·   %d d"%days
		var over := hot(Rect2(927,750,244,39),"service","Under contract   ·   +%d gold per day"%g.service.rate)
		tx(badge,927,764,16,PALE if over else GOLD,strong,242,R)
		tx("Pay +%d   ·   Wages −%d / day"%[g.service.rate,g.wages()],927,784,16,MINT,strong,242,R)
	else:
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
	var quest := Campaign.Winter.lead(g.plot,i)
	if quest:
		button(Rect2(1220,336,350,54),"quest_at/%d"%i,quest.name,"book",true,true,"Open quest   [J]",21)
	else:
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
		button(Rect2(1220,y+43,350,50),"post/%d"%choice,why if why else name_text,"crown" if not choice else s.icon,not choice and not active and not quest,not why,tip,20)


func _landscape(pos:Vector2,rect:Rect2):
	_terrain_crop(pos,rect)

func _building(i:int, rect:Rect2, tint:=Color.WHITE):
	if i<16:
		draw_texture_rect_region(TOWNS,rect,Rect2(384*(i%4)+2,256*(i/4)+2,380,252),tint)
	else:
		var size := rect.size.y*(1.43 if rect.size.y<150 else 1.19)
		var src := Rect2((i%4)*256+2,((i-16)/4)*256+1,252,253)
		draw_texture_rect_region(FRONTIERS,Rect2(rect.get_center()-Vector2.ONE*size/2,Vector2.ONE*size),src,tint)

func _sidebar(plan:Dictionary,watched:Dictionary):
	var i:int = ui.place
	var here:bool = i>=0 and g.march.site==i
	var traveling:bool = g.march.moving and (running or (i==g.march.dest and destination==g.march.path[-1]))
	var art := Rect2(1190,78,410,162)
	panel(Rect2(1190,78,410,822),Color("252b29"),Color("121718"))
	if watched:
		_landscape(watched.pos,art)
		var idx:int = {"bandit":5,"mercenary":4,"army":watched.faction,"caravan":6}[watched.kind]
		_mounted(idx,Vector2(1395,240),147,false)
	elif i>=0 and i<6:
		scene_art(i,art)
	else:
		_landscape(g.march.pos if i<0 else Geo.PLACES[i],art)
		if i>=6: _building(i,Rect2(1265,80,260,165))
	grad(Rect2(1190,141,410,101),Color.TRANSPARENT,Color("242a28"))
	grad(Rect2(1190,241,410,97),Color("242a28"),Color.TRANSPARENT)
	line(1190,78,1190,900,BRASS,2)
	line(1194,78,1194,900,Color("a57c4060"))
	if watched:
		_party_panel(watched)
	elif i>=0:
		var owner:int = g.war.owners[i]
		var label := "CURRENT LOCATION" if here else ("ON THE MARCH" if traveling else "DESTINATION")
		_caption(label,War.NAMES[i])
		var s := Strategy.site(g,i)
		var relation := Campaign.Service.status(g,owner)
		tx("%s  ·  %s  ·  %s"%[s.type,War.FACTIONS[owner],relation],1220,275,18,CORAL if Campaign.Service.hostile(g,owner) else LIGHT[owner],strong,350)
		rule(1220,288,350,true)
		if i<6: _contract(i,here)
		else:
			if here: tx(Strategy.PROVINCES[Strategy.province(i)].to_upper(),1220,321,14,GOLD,small)
			_post(i,s,here)
		if not here: _journey(plan,traveling)
	else:
		_caption("ON THE MARCH" if traveling else "WILDERNESS","Open country")
		tx("The Grey Wolves   ·   %d strength"%Contact.strength(g),1220,276,19,MINT,strong,350)
		rule(1220,296,350,true)
		para("Click anywhere on land to march. Choose a town for contracts or a passing banner to meet its company.",1220,333,350,20,TEXT,body,1.21)
		if traveling:
			_journey(plan,true)
		else:
			tx("FIELD ORDERS",1220,469,14,GOLD,small)
			for n in 4:
				tx(["Space","Right click","F","G"][n],1220,509+n*34,18,PALE,strong)
				tx(["Run or pause the clock","Halt the company","Follow the company","Open the war room"][n],1320,509+n*34,18,TEXT,body)
			_paces(628)
	if not caught:
		_local_orders(i,watched)
		if here and i==_envoy_site() and not watched:
			var step := "Mission stop %d of 2"%[g.envoy.active.step+1]
			button(Rect2(1220,143,350,36),"envoy","%s   ·   %d h left   [N]"%[step,_envoy_left()],"book",true,true,_envoy_tip(),18)
		var faction:int = watched.faction if watched else (g.war.owners[i] if i>=0 else -1)
		if faction>=0: hot(Rect2(1220,252,350,33),"service_at/%d"%faction,"View standing with "+War.FACTIONS[faction]+"   [R]")
	rule(1220,686,350)
	tx("AT "+Strategy.here(g).to_upper() if g.march.site>=0 else "OPEN COUNTRY",1220,713,14,GOLD,small,350)
	button(Rect2(1220,725,169,52),"supplies","Trade","shop",false,not caught,"Buy rations or hire a mercenary.")
	button(Rect2(1401,725,169,52),"camp","Camp","camp",false,not caught,"Rest for a day and heal your wounds.")
	var goal_over := hot(Rect2(1220,797,350,89),"quests","Open Quests  [J]")
	rule(1220,797,350)
	icon("book",1231,830,23)
	tx("THE WINTER TITHE   ·   %d / 9"%g.plot.step,1254,836,14,PALE if goal_over else GOLD,small)
	tx(g.goal(),1220,868,18,PALE if goal_over else TEXT,strong,350)

func _local_orders(site:int,watch:Dictionary):
	var count := 0
	for job in g.war.writs.open:
		var matches:bool = job.target==watch.id if watch else (job.site==site and job.kind!="hunt")
		if not matches: continue
		var signed_job:bool = job.id in g.signed_writs
		var label:String = {"siege":"Siege relief","hunt":"Bounty","supply":"Provisions"}[job.kind]
		var tip:String = Campaign.Contracts.title(g.war,job)+"  ·  "+job.reason
		if signed_job: label = "Signed · "+label
		button(Rect2(1209+187*count,95,180,40),"writ_at/%d"%job.id,label,"quill",false,true,tip,16)
		count+=1

func _caption(label:String,name_text:String):
	icon("pin",1229,195,21)
	tx(label,1250,201,14,PALE,small,318,L,true)
	tx(name_text,1220,244,38,PALE,title,350,L,true)

func _contract(i:int,here:bool):
	var job := g.contract(i)
	var diff:int = job.difficulty
	var siege:Dictionary = g.war.sieges[i]
	icon("armor",1232,309,21)
	tx("%d defenders"%g.war.garrison[i],1251,315,18,PALE,strong)
	icon("food",1428,309,21)
	tx("%d stores"%g.war.stock[i],1449,315,18,TEXT,strong)
	if siege:
		button(Rect2(1220,323,350,37),"engage/%d"%(-i-1),"Join siege  ·  %s  %d%%"%[War.FACTIONS[siege.faction],siege.progress],"battle",true,true,"Take the walls or defend the city.",17)
		bar(1221,358,348,4,siege.progress,100,CORAL)
	else:
		var enemy := Campaign.Service.hostile(g,g.war.owners[i])
		var situation := "Enemy market closed" if enemy else "No siege"
		tx("%s   ·   %+d standing"%[situation,g.reputation[job.faction]],1220,342,17,CORAL if enemy else MINT,strong,350)
	icon("quill",1230,374,23)
	tx("MAIN QUEST" if Campaign.Winter.current(g).site==i else "CONTRACT",1253,380,14,GOLD,small)
	if job.kind=="cleared" or here and not job.available:
		tx(job.name,1220,413,26,PALE,title,350)
		if not here: return
		para(job.desc if job.kind=="cleared" else job.reason+".",1220,451,350,18,TEXT,body)
		button(Rect2(1220,519,170,53),"quests","Quests","book")
		button(Rect2(1400,519,170,53),"writs","Contracts  %d"%g.war.writs.open.size(),"quill",false,true,"War contracts   [K]",18)
	else:
		tx(NAMES[diff-1],1434,380,16,GOLD if diff<3 else CORAL,strong,135,R)
		tx(job.name,1220,413,26,PALE,title,350)
		if here:
			para(job.desc,1220,440,350,17,TEXT,body,1.15)
		var y := 504 if here else 444
		coins(1234,y,job.reward+(25 if 11 in g.strategy.pacts else 0))
		icon("fame",1405,y-7,24)
		tx("+%d renown"%job.fame,1426,y,19,GOLD,strong,149)
		if not here: return
		var price := "Fighting takes one day, %d gold and %d rations."%[g.wages(),g.roster.size()]
		button(Rect2(1220,519,350,53),"start","Take contract" if job.available else job.reason,"battle" if job.available else "lock",true,job.available,price,22)
	var choices := Contact.actions(g,{"kind":"town","target":i})
	var width := 172 if choices.size()>1 else 350
	for n in choices.size():
		var o:Dictionary = choices[n]
		button(Rect2(1220+178*n,585,width,44),"contact/%d"%n,o.name,"",false,o.enabled,o.reason if o.reason else o.desc,18)
		var over:bool = ui.hover=="contact/%d"%n
		if over or (not n and ui.hover!="contact/1"):
			tx(o.reason if o.reason else o.desc,1220,656,17,MUTED if o.reason else MINT,strong,350,C)

func _paces(y:int):
	var tips := ["Normal pace with daily recovery.","8 gold per 24 hours started. Safer if ambushed.","Travel faster with fewer rations and less healing."]
	for n in 3:
		button(Rect2(1220+119*n,y,112,42),"pace/%d"%n,["March","Escort","Forced"][n],"",pace==n,true,tips[n],18)

func _journey(plan:Dictionary,traveling:bool):
	rule(1220,464,350,true)
	if traveling:
		tx("MARCHING" if running else "PAUSED",1220,498,14,GOLD,small)
		tx("%d h remaining"%g.march.hours,1370,499,20,PALE,strong,200,R)
		tx(["Normal march","Escorted column","Forced march"][g.march.pace],1220,531,21,PALE,title)
		if ui.place>=0 and ui.place==_envoy_site():
			var spare:int = _envoy_left()-g.march.hours
			var warning := "Too late to complete the mission." if spare<=0 else "%d h to spare on arrival."%spare
			tx(warning,1220,563,18,CORAL if spare<=0 else MINT,strong,350)
			tx("Right-click to halt here.",1220,588,17,TEXT,body,350)
		else:
			para("Click open ground to change course. Right-click to halt here.",1220,563,350,18,TEXT)
		button(Rect2(1220,615,170,51),"play","Pause" if running else "Resume","",true)
		button(Rect2(1400,615,170,51),"halt","Halt","")
		return
	if not plan:
		tx("Choose a reachable destination.",1220,522,19,MUTED,strong,350)
		return
	_paces(481)
	tx("%d h   ·   %d gold   ·   %d rations"%[plan.hours,plan.gold,plan.food],1220,553,19,CORAL if plan.short else PALE,strong,350,C)
	var arrival := "Day %d, %02d:00   ·   +%d HP each"%[g.day+plan.days,(g.war.hour+plan.hours)%24,plan.recovery]
	if plan.short: arrival = "Short of wages or rations"
	if g.strategy.freight>=0 and g.day+plan.days>g.strategy.deadline: arrival = "Cargo will be overdue"
	var late:bool = ui.place>=0 and ui.place==_envoy_site() and plan.hours>=_envoy_left()
	if late: arrival = "Too late to complete the mission."
	tx(arrival,1220,581,18,CORAL if late or plan.short or "overdue" in arrival else MUTED,strong,350,C)
	button(Rect2(1220,600,350,58),"travel","March to "+War.NAMES[ui.place],"move",true,g.gold>=plan.toll,"Time starts when you march. Space pauses the journey.",21)

func _party_panel(p:Dictionary):
	var distance:float = g.march.pos.distance_to(p.pos)
	var far := distance>Contact.RANGE
	var who:String = War.FACTIONS[p.faction] if p.faction>=0 else "Outlaws"
	_caption("ROADBLOCK" if caught else KINDS[p.kind].to_upper(),p.name)
	if p.faction>=0: who += "  ·  "+Campaign.Service.status(g,p.faction)
	tx("%s   ·   %d strength"%[who,p.strength],1220,276,18,CORAL if p.faction<0 or Campaign.Service.hostile(g,p.faction) else LIGHT[p.faction],strong,350)
	rule(1220,294,350,true)
	tx("In battle" if p.fight else p.goal,1220,329,23,PALE,title,350)
	tx("Your strength  %d   ·   %s"%[Contact.strength(g),"%d steps away"%roundi(distance) if far else "In reach"],1220,357,18,MUTED,strong,350)
	var subject := Field.target_for(g.war,p)
	var key := "engage/%d"%subject
	if p.fight or subject<0:
		var enemy:String = War.party(g.war,p.enemy).name if p.fight else War.NAMES[-1-subject]+" Guard"
		tx("FIGHTING AGAINST",1220,414,15,GOLD,small)
		tx(enemy,1220,452,24,PALE,title,350)
		var advice := "Your employer decides which side you can support. Review the banners before marching." if g.service else "Fight beside either force. You lead the Grey Wolves while your allies act after your turn."
		para(advice,1220,496,350,19,TEXT,body)
		button(Rect2(1220,596,350,61),key,"Join battle" if p.fight else "Join siege","battle",true)
		return
	var options := Contact.actions(g,p)
	for n in options.size():
		var o:Dictionary = options[n]
		var y := 371+n*72
		var label:String = "Auto   ·   "+o.name if o.key in ["rob","drive"] else o.name
		button(Rect2(1220,y,350,40),"contact/%d"%n,label,"",false,o.enabled,o.reason if o.reason else o.desc,18)
		tx(o.desc,1220,y+61,17,TEXT,strong,350,C)
	if running and chasing==p.id:
		button(Rect2(1220,603,350,53),"halt","Break pursuit","move")
		return
	var tip := "Review the target, risks and reward. You command the battle."
	var protected:bool = g.service and p.faction>=0 and not Campaign.Service.hostile(g,p.faction)
	var label:String = "Fight or evade" if caught and p.faction>=0 else Field.DIRECT[p.kind]
	button(Rect2(1220,600,350 if caught else 214,57),key,Campaign.Service.status(g,p.faction) if protected else label,"battle",not protected,not protected,"Your employer forbids this attack." if protected else tip,19)
	if not caught:
		button(Rect2(1445,600,125,57),"pursue" if far else "home_map","Follow" if far else "Back","move" if far else "pin",false,true,"Approach without attacking." if far else "Return to company.")
