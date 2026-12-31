extends RefCounted
## Fixed world units shared by the map, the hour clock and every AI group.
const SIZE := Vector2(3200,1800)
const PLACES := [
	Vector2(1450,1005), Vector2(901,691), Vector2(820,1253),
	Vector2(1954,572), Vector2(2285,1342), Vector2(2646,364),
	Vector2(377,387), Vector2(912,325), Vector2(1442,387),
	Vector2(370,879), Vector2(2099,262), Vector2(1995,1615),
	Vector2(1330,1495), Vector2(2800,1310), Vector2(457,1540), Vector2(2486,822)]
const OCEAN := [Vector2(2020,1800),Vector2(2340,1664),Vector2(2660,1595),
	Vector2(2850,1496),Vector2(2940,1412),Vector2(3062,1340),Vector2(3200,1268),Vector2(3200,1800)]
const RIVER := [Vector2(1520,0),Vector2(1348,161),Vector2(1571,259),Vector2(1419,403),
	Vector2(1435,508),Vector2(1252,610),Vector2(1580,741),Vector2(1661,798),
	Vector2(1418,893),Vector2(1724,1020),Vector2(2100,1203),Vector2(2128,1262),
	Vector2(2297,1360),Vector2(2366,1513),Vector2(2550,1700)]
const BRIDGES := [Vector2(1435,508),Vector2(1580,741),Vector2(1724,1020),Vector2(2128,1262)]
const STEP := 25
static var _grid:AStarGrid2D
static var _sea := PackedVector2Array(OCEAN)

static func speed(pos:Vector2)->float:
	if not pos.is_finite() or pos.x<20 or pos.x>3180 or pos.y<20 or pos.y>1780: return 0
	if Geometry2D.is_point_in_polygon(pos,_sea): return 0
	if pos.y<345 or pos.x<253: return 0.61
	if pos.y<480 or pos.x<385: return 0.78
	if pos.x>1220 and pos.x<2360:
		for bridge in BRIDGES:
			if pos.distance_squared_to(bridge)<2800: return 1.0
		for i in range(2,RIVER.size()):
			var a:Vector2 = RIVER[i-1]
			var b:Vector2 = RIVER[i]
			if pos.y<a.y-22 or pos.y>b.y+22: continue
			if pos.distance_squared_to(Geometry2D.get_closest_point_to_segment(pos,a,b))<425:
				return 0.50
	if pos.y>1330: return 0.80
	return 1.0

static func path(a:Vector2,b:Vector2)->PackedVector2Array:
	if speed(a)==0 or speed(b)==0: return PackedVector2Array()
	if _grid==null:
		_grid = AStarGrid2D.new()
		_grid.region = Rect2i(0,0,129,73)
		_grid.cell_size = Vector2.ONE*STEP
		_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		_grid.update()
		for y in 73:
			for x in 129:
				var tile := Vector2i(x,y)
				var rate := speed(Vector2(tile)*STEP)
				if rate==0: _grid.set_point_solid(tile)
				else: _grid.set_point_weight_scale(tile,1.0/rate)
	var start := _nearest(a)
	var end := _nearest(b)
	var route := _grid.get_point_path(start,end)
	if not route: return PackedVector2Array()
	route[0] = a
	if route.size()==1: route.append(b)
	else: route[-1] = b
	# Smooth grid stairs without cutting the coast or bypassing river crossings.
	var road := PackedVector2Array([a])
	var last := 0
	while last < route.size()-1:
		var stop := mini(route.size()-1,last+9)
		while stop>last+1:
			var clear := true
			for j in range(1,stop-last):
				var projected := route[last].lerp(route[stop],float(j)/(stop-last))
				if projected.distance_to(route[last+j])>34 or speed(projected)<speed(route[last+j])-0.14:
					clear = false
					break
			if clear: break
			stop -= 1
		road.append(route[stop])
		last = stop
	return road

static func _nearest(at:Vector2)->Vector2i:
	var tile := Vector2i((at/STEP).round())
	if not _grid.is_point_solid(tile): return tile
	var best := INF
	var result := tile
	for dx in range(-2,3):
		for dy in range(-2,3):
			var other := tile + Vector2i(dx,dy)
			if not _grid.is_in_boundsv(other) or _grid.is_point_solid(other): continue
			var d := at.distance_squared_to(Vector2(other)*STEP)
			if d < best:
				best = d
				result = other
	return result
