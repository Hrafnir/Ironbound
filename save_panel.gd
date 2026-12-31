extends RefCounted
## Draw from a directory snapshot. No disk access during frame rendering.
const Book = preload("res://save_book.gd")
const BANNERS = preload("res://art/encounter_banners.png")

static func render(h):
	var ui = h.ui
	var saves:Book = ui.saves
	if ui.modal in ["save_confirm","load_confirm"]:
		_confirm(h,saves)
		return
	var saving:bool = ui.modal=="save_game"
	var y := 98 if saving else 36
	var box := Rect2(182,y,1236,900-2*y)
	h._box(box,false)
	var art := Rect2(189,y+7,1222,123)
	var src := Rect2(0,80,h.CAMP.get_width(),h.CAMP.get_width()*art.size.y/art.size.x)
	h.draw_texture_rect_region(h.CAMP,art,src)
	h.grad(art,h.INK,Color("10141544"),true)
	h.grad(art,Color.TRANSPARENT,Color("121514da"))
	h.rule(189,y+130,1222,true)
	h.tx("THE GREY WOLVES",228,y+44,14,h.GOLD,h.small)
	h.tx("Save game" if saving else "Load game",226,y+94,40,h.PALE,h.title,365,h.L,true)
	var note := "Select a slot to keep a separate copy of your game." if saving else "Choose a save to resume. You’ll confirm before loading."
	h.tx(note,568,y+87,20,h.PALE,h.strong,732,h.R,true)
	h.button(Rect2(1342,y+30,44,44),"back","","close",false,true,"Back  [Esc]")
	var top := y+155
	for id in range(1 if saving else Book.START,Book.SLOTS+1):
		var index:int = id-1 if saving else id+1
		var r := Rect2(220+(index%2)*590,top+int(index/2)*141,570,126)
		_card(h,r,id,saves.rows[id],saving)
	_footer(h,box.end.y-38,saves.warning)

static func _footer(h,y:float,warning:String):
	var note := "Manual saves stay here until you overwrite them."
	if OS.has_feature("web"): note = "Saves are stored in this browser. Clearing site data deletes them."
	if not OS.is_userfs_persistent(): warning = warning if warning else "Storage is unavailable. Saves may be lost when you close the game."
	h.tx(warning if warning else note,222,y,18,h.CORAL if warning else h.MUTED,h.strong,1156,h.C)

static func _card(h,r:Rect2,id:int,row:Dictionary,saving:bool,preview:=false):
	var valid:bool = row.get("available",false)
	var enabled := saving or valid
	var over:bool = false
	var caption := Book.label(id)
	var accent:Color = h.MINT if id<=0 else h.GOLD
	if not preview:
		var hint := ("Replace " if row else "Save in ")+caption.to_lower() if saving else "Load "+caption.to_lower()
		over = h.hot(r,"slot/%d"%id,hint if enabled else "",enabled)
	var x := r.position.x
	var y := r.position.y
	var base := Color("33403c") if id<=0 else Color("303531")
	h.panel(r,base.lightened(.1) if over else base if enabled else h.NIGHT,h.INK)
	h.frame(r,h.GOLD if over or preview else h.EDGE,over or preview)
	if not valid:
		h.icon("plus" if not row and saving else ("lock" if not row else "skull"),x+68,y+63,42,accent if enabled else h.MUTED)
		h.tx(caption.to_upper(),x+127,y+45,15,accent,h.small)
		var empty := "Empty slot" if id>0 else ("No battle yet" if id==Book.START else "No autosave yet")
		h.tx(empty if not row else "Unreadable save",x+126,y+84,25,h.MUTED if not row else h.CORAL,h.title,395)
		return
	var art := Rect2(x+13,y+13,104,100)
	if row.battle:
		h.draw_texture_rect_region(BANNERS,art,Rect2(644,4+row.banner*256,255,247))
	else:
		var site:int = row.site
		h.draw_texture_rect_region(h.SITES,art,Rect2(768*(site%2)+210,341.33*int(site/2)+3,348,335))
	h.grad(art,Color.TRANSPARENT,Color("110e0999"))
	h.frame(art,h.BRASS)
	h.icon("battle" if row.battle else "pin",x+34,y+92,26)
	h.tx(caption.to_upper(),x+137,y+31,14,accent,h.small,190)
	h.tx(row.date,x+340,y+31,16,h.MUTED,h.strong,204,h.R)
	h.tx(row.name,x+136,y+63,24,h.PALE,h.title,400)
	h.tx(row.day,x+137,y+89,17,h.TEXT,h.strong,165)
	h.tx(row.detail,x+137,y+111,16,h.MUTED,h.strong,258)
	h.icon("armor",x+409,y+98,22)
	h.tx(row.count,x+424,y+104,17,h.TEXT,h.strong)
	h.icon("coin",x+465,y+98,22)
	h.tx(row.gold,x+480,y+104,17,h.GOLD,h.strong,66)
	if over: h.icon("quill" if saving else "arrow",x+548,y+57,23)

static func _confirm(h,saves:Book):
	var writing:bool = h.ui.modal=="save_confirm"
	var heading := "Overwrite save?" if writing else ("Retry battle?" if saves.retry else "Load game?")
	var text := "The save below will be replaced by your current game." if writing else "This will replace your current autosave. Your manual saves will stay intact."
	if saves.retry: text = "Return to deployment before the first turn. This attempt and its consequences will be undone."
	h._box(Rect2(460,219,680,462),false)
	h.tx(heading,516,290,34,h.PALE,h.title,570)
	h.para(text,516,336,570,19,h.TEXT,h.body,1.23)
	_card(h,Rect2(515,389,570,126),saves.selected,saves.rows[saves.selected],writing,true)
	if saves.warning: h.tx(saves.warning,515,551,17,h.CORAL,h.strong,570,h.C)
	h.button(Rect2(515,573,235,60),"back","Cancel")
	var action := "Overwrite" if writing else ("Retry battle" if saves.retry else "Load game")
	h.button(Rect2(767,573,318,60),"commit_slot",action,"quill" if writing else "arrow",true)
