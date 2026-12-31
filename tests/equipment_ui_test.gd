extends SceneTree
## Real input routed through the same hit rectangles as the desktop game.
var m
var path := "user://kit-input-%d-%d.save"%[OS.get_process_id(),Time.get_ticks_usec()]
var count := 0
var done := false

func _initialize():
	_run.call_deferred()
	_watchdog()

func _watchdog():
	await create_timer(45).timeout
	if not done:
		push_error("Equipment test stalled after %d clicks."%count)
		quit(1)

func _point(key:String) -> Vector2:
	var surface = m.inventory if m.modal=="inventory" else (m.panel if m.modal else m.atlas)
	for zone in surface.regions:
		if zone.key==key and zone.enabled:
			var center:Vector2 = zone.rect.get_center()
			if m._area(center).get("key","")==key: return center
	assert(false,"Missing control: "+key)
	return Vector2.ZERO

func _mouse(pos:Vector2,down:bool,dbl:bool=false):
	var event := InputEventMouseButton.new()
	event.pressed = down
	event.double_click = dbl
	event.position = pos
	event.button_index = MOUSE_BUTTON_LEFT
	m._input(event)

func _click(key:String,drop:="",dbl:=false):
	await process_frame
	await process_frame
	var p := _point(key)
	_mouse(p,true,dbl)
	if drop:
		await process_frame
		await process_frame
		p = _point(drop)
		var motion := InputEventMouseMotion.new()
		motion.position = p
		m._input(motion)
	_mouse(p,false)
	count+=1

func _key(code:Key,unicode:=0):
	var event := InputEventKey.new()
	event.keycode = code
	event.unicode = unicode
	event.pressed = true
	m._input(event)

func _run():
	m = load("res://main.tscn").instantiate()
	m.save_path = path
	m.muted = true
	m.mixer.mute(true)
	root.add_child(m)
	var g = m.game
	var pack = m.inventory
	g._seed = 21
	g._restock()
	await _click("inventory")
	assert(m.modal=="inventory")
	var original:Dictionary = g.roster[0].gear.main
	var blade:Dictionary = g.stash[0]
	await _click("pick/%d"%blade.id)
	await _click("review")
	await _click("target/1")
	assert(pack.selected==blade.id and m.hero==1)
	await _click("target/0")
	await _click("equip")
	assert(g.roster[0].gear.main==blade and original in g.stash)
	await _click("forge")
	blade = g.roster[0].gear.main
	assert(blade.level==2)
	await _click("pick/%d"%blade.id,"target/1")
	assert(g.roster[1].gear.main==blade and not g.roster[1].gear.has("off"))
	assert(g.roster[0].weapon=="dagger")
	await _click("takeoff")
	assert(blade in g.stash and pack.selected==blade.id)
	await _click("pick/%d"%blade.id,"",true)
	assert(g.roster[1].gear.main==blade)
	await _click("pick/%d"%blade.id,"tab/stash")
	assert(blade in g.stash)
	await _click("offer")
	await _click("cancel")
	assert(blade in g.stash)
	var before = g.gold
	await _click("offer")
	await _click("sell")
	assert(g.gold==before+g.sell_price(blade) and blade not in g.stash)
	await _click("tab/company")
	var transfer:int = pack.selected
	await _click("equip")
	assert(g._owner(transfer).id==g.roster[1].id)
	await _click("tab/ledger")
	assert(pack.items.size()==212)
	await _click("filter/5")
	assert(pack.items.size()==212-g.trophies.size()-g.discovered.size())
	await _click("filter/0")
	await _click("page/1")
	assert(pack.page==1)
	await _click("find")
	for c in "relic": _key(KEY_R,c.unicode_at(0))
	_key(KEY_ENTER)
	assert(pack.items.size()==12)
	await _click("clear")
	await _click("filter/2")
	assert(pack.items.size()>10)
	await _click("sort")
	await _click("tab/merchant")
	g.gold = 800
	var buy_id:int = pack.selected
	await _click("buy")
	assert(g._find_item(g.stash,buy_id))
	var vacant = g.shop.filter(func(it): return it.slot!="off")[0]
	await _click("pick/%d"%vacant.id)
	await _click("buywear")
	assert(g.roster[1].gear[vacant.slot].id==vacant.id)
	_key(KEY_I)
	assert(not m.modal)
	await _click("hero/0")
	await _click("inventory")
	await _click("back")
	assert(m.modal=="hero")
	await _click("back")
	await _click("recruit")
	await _click("inventory/merchant")
	assert(m.modal=="inventory" and pack.tab=="merchant")
	await _click("back")
	await _click("back")
	await _click("start")
	await _click("champion/2")
	await _click("sign")
	_key(KEY_I)
	assert(not m.modal and m.in_battle)
	m.fight.units[1].kills=2
	m.fight.result="victory"
	await create_timer(1.2).timeout
	assert(m.modal=="report" and g.last_loot_kept and g.last_loot.size()==3)
	await _click("spoils")
	while m.modal=="event": await _click("resolve/1")
	assert(m.modal=="inventory" and pack.group==4 and pack.items.size()==3)
	assert(not m.save_failed)
	var save = load("res://campaign.gd").new()
	assert(save.load_game(path) and save.last_loot==g.last_loot and save.roster==g.roster)
	# The last trophy must be usable on a fresh contract after the finale.
	await _click("back")
	g.fame = 60
	g.location = 5
	m.place = 5
	assert(not g.contract(5).available)
	m.command("start")
	assert(not m.in_battle and not m.modal)
	g.plot.step = 8
	assert(g.contract(5).available)
	await _click("start")
	assert(m.in_battle)
	m.fight.result="victory"
	await create_timer(1.1).timeout
	await _click("accept")
	assert(m.modal=="ending" and g.plot.step==9)
	await _click("continue_company")
	assert(m.modal=="inventory" and pack.group==4 and pack.items.size()==3)
	var prize:Dictionary = pack.items[0]
	assert(prize.rarity==3 and prize.region==5)
	await _click("equip")
	assert(g.roster[m.hero].gear[prize.slot].id==prize.id)
	await _click("back")
	await _click("start")
	assert(m.modal=="oath" and g.contract(5).kind!="final")
	await _click("sign")
	assert(m.in_battle and m.fight.kind!="final" and not m.save_failed)
	m.mixer.stop()
	await create_timer(.2).timeout
	done = true
	for filename in [path,path+".battle"]:
		if FileAccess.file_exists(filename): DirAccess.remove_absolute(filename)
	print("PASS  Equipment UI · %d clicks, drags, comparison, ledger, transfers, trade, save and loot"%count)
	quit()
