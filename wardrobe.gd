extends RefCounted
## Use the same sockets for the inventory, the enlarged view and every battle
## frame. Coordinates are in the 1024 × 1536 painting, with the origin at its
## top left. Only the outer transform changes for a moving or falling unit.
const BODIES := [preload("res://art/linen.png"), preload("res://art/wool.png")]
const FACES := preload("res://art/heads.png")
const SLEEVES := preload("res://art/sleeves.png")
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
const EDGES := [1.02,0.97,1.085,0.94,1.0,0.95,1.035,1.08]
# The raised shoulder and forward foot are on opposite sides of the body.
const LEAN := [-0.044,0.037,-0.031,0.027,-0.028,0.034,-0.035,0.025]
var host
var pose: Transform2D
var miniature: bool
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
	miniature = r.size.y < 128
	tone = mod if miniature else mod*Color("f5ede3")
	var factor := minf(r.size.x/1080.0, r.size.y/1660.0)
	var feet := Vector2(r.get_center().x, r.get_center().y+750*factor)
	pose = Transform2D(tilt,Vector2(factor*EDGES[hero]*(1.13 if miniature else 0.965),factor),0,feet).translated_local(Vector2(-509,-1532))
	_back()
	_legs()
	# Articulate the entire upper body about the hips so every piece, down
	# to the ring, keeps the same relationship to the hand.
	var hips := Vector2(506,776)
	pose = pose.translated_local(hips).rotated_local(LEAN[hero]).translated_local(-hips)
	_tunic()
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
		host.draw_texture_rect_region(tex,Rect2(dest.position+Vector2(-2 if flip else 2,8),size),src,Color(0.025,0.015,0.01,0.50*tone.a))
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
	var offset := Vector2(3,9).rotated(-rot)*clampf(size.y/285.0,0.25,1.0)
	if flip: offset.x *= -1
	host.gear_art(item,Rect2(-size/2+offset,size),Color(0.025,0.016,0.01,0.55*tone.a))
	host.gear_art(item,Rect2(-size/2,size),tone*tint)

func _back():
	if gear.has("cloak"):
		_item("cloak",Vector2(495,763),Vector2(948,1200),0,true,Color("a89d93"))
	if gear.get("off",{}).get("kind","")=="quiver":
		_item("off",Vector2(734,354),Vector2(387,622),0.12)

func _legs():
	if gear.has("legs"):
		if not gear.has("feet"): _linen(Rect2(140,1385,710,151))
		var n := LEGS.find(gear.legs.base_id)
		for side in [-1,1]:
			var pos := Vector2(505+side*(120 if slim else 131),1141+side*10*signf(LEAN[hero]))
			_part(HOSE,_cell(HOSE,n,3,0.29,0.009),pos,Vector2(187 if slim else 200,671),-side*0.132+LEAN[hero]*0.85,side==1)
	else:
		_linen(Rect2(150,863,720,418 if gear.has("feet") else 673))
	if gear.has("feet"):
		var n := LIMBS.find(gear.feet.base_id)
		for side in [-1,1]:
			var tall := 328 if n!=10 else 274
			_part(ENDS,_cell(ENDS,n,4,0.06,0.006),Vector2(502+side*184-LEAN[hero]*300,1527+side*12*signf(LEAN[hero])-tall*0.5),
				Vector2(242,tall),-side*0.045,side==1,Color("d4ced0") if side*LEAN[hero]<0 else Color.WHITE)

func _tunic():
	# The hem belongs above the chausses.
	var cloth := Color(CLOTH[hero])
	# A long outer coat replaces the linen hem. Keep the bare hands on
	# either side, and leave the leg layer visible below its curved edge.
	if gear.has("under"):
		_linen(Rect2(140,206,748,415),cloth)
		_linen(Rect2(140,621,164,229),cloth)
		_linen(Rect2(712,621,176,229),cloth)
	else:
		_linen(Rect2(140,206,748,652),cloth)
		# Finish the curved edge without covering the chausses in a strip of
		# the original painted trousers.
		for i in 10:
			var edge := (885+7*sin((i+0.5)*PI/10)) if not slim else 878.0
			_linen(Rect2(311+i*39,858,39,edge-858),cloth)

func _sleeves():
	var sleeve := -1
	if gear.has("under"):
		sleeve = {27:7,28:2,129:2,130:0,131:7,132:1,133:3,134:7}.get(gear.under.base_id,2)
	if gear.has("body"):
		match gear.body.icon:
			24: sleeve = 6 if gear.body.base_id==121 else 2
			25: sleeve = 0
			26: sleeve = 5 if gear.body.base_id in [127,128] else 4
	if sleeve<0: return
	var src := _cell(SLEEVES,sleeve,2,0.265,0.015)
	for side in [-1,1]:
		var pos := Vector2(507+side*(186 if slim else 199),420)
		_part(SLEEVES,src,pos,Vector2(166*width,342),-side*0.255,side==1,Color("cbc2bc") if side==1 else Color.WHITE)

func _padding():
	# Padded coats have their own hanging sleeves in the catalog art.
	# Keep just the front panel under the separate, fitted upper arms.
	var coat:Dictionary = gear.under
	var index:int = coat.base_id
	var sleeved:bool = coat.icon==28 or index in [129,130]
	var trim := 54 if sleeved else 1
	var src := Rect2(index%6*256+trim,(index%24)/6*256+1,256-2*trim,254)
	var size := Vector2((355 if sleeved else 503)*width,706)
	_part(host.GEAR_PAGES[index/24],src,Vector2(510,554),size,0,false,Color("dcd4cd"))

func _torso():
	if gear.has("under"): _padding()
	var open_armholes:bool = gear.has("body") and gear.body.icon!=25
	if not open_armholes: _sleeves()
	if gear.has("body"):
		var mail:bool = gear.body.icon==25
		var w := (549 if mail else 491)*width
		_item("body",Vector2(510,454 if mail else 429),Vector2(w,560 if mail else 461),0,false,Color("efe9df"))
	if open_armholes: _sleeves()
	if gear.has("shoulders"):
		var fur:bool = gear.shoulders.icon==17
		for side in [-1,1]:
			var x:float = 509+side*(171 if fur else 188)*width
			var mantle := Vector2(252,206) if fur else Vector2(223,213)
			_item("shoulders",Vector2(x,345 if fur else 351),mantle,-side*0.035,side==1,Color("d1c9c4") if side==1 else Color.WHITE)
	if gear.has("belt"):
		var n := STRAPS.find(gear.belt.base_id)
		var src := _cell(FITTINGS,n,4,0.025,0.25)
		var broad:bool = gear.has("body") or gear.has("under")
		var span:float = (396 if broad else 325)*width
		_part(FITTINGS,src,Vector2(510,600),Vector2(span,117),-LEAN[hero]*1.7)
	if gear.has("pouch"):
		_item("pouch",Vector2(391,684),Vector2(117,135),-0.09)
	if gear.has("charm"):
		_item("charm",Vector2(623,664),Vector2(84,109),0.10)
	if gear.has("neck"):
		var torc:bool = gear.neck.icon==22
		_item("neck",Vector2(510,277 if torc else 308),Vector2(201 if torc else 110,92 if torc else 127),0,false,Color("fff2d6"))

func _head():
	var helm:Dictionary = gear.get("head",{})
	var closed:bool = helm.get("icon",0)==14
	if closed:
		_item("head",Vector2(510,135),Vector2(255,286))
		return
	var size := Vector2(264,263) if hero==2 else Vector2(233,248)
	var center := Vector2(509,159 if slim else 151)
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
		var y := (91 if slim else 84) - (14 if n==7 else 0)
		var cap := _cell(CAPS,n,2,0.009,0.018)
		var span := Vector2(254,226) if n!=7 else Vector2(287,252)
		var at := Vector2(510 if n!=7 else 502,y)
		if hero==2:
			span.x *= 1.08
			at.y -= 6
		# The far cheek strap passes behind the head. Only the brow, the
		# nasal bar and the near strap belong in front of the face.
		var cut := 0.54 if n==7 else 0.52
		var left := 0.84 if n==7 else 0.81
		var front := Rect2(cap.position,cap.size*Vector2(1,cut))
		_part(CAPS,front,at-Vector2(0,span.y*(1-cut)/2),span*Vector2(1,cut))
		var near := Rect2(cap.position+Vector2(0,cap.size.y*cut),cap.size*Vector2(left,1-cut))
		_part(CAPS,near,at+Vector2(-span.x*(1-left)/2,span.y*cut/2),span*Vector2(left,1-cut),0,false,Color.WHITE,false)

func _arms():
	if gear.has("arms"):
		var n := STRAPS.find(gear.arms.base_id)
		for side in [-1,1]:
			_part(FITTINGS,_cell(FITTINGS,n,4,0.188,0.012),Vector2(509+side*(231 if slim else 244),620),
				Vector2(146,227),-side*0.25,side==1)
	_weapon()
	if gear.has("hands"):
		var n := LIMBS.find(gear.hands.base_id)
		for side in [-1,1]:
			_part(ENDS,_cell(ENDS,n,4,0.1,0.009),Vector2(508+side*(508-hand.x),hand.y-19),
				Vector2(147,162),-side*0.08,side==1)
	else:
		# Redraw the gripping fingers in front of the shaft.
		_linen(Rect2(hand.x-49,hand.y-51,99,110))
		_linen(Rect2(1015-hand.x-44,hand.y-50,89,110))
	if gear.has("ring"):
		_item("ring",hand+Vector2(-15,17),Vector2(35,31),0.23,false,Color(1.32,1.24,1.11))
	if gear.get("off",{}).get("kind","")=="shield":
		var round_shield:bool = gear.off.icon==8
		_item("off",Vector2(826,701),Vector2(429,426 if round_shield else 524),0.13)

func _weapon():
	var w:Dictionary = gear.get("main",{})
	if not w:
		# The spare knife is painted next to the relics.
		_part(host.GEAR_PAGES[8],Rect2(516,776,242,239),hand+Vector2(-49,86),Vector2(247,247),-0.32)
		return
	# Work in weapon space, with the length axis vertical and the origin
	# at the palm. A sword hangs point down, a polearm stays upright.
	var span := 614.0
	var grip := Vector2(0.203,0.795)
	var across := 0.64
	var angle := PI+0.292
	var align := -PI/4
	match w.weapon:
		"sword":
			if w.base_id==53: across = 0.54
			if w.trophy_id==0:
				grip = Vector2(0.81,0.19)
				align += PI
		"axe":
			grip = Vector2(0.276,0.649)
			span = 594
			angle = -0.305
			align = -0.57
			across = 0.79
		"spear":
			span = 720
			grip = Vector2(0.31,0.687)
			angle = -0.16
			across = 0.63
		"bow":
			span = 787
			grip = Vector2(0.336,0.505) if w.base_id==6 else Vector2(0.369,0.49)
			if w.base_id>=66:
				grip = Vector2(0.404,0.457)
				if w.base_id in [68,69,70]: grip = Vector2(0.394,0.424)
			angle = -0.015
			across = 0.94
	var tr := Transform2D(angle-LEAN[hero],Vector2(across,1),0,hand).rotated_local(align)
	host.draw_set_transform_matrix(pose*tr)
	var dest := Rect2(-grip*span,Vector2.ONE*span)
	host.gear_art(w,Rect2(dest.position+Vector2(-4,5),dest.size),Color(0.045,0.025,0.01,0.44*tone.a))
	host.gear_art(w,dest,tone)
