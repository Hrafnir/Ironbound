extends RefCounted
## Fixed world units shared by the map, the hour clock and every AI group.
# The old realm keeps its original coordinates for saves and live orders.
const ORIGIN := Vector2(-3200,-1800)
const SIZE := Vector2(6400,3600)
const LIMIT := ORIGIN + SIZE
const PLACES := [
	Vector2(1450,1005), Vector2(901,691), Vector2(820,1253),
	Vector2(1954,572), Vector2(2285,1342), Vector2(2646,364),
	Vector2(377,387), Vector2(912,325), Vector2(1442,387),
	Vector2(370,879), Vector2(2099,262), Vector2(1995,1615),
	Vector2(1330,1495), Vector2(2800,1310), Vector2(457,1540), Vector2(2486,822),
	# Western downs
	Vector2(-2700,375), Vector2(-1770,290), Vector2(-750,375), Vector2(-2265,855),
	Vector2(-1220,930), Vector2(-2750,1440), Vector2(-1690,1440), Vector2(-480,1370),
	# Northern moors
	Vector2(-2670,-1380), Vector2(-1600,-1460), Vector2(-520,-1330), Vector2(-2250,-870),
	Vector2(-1060,-920), Vector2(-2680,-365), Vector2(-1640,-330), Vector2(-510,-390),
	# Frostmarch
	Vector2(430,-1390), Vector2(1490,-1460), Vector2(2620,-1380), Vector2(910,-905),
	Vector2(2080,-865), Vector2(430,-390), Vector2(1520,-355), Vector2(2750,-430),
]
const OCEAN := [Vector2(2020,1800),Vector2(2340,1664),Vector2(2660,1595),
	Vector2(2850,1496),Vector2(2940,1412),Vector2(3062,1340),Vector2(3200,1268),Vector2(3200,1800)]
const RIVER := [Vector2(1520,0),Vector2(1348,161),Vector2(1571,259),Vector2(1419,403),
	Vector2(1435,508),Vector2(1252,610),Vector2(1580,741),Vector2(1661,798),
	Vector2(1418,893),Vector2(1724,1020),Vector2(2100,1203),Vector2(2128,1262),
	Vector2(2297,1360),Vector2(2366,1513),Vector2(2550,1700)]
const BRIDGES := [Vector2(1435,508),Vector2(1580,741),Vector2(1724,1020),Vector2(2128,1262)]
# Beds traced along the painted waterways. The western crossings are
# shallow fords. The northern valley has four stone bridges and a spur.
const CHANNELS := [
	[Vector2(-3194,1163),Vector2(-3118,1201),Vector2(-3045,1197),Vector2(-2989,1211),Vector2(-2930,1255),
		Vector2(-2865,1285),Vector2(-2777,1280),Vector2(-2670,1253),Vector2(-2588,1255),Vector2(-2532,1280),
		Vector2(-2549,1339),Vector2(-2534,1366),Vector2(-2463,1383),Vector2(-2364,1379),Vector2(-2320,1368),
		Vector2(-2251,1333),Vector2(-2216,1299),Vector2(-2144,1282),Vector2(-2048,1295),Vector2(-2011,1326),
		Vector2(-2033,1356),Vector2(-2086,1389),Vector2(-2054,1423),Vector2(-1975,1433),Vector2(-1885,1417),
		Vector2(-1841,1379),Vector2(-1784,1360),Vector2(-1703,1349),Vector2(-1644,1360),Vector2(-1589,1385),
		Vector2(-1497,1391),Vector2(-1399,1349),Vector2(-1313,1341),Vector2(-1248,1350),Vector2(-1196,1377),
		Vector2(-1219,1423),Vector2(-1185,1454),Vector2(-1066,1463),Vector2(-961,1448),Vector2(-884,1421),
		Vector2(-792,1425),Vector2(-723,1448),Vector2(-704,1490),Vector2(-616,1511),Vector2(-484,1492),
		Vector2(-425,1471),Vector2(-398,1433),Vector2(-296,1393),Vector2(-160,1385)],
	[Vector2(-2733,-1591),Vector2(-2773,-1542),Vector2(-2758,-1521),Vector2(-2687,-1492),Vector2(-2678,-1477),
		Vector2(-2739,-1435),Vector2(-2722,-1416),Vector2(-2555,-1373),Vector2(-2500,-1345),Vector2(-2532,-1318),
		Vector2(-2593,-1276),Vector2(-2685,-1255),Vector2(-2725,-1238),Vector2(-2737,-1196),Vector2(-2687,-1167),
		Vector2(-2614,-1155),Vector2(-2584,-1136),Vector2(-2637,-1104),Vector2(-2555,-1067),Vector2(-2580,-1046),
		Vector2(-2639,-1031),Vector2(-2689,-1010),Vector2(-2670,-987),Vector2(-2729,-958),Vector2(-2754,-935),
		Vector2(-2710,-916),Vector2(-2574,-867),Vector2(-2584,-840),Vector2(-2534,-813),Vector2(-2434,-792),
		Vector2(-2375,-769),Vector2(-2423,-735),Vector2(-2316,-692),Vector2(-2201,-664),Vector2(-2096,-618),
		Vector2(-2115,-595),Vector2(-2220,-543),Vector2(-2201,-505),Vector2(-2109,-471),Vector2(-2013,-459),
		Vector2(-2034,-423),Vector2(-2013,-402),Vector2(-1876,-375),Vector2(-1799,-352),Vector2(-1705,-352),
		Vector2(-1661,-339),Vector2(-1696,-298),Vector2(-1610,-252),Vector2(-1449,-206)],
	[Vector2(1860,-1570),Vector2(1772,-1492),Vector2(1667,-1437),Vector2(1611,-1368),Vector2(1631,-1329),
		Vector2(1615,-1305),Vector2(1464,-1253),Vector2(1395,-1205),Vector2(1447,-1152),Vector2(1405,-1090),
		Vector2(1437,-1046),Vector2(1596,-1018),Vector2(1569,-968),Vector2(1474,-922),Vector2(1506,-882),
		Vector2(1623,-857),Vector2(1701,-821),Vector2(1684,-782),Vector2(1569,-740),Vector2(1466,-677),
		Vector2(1384,-614),Vector2(1397,-562),Vector2(1481,-524),Vector2(1646,-486),Vector2(1688,-446),
		Vector2(1686,-394),Vector2(1732,-311),Vector2(1703,-242),Vector2(1566,-140),Vector2(1491,-40)],
	[Vector2(2111,-937),Vector2(1987,-893),Vector2(1799,-851),Vector2(1705,-821)],
]
const FORDS := [
	Vector2(-2930,1255),Vector2(-2320,1368),Vector2(-1589,1385),Vector2(-1066,1463),Vector2(-484,1492),
	Vector2(-2725,-1238),Vector2(-2639,-1031),Vector2(-2375,-769),Vector2(-2220,-543),Vector2(-2013,-402),
		Vector2(-1696,-298),
	Vector2(1631,-1329),Vector2(1405,-1090),Vector2(1466,-677),Vector2(1686,-394),Vector2(2111,-937),
]
const CELL := 128.0
static var _stream_cells := {}
const STEP := 25
static var _grid:AStarGrid2D
static var _sea := PackedVector2Array(OCEAN)

# Index stream segments once. Long marches sample ground every ten units.
static func _stream(pos: Vector2) -> bool:
	if _stream_cells.is_empty():
		for channel in CHANNELS:
			for i in range(1, channel.size()):
				var a: Vector2 = channel[i-1]
				var b: Vector2 = channel[i]
				var bounds := Rect2(a, b-a).abs().grow(25.0)
				var lo := Vector2i((bounds.position / CELL).floor())
				var hi := Vector2i((bounds.end / CELL).floor())
				for y in range(lo.y,hi.y + 1):
					for x in range(lo.x,hi.x + 1):
						var key := Vector2i(x,y)
						if not _stream_cells.has(key): _stream_cells[key] = []
						_stream_cells[key].append([a,b])
	var cell := Vector2i((pos / CELL).floor())
	if not _stream_cells.has(cell): return false
	for line in _stream_cells[cell]:
		if pos.distance_squared_to(Geometry2D.get_closest_point_to_segment(pos,line[0],line[1])) < 575:
			return true
	return false


static func _frontier(pos: Vector2) -> float:
	if _stream(pos):
		for ford in FORDS:
			if pos.distance_squared_to(ford) < 2401: return 1.0
		return 0.50
	if pos.x < 0:
		# Timber slows the column on the western downs. Two saddles
		# through the ridge keep the old valley reachable at both ends.
		if pos.y >= 0:
			if pos.x > -485:
				var saddle := absf(pos.y-790)<107 or absf(pos.y-1360)<115
				return 0.93 if saddle else (0.60 if pos.x > -260 else 0.73)
			if pos.distance_squared_to(Vector2(-2590,945)) < 174000 or pos.distance_squared_to(Vector2(-1270,1495)) < 111000:
				return 0.76
			if pos.distance_squared_to(Vector2(-1610,265)) < 87500: return 0.84
			return 1.0
		# Snowfields and wooded foothills fringe the moor.
		if pos.y < -1580 or pos.x < -2900 or (pos.x > -320 and pos.y < -648): return 0.57
		if pos.y < -1290 or pos.x < -2640: return 0.70
		if pos.distance_squared_to(Vector2(-1950,-795)) < 141000 or pos.distance_squared_to(Vector2(-750,-1180)) < 77800:
			return 0.68
		return 0.87
	# The northern valley follows a fold between the two snowy ridges.
	var ridge := absf(pos.y + 925.0 - 140.0*sin(pos.x*0.003))
	if ridge < 226: return 0.96
	if ridge < 485: return 0.82
	if ridge < 720: return 0.69
	return 0.57


static func speed(pos:Vector2)->float:
	if not pos.is_finite() or pos.x<ORIGIN.x or pos.x>LIMIT.x or pos.y<ORIGIN.y or pos.y>LIMIT.y: return 0
	if pos.x<0 or pos.y<0: return _frontier(pos)
	if pos.x>=2020 and pos.y>=1268 and Geometry2D.is_point_in_polygon(pos,_sea): return 0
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
		# Grid IDs use signed world coordinates, just like the campaign.
		_grid.region = Rect2i(Vector2i(ORIGIN/STEP), Vector2i(SIZE/STEP) + Vector2i.ONE)
		_grid.cell_size = Vector2.ONE*STEP
		_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		_grid.update()
		for y in range(_grid.region.position.y,_grid.region.end.y):
			for x in range(_grid.region.position.x,_grid.region.end.x):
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
