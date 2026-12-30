extends RefCounted
## Use the same sockets for the inventory, the enlarged view and every battle
## frame. Coordinates are in the 1024 × 1536 painting, with the origin at its
## top left. Only the outer transform changes for a moving or falling unit.
const BODIES := [preload("res://art/linen.png"), preload("res://art/wool.png")]
const FACES := preload("res://art/heads.png")
const CAPS := preload("res://art/caps.png")
const HOSE := preload("res://art/hose.png")
const FITTINGS := preload("res://art/straps.png")
const ENDS := preload("res://art/extremities.png")
# Catalog numbers in the fitted atlases, in row order. They are independent
# of the physical instance ID, item owner and tempering level.
const OPEN := [12,84,85,86,13,87,88,89]
const LEGS := [35,153,154,155,36,156,157,158,37,159,160,161]
const STRAPS := [33,34,147,148,149,150,151,152,29,30,135,136,137,138,139,140]
const LIMBS := [31,32,141,142,143,144,145,146,38,39,162,163,164,165,166,167]
const CLOTH := ["9ebdc0","8dae95","d0a174","edc670","939faa","97a186","a2bacc","bd9776"]
const EDGES := [1.0,0.97,1.085,0.94,1.0,0.95,1.035,1.08]
var host
var pose: Transform2D
var tone: Color
var gear: Dictionary
var body: Texture2D
var slim: bool
var hand: Vector2
var width: float
var hero: int

func render(canvas, soldier:Dictionary, r:Rect2, mod:Color, tilt:float):
	if soldier.is_empty(): return
	host = canvas
	gear = soldier.gear
	hero = soldier.portrait
	slim = hero in [1,4,6]
	body = BODIES[int(slim)]
	width = 0.91 if slim else 1.0
	hand = Vector2(252,767) if slim else Vector2(238,783)
	tone = mod
	var factor := minf(r.size.x/1080.0, r.size.y/1660.0)
	var feet := Vector2(r.get_center().x, r.get_center().y+750*factor)
	pose = Transform2D(tilt,Vector2(factor*EDGES[hero]*(1.13 if r.size.y<128 else 1.0),factor),0,feet).translated_local(Vector2(-509,-1532))
	_back()
	_legs()
	_torso()
	_head()
	_arms()
	host.draw_set_transform_matrix(Transform2D.IDENTITY)
	host = null
	gear = {}

func _part(tex:Texture2D,src:Rect2,at:Vector2,size:Vector2,rot:=0.0,flip:=false,tint:=Color.WHITE,shadow:=true):
	var local := Transform2D(rot,Vector2(-1 if flip else 1,1),0,at)
	host.draw_set_transform_matrix(pose*local)
	var dest := Rect2(-size/2,size)
	if shadow:
		host.draw_texture_rect_region(tex,Rect2(dest.position+Vector2(2,7),size),src,Color(0.025,0.015,0.01,0.62*tone.a))
	host.draw_texture_rect_region(tex,dest,src,tint*tone)

func _cell(tex:Texture2D,i:int,rows:int,trim_x:=0.0,trim_y:=0.0) -> Rect2:
	var size := tex.get_size()/Vector2(4,rows)
	var origin := size*Vector2(i%4,i/4)
	return Rect2(origin+size*Vector2(trim_x,trim_y),size*Vector2(1-2*trim_x,1-2*trim_y))

func _linen(r:Rect2,col:=Color.WHITE):
	_part(body,r,r.get_center(),r.size,0,false,col,false)

func _item(slot:String,at:Vector2,size:Vector2,rot:=0.0,flip:=false,tint:=Color.WHITE):
	var item:Dictionary = gear[slot]
	var tr := Transform2D(rot,Vector2(-1 if flip else 1,1),0,at)
	host.draw_set_transform_matrix(pose*tr)
	host.gear_art(item,Rect2(-size/2+Vector2(2,8),size),Color(0.02,0.01,0.008,0.65*tone.a))
	host.gear_art(item,Rect2(-size/2,size),tone*tint)

func _back():
	if gear.has("cloak"):
		_item("cloak",Vector2(502,759),Vector2(923,1210),0,true,Color("bdaf9e"))
	if gear.get("off",{}).get("kind","")=="quiver":
		_item("off",Vector2(713,355),Vector2(423,628),0.06)

func _legs():
	if gear.has("legs"):
		if not gear.has("feet"): _linen(Rect2(140,1385,710,151))
		var n := LEGS.find(gear.legs.base_id)
		for side in [-1,1]:
			var pos := Vector2(505+side*131,1121)
			_part(HOSE,_cell(HOSE,n,3,0.29,0.009),pos,Vector2(205,684),-side*0.132,side==1)
	else:
		_linen(Rect2(150,863,720,418 if gear.has("feet") else 673))
	if gear.has("feet"):
		var n := LIMBS.find(gear.feet.base_id)
		for side in [-1,1]:
			var tall := 328 if n!=10 else 274
			_part(ENDS,_cell(ENDS,n,4,0.06,0.006),Vector2(502+side*184,1535-tall*0.5),
				Vector2(256,tall),-side*0.045,side==1)
	# The hem belongs above the chausses.
	var cloth := Color(CLOTH[hero])
	_linen(Rect2(140,206,748,658),cloth)
	_linen(Rect2(238,864,520,31),cloth)

func _torso():
	if gear.has("under"):
		var coat:Dictionary = gear.under
		var sleeved:bool = coat.icon==28 or coat.base_id in [129,130]
		_item("under",Vector2(510,548),Vector2((560 if sleeved else 507)*width,681))
	if gear.has("body"):
		var id:int = gear.body.icon
		var mail:bool = id==25
		var w := (548 if mail else 480)*width
		_item("body",Vector2(510,463 if mail else 434),Vector2(w,601 if mail else 495))
	if gear.has("shoulders"):
		var fur:bool = gear.shoulders.icon==17
		for side in [-1,1]:
			var x:float = 509+side*(193 if fur else 210)*width
			_item("shoulders",Vector2(x,322),Vector2(271 if fur else 223,237 if fur else 218),-side*0.12,side==1)
	if gear.has("belt"):
		var n := STRAPS.find(gear.belt.base_id)
		var src := _cell(FITTINGS,n,4,0.025,0.25)
		var broad:bool = gear.has("body") or gear.has("under")
		var span:float = (426 if broad else 325)*width
		_part(FITTINGS,src,Vector2(510,584),Vector2(span,146))
	if gear.has("pouch"):
		_item("pouch",Vector2(400,679),Vector2(138,162),-0.12)
	if gear.has("charm"):
		_item("charm",Vector2(597,666),Vector2(108,150),0.14)
	if gear.has("neck"):
		var torc:bool = gear.neck.icon==22
		_item("neck",Vector2(509,277 if torc else 331),Vector2(223 if torc else 162,115 if torc else 187),0,false,Color("fff2d6"))

func _head():
	var helm:Dictionary = gear.get("head",{})
	var closed:bool = helm.get("icon",0)==14
	if closed:
		_item("head",Vector2(510,114),Vector2(295,313))
		return
	var size := Vector2(289,278) if hero==2 else Vector2(258,269)
	var center := Vector2(509,150 if slim else 140)
	var src := _cell(FACES,hero,2,0.007,0.009)
	if helm:
		# Hair at the crown tucks into open helmets, while eyes, nose and
		# the wearer's beard remain visible below the brow.
		var trim := 0.16
		src.position.y += src.size.y*trim
		src.size.y *= 1.0-trim
		center.y += size.y*trim/2
		size.y *= 1.0-trim
	_part(FACES,src,center,size)
	if helm:
		var n := OPEN.find(helm.base_id)
		var y := (75 if slim else 65) - (15 if n==7 else 0)
		_part(CAPS,_cell(CAPS,n,2,0.005,0.008),Vector2(510,y),Vector2(302 if n!=7 else 337,247 if n!=7 else 280))

func _arms():
	if gear.has("arms"):
		var n := STRAPS.find(gear.arms.base_id)
		for side in [-1,1]:
			_part(FITTINGS,_cell(FITTINGS,n,4,0.188,0.012),Vector2(509+side*(231 if slim else 244),620),
				Vector2(153,231),-side*0.25,side==1)
	_weapon()
	if gear.has("hands"):
		var n := LIMBS.find(gear.hands.base_id)
		for side in [-1,1]:
			_part(ENDS,_cell(ENDS,n,4,0.1,0.009),Vector2(508+side*(508-hand.x),hand.y-19),
				Vector2(157,174),-side*0.08,side==1)
	else:
		# Redraw the gripping fingers in front of the shaft.
		_linen(Rect2(hand.x-49,hand.y-51,99,110))
		_linen(Rect2(1015-hand.x-44,hand.y-50,89,110))
	if gear.has("ring"):
		_item("ring",hand+Vector2(-15,17),Vector2(41,36),0.23,false,Color(1.32,1.24,1.11))
	if gear.get("off",{}).get("kind","")=="shield":
		var round_shield:bool = gear.off.icon==8
		_item("off",Vector2(817,671),Vector2(422,420 if round_shield else 510),0.17)

func _weapon():
	var w:Dictionary = gear.get("main",{})
	if not w:
		# The spare knife is painted next to the relics.
		_part(host.GEAR_PAGES[8],Rect2(516,776,242,239),hand+Vector2(-49,86),Vector2(247,247),-0.32)
		return
	var span := 554.0
	var grip := Vector2(0.21,0.81)
	var angle := -0.94
	match w.weapon:
		"axe":
			grip = Vector2(0.235,0.747)
			span = 524
			angle = -0.85
		"spear":
			span = 605
			grip = Vector2(0.245,0.755)
			angle = -0.96
		"bow":
			span = 720
			grip = Vector2(0.32,0.475) if w.base_id==6 else Vector2(0.316,0.432)
			angle = -0.8
	if w.trophy_id==0:
		grip=Vector2(0.81,0.19)
		angle+=PI
	var unit := Vector2.ONE*span
	var mid := hand+((Vector2(0.5,0.5)-grip)*unit).rotated(angle)
	_item("main",mid,unit,angle)
