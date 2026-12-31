extends "res://canvas.gd"
## Rendering only. Orders, AP and hit rolls belong to combat.gd.
## Animations replay immutable event records; the simulation already advanced.

const PATCHES := preload("res://art/terrain.png")
const FIELD := preload("res://art/field.png")
const COAST := preload("res://art/coast.png")
const FORT := preload("res://art/fort.png")
const ENEMY_PIECES := preload("res://art/pieces.png")
const LEVIES := preload("res://art/levies.png")
const STONE := preload("res://art/siege_train.png")
const WAGON := Rect2(714,524,815,467)
const WALL := Rect2(20,67,712,362)
const BREACH := Rect2(771,69,748,384)
const GATE := Rect2(20,475,693,520)
const LINES := [0,310,625,937,1254]
const FILES := [4,325,624,963,1251]
const LIVERY := [Color("bc4135"), Color("437ebd"), Color("d39b37")]
const BOUNDS := Rect2(0, 78, 1190, 664)
const FIRST := Vector2(91.5, 167)
const DX := 106.0
const DY := 81.0
const RAD := Vector2(53, 54)
const SEA := Color("74eddf")
const ENEMY := Color("ff815b")
const BRIGHT := Color("ffdf91")
const VOID := Vector2i(-1, -1)
const CORNERS := [
	Vector2(0,-54), Vector2(53,-27), Vector2(53,27),
	Vector2(0,54), Vector2(-53,27), Vector2(-53,-27)
]

var _clips: Array[Dictionary] = []
var _numbers: Array[Dictionary] = []


func rearmed(unit: Dictionary) -> bool:
	if unit.team != 0 or unit.party_id < 0 or unit.portrait < 0 or unit.portrait >= Campaign.PEOPLE.size():
		return false
	return unit.weapon != Campaign.PEOPLE[unit.portrait][2]


func is_guest(unit: Dictionary) -> bool:
	return unit.team == 0 and unit.party_id == -1


func is_wagon(unit: Dictionary) -> bool:
	if f.kind != "field" or not unit.leader:
		return false
	return (f.operation.ally_kind if unit.team == 0 else f.operation.enemy_kind) == "caravan"


func _hex_hit(cell: Vector2i, unit: Dictionary, head := false):
	var guest := not unit.is_empty() and is_guest(unit)
	var rect := _head_rect(cell) if head else Rect2(center(cell) - RAD, RAD * 2)
	var hint := "%s   ·   Allied fighter. Acts after your turn." % unit.name if guest else ""
	if guest and is_wagon(unit):
		hint = "Allied wagonmaster   ·   Protect the cart."
	var region := {"rect":rect, "key":"hex/%d/%d" % [cell.x, cell.y], "tip":hint, "enabled":not guest}
	if not head:
		region.poly = _polygon(center(cell))
	regions.append(region)


func center(cell: Vector2i) -> Vector2:
	return FIRST + Vector2((cell.x + 0.5 * (cell.y & 1)) * DX, cell.y * DY)


func _polygon(c: Vector2, scale_by: float = 1.0, close: bool = false) -> PackedVector2Array:
	var poly := PackedVector2Array()
	for point in CORNERS:
		poly.append(c + point * scale_by)
	if close:
		poly.append(poly[0])
	return poly


func hover_cell(p: Vector2) -> Vector2i:
	if not BOUNDS.has_point(p):
		return VOID
	# Helmets extend above the top of a tile. Clicking one must select
	# its owner, not order a march to the cell behind the miniature.
	for unit in f.units:
		if unit.alive and _head_rect(unit.pos).has_point(p):
			return unit.pos
	# Only the nearest row and either of its neighbours can own this point.
	var row := roundi((p.y - FIRST.y) / DY)
	for y in range(mini(row + 1, f.HEIGHT - 1), maxi(0, row - 1) - 1, -1):
		var x := roundi((p.x - FIRST.x) / DX - 0.5 * (y & 1))
		var cell := Vector2i(x, y)
		if x >= 0 and x < f.WIDTH and Geometry2D.is_point_in_polygon(p, _polygon(center(cell))):
			return cell
	return VOID


func _head_rect(cell: Vector2i) -> Rect2:
	return Rect2(center(cell) - Vector2(21, 66), Vector2(42, 32))


func clear_effects():
	_clips.clear()
	_numbers.clear()


func animate(events: Array) -> float:
	_clips.clear()
	var start: float = ui.clock
	var cursor := start
	var impact := start
	for e in events:
		var duration := 0.0
		var at := cursor
		match e.type:
			"move":
				duration = 0.055 + 0.145 * (e.path.size() - 1)
			"hit", "miss":
				var arrow: bool = f.units[e.id].weapon == "bow"
				duration = 0.47 if arrow else 0.37
				if e.skill:
					duration += 0.07
				impact = at + duration * 0.56
				_numbers.append({"event":e, "at":impact})
			"guard":
				at = maxf(start, at - 0.1)
				duration = 0.23
			"heal":
				_numbers.append({"event":e, "at":start})
				continue
			"death":
				at = impact + 0.04
				duration = 0.34
			_:
				continue
		_clips.append({"event":e, "at":at, "length":duration})
		cursor = maxf(cursor, at + duration)
	return cursor - start


func _draw():
	begin()
	var site: int = f.operation.site if f.kind == "field" else g.current_job().get("region",g.location)
	var field:Texture2D = [FIELD,FORT,FIELD,FIELD,COAST,FORT][site]
	if f.kind=="field" and f.operation.mode=="siege": field = FORT
	draw_texture_rect(field, BOUNDS, false)
	if field == FORT:
		draw_rect(BOUNDS, Color("14203430"))
		for p in [Vector2(88,220),Vector2(780,109),Vector2(1139,249),Vector2(975,656),Vector2(150,662)]:
			var intensity := 0.45 + 0.12*sin(clock*7.0+p.x) + 0.08*sin(clock*17.0+p.y)
			draw_texture_rect(ui.glow,Rect2(p-Vector2(47,47),Vector2(94,94)),false,Color(1.0,0.56,0.12,intensity))
	elif field == COAST:
		draw_rect(BOUNDS, Color("0e283627"))
	grad(Rect2(0,78,1190,100), Color("130e0b5e"), Color.TRANSPARENT)
	grad(Rect2(0,644,1190,98), Color.TRANSPARENT, Color("0b090875"))
	if f.tiles.is_empty():
		return
	if f.kind == "field":
		if "caravan" in [f.operation.ally_kind, f.operation.enemy_kind]:
			_cart_tracks()
		elif f.operation.mode == "siege":
			grad(BOUNDS,Color("190f0750"),Color.TRANSPARENT, true)
	var focus := hover_cell(ui.mouse) if ui.modal == "" and ui.busy <= 0 else VOID
	var can_order: bool = f.turn == 0 and f.result == "" and ui.busy <= 0 and f.is_player(ui.actor) and f.units[ui.actor].alive
	var costs := f.reachable(ui.actor) if can_order and ui.order!="swap" else {}
	var selected: Vector2i = f.units[ui.actor].pos if can_order else VOID
	var aim := {}
	if can_order:
		for unit in f.units:
			if unit.alive and unit.team == 1 and f.preview(ui.actor, ui.order, unit.pos).ok:
				aim[unit.pos] = true
	var occupied := {}
	for unit in f.units:
		if unit.alive:
			occupied[unit.pos] = unit
	for cell in f.tiles:
		var c := center(cell)
		_hex_hit(cell, occupied.get(cell, {}))
		_ground(cell, c, f.tiles[cell], cell == selected, costs.has(cell), aim.has(cell), cell == focus)
	for unit in f.units:
		if not unit.alive and f.unit_at(unit.pos) < 0 and not _dying(unit.id):
			icon("skull", center(unit.pos).x, center(unit.pos).y, 22, Color("d6ccbea4"))
	if costs.has(focus):
		_route(f.path_to(ui.actor, focus), costs[focus])
	# Vertical sort after movement interpolation so a retreat behind a friend
	# crosses the friend's shadow first, then passes behind their shoulders.
	var figures := []
	for unit in f.units:
		if unit.alive or _dying(unit.id):
			figures.append(_pose(unit))
	figures.sort_custom(func(a, b): return a.pos.y < b.pos.y)
	for pose in figures:
		_shadow(pose)
	for pose in figures:
		_figure(pose, pose.unit.pos == selected, pose.unit.pos == focus)
		var p: Vector2i = pose.unit.pos
		if pose.unit.alive:
			_hex_hit(p, pose.unit, true)
	_effects()
	_motes(site)


func _ground(cell: Vector2i, c: Vector2, terrain: String, selected: bool, accessible: bool, threat: bool, over: bool):
	var rim := Color("f6dd9c62")
	var wash := Color("3b2e1e16")
	var weight := 1.0
	if accessible:
		wash = Color("1b7e793b")
		rim = Color("9ae2d28a")
		weight = 1.4
	if threat:
		wash = Color("a62f2458")
		rim = ENEMY
		weight = 2.2
	if selected:
		wash = Color("126e6a83")
		rim = BRIGHT
		weight = 2.7
	if over:
		wash = Color("e4bb6547") if not accessible else Color("5cceba68")
		rim = ENEMY if threat else (SEA if accessible else BRIGHT)
		weight = 2.8
	draw_colored_polygon(_polygon(c, 0.971), wash)
	var edge := _polygon(c, 0.968, true)
	draw_polyline(edge, Color("29180663"), weight + 1.7, true)
	draw_polyline(edge, rim, weight, true)
	if over or selected or threat:
		draw_polyline(_polygon(c, 0.893, true), Color(rim,0.62), 1, true)
	if terrain != "plain":
		draw_set_transform(c, 0.0)
		if f.kind == "field" and f.operation.mode == "siege" and cell.x == f.gate.x:
			_fortification(cell, terrain)
		else:
			var idx := ["rock","cover","high","mud"].find(terrain)
			var src := Rect2((idx%2)*836+6, (idx/2)*470+6,824,458)
			var dest := Rect2(-48,-34 if idx<2 else -27,96,54)
			draw_texture_rect_region(PATCHES,Rect2(dest.position+Vector2(3,4),dest.size),src,Color(0.09,0.06,0.03,0.56))
			draw_texture_rect_region(PATCHES,dest,src,Color("dfd6c6"))
		# A common marker links the miniature scenery to its legend.
		var seal := Vector2(-30, 17)
		draw_circle(seal, 11.5, Color("211b12e5"), true, -1, true)
		draw_circle(seal, 11.5, Color("bc975dbe"), false, 1.2, true)
		icon(terrain, seal.x, seal.y, 18)
		draw_set_transform(Vector2.ZERO, 0.0)
	elif accessible and not over:
		lozenge(c.x, c.y, 3.8, Color("162725a3"))
		lozenge(c.x, c.y, 2.2, Color("c7e2cfce"))
	if selected:
		for off in [-1, 1]:
			var v := c + Vector2(off * (46 + sin(clock * 4.5) * 1.8), 0)
			draw_colored_polygon(PackedVector2Array([v, v + Vector2(-off * 9,-7), v + Vector2(-off * 9,7)]), BRIGHT)


# The road follows the same row as the wagonmaster. Keep the ruts faint
# enough for the reachable cells and the attack outlines to read over them.
func _cart_tracks():
	var y := center(Vector2i(0,3)).y
	grad(Rect2(0,y-40,1190,40), Color.TRANSPARENT, Color("bb90514f"))
	grad(Rect2(0,y,1190,40), Color("bb90514f"), Color.TRANSPARENT)
	for side in [-1,1]:
		var track := PackedVector2Array()
		for i in 61:
			track.append(Vector2(i*19.8, y+side*14+2.2*sin(i*0.45)+0.9*sin(i*1.6)))
		draw_polyline(track, Color("482e1957"), 5.0, true)
		draw_polyline(track, Color("dfbd8066"), 1.3, true)


# Raised facing stones and battlements share the same footprint. Only the
# solid sections block movement. The gate remains an open, marked hex.
func _fortification(cell: Vector2i, terrain: String):
	if cell == f.gate:
		var pulse := 0.72 + 0.22*sin(clock*3.0)
		draw_texture_rect(ui.glow,Rect2(-65,-54,130,108),false,Color(1,0.62,0.12,pulse*0.55))
		draw_texture_rect_region(STONE,Rect2(-46,-37,92,64),GATE)
		for point in CORNERS:
			var p: Vector2 = point * 0.83
			lozenge(p.x,p.y,5,INK)
			lozenge(p.x,p.y,3,Color(BRIGHT,pulse))
		draw_polyline(_polygon(Vector2.ZERO,0.83,true),Color(BRIGHT,pulse),2,true)
		_badge(Vector2(30,16), "fame", Color("483015"))
		return
	var wall := terrain == "rock"
	draw_texture_rect(ui.glow,Rect2(-70,-11,140,62),false,Color("110c09db"))
	if wall:
		draw_texture_rect_region(STONE,Rect2(-49,-31,98,56),WALL)
	else:
		draw_texture_rect_region(STONE,Rect2(-49,-17,98,46),BREACH)
	if wall and cell.y in [0,6]:
		var side: int = f.operation.enemy_faction if f.operation.assault else f.operation.ally_faction
		var cloth: Color = LIVERY[side] if side>=0 else Color("443a31")
		var swing := 2.0*sin(clock*2.3+cell.y)
		_shape([-14,-20,14,-20,14+swing,16,swing,27,-14+swing,16],cloth.darkened(0.16),GOLD)
		grad(Rect2(-12,-17,24,31),Color("280e079e"),Color.TRANSPARENT)
		line(-17,-21,17,-21,BRASS,3)
		icon(["crown","axe","day"][side] if side>=0 else "skull",0,-1,21)


func _route(path: Array, cost: int):
	if path.size() < 2:
		return
	for i in range(1, path.size()):
		var a := center(path[i-1])
		var b := center(path[i])
		for step in 7:
			var t := (step + fmod(clock * 3.5, 1)) / 7.0
			var p := a.lerp(b, t)
			draw_circle(p, 3.4, Color("282417c2"))
			draw_circle(p, 2.2, BRIGHT)
	var end := center(path[-1])
	draw_set_transform(end, 0)
	draw_circle(Vector2.ZERO, 18, Color("132826e9"), true, -1, true)
	draw_circle(Vector2.ZERO, 18, SEA, false, 1, true)
	tx(str(cost), -14, 7, 19, PALE, strong, 28, C)
	draw_set_transform(Vector2.ZERO, 0.0)


# Polygon for the arrowhead, in local projectile coordinates.
func _shape(points: Array, fill: Color, edge := Color.TRANSPARENT):
	var poly := PackedVector2Array()
	for i in range(0, points.size(), 2):
		poly.append(Vector2(points[i], points[i+1]))
	draw_colored_polygon(poly, fill)
	if edge.a > 0:
		poly.append(poly[0])
		draw_polyline(poly, edge, 1.4, true)


func _dying(id: int) -> bool:
	for clip in _clips:
		if clip.event.type == "death" and clip.event.id == id and clock < clip.at + clip.length:
			return true
	return false


func _pose(unit: Dictionary) -> Dictionary:
	var pose := {"unit":unit, "pos":center(unit.pos), "tilt":0.0, "hop":0.0, "fade":1.0,
		"flash":0.0, "hp":unit.hp, "armor":unit.armor}
	for clip in _clips:
		var e: Dictionary = clip.event
		var t: float = (clock - clip.at) / clip.length
		if t > 1.0:
			continue
		if e.type == "hit" and e.target == unit.id and t < 0.56:
			pose.hp += e.damage
			pose.armor += e.armor
		if t < 0:
			continue
		match e.type:
			"move":
				if e.id != unit.id: continue
				var step: float = t * (e.path.size() - 1)
				var i := mini(int(step), e.path.size() - 2)
				var a := center(e.path[i])
				var b := center(e.path[i+1])
				var u := step - i
				pose.pos = a.lerp(b, u)
				pose.hop = sin(u*PI) * 8
				pose.tilt = sin(u*PI) * 0.09 * signf(b.x - a.x)
			"hit", "miss":
				var direction := center(e.from).direction_to(center(e.to))
				if e.id == unit.id:
					var lunge := sin(PI * clampf((t-0.18) / 0.78, 0, 1))
					pose.pos += direction * lunge * (4 if unit.weapon == "bow" else 29)
					pose.tilt = (lunge * 0.15 - 0.06 * sin(t * TAU)) * direction.x
				elif e.target == unit.id and t >= 0.5:
					var recoil := sin((t - 0.5) * TAU)
					pose.pos += direction * recoil * (8 if e.type == "hit" else 15)
					pose.tilt = recoil * direction.x * 0.16
					pose.flash = recoil if e.type == "hit" else 0.0
			"death":
				if e.id == unit.id:
					pose.tilt = (1 if unit.team == 1 else -1) * t * t * 1.45
					pose.fade = 1.0 - t * t
	return pose


func _shadow(pose: Dictionary):
	var c: Vector2 = pose.pos + Vector2(0, 23)
	draw_set_transform(c + Vector2(6,2), -0.1, Vector2(1, 0.3))
	draw_circle(Vector2.ZERO, 47, Color("1e100966"), true, -1, true)
	draw_circle(Vector2.ZERO, 36, Color("19100980"), true, -1, true)
	draw_set_transform(c, 0.0, Vector2(1, 0.31))
	var team := BRIGHT if is_guest(pose.unit) else (Color("76d5ca") if pose.unit.team == 0 else ENEMY)
	draw_circle(Vector2.ZERO, 39, Color(team.darkened(0.57), 0.83), true, -1, true)
	draw_circle(Vector2.ZERO, 38, team, false, 2.5, true)
	if is_guest(pose.unit):
		draw_circle(Vector2.ZERO, 43, team, false, 1.6, true)
	draw_set_transform(Vector2.ZERO, 0.0)


func _figure(pose: Dictionary, chosen: bool, over: bool):
	var u: Dictionary = pose.unit
	var guest := is_guest(u)
	var tired: bool = u.team == 0 and not guest and u.ap < 2 and f.turn == 0
	var modulation := Color("b8b3a8") if tired else Color.WHITE
	if chosen or over:
		modulation *= 1.10
	modulation = modulation.lerp(Color(2.0,1.1,0.9), pose.flash)
	modulation.a = pose.fade
	var c: Vector2 = pose.pos
	var idle := 0.55 * sin(clock * 2.8 + u.id * 1.7)
	var foot := c + Vector2(0.0, 26 - pose.hop + idle)
	if is_wagon(u):
		draw_set_transform(foot, pose.tilt, Vector2(-1 if u.team == 0 else 1,1))
		draw_texture_rect_region(STONE,Rect2(-56,-66,112,67),WAGON,modulation)
		draw_set_transform(Vector2.ZERO, 0.0)
	elif u.team == 0 and not guest:
		# The shared equipped figure pivots near the bottom of its 2:3 frame.
		var soldier := g._member(u.party_id)
		warrior(soldier, Rect2(foot - Vector2(33,96), Vector2(66,99)), modulation, pose.tilt)
	elif f.kind == "field":
		var faction:int = f.operation.ally_faction if guest else f.operation.enemy_faction
		var rank:int = faction if faction>=0 else 3
		var col:int = {"sword":0,"axe":1,"bow":2,"spear":3}[u.weapon]
		var src := Rect2(FILES[col],LINES[rank],FILES[col+1]-FILES[col],LINES[rank+1]-LINES[rank])
		var height := 85.0 if u.leader else 78.0
		var width := height*src.size.x/src.size.y
		draw_set_transform(foot,pose.tilt,Vector2(-1 if guest else 1,1))
		var placed := Rect2(-width*0.5,-height,width,height)
		draw_texture_rect_region(LEVIES,Rect2(placed.position+Vector2(2,2),placed.size),src,Color("160d08b8")*modulation)
		draw_texture_rect_region(LEVIES,placed,src,modulation)
		draw_set_transform(Vector2.ZERO,0)
	else:
		var face: int = u.portrait
		draw_set_transform(foot, pose.tilt, Vector2(-1 if guest else 1,1))
		var src := Rect2(362*(face%4)+1, 362*(face/4)+1, 360,360)
		draw_texture_rect_region(ENEMY_PIECES, Rect2(-46,-92,92,92), src, modulation)
		draw_set_transform(Vector2.ZERO, 0.0)
	if not u.alive and pose.hp <= 0:
		return
	# Overlapping pieces carry their health directly below their own feet.
	var x := roundf(c.x - 27)
	var y := roundf(c.y + 26)
	draw_rect(Rect2(x-3, y-2, 60, 14), Color("191813"))
	draw_rect(Rect2(x-3, y-2, 60, 14), GOLD if chosen or guest else Color("765f42"), false)
	var health := GOLD if guest else (Color("71d6b5") if u.team == 0 else Color("eb6444"))
	bar(x,y,54,6,pose.hp,u.max_hp,health)
	bar(x,y+7,54,3,pose.armor,u.max_armor,Color("bfcad2"))
	if guest or u.leader:
		var mark := "crown" if u.leader else "fame"
		_badge(c + Vector2(32,-39), mark, Color("59451c") if guest else Color("743122"))
	if rearmed(u):
		# Match rearmed fighters to their numbered portraits in the lineup.
		var pin := c + Vector2(33, -34)
		draw_circle(pin, 11.5, INK, true, -1, true)
		draw_circle(pin, 10, GOLD, true, -1, true)
		tx(str(u.id+1), pin.x-10, pin.y+5, 15, INK, strong, 20, C)
	if u.weapon == "dagger":
		_badge(c + Vector2(-32,0), "dagger", Color("123239"))
	if u.guard:
		_badge(c + Vector2(-32,-27), "armor", Color("123239"))
	if u.snared:
		_badge(c + Vector2(32,-10), "spear", Color("7b3019"))


func _badge(c: Vector2, sym: String, paper: Color):
	draw_circle(c, 13, paper, true, -1, true)
	draw_circle(c, 13, GOLD, false, 1.4, true)
	icon(sym, c.x, c.y, 20)


func _effects():
	for clip in _clips:
		var t: float = (clock - clip.at) / clip.length
		if t < 0 or t > 1: continue
		var e: Dictionary = clip.event
		match e.type:
			"hit", "miss":
				var a := center(e.from) - Vector2(0, 17)
				var b := center(e.to) - Vector2(0, 17)
				if f.units[e.id].weapon == "bow":
					if t < 0.57 and t > 0.10:
						_arrow(a, b, (t - 0.1)/0.47)
				elif t >= 0.28 and t < 0.78:
					var progress := (t - 0.28) * 2.0
					var arc := a.angle_to_point(b) + (progress - 0.5) * 2.2
					var mid := a.lerp(b, 0.56)
					draw_arc(mid, 45, arc - 0.67, arc + 0.45, 16, Color(PALE, sin(progress*PI)), 3.6, true)
					draw_arc(mid, 51, arc - 0.8, arc + 0.25, 14, Color(GOLD, sin(progress*PI)), 1.6, true)
				if t >= 0.56 and e.type == "hit":
					_sparks(b, (t - 0.56)/0.44, e.damage > 0)
			"guard":
				draw_arc(center(e.to), 22 + t*31, 0, TAU, 30, Color(BRIGHT, 1-t), 3, true)
	for i in range(_numbers.size()-1,-1,-1):
		var item := _numbers[i]
		var progress: float = (clock - item.at) / 0.83
		if progress < 0: continue
		if progress >= 1:
			_numbers.remove_at(i)
			continue
		var e: Dictionary = item.event
		var c := center(e.to)
		var text := "Miss"
		var col := PALE
		if e.type == "heal":
			text = "+%d" % e.value
			col = MINT
		elif e.type == "hit":
			text = "−%d" % e.value
			col = CORAL if e.damage > 0 else Color("bcdcea")
			if e.critical:
				text += "!"
				col = BRIGHT
		col.a = 1.0 - pow(progress, 4)
		var y := maxf(108, c.y - 33 - 52*sqrt(progress))
		tx(text, c.x-58, y, 34 if e.get("critical",false) else 28, col, strong, 116, C, true)


func _arrow(a: Vector2, b: Vector2, t: float):
	var h := minf(a.distance_to(b)*0.10, 42)
	var p := a.lerp(b,t) - Vector2(0, sin(t*PI)*h)
	var velocity := b - a - Vector2(0, cos(t*PI)*PI*h)
	draw_set_transform(p, velocity.angle())
	line(-58,0,0,0,Color("ffdd8c55"),4)
	line(-34,0,0,0,Color("29170b"),4)
	line(-34,0,0,0,PALE,1.6)
	_shape([-4,-4,7,0,-4,4],PALE,Color("3d3529"))
	line(-32,-3,-26,0,Color("dd8b55"),3)
	line(-32,3,-26,0,Color("dd8b55"),3)
	draw_set_transform(Vector2.ZERO, 0.0)


func _sparks(c: Vector2, t: float, wound: bool):
	for i in 11:
		var dir := Vector2.from_angle(i * 2.4)
		var p := c + dir * (10 + t * (25 + i * 1.4)) + Vector2(0,t*t*18)
		var col := Color("f28e65") if wound and i % 2 == 1 else BRIGHT
		draw_line(p,p+dir*8, Color(col,1-t), 2.2, true)


func _motes(site: int):
	if site in [1,5]:
		for i in 173:
			var t := clock * (0.6 + (i%11)*0.095)
			var x := fposmod(i*173.1+t*42+sin(i+t*1.95)*11,1185.0)
			var y := 85.0 + fmod(i*72.17+t*55,645.0)
			var a := 0.22+0.16*cos(i+t)
			draw_circle(Vector2(x,y),0.8+i%4*0.29,Color(0.89,0.96,1,a),true,-1,true)
		return
	if site==4:
		for i in 152:
			var x := fposmod(i*197.33-clock*214.0,1180.0)
			var y := 83.0+fmod(i*112.19+clock*(631.0+i%8*19),632.0)
			line(x+7,y,x+2,y+16,Color(0.79,0.9,0.98,0.10+i%5*0.023),1)
		return
	for i in 36:
		var x := fmod(i * 277.43 + clock * (9 + i % 6), 1186)
		var y := 102 + fmod(i * 146.37 + clock * 3.1, 606) + sin(i + clock * 0.65) * 12
		draw_circle(Vector2(x+2, y), 0.75 + (i%3)*0.29, Color(BRIGHT, 0.23 + 0.22*sin(i + 0.9*clock)))
