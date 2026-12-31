extends Node2D
## Shared drawing primitives. The board, atlas and overlay each own their hit areas.
const INK := Color("101415")
const NIGHT := Color("171b1a")
const BRASS := Color("977544")
const EDGE := Color("665335")
const GOLD := Color("e2bc78")
const PALE := Color("f8e9c8")
const TEXT := Color("e1d9c8")
const MUTED := Color("b7ae99")
const MINT := Color("9ad6b7")
const CORAL := Color("ff9b79")
const RUST := Color("87362a")
const GLYPHS := preload("res://art/glyphs.svg")
const WOLF := preload("res://art/wolf.svg")
const FACES := preload("res://art/portraits.png")
const SITES := preload("res://art/sites.png")
const CAMP := preload("res://art/camp.png")
const SYMBOLS := ["coin","food","morale","fame","day","sword","bow","spear","axe","armor","battle","hp","star","book","plus","menu","lock","pin","crown","camp","close","sound","silent","quill","arrow","move","shop","rock","high","mud","cover","skull"]
const WEAPON := {"axe":"Axe","sword":"Sword","spear":"Spear","bow":"Bow","dagger":"Belt knife"}
const ROLE := {"axe":"Axefighter","sword":"Swordfighter","spear":"Spearfighter","bow":"Archer","dagger":"Skirmisher"}
const L := HORIZONTAL_ALIGNMENT_LEFT
const R := HORIZONTAL_ALIGNMENT_RIGHT
const C := HORIZONTAL_ALIGNMENT_CENTER
var ui
const Campaign = preload("res://campaign.gd")
var g: Campaign
const Combat = preload("res://combat.gd")
var f: Combat
var regions: Array = []
var body: Font
var strong: Font
var title: Font
var small: Font
var clock: float

func bind(root):
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	ui = root
	g = root.game
	f = root.fight
	body = root.fonts[0]
	strong = root.fonts[1]
	title = root.fonts[2]
	small = root.fonts[3]

func begin():
	clock = ui.clock
	regions.clear()

func index_at(p:Vector2) -> Dictionary:
	for n in range(regions.size() - 1, -1, -1):
		var a = regions[n]
		if a.rect.has_point(p) and (not a.has("poly") or Geometry2D.is_point_in_polygon(p, a.poly)):
			return a
	return {}

func hot(r:Rect2, key:String, desc:String = "", enabled := true) -> bool:
	regions.append({"rect":r, "key":key, "tip":desc, "enabled":enabled})
	return key == ui.hover and enabled and key != ""

func tx(s, x, y, sz:int=18, col:Color=TEXT, face:Font=null, w:float=-1, align:int=L, shade:=false):
	var font := face if face else body
	var t := str(s)
	var p := Vector2(x,y).round()
	if w > 0:
		while sz > 11 and font.get_string_size(t, L, -1, sz).x > w:
			sz -= 1
	if shade:
		draw_string_outline(font,p+Vector2(0,1),t,align,w,sz,4,Color("160f0acf"))
	draw_string(font,p,t,align,w,sz,col)

func para(s:String, x, y, w, sz:=19, col:=TEXT, face:Font=null, spacing:=1.34) -> int:
	var font := face if face else body
	var line := ""
	var yy := int(y)
	var step := roundi(sz*spacing)
	for word in s.split(" "):
		var more := line + (" " if line else "") + word
		if font.get_string_size(more,L,-1,sz).x > w and line:
			tx(line,x,yy,sz,col,font)
			yy += step
			line = word
		else:
			line = more
	tx(line,x,yy,sz,col,font)
	return yy + step

func icon(k:String,x,y,sz:=26.0,mod:=Color.WHITE):
	if k=="dagger":
		k="sword"
		sz*=0.8
	var i := SYMBOLS.find(k)
	if i < 0: return
	var src := Rect2((i%8)*128, (i/8)*128,128,128)
	draw_texture_rect_region(GLYPHS,Rect2(x-sz/2.0,y-sz/2.0,sz,sz),src,mod)

func portrait(i:int, r:Rect2, mod:=Color.WHITE):
	draw_texture_rect_region(FACES,r,Rect2(362*(i%4)+4,362*(i/4)+4,354,354),mod)

func scene_art(i:int,r:Rect2):
	draw_texture_rect_region(SITES,r,Rect2(768*(i%2)+2,341.33*(i/2)+2,764,337))

func line(x,y,end_x,end_y,col:=EDGE,thick:=1.0):
	draw_line(Vector2(x,y),Vector2(end_x,end_y),col,thick,true)

func lozenge(x,y,s,col:=GOLD):
	draw_colored_polygon(PackedVector2Array([Vector2(x-s,y),Vector2(x,y-s),Vector2(x+s,y),Vector2(x,y+s)]),col)

func rule(x,y,w,ornament:=false):
	line(x,y,x+w,y,Color("151009"))
	line(x,y+1,x+w,y+1,EDGE)
	if ornament:
		for i in [-1,0,1]:
			lozenge(x+w/2+i*10,y+0.5,4 if i==0 else 2,BRASS)

func grad(r:Rect2, top:Color, bottom:Color, horizontal:=false):
	if top.a==0: top = Color(bottom,0)
	if bottom.a==0: bottom = Color(top,0)
	var p := r.position
	var q := r.end
	draw_polygon(PackedVector2Array([p,Vector2(q.x,p.y),q,Vector2(p.x,q.y)]),
		PackedColorArray([top,bottom if horizontal else top,bottom,top if horizontal else bottom]))

func panel(r:Rect2, a:=Color("222725"),b:=INK):
	grad(r,a,b)
	draw_texture_rect(ui.grain,r,true,Color(1,1,1,0.078))

func frame(r:Rect2, col:=BRASS, trim:=false):
	draw_rect(r.grow(1.0),Color("100c0a"),false)
	draw_rect(r,col,false)
	if trim:
		draw_rect(r.grow(-4.0),Color(col,0.48),false)
		for i in [r.position.x+4,r.end.x-4]:
			for j in [r.position.y+4,r.end.y-4]: lozenge(i,j,3,GOLD)

func button(r:Rect2, key:String, label:String, sym:="", primary:=false, enabled:=true, tip:="", sz:=19):
	var over := hot(r,key,tip,enabled)
	var a := Color("a9412d") if primary else Color("353b37")
	var b := Color("6a211b") if primary else Color("202322")
	if not enabled:
		a = Color("242623")
		b = Color("181a18")
	elif over:
		a = a.lightened(0.14)
		b = b.lightened(0.09)
	draw_rect(Rect2(r.position+Vector2(0,3),r.size),Color("07070882"))
	panel(r,a,b)
	frame(r,(GOLD if over else (Color("c69a55") if primary else BRASS)) if enabled else EDGE,primary)
	line(r.position.x+1,r.position.y+1,r.end.x-1,r.position.y+1,Color(1,0.95,0.76,0.12))
	var center := r.get_center()
	var font := title if primary else strong
	var pad := 34 if sym and label else 0
	var maxw := r.size.x - pad - 16
	if sym:
		var tw := minf(maxw,font.get_string_size(label,L,-1,sz).x) if label else 0.0
		icon(sym,center.x-(tw+9)/2 if label else center.x,center.y,26 if primary else 23,Color.WHITE if enabled else Color("888888"))
	if label:
		tx(label,r.position.x+8+pad,center.y+0.34*sz,sz,PALE if enabled else MUTED.darkened(0.18),font,maxw,C)

func bar(x,y,w,h,val,total,col:=Color("81b897")):
	var r := Rect2(x,y,w,h)
	draw_rect(r.grow(1),Color("0c0c0b"))
	draw_rect(r,Color("383530"))
	if total > 0 and val > 0:
		r.size.x *= clampf(float(val)/total,0,1)
		grad(r,col,col.darkened(0.3))

func coins(x,y,amount):
	icon("coin",x,y-7,24)
	tx(str(amount)+" gold",x+20,y,20,GOLD,strong)

# Both the quartermaster and the battle report use the same art and vocabulary.
const BOOTY := preload("res://art/booty.png")
const ARMS_ART := preload("res://art/gear_weapons.png")
const KIT_ART := preload("res://art/gear_armor.png")
const TINT := [Color("c6b89d"),Color("92d2ad"),Color("85c6ff"),Color("ffc45d")]
const RARITY := ["Common","Fine","Rare","Relic"]
const SLOT := {"main":"Weapon","off":"Off hand","head":"Head","shoulders":"Shoulders",
	"cloak":"Cloak","neck":"Neck","body":"Chest","under":"Padding","arms":"Arms",
	"hands":"Hands","belt":"Belt","legs":"Legs","feet":"Feet","ring":"Ring","charm":"Charm","pouch":"Pouch"}
const STAT := {"damage":"Damage","armor":"Armor","defense":"Defense","skill":"Accuracy",
	"power":"Power","morale":"Morale","crit":"Critical","piercing":"Pierce",
	"ward":"Ward","mend":"Mend","reach":"Range","weight":"Weight","max_ap":"AP"}

const GEAR_PAGES := [
	ARMS_ART, KIT_ART, preload("res://art/gear_48.png"),
	preload("res://art/gear_72.png"), preload("res://art/gear_96.png"),
	preload("res://art/gear_120.png"), preload("res://art/gear_144.png"),
	preload("res://art/gear_168.png"), preload("res://art/gear_192.png")
]

const Weapons = preload("res://weapon_art.gd")
const Fitted = preload("res://fitted.gd")

func gear_art(item:Dictionary, r:Rect2, mod:=Color.WHITE):
	var idx:int = item.get("base_id",item.icon)
	if item.get("trophy_id",-1)>=0: idx = item.trophy_id+200
	if idx in Weapons.pieces:
		Weapons.icon(self,idx,r,mod)
		return
	var piece := Fitted.region(idx)
	if piece:
		draw_texture_rect_region(piece[0],r,piece[1],mod)
		return
	if idx in Fitted.OXIDE: mod *= Color("b9bdc6")
	var tex:Texture2D = GEAR_PAGES[idx/24]
	var row := (idx%24)/6
	var src := Rect2(idx%6*256+1,row*256+1,254,254)
	# The tower shield on this sheet is taller than the other rows.
	if idx/24==8:
		var edges := [0,257,514,769,1024,1280,1536]
		if row==1: edges = [0,251,508,777,1000,1276,1536]
		if row==2: edges = [0,255,514,759,1026,1276,1536]
		src.position.x = edges[idx%6]+1
		src.size.x = edges[idx%6+1]-edges[idx%6]-2
	if idx/24==3:
		var margins := [0,281,532,770,1024]
		src.position.y = margins[row]+1
		src.size.y = margins[row+1]-margins[row]-2
		var scale_factor := minf(r.size.x/src.size.x,r.size.y/src.size.y)
		r = Rect2(r.get_center()-src.size*scale_factor*0.5,src.size*scale_factor)
	draw_texture_rect_region(tex,r,src,mod)

func stat_value(k:String, v:int, sign:=false) -> String:
	return ("+" if sign and v>0 else "")+str(v)+("%" if k in ["crit","piercing"] else "")

func effects_text(stats:Dictionary) -> String:
	var words := PackedStringArray()
	for k in STAT:
		if stats.get(k,0)!=0:
			words.append(stat_value(k,stats[k],k not in ["damage","reach","weight"])+" "+STAT[k])
	return "   ·   ".join(words)

const Wardrobe = preload("res://wardrobe.gd")
var _dresser = Wardrobe.new()

func warrior(s:Dictionary,r:Rect2,mod:=Color.WHITE,tilt:=0.0):
	_dresser.render(self,s,r,mod,tilt)
