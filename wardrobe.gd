extends RefCounted
## Two articulated arms, two legs and a torso share a local coordinate system.
## All dimensions are in the 1024 x 1536 portrait. The equipped instance is
## the only source of appearance, including during preview and battle.
const Fit = preload("res://fitted.gd")
const FACES := preload("res://art/heads.png")
const SLEEVES := preload("res://art/sleeves.png")
const CAPS := preload("res://art/caps.png")
const HOSE := preload("res://art/hose.png")
const FITTINGS := preload("res://art/straps.png")
const ENDS := preload("res://art/extremities.png")
const OPEN := [12,84,85,86,13,87,88,89]
const LEGS := [35,153,154,155,36,156,157,158,37,159,160,161]
const STRAPS := [33,34,147,148,149,150,151,152,29,30,135,136,137,138,139,140]
const LIMBS := [31,32,141,142,143,144,145,146,38,39,162,163,164,165,166,167]
const CLOTH := ["777065","918768","997b65","8e795f","78665d","67645e","646c66","93684f"]
const WIDTH := [1.02,0.91,1.08,0.94,0.97,0.96,0.95,1.07]
const LEAN := [-0.055,0.032,-0.032,0.024,-0.038,0.027,-0.027,0.025]
const STEP := [40,14,27,51,34,22,44,26]
const SHOULDER := [0,10,-4,12,3,5,6,-8]
const FAR := Color("b6aea6")
var host
var pose:Transform2D
var tone:Color
var gear:Dictionary
var hero:int
var slim:bool
var small:bool
var width:float
var hand:Vector2
var weapon:String
var shield:bool

func render(canvas,soldier:Dictionary,r:Rect2,mod:Color,tilt:float):
	if soldier.is_empty(): return
	host = canvas
	gear = soldier.gear
	hero = soldier.portrait
	slim = hero in [1,4,6]
	small = r.size.y < 128
	weapon = gear.get("main",{}).get("weapon","knife")
	shield = gear.get("off",{}).get("kind","")=="shield"
	width = WIDTH[hero]
	tone = mod
	var k := minf(r.size.x/1100.0,r.size.y/1628.0)
	var origin := r.get_center()+Vector2(0,746*k)
	pose = Transform2D(tilt,Vector2(k*(1.16 if small else 1.0),k),0,origin).translated_local(Vector2(-510,-1532))
	_back()
	_leg(1)
	_leg(-1)
	var hips := Vector2(503,716)
	pose = pose.translated_local(hips).rotated_local(LEAN[hero]).translated_local(-hips)
	if gear.get("off",{}).get("kind","")=="quiver":
		_item("off",Vector2(681,356),Vector2(352,620),0.31,false,Color("dac9b4"))
	_arm(1)
	_torso()
	_head()
	_arm(-1)
	if shield:
		var round_shield:bool = gear.off.icon==8
		var tower:bool = gear.off.base_id==74
		var size := Vector2(480,451) if round_shield else Vector2(476,587)
		if tower: size = Vector2(491,628)
		_item("off",Vector2(838,714),size,-0.125,false,Color("e6d9c8"))
	host.draw_set_transform_matrix(Transform2D.IDENTITY)
	host = null
	gear = {}

# Shade pieces in screen space, so the near shoulder catches the light and
# the opposite side of the body recedes even for mirrored parts.
func _part(tex:Texture2D,src:Rect2,at:Vector2,size:Vector2,rot:=0.0,flip:=false,tint:=Color.WHITE,shadow:=true):
	var tr := Transform2D(rot,Vector2(-1 if flip else 1,1),0,at)
	host.draw_set_transform_matrix(pose*tr)
	var dst := Rect2(-size*0.5,size)
	if shadow:
		var offset := Vector2(7,12).rotated(-rot)*clampf(size.y/300.0,0.33,1.0)
		if flip: offset.x *= -1
		host.draw_texture_rect_region(tex,Rect2(dst.position+offset,size),src,Color(0.025,0.012,0.009,tone.a*0.52))
	var base := tint*tone
	if small or size.y<110:
		host.draw_texture_rect_region(tex,dst,src,base)
		return
	var a := dst.position
	var b := dst.end
	var l := src.position/tex.get_size()
	var h := src.end/tex.get_size()
	var lit := base*Color(1.12,1.08,1.04)
	var dim := base*Color(0.76,0.74,0.72)
	var colors := PackedColorArray([lit,base,dim,base*0.95])
	if flip: colors = PackedColorArray([base,lit,base*0.95,dim])
	host.draw_polygon(PackedVector2Array([a,Vector2(b.x,a.y),b,Vector2(a.x,b.y)]),colors,
		PackedVector2Array([l,Vector2(h.x,l.y),h,Vector2(l.x,h.y)]),tex)

func _item(slot:String,at:Vector2,size:Vector2,rot:=0.0,flip:=false,tint:=Color.WHITE):
	var item:Dictionary = gear[slot]
	var idx:int = item.base_id if item.trophy_id<0 else item.trophy_id+200
	var part := Fit.region(idx)
	if part:
		_part(part[0],part[1],at,size,rot,flip,tint)
		return
	var tr := Transform2D(rot,Vector2(-1 if flip else 1,1),0,at)
	host.draw_set_transform_matrix(pose*tr)
	var offset := Vector2(4,10).rotated(-rot)*clampf(size.y/255.0,0.25,1.0)
	if flip: offset.x *= -1
	host.gear_art(item,Rect2(-size/2+offset,size),Color(0.025,0.012,0.009,0.56*tone.a))
	host.gear_art(item,Rect2(-size/2,size),tone*tint)

func _back():
	if not gear.has("cloak"): return
	var fitted:bool = gear.cloak.base_id in [19,103,105,109,110] or gear.cloak.trophy_id==11
	var at := Vector2(400,788) if fitted else Vector2(466,784)
	var size := Vector2(742,1169) if fitted else Vector2(921,1168)
	_item("cloak",at,size,0.015,not fitted,Color("b1a99e"))
	# A single fold returns behind the outside leg.
	if fitted: _item("cloak",Vector2(565,737),Vector2(418,1018),-0.03,true,Color("82786f"))

func _leg(side:int):
	var far := side>0
	var light := FAR if far else Color.WHITE
	var stance:int = STEP[hero]
	var ankle := Vector2(650+stance if far else 367-stance,1370-stance*0.58 if far else 1380)
	var thigh := Vector2(510+side*84*width,737 if far else 752)
	var joint := thigh.lerp(ankle,0.51)+Vector2(28 if far else 7,-5)
	var bottom := ankle+Vector2(side*5,56)
	var tex := Fit.CLOTH
	var src := Fit.source(tex,14)
	src = src.grow_individual(-82,0,-94,0)
	var trousers := not gear.has("legs")
	if not trousers:
		var n := LEGS.find(gear.legs.base_id)
		if gear.legs.base_id in [160,161]:
			tex = Fit.STEEL if gear.legs.base_id==160 else Fit.ROAD
			src = Fit.source(tex,10).grow_individual(-85,0,-82,0)
		else:
			tex = HOSE
			src = Fit.cell(tex,n,3,0.30,0.013)
	var w := (232 if trousers else 225)*width*(0.91 if far else 1.0)
	# Meet at a knee rather than stretching the shin to imply a step.
	if gear.get("legs",{}).get("icon",-1)==37:
		# A greave is rigid. Keep the kneecap intact and let the mail
		# beneath it flex at the hip.
		_segment(HOSE,Fit.cell(HOSE,4,3,0.30,0.013),thigh,joint,238*width,far,light*Color("716353"),12)
		var top := joint.lerp(thigh,0.60)
		_segment(tex,src,top,bottom,w*1.02,far,light,14)
	else:
		_segment(tex,Rect2(src.position,src.size*Vector2(1,0.55)),thigh,joint,w,far,light,28)
		_segment(tex,Rect2(src.position+Vector2(0,src.size.y*0.49),src.size*Vector2(1,0.51)),joint,bottom,w,far,light,15)
	var foot := ankle+Vector2(31 if far else -21,4)
	if gear.has("feet"):
		var id:int = gear.feet.base_id
		var i := LIMBS.find(id)
		var tall := 321 if i!=10 else 282
		if id in [166,167]:
			var mat := Fit.STEEL if id==166 else Fit.ROAD
			_part(mat,Fit.source(mat,11),foot,Vector2(263 if far else 242,322),-side*0.026,far,light)
		else:
			_part(ENDS,Fit.cell(ENDS,i,4,0.066,0.009),foot+Vector2(0,157-tall*0.5),
				Vector2(261 if far else 243,tall),-side*0.035,far,light)
	else:
		_part(Fit.CLOTH,Fit.source(Fit.CLOTH,15),foot+Vector2(0,88),Vector2(227,240),0,far,light)

func _segment(texture:Texture2D,src:Rect2,a:Vector2,b:Vector2,w:float,flip:bool,tint:Color,overlap:float):
	var axis := b-a
	_part(texture,src,(a+b)/2,Vector2(w,axis.length()+overlap*2),axis.angle()-PI/2,flip,tint,false)

func _torso():
	var p:int = Fit.PADDING.find(gear.under.base_id) if gear.has("under") else 2
	var skirt := Fit.source(Fit.CLOTH,p)
	var cloth := Color.WHITE if gear.has("under") else Color(CLOTH[hero])
	_part(Fit.CLOTH,skirt,Vector2(507,761),Vector2(461*width,334),0.022,false,cloth)
	if gear.has("body"):
		_item("body",Vector2(516,444),Vector2(508*width,460),-0.03)
	else:
		var index := 9 if slim else 8
		var dye:Color = [Color("cab791"),Color("a44b46"),Color("a69886"),Color("dfdbbf"),Color("657496"),
			Color("994941"),Color("657655"),Color("c49150")][p] if gear.has("under") else Color(CLOTH[hero])
		_part(Fit.CLOTH,Fit.source(Fit.CLOTH,index),Vector2(517,442),Vector2(528*width,465),-0.02,false,dye)
	if gear.has("belt"):
		var id:int = gear.belt.base_id
		if id in [151,152]:
			_item("belt",Vector2(528,672),Vector2(386*width,151),0.015)
		else:
			var src := Fit.cell(FITTINGS,STRAPS.find(id),4,0.033,0.25)
			_part(FITTINGS,src,Vector2(528,644),Vector2(357*width,91),0.028,false,Color("c6bcaa"))
	if gear.has("pouch"):
		_item("pouch",Vector2(415,702),Vector2(124,133),0.06,false,Color("c7b49c"))
	if gear.has("charm"):
		_item("charm",Vector2(601,665),Vector2(69,80),0.08,false,Color("d1c9bc"))
	if gear.has("neck"):
		var torc:bool = gear.neck.icon==22
		_item("neck",Vector2(557,282 if torc else 306),Vector2(193 if torc else 103,75 if torc else 109),0.04,false,Color("e2d4bb"))

func _head():
	var helmet:Dictionary = gear.get("head",{})
	if helmet.get("icon",0)==14:
		_item("head",Vector2(545,164),Vector2(268,294),0.015)
		return
	var span := Vector2(265,261) if hero==2 else Vector2(243,244)
	var at := Vector2(539,166 if slim else 161)
	var face := Fit.cell(FACES,hero,2,0.015,0.022)
	if not helmet:
		_part(FACES,face,at,span,0.02)
		return
	var i := OPEN.find(helmet.base_id)
	var steel := i in [6,7]
	var crown := Fit.FIELD if steel else CAPS
	var cap := Fit.source(crown,8 if i==7 else 9) if steel else Fit.cell(CAPS,i,2,0.015,0.022)
	var size := Vector2(293,253) if steel else Vector2(260,211)
	var fit := at+Vector2(-9 if i==7 else 0,-54 if steel else -65)
	if hero==2:
		size.x *= 1.08
		fit.y -= 9
	var cut := 0.487 if steel else 0.54
	var cheek := 0.57 if steel else 0.80
	# Hide just the far cheek piece behind the face.
	var far := Rect2(cap.position+cap.size*Vector2(cheek,cut),cap.size*Vector2(1-cheek,1-cut))
	_part(crown,far,fit+size*Vector2(cheek,cut)*0.5,size*Vector2(1-cheek,1-cut),0,false,Color("69594f"),false)
	face.position.y+=face.size.y*0.15
	face.size.y*=0.85
	at.y+=span.y*0.075
	span.y*=0.85
	_part(FACES,face,at,span,0.02)
	var front := Rect2(cap.position,cap.size*Vector2(1,cut))
	_part(crown,front,fit-Vector2(0,size.y*(1-cut)*0.5),size*Vector2(1,cut))
	var near := Rect2(cap.position+Vector2(0,cap.size.y*cut),cap.size*Vector2(cheek,1-cut))
	_part(crown,near,fit+size*Vector2(cheek-1,cut)*0.5,size*Vector2(cheek,1-cut),0,false,Color.WHITE,false)

func _arm(side:int):
	var far := side>0
	var light := FAR if far else Color.WHITE
	var reach := 0.96 if far else 1.0
	var shoulder := Vector2(505+side*(177 if far else 166)*width,318+SHOULDER[hero])
	var elbow := Vector2(511+side*(257 if far else 239)*width,525+SHOULDER[hero])
	var grip := Vector2(508+side*(256 if far else 234)*width,758)
	if not far:
		match weapon:
			"axe": grip += Vector2(-41,-123)
			"spear": grip += Vector2(-72,-107)
			"bow": grip += Vector2(-52,-79)
			"sword": grip += Vector2(-4,-24)
		elbow.x -= 32 if weapon=="sword" else 23
	elif shield: grip += Vector2(64,-134)
	elif weapon=="axe": grip += Vector2(-17,-46)
	var i := 2
	if gear.has("under"): i = [7,1,2,0,7,1,3,7][Fit.PADDING.find(gear.under.base_id)]
	if gear.has("body"):
		match gear.body.icon:
			24: i = 6 if gear.body.base_id==121 else 2
			25: i = 0
			26: i = 4
	var arm_src := Fit.cell(SLEEVES,i,2,0.269,0.018)
	var w := width*reach
	_segment(SLEEVES,arm_src,shoulder,elbow,158*w,far,light,57)
	var v := (grip-elbow).normalized()
	var angle := v.angle()-PI/2
	var fore := Fit.source(Fit.CLOTH,12).grow_individual(-70,0,-70,0)
	_segment(Fit.CLOTH,fore,elbow,grip,149*w,far,light*Color("b29d85"),19)
	if gear.has("arms"):
		var id:int = gear.arms.base_id
		var length := elbow.distance_to(grip)
		if id in [139,140]:
			var mat := Fit.STEEL if id==139 else Fit.ROAD
			var src := Fit.source(mat,8 if id==139 else 12).grow_individual(-70,0,-70,0)
			_segment(mat,src,elbow,grip-v*48,158*w,far,light,26)
		else:
			var src := Fit.cell(FITTINGS,STRAPS.find(id),4,0.191,0.018)
			_part(FITTINGS,src,(elbow+grip)/2-v*24,Vector2(139*w,length*0.97),angle,far,light)
	if gear.has("shoulders"):
		var fur:bool = gear.shoulders.icon==17
		var plate:bool = gear.shoulders.icon==16
		var pauldron := Vector2(248,203) if fur else Vector2(222,182)
		var rot := 0.145 if plate else -0.15
		var perch := shoulder+Vector2(18 if far else -5,12 if fur else 21)
		_item("shoulders",perch,pauldron*Vector2(w,reach),rot*side,not far if plate else far,light)
	if not far:
		hand = grip
		_weapon()
	if gear.has("hands"):
		var id:int = gear.hands.base_id
		if id in [145,146]:
			var mat := Fit.STEEL if id==145 else Fit.ROAD
			_part(mat,Fit.source(mat,9 if id==145 else 13).grow_individual(-51,0,-51,0),grip-v*24,Vector2(152*w,177),angle,far,light)
		else:
			_part(ENDS,Fit.cell(ENDS,LIMBS.find(id),4,0.112,0.011),grip-v*17,Vector2(130*w,153),angle,far,light)
	else:
		_part(Fit.CLOTH,Fit.source(Fit.CLOTH,13).grow_individual(-42,0,-42,0),grip-v*13,Vector2(111*w,139),angle,far,light*Color("e6c6b0"))
	if not far and gear.has("ring"):
		_item("ring",grip+Vector2(-9,20),Vector2(30,24),angle+0.1,false,Color(1.17,1.12,1.1))
func _weapon():
	var w:Dictionary = gear.get("main",{})
	if not w:
		# The spare knife is painted next to the relics.
		_part(host.GEAR_PAGES[8],Rect2(516,776,242,239),hand+Vector2(-49,86),Vector2(247,247),-0.32)
		return
	# Work in weapon space, with the length axis vertical and the origin
	# at the palm. A sword hangs point down, a polearm stays upright.
	var span := 621.0
	var grip := Vector2(0.203,0.795)
	var across := 0.64
	var angle := PI+0.323
	var align := -PI/4
	match w.weapon:
		"sword":
			if w.base_id in [0,1,51,53] and w.trophy_id<0:
				across = 0.86
				grip = Vector2(0.194,0.84)
				span = 624
			if w.trophy_id==0:
				grip = Vector2(0.81,0.19)
				align += PI
		"axe":
			grip = Vector2(0.276,0.649)
			span = 594
			angle = -0.229
			align = -0.57
			across = 0.79
			if w.base_id in [3,59] and w.trophy_id<0:
				grip = Vector2(0.265,0.654)
				align = -0.67 if w.base_id==3 else -0.61
				span = 600
		"spear":
			span = 692
			grip = Vector2(0.31,0.687)
			if w.base_id==4:
				grip.x = 0.345
				align = -0.755
			angle = 0.115
			across = 0.63
		"bow":
			span = 787
			grip = Vector2(0.336,0.505) if w.base_id==6 else Vector2(0.369,0.49)
			if w.base_id>=66:
				grip = Vector2(0.404,0.457)
				if w.base_id in [68,69,70]: grip = Vector2(0.394,0.424)
			if w.base_id==7 and w.trophy_id<0:
				grip = Vector2(0.399,0.495)
				span = 886
			if w.base_id==71: grip = Vector2(0.434,0.481)
			if w.trophy_id==4: grip = Vector2(0.417,0.414)
			angle = -0.052
			across = 0.94
	# The catalogue shows only the head and forward length of polearms.
	# Continue the socketed shaft past the palm down to the iron shoe.
	if w.weapon=="spear":
		_shaft(angle-LEAN[hero])
	var tr := Transform2D(angle-LEAN[hero],Vector2(across,1),0,hand).rotated_local(align)
	host.draw_set_transform_matrix(pose*tr)
	var dest := Rect2(-grip*span,Vector2.ONE*span)
	host.gear_art(w,Rect2(dest.position+Vector2(-4,5),dest.size),Color(0.045,0.025,0.01,0.44*tone.a))
	host.gear_art(w,dest,tone)

func _shaft(angle:float):
	host.draw_set_transform_matrix(pose*Transform2D(angle,hand))
	var length := 1498.0-hand.y
	var layers := [
		[-11,22,"291d19"],[-9,17,"51301c"],[-7,12,"7a4f2b"],[-6,4,"ad7c4f"],
		[2,2,"634126"]]
	for band in layers:
		host.draw_rect(Rect2(band[0],170,band[1],length-170),Color(band[2])*tone)
	for y in [178,length-49]:
		host.draw_rect(Rect2(-12,y,24,48),Color("332924")*tone)
		host.draw_rect(Rect2(-8,y,14,47),Color("766962")*tone)
		host.draw_rect(Rect2(-6,y,4,47),Color("b3ada0")*tone)
		for n in 3:
			host.draw_rect(Rect2(-13,y+n*19,26,5),Color("433931")*tone)
