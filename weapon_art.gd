extends RefCounted
## Each row describes a real handle, not the center of an inventory tile.
## Pattern ID (200+ for relics), left edge, right edge, palm x, worn length.
const SWORDS := [
	[0,20,205,114,682], [1,207,404,304,814], [50,408,590,500,747],
	[51,600,786,694,775], [52,797,977,887,659], [53,985,1176,1081,798],
	[48,1190,1360,1272,582], [49,1379,1560,1472,686], [200,1575,1753,1665,768]]
const AXES := [
	[2,3,185,144,627], [3,201,379,340,694], [54,402,561,521,487],
	[55,571,788,679,594], [56,791,943,905,572], [57,951,1150,1109,757],
	[58,1160,1336,1294,670], [59,1351,1531,1497,722], [202,1545,1758,1718,753]]
const SPEARS := [
	[4,78,192,134,1434], [5,270,399,334,1466], [60,480,581,531,1388],
	[61,852,952,895,1360], [62,658,762,713,1498], [63,1220,1320,1272,1390],
	[64,1405,1505,1455,1472], [65,1042,1140,1092,1482], [208,1585,1685,1637,1496]]
const BOWS := [
	[6,47,202,83,976], [7,240,395,271,1290], [66,420,579,452,1088],
	[67,610,770,644,924], [68,799,961,834,1236], [69,991,1147,1027,1260],
	[70,1183,1331,1216,1110], [71,1365,1519,1398,1315], [204,1552,1711,1582,1208]]
const FAMILIES := [
	# texture, patterns, palm y, scale across the haft, carrying angle
	[preload("res://art/blades.png"),SWORDS,707,0.90,PI+0.293],
	[preload("res://art/hatchets.png"),AXES,680,1.04,-0.172],
	[preload("res://art/poles.png"),SPEARS,452,0.70,-0.025],
	[preload("res://art/staves.png"),BOWS,443,0.98,-0.039],
]

static func build() -> Dictionary:
	var all := {}
	for i in FAMILIES.size():
		var group:Array = FAMILIES[i]
		for row in group[1]:
			var rect := Rect2(row[1],0,row[2]-row[1],887)
			var anchor := Vector2(row[3]-row[1],group[2])/rect.size
			var size := rect.size*Vector2(group[3],1)*float(row[4])/rect.size.y
			all[row[0]] = {"texture":group[0],"src":rect,"anchor":anchor,
				"size":size,"angle":group[4],"family":i}
	return all

static var pieces := build()

# Use the same steel and timber in the shop. The spearhead and socket
# are the identifying features of a spear at the smallest icon size.
static func icon(host, id:int, tile:Rect2, tint:Color):
	var part:Dictionary = pieces[id]
	var src:Rect2 = part.src
	var texture:Texture2D = part.texture
	var k:int = part.family
	if k==2: src.size.y = 440
	if k==1: src.size.y = 780
	var height := minf(tile.size.x,tile.size.y)*1.18
	var width := height*src.size.x/src.size.y*1.31
	var xy := PackedVector2Array()
	var uv := PackedVector2Array()
	for corner in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
		var offset:Vector2 = (corner-Vector2(0.5,0.5))*Vector2(width,height)
		if k==1: offset.x += width*0.20
		xy.append(tile.get_center()+offset.rotated(PI/4))
		uv.append((src.position+src.size*corner)/texture.get_size())
	host.draw_polygon(xy,PackedColorArray([tint]),uv,texture)
