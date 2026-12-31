extends RefCounted
## Shared item illustrations. Source rectangles exclude the narrowly spaced
## edges of adjacent sprites, including the irregular rows of the lower sheets.
const HELMS = preload("res://art/helms.png")
const HELMET_BOUNDS := {
	12:Rect2(7,3,301,301), 84:Rect2(311,3,313,301), 85:Rect2(628,3,326,301),
	86:Rect2(955,3,300,301), 13:Rect2(1256,3,312,301),
	87:Rect2(1,308,282,311), 88:Rect2(289,308,346,306), 89:Rect2(637,305,298,303),
	14:Rect2(0,623,297,378), 90:Rect2(310,623,306,378), 91:Rect2(618,623,300,378),
	92:Rect2(931,622,313,379), 203:Rect2(1252,607,316,394)}
const CHESTS = preload("res://art/cuirass.png")
const STEEL = preload("res://art/harness.png")
const FIELD = preload("res://art/fieldkit.png")
const CLOTH = preload("res://art/coats.png")
const ROAD = preload("res://art/veteran.png")
const VETERAN := [7,71,3,59,62,5,11,83,105,211,161,167,140,146,152,201]
const MAIL := [24,120,121,122,25,123,124,125]
const PLATE := [26,126,127,128,16,96,97,98,139,145,160,166,151,193,118,176]
const ARMS := [0,1,53,51,77,76,75,74,89,88,14,92,110,19,188,194]
const PADDING := [27,28,129,130,131,132,133,134]
const ROUGH := [109,103]
# The iron fixings on these pieces are cooler than the old decorative brass.
const OXIDE := [20,30,34,39,70,87,94,104,107,108,114,115,116,117,119,158,174,175,177,189,199]

static func cell(tex:Texture2D, i:int, rows:int, mx:=0.01, my:=0.01) -> Rect2:
	var size := tex.get_size()/Vector2(4,rows)
	var origin := size*Vector2(i%4,i/4)
	return Rect2(origin+size*Vector2(mx,my),size*Vector2(1-2*mx,1-2*my))

static func source(tex:Texture2D,n:int) -> Rect2:
	if tex==CHESTS:
		return cell(tex,n,3,0.014,0.016)
	var cuts := [1,313,626,942,1251]
	if tex==ROAD: cuts = [1,307,626,940,1252]
	if tex==FIELD: cuts = [3,315,630,923,1245]
	if tex==STEEL: cuts = [2,317,624,943,1251]
	var pad := 0.016*tex.get_width()/4.0
	var y:int = cuts[n/4]
	var bottom:int = cuts[1+n/4]
	return Rect2(n%4*tex.get_width()/4.0+pad,y+3,tex.get_width()/4.0-2*pad,bottom-y-6)

static func region(id:int) -> Array:
	if id in HELMET_BOUNDS: return [HELMS,HELMET_BOUNDS[id]]
	if id in VETERAN: return [ROAD,source(ROAD,VETERAN.find(id))]
	if id in MAIL: return [CHESTS,source(CHESTS,MAIL.find(id))]
	if id in PLATE: return [STEEL,source(STEEL,PLATE.find(id))]
	if id in ARMS: return [FIELD,source(FIELD,ARMS.find(id))]
	if id in ROUGH: return [CLOTH,source(CLOTH,10+ROUGH.find(id))]
	return []
