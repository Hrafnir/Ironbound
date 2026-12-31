extends "res://canvas.gd"
## The list keeps references to real objects. The ledger only has templates
## with negative view IDs and cannot issue, sell or transfer an item.
const Catalog = preload("res://catalog.gd")
const Armory = preload("res://armory.gd")
const SLOTS := ["head","shoulders","body","under","arms","hands","legs","feet",
	"main","off","cloak","neck","belt","ring","charm","pouch"]
const GHOST := [14,16,26,28,30,32,36,38,1,8,18,23,34,41,43,46]
const TABS := ["stash","company","merchant","ledger"]
const GROUP := ["All","Weapons","Armor","Extras","Loot"]
const FILTER := [[],["main","off"],["head","shoulders","body","under","arms","hands","legs","feet"],["cloak","neck","ring","belt","charm","pouch"]]
const SORT := ["Rarity","Value","Weight","Name","Newest"]
const PER_PAGE := 20
const STATS := ["damage","armor","defense","skill","crit","piercing","reach","ward","mend","morale","weight","max_ap"]
const HINTS := [
	"Base weapon damage plus power, before terrain, morale, talents and critical hits.",
	"Armor takes damage before health. It is repaired between battles.",
	"Each point lowers an enemy’s hit chance by one percentage point.",
	"Base chance to hit before defense, terrain and morale.",
	"Chance to inflict 50% more damage. Maximum 40%.",
	"Damage that bypasses armor. Gear grants up to 60%. Includes Mailbreaker.",
	"Maximum range in hexes for a basic attack.",
	"Blocks up to 3 damage on each hit. A hit always deals at least 1.",
	"Health restored at the start of each new round, up to 3.",
	"At 75 or more gain 5 accuracy. Below 35 lose 12 accuracy and 2 damage.",
	"Up to 25 weight grants 6 AP. Above 25 lose 1 AP. Above 35 lose 2 AP.",
	"Action points available each round. An attack costs 3 AP, Guard costs 2."
]

var tab := "stash"
var group := 0
var only_slot := ""
var sort_by := 0
var page := 0
var selected := 0
var items := []
var book := []
var owners := {}
var objects := {}
var search := ""
var typing := false
var compare := false
var try_on := false
var confirm_sale := false
var drag := 0
var origin := Vector2.ZERO
var plans := {}
var drag_item := false

func reset(which:String):
	tab = "stash" if which=="loot" else which
	group = 4 if which=="loot" else 0
	sort_by = 0
	only_slot = ""
	page = 0
	search = ""
	typing = false
	drag = 0
	drag_item = false
	compare = false
	confirm_sale = false
	if book.is_empty():
		book = Catalog.base_items()+Catalog.relics()
		for i in book.size(): book[i].id = -1-i
	_rebuild()

func _hero() -> Dictionary:
	return g.roster[ui.hero]

func _rebuild(keep:=0):
	try_on = false
	confirm_sale = false
	plans.clear()
	objects.clear()
	owners.clear()
	items.clear()
	var all_items := []
	for s in g.roster:
		for it in s.gear.values():
			owners[it.id] = s
			objects[it.id] = it
			if tab=="company" and s.id!=_hero().id: all_items.append(it)
	for it in g.stash+g.shop: objects[it.id] = it
	match tab:
		"stash": all_items = g.stash
		"merchant": all_items = g.shop
		"ledger": all_items = book
	for it in all_items:
		objects[it.id] = it
		if only_slot and it.slot!=only_slot: continue
		if group==4 and it.id not in g.last_loot: continue
		if group==5 and _found(it): continue
		if group>0 and group<4 and it.slot not in FILTER[group]: continue
		if search:
			var area:String = Campaign.SETS[it.region].name+" "+g.sites[it.region].name if it.region>=0 else ""
			var tags := "%s %s %s %s %s %s %s %s"%[it.name,SLOT[it.slot],it.weapon,it.kind,area,effects_text(it.stats),RARITY[it.rarity],owners.get(it.id,{}).get("name","")]
			if tags.findn(search.strip_edges())<0: continue
		items.append(it)
	items.sort_custom(_before)
	page = clampi(page,0,_pages()-1)
	selected = items[page*PER_PAGE].id if items else 0
	if keep!=0 and objects.has(keep):
		if items.has(objects[keep]):
			selected = keep
			page = items.find(objects[keep])/PER_PAGE
		elif owners.get(keep,{}).get("id",-1)==_hero().id:
			selected = keep

func _pages() -> int:
	return maxi(1,ceili(items.size()/float(PER_PAGE)))

func _before(a:Dictionary,b:Dictionary) -> bool:
	match sort_by:
		0:
			if tab=="stash" and (a.id in g.last_loot)!=(b.id in g.last_loot): return a.id in g.last_loot
			if a.rarity!=b.rarity: return a.rarity>b.rarity
		1:
			if a.price!=b.price: return a.price>b.price
		2:
			if a.stats.get("weight",0)!=b.stats.get("weight",0): return a.stats.get("weight",0)<b.stats.get("weight",0)
		3: return a.name.naturalnocasecmp_to(b.name)<0
		4: return a.id>b.id
	return a.id<b.id if a.id>0 else a.id>b.id

func _plan(s:Dictionary,it:Dictionary) -> Dictionary:
	if not plans.has(s.id): plans[s.id] = {}
	if not plans[s.id].has(it.id):
		var plan:Dictionary
		if it.id<0:
			plan = Armory.preview(s,{},it,"",g.morale)
		elif owners.get(it.id,{}).get("id",-1)==s.id:
			plan = g.preview_gear(s.id,0,it.slot)
		else:
			plan = g.preview_gear(s.id,it.id)
		plans[s.id][it.id] = plan
	return plans[s.id][it.id]

func _source(it:Dictionary) -> String:
	if it.id<0: return "ledger"
	if owners.has(it.id): return "worn" if owners[it.id].id==_hero().id else "company"
	return "merchant" if it in g.shop else "stash"

func _focus(i:int):
	if i<0 or i>=g.roster.size(): return
	if owners.has(selected) and owners[selected].id==_hero().id and ui.hero!=i:
		tab="company"
		only_slot=""
		group=0
		search=""
	ui.hero = i
	_rebuild(selected)

func _action(kind:String, target:int=-1):
	if not selected or selected<0 or g._blocked(): return
	var it:Dictionary = objects[selected]
	var source := _source(it)
	var s:Dictionary = g.roster[target] if target>=0 else _hero()
	var plan := _plan(s,it)
	var msg := ""
	var sound := "equip"
	if it.slot in ["ring","charm","neck"]: sound = "jewel"
	elif it.slot in ["cloak","belt","under","pouch"]: sound = "cloth"
	if it.rarity==3: sound = "level"
	if g.Service.trade_block(g) and kind in ["sell","buy","buywear","forge"]: return
	var keep := selected
	match kind:
		"equip","buywear":
			if not plan.ok:
				ui.say(plan.reason)
				return
			if owners.get(selected,{}).get("id",-1)==s.id: return
			if source=="merchant":
				if kind!="buywear" or g.gold<g.buy_price(it): return
				g.buy_item(selected)
				sound = "coin"
			msg = g.equip(s.id,selected)
			if target>=0: ui.hero = target
		"takeoff":
			if source!="worn": return
			msg = g.unequip(s.id,it.slot)
			tab = "stash"
			group = 0
			search = ""
			only_slot = ""
		"buy":
			if source!="merchant" or g.gold<g.buy_price(it): return
			msg = g.buy_item(selected)
			sound = "coin"
			keep = 0
		"sell":
			if source!="stash" or not confirm_sale: return
			msg = g.sell_item(selected)
			sound = "coin"
			keep = 0
		"forge":
			if source!="worn" or g.upgrade_cost(s.id,it.slot)==0: return
			msg = g.upgrade(s.id,it.slot)
			sound = "level"
		_: return
	ui.mixer.fx(sound)
	ui.say(msg)
	ui._store()
	ui._ignore_frame = Engine.get_process_frames()
	_rebuild(keep)

func command(key:String):
	var verb := key.get_slice("/",0)
	var arg := key.get_slice("/",1)
	if confirm_sale and verb not in ["sell","cancel"]: return
	typing = verb=="find"
	match verb:
		"pick":
			if not objects.has(int(arg)): return
			selected = int(arg)
			if _source(objects[selected])=="worn": try_on=false
			if _source(objects[selected])=="worn": compare = false
		"target": _focus(int(arg))
		"tab":
			tab = arg
			group = 0
			only_slot = ""
			page = 0
			search = ""
			_rebuild()
		"filter","slot":
			group = int(arg) if verb=="filter" else 0
			only_slot = arg if verb=="slot" and arg!=only_slot else ""
			page = 0
			search = ""
			_rebuild()
		"find": pass
		"set":
			group = 0
			only_slot = ""
			search = Campaign.SETS[int(arg)].name
			page = 0
			_rebuild()
		"clear":
			search = ""
			_rebuild()
		"sort":
			sort_by = (sort_by+1)%SORT.size()
			page = 0
			_rebuild()
		"page":
			page = clampi(page+int(arg),0,_pages()-1)
			_rebuild()
		"review": compare = not compare
		"try": try_on = not try_on
		"offer": confirm_sale = true
		"cancel": confirm_sale = false
		"equip","takeoff","buy","buywear","sell","forge":
			_action(verb)
			return
		_: return
	ui.mixer.fx("click")

func cancel() -> bool:
	if drag!=0: drag=0
	elif confirm_sale: confirm_sale=false
	elif typing: typing=false
	else: return false
	return true

func handle(event:InputEvent) -> bool:
	if event is InputEventKey and event.pressed:
		if typing:
			match event.keycode:
				KEY_ESCAPE,KEY_ENTER,KEY_KP_ENTER: typing=false
				KEY_BACKSPACE: search=search.left(-1)
				_:
					if event.unicode>=32 and search.length()<20: search+=String.chr(event.unicode)
			page = 0
			_rebuild()
			return true
		if event.echo: return true
		if confirm_sale: return event.keycode!=KEY_ESCAPE
		if event.keycode>=KEY_1 and event.keycode<=KEY_6:
			command("target/%d"%(event.keycode-KEY_1))
			return true
		match event.keycode:
			KEY_TAB: command("target/%d"%posmod(ui.hero+(-1 if event.shift_pressed else 1),g.roster.size()))
			KEY_F: command("find")
			KEY_LEFT: command("page/-1")
			KEY_RIGHT: command("page/1")
			_: return false
		return true
	if event is InputEventMouseMotion and drag:
		drag_item = drag_item or origin.distance_to(ui.mouse)>9
		return true
	if not event is InputEventMouseButton: return false
	var zone:Dictionary = ui._area(ui.mouse)
	var key:String = zone.get("key","")
	if not event.pressed:
		if event.button_index==MOUSE_BUTTON_LEFT and drag:
			if drag_item: _drop(key)
			drag = 0
			drag_item = false
		return true
	if confirm_sale: return false
	if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		if _pages()>1: command("page/1" if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else "page/-1")
		return true
	if event.button_index!=MOUSE_BUTTON_LEFT: return false
	typing = false
	if key.begins_with("pick/"):
		command(key)
		var source := _source(objects[selected])
		if source in ["merchant","ledger"]: return true
		if event.double_click:
			_action("takeoff" if source=="worn" else "equip")
		else:
			drag = selected
			origin = ui.mouse
			drag_item = false
		return true
	return false

func _drop(key:String):
	if drag!=selected or not objects.has(drag): return
	var it:Dictionary = objects[drag]
	if key.begins_with("target/"):
		_action("equip",int(key.get_slice("/",1)))
	elif _source(it)=="worn":
		if Rect2(540,96,565,790).has_point(ui.mouse): _action("takeoff")
	elif Rect2(16,97,506,520).has_point(ui.mouse):
		var slot := ""
		if key.begins_with("slot/"): slot = key.get_slice("/",1)
		elif key.begins_with("pick/"): slot = objects[int(key.get_slice("/",1))].slot
		if not slot or slot==it.slot: _action("equip")
		else: ui.say("Drop this item on the "+SLOT[it.slot].to_lower()+" slot.")

func _draw():
	begin()
	if not visible or not g.roster: return
	var s := _hero()
	var it:Dictionary = objects.get(selected,{})
	var plan := _plan(s,it) if it else {}
	panel(Rect2(0,0,1600,900),Color("262e2c"),Color("111515"))
	panel(Rect2(535,92,574,808),Color("171c1c"),Color("0e1314"))
	for x in [534,1109]:
		line(x,91,x,900,EDGE)
		line(x+3,91,x+3,900,Color("080b0b"))
	_top(s)
	_outfit(s,it,plan)
	_bag()
	if it: _detail(s,it,plan)
	else:
		draw_texture_rect(WOLF,Rect2(1287,298,128,128),false,Color(1,1,1,0.38))
		tx("Select a piece of equipment",1130,487,25,GOLD,title,450,C)
		tx("Choose a worn item or browse the merchant.",1130,535,17,MUTED,body,450,C)
	if confirm_sale:
		regions.clear()
		draw_rect(Rect2(0,0,1600,900),Color("040708c9"))
		panel(Rect2(468,302,664,296))
		frame(Rect2(468,302,664,296),GOLD,true)
		gear_art(it,Rect2(498,334,113,113))
		tx("Sell "+it.name+"?",632,373,29,TINT[it.rarity],title,459)
		tx("You cannot buy this item back.",632,412,19,TEXT)
		button(Rect2(511,491,240,62),"cancel","Keep item")
		button(Rect2(773,491,316,62),"sell","Sell for %d gold"%g.sell_price(it),"coin",true)
	if drag and drag_item and objects.has(drag):
		var r := Rect2(ui.mouse-Vector2(40,40),Vector2(80,80))
		draw_texture_rect(ui.glow,r.grow(51),false,Color("000000d9"))
		gear_art(objects[drag],r)

func _top(s:Dictionary):
	panel(Rect2(0,0,1600,90),Color("272b26"),Color("121615"))
	rule(0,88,1600)
	draw_texture_rect(WOLF,Rect2(28,13,62,62),false)
	tx("Inventory",109,57,36,PALE,title)
	tx("THE GREY WOLVES",326,52,15,GOLD,small,192)
	var start := 818-g.roster.size()*48
	for i in g.roster.size():
		var u:Dictionary = g.roster[i]
		var r := Rect2(start+i*96,11,64,64)
		var over := hot(r,"target/%d"%i,"Compare on %s   [ %d ]    ·    Drop an item here to equip it."%[u.name,i+1])
		portrait(u.portrait,r)
		frame(r,GOLD if over or s.id==u.id else EDGE,s.id==u.id)
		if s.id==u.id: lozenge(r.get_center().x,80,5)
		draw_rect(Rect2(r.end.x-11,54,20,22),INK)
		tx(i+1,r.end.x-10,71,14,GOLD,strong,18,C)
	coins(1192,54,g.gold)
	button(Rect2(1382,22,189,46),"back","Close    [ I ]","close",false,true,"Back   [Esc]")

func displayed() -> Dictionary:
	var s := _hero()
	if try_on and selected and objects.has(selected):
		var plan := _plan(s,objects[selected])
		if plan.ok: return plan.after
	return s

func _outfit(s:Dictionary,it:Dictionary,plan:Dictionary):
	var can_try:bool = it and plan.ok
	if not can_try: try_on=false
	var removing:bool = it and _source(it)=="worn"
	var face := Rect2(112,106,309,474)
	var shown := displayed()
	var active := hot(face,"inspect","View full equipment   [ V ]   ·   Drop an item here to equip it.")
	draw_texture_rect_region(CAMP,face,Rect2(CAMP.get_width()*0.12,0,CAMP.get_height()*face.size.x/face.size.y,CAMP.get_height()))
	draw_rect(face,Color("0a1011a1"))
	draw_texture_rect(ui.glow,face,false,Color("ffd58e35" if active else "f7cd941d"))
	grad(Rect2(112,470,309,110),Color.TRANSPARENT,Color("090d0efc"))
	frame(face,GOLD if active or try_on else EDGE,true)
	draw_texture_rect(ui.glow,Rect2(142,488,242,62),false,Color("000000ee"))
	warrior(shown,Rect2(119,127,294,416))
	tx(shown.name+"    ·    Lv. %d"%shown.level,119,551,19,PALE,title,295,C,true)
	tx("Preview" if try_on else ROLE[s.weapon]+"    ·    %d / %d HP"%[s.hp,s.max_hp],117,572,15,GOLD if try_on else TEXT,strong,299,C,true)
	button(Rect2(113,586,146,34),"inspect","Inspect    [ V ]","",false,true,"Enlarge the figure",16)
	button(Rect2(269,586,151,34),"try","Show worn" if try_on else ("See removal" if removing else "Try on"),"",try_on,can_try,plan.get("reason",""),16)
	for n in SLOTS.size():
		var slot:String = SLOTS[n]
		var col := n/8
		var row := n%8
		var x := 19+412*col
		var y := 105+row*65
		var r := Rect2(x,y,82,60)
		var worn:Dictionary = s.gear.get(slot,{})
		var match_slot:bool = it.get("slot","")==slot
		var picked:bool = selected!=0 and selected==worn.get("id",0)
		var over:bool
		if worn:
			over = hot(r,"pick/%d"%worn.id,"%s    ·    %s    ·    Double-click to unequip"%[worn.name,effects_text(worn.stats)])
		else:
			over = hot(r,"slot/"+slot,"Filter by "+SLOT[slot].to_lower()+" slot")
		var rim:Color = TINT[worn.rarity] if worn else EDGE
		if match_slot: rim = GOLD if picked else (MINT if plan.ok else CORAL)
		_tile(r,rim,picked or match_slot,over,not worn)
		var art := Rect2(x+20,y+1,42,42)
		if worn:
			gear_art(worn,art)
			_rank(worn,r)
		else:
			gear_art({"icon":GHOST[n]},art,Color(0.9,0.87,0.75,0.35 if over or match_slot else 0.2))
		tx(SLOT[slot],x+2,y+54,14,PALE if worn or match_slot else MUTED,strong,78,C)
	var after:Dictionary = plan.after if it and plan.ok else {}
	rule(25,630,482,true)
	tx("AFTER REMOVAL" if removing else ("IF EQUIPPED" if after else "IN BATTLE"),26,651,15,GOLD,small)
	tx("Change from current gear" if after else s.weapon_name,209,651,16,MUTED,strong,298,R)
	for i in STATS.size():
		var key:String = STATS[i]
		var x := 26+(i%3)*165
		var y := 686+(i/3)*57
		hot(Rect2(x,y-19,157,55),"stat/"+key,HINTS[i],false)
		var v := _value(s,key)
		var delta := _value(after,key)-v if after else 0
		var col := MINT if (delta>0)!=(key=="weight") else CORAL
		tx(STAT[key],x,y,16,MUTED,strong)
		tx(stat_value(key,v+delta),x,y+26,22,PALE,title)
		if delta: tx(stat_value(key,delta,true),x+65,y+25,18,col,strong)
		elif key=="max_ap": tx("per turn",x+31,y+25,15,MUTED)
		elif key=="weight": tx("Light" if v<=25 else ("Medium" if v<=35 else "Heavy"),x+43,y+25,15,MUTED)
		if i%3!=2: line(x+148,y-11,x+148,y+23,Color("4b4331"))

func _value(s:Dictionary,k:String) -> int:
	match k:
		"damage": return Combat.WEAPONS[s.weapon].damage+s.power
		"reach": return Combat.WEAPONS[s.weapon].reach
		"piercing": return s.total_piercing
		_: return s[k]

func _tile(r:Rect2, rim:Color, picked:bool, over:bool, empty:=false):
	var lit := rim if over or picked else rim.darkened(0.39)
	grad(r,Color("101313"),Color("1b2020") if empty else rim.darkened(0.74 if not picked else 0.58))
	draw_texture_rect(ui.glow,r,false,Color(rim,0.19 if over or picked else (0.0 if empty else 0.09)))
	frame(r,lit,picked)
	if picked: draw_rect(r.grow(1),Color(rim,0.72),false,1.5)

func _rank(it:Dictionary,r:Rect2):
	if it.level>=2:
		for n in it.level: lozenge(r.end.x-9,r.position.y+10+n*10,3.5,GOLD)

func _tab(r:Rect2,key:String,label:String,chosen:bool,tip:="",sz:=18):
	var over := hot(r,key,tip)
	if chosen or over:
		grad(r,Color.TRANSPARENT,Color(GOLD,0.15 if chosen else 0.08))
		line(r.position.x,r.end.y,r.end.x,r.end.y,GOLD if chosen else EDGE,2)
	tx(label,r.position.x+3,r.get_center().y+sz*0.35,sz,GOLD if chosen else (PALE if over else MUTED),strong,r.size.x-6,C)

func _found(it:Dictionary) -> bool:
	return g.trophies.has(it.trophy_id) if it.trophy_id>=0 else g.discovered.has(it.base_id)

func _bag():
	for i in TABS.size():
		_tab(Rect2(553+134*i,101,132,44),"tab/"+TABS[i],["Stash","Company","Merchant","Collection"][i],tab==TABS[i],
			["Shared equipment","Transfer an item from another soldier.","New stock each day and after travel.","Find the origins and bonuses of all 200 pieces and 12 relics."][i],19)
	var filters := 5 if tab=="stash" else 4
	for i in filters:
		_tab(Rect2(555+i*89,153,87,38),"filter/%d"%i,GROUP[i],group==i and not only_slot,"Latest battle spoils still in the stash." if i==4 else "",16)
	if tab=="ledger":
		_tab(Rect2(911,153,79,38),"filter/5","Missing",group==5,"Equipment the company has yet to find.",16)
	if only_slot: button(Rect2(995,153,91,36),"filter/0",SLOT[only_slot]+" ×","",false,true,"Remove slot filter",15)
	var r := Rect2(557,205,336,38)
	var over := hot(r,"find","Search names, slots, sets, mercenaries or bonuses.   [ F ]")
	draw_rect(r,Color("0b1011"))
	frame(r,GOLD if over or typing else EDGE)
	icon("quill",577,224,20)
	tx((search+("|" if typing and fmod(clock,1.0)<0.55 else "")) if typing or search else "Search items or sets    [ F ]",597,230,16,TEXT if search or typing else MUTED,body,255)
	if search: button(Rect2(856,208,32,32),"clear","","close")
	button(Rect2(905,205,181,38),"sort","Sort by "+SORT[sort_by].to_lower(),"",false,true,"Cycle through rarity, value, weight, name and most recent.",16)
	var start := page*PER_PAGE
	if not items:
		tx("No items here",577,390,26,GOLD,title,482,C)
		var prompt := "Try another search or filter." if search or group or only_slot else "Visit the merchant for fresh equipment."
		if group==4: prompt = "Spoils from your last victory appear here."
		if group==5 and not search: prompt = "You found every piece of equipment."
		tx(prompt,577,432,18,MUTED,body,482,C)
	for n in mini(PER_PAGE,items.size()-start):
		var it:Dictionary = items[start+n]
		var id:int = it.id
		var x := 558+107*(n%5)
		var y := 260+105*(n/5)
		var cell := Rect2(x,y,98,96)
		var tint:Color = TINT[it.rarity]
		var picked := id==selected
		var hovered := hot(cell,"pick/%d"%id,it.name+"    ·    "+effects_text(it.stats))
		var faded := tab=="ledger" and not _found(it)
		_tile(cell,GOLD if picked else tint,picked,hovered)
		var info := ""
		if tab=="merchant": info = "%d gold"%g.buy_price(it)
		elif tab=="company": info = owners[id].name
		if info:
			gear_art(it,Rect2(x+15,y+2,68,68))
			tx(info,x+3,y+87,15,GOLD if tab=="merchant" else PALE,strong,92,C)
		else:
			gear_art(it,Rect2(x+7,y+7,84,82),Color(1,1,1,0.49 if faded and not (picked or hovered) else 1))
		_rank(it,cell)
		if id in g.last_loot or (tab=="ledger" and not faded):
			icon("star",x+12,y+13,22)
		if it.rarity>=2:
			var sparkle := 0.54+0.43*sin(clock*2.4+id)
			draw_texture_rect(ui.glow,Rect2(x+24,y+78,50,34),false,Color(tint,sparkle*0.56))
			lozenge(x+49,y+96,4.2,tint)
	if tab in ["stash","merchant"] and items.size()-start<=10:
		_set_list()
	button(Rect2(559,689,68,39),"page/-1","‹","",false,page>0,"Previous page",27)
	button(Rect2(1018,689,68,39),"page/1","›","",false,page+1<_pages(),"Next page",27)
	var count := "%d item%s"%[items.size(),"" if items.size()==1 else "s"]
	tx("%s       ·       Page %d / %d"%[count,page+1,_pages()],633,715,17,MUTED,strong,379,C)
	draw_texture_rect(BOOTY,Rect2(538,742,571,158),false)
	grad(Rect2(538,742,571,158),Color("0e1314"),Color("0e131417"))
	grad(Rect2(538,742,571,158),Color("0e1314df"),Color.TRANSPARENT,true)
	var msg := "Drag to a portrait or double-click to equip."
	match tab:
		"ledger": msg = "%d / 200 found    ·    %d / 12 relics"%[g.discovered.size(),g.trophies.size()]
		"merchant": msg = g.sites[g.location].name+"    ·    New wares tomorrow"
		"company": msg = "Select a warrior above to receive an item."
	tx(msg,561,778,18,PALE,strong,524,L,true)
	if ui.toast_left>0:
		draw_rect(Rect2(552,797,536,66),Color("0c1011d4"))
		para(ui.toast,565,823,505,17,GOLD,strong)

func _set_list():
	var s := _hero()
	var reserve := [0,0,0,0,0,0]
	for item in (g.stash if tab=="stash" else g.shop):
		if item.region>=0: reserve[item.region]+=1
	rule(559,489,526,true)
	tx("REGIONAL SETS",559,518,14,GOLD,small)
	tx("Worn   /   "+("In stash" if tab=="stash" else "On sale"),817,518,15,MUTED,strong,268,R)
	for i in 6:
		var x := 559+267*(i/3)
		var y := 532+45*(i%3)
		var data:Dictionary = Campaign.SETS[i]
		var amount:int = s.set_counts[i]
		var tip := "%s    ·    2 pieces  %s     ·    4 pieces  %s"%[data.name,effects_text(data.two),effects_text(data.four)]
		var r := Rect2(x,y,259,39)
		var over := hot(r,"set/%d"%i,tip,reserve[i]>0)
		grad(r,Color(GOLD,0.15 if over else 0.05),Color.TRANSPARENT,true)
		lozenge(x+13,y+20,4,MINT if amount>=2 else (GOLD if reserve[i] else EDGE))
		tx(g.sites[i].name,x+26,y+25,16,PALE if over or reserve[i] else MUTED,strong,133)
		tx(str(amount),x+161,y+25,16,MINT if amount>=2 else TEXT,strong,30,R)
		tx("/",x+202,y+25,16,EDGE,strong)
		tx(str(reserve[i]),x+210,y+25,16,GOLD if reserve[i] else MUTED,strong,29,C)

func _detail(s:Dictionary,it:Dictionary,plan:Dictionary):
	var source := _source(it)
	var owned := source=="worn"
	var tint:Color = TINT[it.rarity]
	var head:String = SLOT[it.slot]
	if it.weapon: head = WEAPON[it.weapon]+("   ·   Two hands" if it.weapon=="axe" else "")
	elif it.kind: head = it.kind.capitalize()
	if it.slot in ["main","body"]: head += "   ·   Tier %d"%it.level
	var header := Rect2(1112,91,488,235)
	grad(header,tint.darkened(0.82),Color.TRANSPARENT)
	draw_texture_rect(ui.glow,Rect2(1160,64,390,292),false,Color(tint,0.13+0.03*abs(sin(clock*1.7))))
	tx(RARITY[it.rarity].to_upper(),1140,134,15,tint,small)
	tx(head,1262,134,16,TEXT,strong,307,R)
	gear_art(it,Rect2(1279,146,148,148))
	if it.rarity>0:
		for i in 12:
			var phase := fmod(clock*0.26+0.07*i,1)
			var x := 1354+sin(i*14.7+phase*0.65)*126
			if sin(phase*PI)>0.29: lozenge(x,291-phase*132,1.95*sin(phase*PI),Color(tint,sin(phase*PI)*0.9))
	tx(it.name,1135,328,30,tint,title,440,C,true)
	para(it.desc,1141,358,430,15 if it.desc.length()>83 else 17,TEXT,body,1.12)
	rule(1141,401,428,true)
	if compare:
		_comparison(s,it)
	else:
		_attributes(it)
		_set_info(s,it,plan,owned)
		_exchange(s,it,plan,source)
	_buttons(s,it,plan,source)

func _attributes(it:Dictionary):
	var pairs := []
	if it.weapon:
		var weapon:Dictionary = Combat.WEAPONS[it.weapon]
		pairs.append(["damage",weapon.damage+it.stats.get("power",0)])
		pairs.append(["reach",weapon.reach])
	for k in STAT:
		if k=="power" and it.weapon: continue
		if it.stats.get(k,0)!=0: pairs.append([k,it.stats[k]])
	for i in pairs.size():
		var k:String = pairs[i][0]
		var v:int = pairs[i][1]
		var x:int = 1140+(i%3)*147
		var y:int = 434+(i/3)*27
		var signed:bool = k not in ["damage","reach","weight"]
		var value := stat_value(k,v,signed)
		var col:Color = (MINT if v>0 else CORAL) if signed else PALE
		tx(STAT[k],x,y,16,MUTED,strong,79)
		tx(value,x+77,y,17,col,strong,54,R)
	if it.weapon:
		var w:Dictionary = Combat.WEAPONS[it.weapon]
		tx(w.skill+"    ·    "+w.desc,1140,512,16,GOLD,strong,431)
	elif it.kind:
		tx("Requires a bow." if it.kind=="quiver" else "Fits a sword, spear or belt knife.",1141,512,17,GOLD,strong)

# The default Web font has no right arrow glyph.
func _change_label(before:int, after:int, unit:String) -> String:
	var link := "to" if OS.has_feature("web") else "→"
	return "%d %s %d %s"%[before,link,after,unit]

func _set_info(s:Dictionary,it:Dictionary,plan:Dictionary,owned:bool):
	var region:int = it.region
	var r := Rect2(1138,532,433,99)
	draw_rect(r,Color("10151594"))
	if region>=0:
		var data:Dictionary = Campaign.SETS[region]
		var count:int = s.set_counts[region]
		var projected:int = plan.after.set_counts[region] if plan.ok else count
		var label := "%d worn"%count
		if count!=projected: label = _change_label(count,projected,"worn")
		tx(data.name,1153,559,20,GOLD,title,267)
		tx(label,1415,559,16,MUTED,strong,139,R)
		for i in 2:
			var threshold:int = 2+i*2
			var active:bool = projected>=threshold
			var col:Color = MINT if active else (CORAL if count>=threshold else MUTED)
			lozenge(1159,578+i*25,4,col)
			tx("%d pieces    %s"%[threshold,effects_text(data.two if i==0 else data.four)],1173,584+i*25,16,col,strong,379)
	else:
		var bonus:String = effects_text(s.set_bonus)
		tx("Active set bonuses",1153,562,19,GOLD,title)
		if not bonus: bonus="Wear two or four pieces from the same region to unlock a bonus."
		para(bonus,1153,591,402,16,TEXT,body,1.25)

func _exchange(s:Dictionary,it:Dictionary,plan:Dictionary,source:String):
	var current:Dictionary = s.gear.get(it.slot,{})
	var label:String = "Worn by "+s.name if source=="worn" else "Replaces "+current.get("name","nothing")
	if source=="company": label = "From "+owners[it.id].name+"    ·    "+label
	elif source=="ledger":
		label = ("Found" if _found(it) else "Undiscovered")+"    ·    "
		label += ("Victory at " if it.trophy_id>=0 else "Trade in ")+g.sites[it.region].name if it.region>=0 else "Valley merchants"
	tx(label,1140,667,19,PALE,strong,430)
	var desc := ""
	var warn := false
	if not plan.ok:
		desc = plan.reason
		warn = true
	elif source=="merchant" and g.gold<g.buy_price(it):
		desc = "You need %d more gold."%(g.buy_price(it)-g.gold)
		warn = true
	else:
		var returns := PackedStringArray()
		for obj in plan.returned: returns.append(obj.name)
		if returns: desc = "To stash    ·    "+", ".join(returns)
		if source=="company":
			var donor:Dictionary = owners[it.id]
			var cost := _difference(donor,plan.source_after,330)
			tx(donor.name+"    "+cost,1141,693,16,CORAL,strong,429)
			tx(desc,1141,718,15,MUTED,strong,429)
			return
		if source=="ledger":
			desc = "Standard issue. Loot and merchant stock can have additional bonuses." if it.trophy_id<0 else "A trophy of battle. Harder contracts improve your chances."
		elif plan.after.max_ap!=s.max_ap:
			desc += ("   ·   " if desc else "")+_change_label(s.max_ap,plan.after.max_ap,"AP")
			warn = plan.after.max_ap<s.max_ap
		elif not desc:
			desc = "Fits an empty slot. Compare the effect on each mercenary below."
	para(desc,1141,698,427,16,CORAL if warn else MUTED,body,1.23)

func _difference(m:Dictionary,after:Dictionary,width:int) -> String:
	var diffs := PackedStringArray()
	var compact := PackedStringArray()
	var labels := ["Dmg","Arm","Def","Acc","Crit","Pierce","Rng","Ward","Heal","Mor","Wt","AP"]
	for i in STATS.size():
		var k:String = STATS[i]
		var v := _value(after,k)-_value(m,k)
		if v:
			diffs.append(stat_value(k,v,true)+" "+STAT[k])
			compact.append(stat_value(k,v,true)+labels[i])
	var long_line := "  ·  ".join(diffs)
	if not diffs: return "No stat change"
	if strong.get_string_size(long_line,L,-1,14).x>width:
		return "  ".join(compact)
	return long_line

func _comparison(s:Dictionary,it:Dictionary):
	tx("COMPANY COMPARISON",1140,433,15,GOLD,small)
	tx("Select a row to preview",1360,433,15,MUTED,body,210,R)
	for i in g.roster.size():
		var m:Dictionary = g.roster[i]
		var plan := _plan(m,it)
		var y := 446+i*49
		var r := Rect2(1138,y,433,46)
		var over := hot(r,"target/%d"%i,"Compare on "+m.name)
		if s.id==m.id or over: draw_rect(r,Color(GOLD,0.13))
		portrait(m.portrait,Rect2(1140,y+3,39,39))
		tx(m.name,1190,y+19,17,PALE,strong,210)
		if owners.get(it.id,{}).get("id",-1)==m.id:
			tx("If removed",1383,y+18,15,GOLD,strong,173,R)
			tx(_difference(m,plan.after,364),1190,y+39,15,GOLD,strong,371)
		elif not plan.ok:
			tx(plan.reason,1190,y+39,15,CORAL,strong,370)
		else:
			tx(_difference(m,plan.after,365),1190,y+39,15,TEXT,strong,371)
			tx("%d AP"%plan.after.max_ap,1432,y+18,15,CORAL if plan.after.max_ap<m.max_ap else MINT,strong,125,R)

func _buttons(s:Dictionary,it:Dictionary,plan:Dictionary,source:String):
	var closed:String = g.Service.trade_block(g)
	var main := Rect2(1139,817,431,58)
	var other := Rect2(1139,754,207,47)
	button(other,"review","Item details" if compare else "Compare all","battle",false,true,"Preview on every mercenary.")
	other.position.x += 223
	match source:
		"stash":
			button(other,"offer","Sale refused" if closed else "Sell   ·   %d gold"%g.sell_price(it),"lock" if closed else "coin",false,not closed,closed)
			button(main,"equip","Equip on "+s.name,"armor",true,plan.ok,plan.reason,22)
		"worn":
			var price := g.upgrade_cost(s.id,it.slot)
			if price:
				button(other,"forge","Forge closed" if closed else "Forge   ·   %d gold"%price,"lock" if closed else "",false,not closed and price<=g.gold,"+2 damage" if it.slot=="main" else "+5 armor")
			else:
				button(other,"slot/"+it.slot,"Find "+SLOT[it.slot].to_lower(),"quill",false,true,"Filter by slot.")
			button(main,"takeoff","Move to stash","",true,true,"",22)
		"merchant":
			var price := g.buy_price(it)
			button(other,"buy","Buy to stash","coin",false,not closed and price<=g.gold,"Spend %d gold"%price)
			button(main,"buywear","Enemy merchants refuse to trade" if closed else "Buy & equip    ·    %d gold"%price,"lock" if closed else "coin",not closed,not closed and plan.ok and price<=g.gold,closed if closed else plan.reason,21)
		"company":
			button(other,"target/%d"%g.roster.find(owners[it.id]),"View wearer")
			button(main,"equip","Transfer to "+s.name,"armor",true,plan.ok,plan.reason,22)
		"ledger":
			button(other,"slot/"+it.slot,"Find similar","quill")
			button(main,"tab/stash","Return to stash","",false,true,"This is a collection entry, not a physical item.")
