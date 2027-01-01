extends Node2D
## The campaign owns the persistent world. The tactical controller is restored
## from it at launch, including partially completed turns and pending outcomes.
const Campaign := preload("res://campaign.gd")
const Field = preload("res://field_orders.gd")
const Combat := preload("res://combat.gd")
var game := Campaign.new()
var fight := Combat.new()
var mixer := preload("res://sound.gd").new()
var atlas := preload("res://atlas.gd").new()
var header := preload("res://header.gd").new()
var panel := preload("res://dialogs.gd").new()
var hud := preload("res://orders.gd").new()
var inventory := preload("res://inventory.gd").new()
var browse_spoils := false
var board := preload("res://board.gd").new()
var fonts := []
var grain: ImageTexture
var glow: ImageTexture
var clock := 0.0
var mouse := Vector2(-100,-100)
var hover := ""
var hint := ""
var hover_time := 0.0
var modal := ""
var last_modal := ""
var toast := ""
var toast_left := 0.0
var save_path := Campaign.SAVE_PATH
var save_failed := false
var saves := preload("res://save_book.gd").new()
var muted := false
var in_battle := false
var place := 0
var quest_site := -1
var service_faction := 0
var service_term := 0
var service_confirm := ""
var treaty_index := 0
var envoy_pair := 0
var envoy_confirm := false
var envoy_result := {}
var writ_id := 0
var writ_page := 0
var writ_eta := -1
var show_history := false
var field_options := []
var field_side := -1
var field_time := -1
var pledge := 0
var champion := -1
var replace_slot := false
var hero := 0
var rpg_tab := 0
var inspected: Dictionary = {}
var trying := false
var inspect_parent := ""
var page := 0
var busy := 0.0
var actor := 0
var order := "attack"
var casualties := []
var report_at := 0.0
var report_text := ""
var last_won := false
var last_round := 0
var transition := 0.0
var _ignore_frame := -1
var quitting := false

func _font(serif:bool,weight:int,spacing:=0) -> Font:
	# WebAssembly has no access to the player's installed system fonts.
	var base:Font = preload("res://fonts/SourceSans3-Regular.ttf")
	if serif:
		base = preload("res://fonts/SourceSerif4-Bold.ttf")
	elif weight >= 600:
		base = preload("res://fonts/SourceSans3-Bold.ttf")
	if spacing == 0: return base
	var variant := FontVariation.new()
	variant.base_font = base
	variant.spacing_glyph = spacing
	return variant

func _surface():
	var img := Image.create(128,128,false,Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.078
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	for x in 128:
		for y in 128:
			var k := rng.randf()*0.65+noise.get_noise_2d(x,y)*0.4
			img.set_pixel(x,y,Color(k,k,k))
	grain = ImageTexture.create_from_image(img)
	for x in 128:
		for y in 128:
			var d := Vector2(x-64,y-64).length()/64.0
			img.set_pixel(x,y,Color(1,1,1,pow(maxf(0,1-d*d),4)))
	glow = ImageTexture.create_from_image(img)

func _ready():
	get_tree().auto_accept_quit = false
	Engine.max_fps = 60
	get_window().min_size = Vector2i(960,540)
	fonts = [_font(false,500),_font(false,650),_font(true,700),_font(false,720,2)]
	_surface()
	add_child(mixer)
	for view in [atlas,board,hud,header,inventory,panel]:
		add_child(view)
	var damaged := FileAccess.file_exists(save_path) and (not game.load_game(save_path) or (not game.battle.is_empty() and not fight.restore(game.battle)))
	_resume_game(game,fight,damaged)

func slot_path(id:int) -> String:
	return saves.path(save_path,id)

func _resume_game(world:Campaign, combat:Combat, damaged:=false):
	game = world
	fight = combat
	for view in [atlas,board,hud,header,inventory,panel]:
		view.bind(self)
		view.regions.clear()
	board.clear_effects()
	busy = 0
	transition = 0
	last_modal = ""
	modal = "corrupt" if damaged else ""
	hero = 0
	page = 0
	service_confirm = ""
	service_faction = 0
	service_term = 0
	treaty_index = 0
	envoy_pair = 0
	envoy_confirm = false
	envoy_result = {}
	writ_id = 0
	writ_page = 0
	pledge = 0
	champion = -1
	order = "attack"
	browse_spoils = false
	field_options = []
	inspected = {}
	casualties = []
	report_text = ""
	toast_left = 0
	save_failed = false
	in_battle = not damaged and not game.battle.is_empty()
	replace_slot = in_battle and game.battle.get("can_deploy",false)
	actor = game.battle.get("actor",0) if in_battle else 0
	atlas.reset_map()
	_sync()
	saves.can_retry = false
	if in_battle:
		saves.checkpoint(self)
	elif not damaged:
		_pending()

func _sync():
	inventory.visible = modal=="inventory"
	header.visible = not inventory.visible
	atlas.visible = not in_battle and not inventory.visible
	board.visible = in_battle
	hud.visible = in_battle
	if in_battle:
		if fight.kind=="field":
			mixer.scene("fort" if fight.operation.mode=="siege" else ("coast" if fight.operation.site==4 else "battle"))
		else:
			mixer.scene(["battle","fort","battle","battle","coast","fort"][game.current_job().get("region",game.location)])
	else:
		mixer.scene("camp" if modal in ["camp","event"] else "map")
	hover = ""
	hint = ""
	_ignore_frame = Engine.get_process_frames()

func _capture():
	if not in_battle: return
	var state := fight.dump()
	state.actor = actor
	state.can_deploy = replace_slot
	if game.battle.has("opening"): state.opening = game.battle.opening
	game.battle = state

func _store():
	if modal=="corrupt": return
	_capture()
	save_failed = not game.save_game(save_path)

func _pending():
	if game.status!="active":
		open("ending")
	elif game.event:
		open("event")
	elif browse_spoils:
		browse_spoils = false
		_open_pack("loot")

func _open_pack(tab: String):
	if in_battle or game._blocked() or modal not in ["","hero","recruit"]: return
	hero = clampi(hero,0,game.roster.size()-1)
	toast_left = 0
	inventory.reset(tab)
	open("inventory")

func open(k:String):
	if k and not in_battle and not modal:
		atlas.pause()
		atlas.held = 0
	last_modal = modal
	modal = k
	page = 0
	_sync()

func say(s:String):
	toast = s
	toast_left = 2.9

func _notification(what):
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT] and is_node_ready():
		atlas.held = 0
		atlas.pause()
	if what==NOTIFICATION_WM_CLOSE_REQUEST: _quit_game()

func _quit_game():
	if quitting: return
	quitting = true
	atlas.pause()
	mixer.stop()
	await get_tree().create_timer(0.18).timeout
	get_tree().quit()

func _process(delta):
	if quitting: return
	clock += delta
	transition = maxf(0.0,transition-delta)
	toast_left = maxf(0.0,toast_left-delta)
	if not in_battle and not modal: atlas.advance(delta)
	busy = maxf(0.0,busy-delta)
	hover_time += delta
	if in_battle and not modal and busy<=0:
		if fight.result:
			_conclude()
		elif fight.turn==1:
			fight.enemy_step()
			_consume()
		elif not fight.units[actor].alive:
			_select_next()
	_update_hover()
	for view in [atlas,board,hud,header,inventory,panel]:
		if view.visible: view.queue_redraw()

func _area(p:Vector2) -> Dictionary:
	if Engine.get_process_frames()<=_ignore_frame: return {}
	if modal=="inventory": return inventory.index_at(p)
	if modal: return panel.index_at(p)
	for layer in [header,hud,board,atlas]:
		if layer.visible:
			var area:Dictionary = layer.index_at(p)
			if area: return area
	return {}

func _update_hover():
	var area := _area(mouse)
	var code:String = area.get("key","")
	if hover!=code:
		hover_time = 0
		hover = code
	hint = area.get("tip","")
	var clickable:bool = area.get("enabled",false) and (not hover.begins_with("hex/") or _can_order())
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if clickable else Input.CURSOR_ARROW)

func _input(event):
	if quitting: return
	if event is InputEventMouse:
		mouse = event.position
	if not in_battle and not modal and atlas.handle(event): return
	if modal=="inventory" and inventory.handle(event): return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_RIGHT:
			if modal: _back()
			elif in_battle: order="attack"
		if event.button_index==MOUSE_BUTTON_LEFT:
			var a := _area(mouse)
			if a.get("enabled",false): command(a.key)
		if event.button_index==MOUSE_BUTTON_WHEEL_DOWN and modal=="log":
			page = mini(page+1,_pages()-1)
		if event.button_index==MOUSE_BUTTON_WHEEL_UP and modal=="log":
			page = maxi(0,page-1)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.shift_pressed and not (event.ctrl_pressed or event.meta_pressed or event.alt_pressed):
			if event.keycode in [KEY_S,KEY_L] and modal not in ["inventory","inspect"]:
				command("save_game" if event.keycode==KEY_S else "load_game")
				return
		match event.keycode:
			KEY_ESCAPE: _back()
			KEY_M: command("audio")
			KEY_V: command("inspect")
			KEY_I: command("inventory")
			KEY_J: command("quests")
			KEY_K: command("writs")
			KEY_R: command("service")
			KEY_P: command("diplomacy")
			KEY_N: command("envoy")
			KEY_F11: _fullscreen()
			KEY_H:
				if not modal: open("help")
				elif modal=="help": _back()
			KEY_TAB:
				if _can_order(): _select_next()
			KEY_SPACE:
				if _can_order(): command("end")
			KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6:
				var i:int = event.keycode-KEY_1
				if modal or i>=game.roster.size(): return
				if not in_battle: command("hero/%d"%i)
				elif _can_order() and fight.units[i].alive: _select(i)
			KEY_Q,KEY_W,KEY_E:
				if _can_order(): command({KEY_Q:"attack",KEY_W:"skill",KEY_E:"guard"}[event.keycode])

func _pages() -> int:
	return maxi(1,ceili((fight.log.size() if in_battle else game.journal.size())/7.0))

func _fullscreen():
	var win := get_window()
	win.mode = Window.MODE_WINDOWED if win.mode==Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN

func _back():
	if modal=="envoy" and envoy_confirm:
		envoy_confirm = false
		return
	if modal=="service" and service_confirm:
		service_confirm = ""
		return
	match modal:
		"save_game","load_game","save_confirm","load_confirm": saves.back(self)
		"inspect":
			modal = last_modal
			last_modal = inspect_parent
			inspected = {}
			trying = false
			_sync()
		"event","corrupt","ending": return
		"inventory":
			if inventory.cancel(): return
			open(last_modal if last_modal in ["hero","recruit"] else "")
		"report": command("accept")
		"confirm": open("ending" if game.status!="active" else "menu")
		"log","help": open("menu" if last_modal=="menu" else "")
		"":
			if in_battle and order=="skill": order="attack"
			else: open("menu")
		_: open("")

func _can_order() -> bool:
	return in_battle and fight.turn==0 and not modal and not fight.result and busy<=0

func _select(i:int):
	if not fight.is_player(i): return
	actor = i
	order = "attack"

func _select_next():
	var n := game.roster.size()
	for i in range(1,n+1):
		var j := (actor+i)%n
		if fight.units[j].alive and fight.units[j].ap>=2:
			_select(j)
			return
	for i in n:
		if fight.units[i].alive:
			_select(i)
			return

func _battle_action(cell:Vector2i):
	if not _can_order(): return
	var target := fight.unit_at(cell)
	if target>=0 and fight.units[target].team==0:
		if not fight.is_player(target):
			say("Allied troops act after your turn.")
			return
		if replace_slot and order=="swap" and target!=actor:
			var prev:Vector2i = fight.units[actor].pos
			fight.units[actor].pos = cell
			fight.units[target].pos = prev
			order = "attack"
			mixer.fx("step",cell.x/5.0-0.9)
			_store()
			return
		_select(target)
		mixer.fx("click")
		return
	if order=="swap":
		say("Choose a second mercenary to swap positions.")
		return
	var key := order if target>=0 else "move"
	if fight.act(actor,key,cell):
		order="attack"
		_consume()
	else: say(fight.preview(actor,key,cell).reason)

func _consume():
	var offset := 0.0
	replace_slot = false
	var events := fight.events.duplicate(true)
	fight.events.clear()
	busy = board.animate(events)
	for e in events:
		var pan:float = e.to.x/5.0-0.9 if e.has("to") else 0.0
		match e.type:
			"move": mixer.fx("step",pan)
			"guard": mixer.fx("guard",pan)
			"hit","miss":
				var arrow:bool = fight.units[e.id].weapon=="bow"
				if arrow: mixer.fx("bow",e.from.x/5.0-0.9)
				var duration := (0.47 if arrow else 0.37) + (0.07 if e.skill else 0.0)
				get_tree().create_timer(offset+duration*0.56).timeout.connect(mixer.fx.bind(e.type,pan))
				offset += duration
			"round":
				actor = game.roster.size()-1
				_select_next()
				say("Round %d   ·   Your turn"%fight.round_no)
			"end": busy = maxf(busy,0.55)
	if fight.turn==0 and not fight.result and fight.units[actor].ap<2: _select_next()
	_store()

func _conclude():
	report_at = clock
	last_won = fight.result=="victory"
	last_round = fight.round_no
	casualties = []
	for u in fight.units:
		if u.team==0 and u.party_id>=0: casualties.append(u.duplicate(true))
	report_text = game.finish_battle(fight.report())
	in_battle = false
	if fight.kind=="field":
		atlas.caught = false
		atlas.chasing = -1
		atlas.pace = 0
		atlas.recenter()
	mixer.fx("win" if last_won else "lose")
	open("report")
	_store()

func _inspect_gear():
	if modal=="inspect":
		_back()
		return
	if modal=="inventory" and not inventory.confirm_sale:
		inspected = inventory.displayed()
		trying = inventory.try_on
	elif _can_order() and fight.units[actor].alive:
		inspected = game._member(fight.units[actor].party_id)
		trying = false
	else: return
	if inspected.is_empty(): return
	toast_left = 0
	inspect_parent = last_modal
	mixer.fx("click")
	open("inspect")

# Both the board and the briefing quote travel to the edge of combat range.
func _field_eta(op:Dictionary) -> int:
	if not op: return -1
	if Field.close(game.war,game.march.pos,op): return 0
	var dest := Field.point(game.war,game.march.pos,op)
	var route := Campaign.March.plan(game,dest,2,op.site if op.mode=="siege" else -1)
	if not route: return -1
	var index := 0
	for step in route.steps.size():
		index += route.steps[step]
		var point:Vector2 = route.path[index]
		if point.distance_to(dest)<=Field.reach(op): return step+1
	return -1


func open_field(target:int, initial_side := -1):
	if in_battle or modal not in ["","war"] or game._blocked(): return
	if atlas.caught and target!=atlas.selected: return
	atlas.pause()
	field_options = Field.choices(game.war,target,game._seed)
	if not field_options:
		say("The fighting is over.")
		return
	var op:Dictionary = field_options[0]
	field_side = 0 if field_options.size()==1 else clampi(initial_side,-1,1)
	if game.service and field_side<0:
		for i in field_options.size():
			if not Campaign.Service.field_block(game,field_options[i]):
				field_side = i
				break
	field_time = _field_eta(op)
	if op.target>0:
		atlas.selected = op.target
	else:
		atlas._select_site(op.site)
	toast_left = 0
	open("engage")


func _deploy():
	modal = ""
	replace_slot = true
	in_battle = true
	busy = 0.28
	transition = 0.3
	_select(0)
	_sync()
	mixer.fx("start")
	toast_left = 0
	_capture()
	game.battle.opening = game.battle.duplicate(true)
	saves.checkpoint(self)


func _select_writ(id:int=0, requested_page:int=0):
	var rows := game.open_writs()
	var size:int = panel.WarContracts.PAGE_SIZE
	writ_page = clampi(requested_page,0,maxi(0,(rows.size()-1)/size))
	writ_id = rows[writ_page*size].id if rows else 0
	for i in rows.size():
		if rows[i].id==id:
			writ_id = id
			writ_page = i/size
			break
	# The clock is paused. Plan only once per selection, never on every frame.
	writ_eta = -1
	var job := Campaign.War.Writs.find(game.war,writ_id)
	if not job: return
	if job.kind=="supply":
		if game.march.site==job.site and not game.march.moving:
			writ_eta = 0
		else:
			var route := Campaign.March.plan(game,Campaign.Contracts.Geo.PLACES[job.site],0,job.site)
			writ_eta = route.get("hours",-1)
	else:
		writ_eta = _field_eta(game.writ_order(writ_id))


func _writ_command(action:String,id:int):
	if in_battle or game._blocked(): return
	if action in ["writs","writ_at"]:
		if modal not in ["","quests","writs"]: return
		if action=="writs" and modal=="writs":
			open("")
			return
		_select_writ(id if action=="writ_at" else 0)
		toast_left = 0
		open("writs")
		return
	if action=="writ_brief":
		if modal!="engage" or field_side<0: return
		var match_job := Campaign.Contracts.for_battle(game,field_options[field_side])
		if match_job and match_job.id==id and not match_job.accepted:
			game.sign_writ(id)
			_store()
		return
	if modal!="writs": return
	if action=="writ_page":
		_select_writ(0,id)
		return
	var row := Campaign.War.Writs.find(game.war,id)
	if not row: return
	if action=="writ_select":
		_select_writ(id)
		return
	if id!=writ_id: return
	match action:
		"writ_sign","writ_drop":
			if action=="writ_sign": game.sign_writ(id)
			else: game.drop_writ(id)
			_select_writ(id)
			_store()
		"writ_focus":
			open("")
			atlas.focus_writ(row)
		"writ_act":
			if id not in game.signed_writs: return
			if row.kind=="supply":
				var message := game.deliver_writ(id)
				if id not in game.signed_writs:
					_store()
					open("")
				say(message)
			else:
				var op := game.writ_order(id)
				if not op: return
				var side := Field.choices(game.war,op.target,game._seed).find(op)
				atlas.focus_writ(row)
				open("")
				open_field(op.target,side)
	_ignore_frame = Engine.get_process_frames()


func _service_command(action:String,index:int):
	if in_battle or game._blocked() or atlas.caught: return
	var patron := Campaign.Service.employer(game)
	if action in ["service","service_at"]:
		if modal not in ["","war","writs","service","log","diplomacy"]: return
		if modal=="service" and action=="service":
			_back()
			return
		var current_site:int = game.march.site if game.march.site>=0 else game.location
		service_faction = patron if patron>=0 else game.war.owners[current_site]
		if action=="service_at" and index in [0,1,2]: service_faction = index
		service_term = game.service.get("term",0)
		service_confirm = ""
		toast_left = 0
		open("service")
		return
	if modal!="service": return
	match action:
		"service_select","term","cancel_service":
			if index not in [0,1,2]: return
			service_confirm = ""
			toast_left = 0
			if action=="service_select": service_faction = index
			if action=="term": service_term = index
			return
		"sign_service","break_service","amends":
			var selected := service_faction
			var prompt:String = {"sign_service":"sign","break_service":"break","amends":"amends"}[action]
			if prompt=="sign" and Campaign.Service.offer(game,selected,service_term).blocked: return
			if prompt=="break" and (patron<0 or selected!=patron): return
			if prompt=="amends" and Campaign.Service.amends_block(game,selected): return
			if service_confirm!=prompt:
				service_confirm = prompt
				toast_left = 0
				return
			service_confirm = ""
			match prompt:
				"sign": say(Campaign.Service.sign(game,selected,service_term))
				"break": say(Campaign.Service.break_contract(game))
				"amends": say(Campaign.Service.amends(game,selected))
			atlas.last_key.clear()
			if not game.march.moving and atlas.chasing>0:
				atlas.chasing = -1
				atlas.recenter()
			_store()
			_pending()
			_ignore_frame = Engine.get_process_frames()


func _envoy_command(action:String,index:int):
	if in_battle or game._blocked() or atlas.caught: return
	if action in ["envoy","envoy_at"]:
		if modal not in ["","war","writs","service","log","diplomacy","envoy"]: return
		envoy_confirm = false
		envoy_result = {}
		if modal=="envoy" and action=="envoy":
			open("")
			return
		if action=="envoy_at" and index not in [0,1,2]: return
		envoy_pair = index if action=="envoy_at" else game.envoy.active.get("pair",treaty_index)
		service_confirm = ""
		toast_left = 0
		open("envoy")
		return
	if modal!="envoy": return
	if action in ["envoy_cancel","envoy_select","envoy_done"]:
		envoy_result = {}
		envoy_confirm = false
		if action=="envoy_select" and index in [0,1,2]: envoy_pair = index
		return
	if envoy_confirm and action!="envoy_drop": return
	var job := Campaign.Envoy.view(game,envoy_pair)
	match action:
		"envoy_focus":
			if index!=envoy_pair or job.finished: return
			treaty_index = envoy_pair
			open("")
			atlas.focus_envoy(job.site)
			return
		"envoy_accept":
			if index!=envoy_pair or job.blocked: return
			Campaign.Envoy.accept(game,index)
		"envoy_choice":
			if not job.active or not job.here or index not in [0,1] or job.choices[index].blocked: return
			Campaign.Envoy.choose(game,index,envoy_result)
		"envoy_drop":
			if not job.active: return
			if not envoy_confirm:
				envoy_confirm = true
				return
			envoy_confirm = false
			Campaign.Envoy.abandon(game)
		_: return
	atlas.last_key.clear()
	_store()
	_pending()
	_ignore_frame = Engine.get_process_frames()


func command(key:String):
	if key=="inspect":
		_inspect_gear()
		return
	if modal=="inspect" and key not in ["back","audio","full"]: return
	if modal=="inventory" and key not in ["back","inventory","audio","full"]:
		inventory.command(key)
		return
	var parts := key.split("/")
	var choice := int(parts[1]) if parts.size()>1 else 0
	var action := parts[0]
	if action not in ["sign","hex","end","guard","audio","travel","start","hire","food","upgrade","learn"]: mixer.fx("click")
	if not in_battle and not modal and atlas.command_map(action,choice): return
	if action in ["service","service_at","service_select","sign_service","break_service","amends","term","cancel_service"]:
		_service_command(action,choice)
		return
	if action.begins_with("envoy"):
		_envoy_command(action,choice)
		return
	if action=="diplomacy":
		if in_battle or game._blocked() or atlas.caught: return
		if modal=="diplomacy":
			open("")
			return
		if modal=="envoy":
			treaty_index = envoy_pair
			envoy_confirm = false
			open("diplomacy")
			return
		if modal not in ["","war","writs","service","log"]: return
		service_confirm = ""
		treaty_index = 0
		var latest := -1
		var patron := Campaign.Service.employer(game)
		for i in 3:
			if patron>=0 and patron not in Campaign.Diplomacy.PAIRS[i]: continue
			var since:int = game.war.diplomacy.pairs[i].since
			if since>latest:
				treaty_index = i
				latest = since
		toast_left = 0
		open("diplomacy")
		return
	if action=="treaty":
		if modal=="diplomacy" and choice in [0,1,2]: treaty_index = choice
		return
	if action=="war" and modal in ["service","diplomacy"]:
		service_confirm = ""
		atlas.command_map("war",0)
		return
	if action=="writs" or action.begins_with("writ_"):
		_writ_command(action,choice)
		return
	match action:
		"quests","quest_at":
			if in_battle or modal not in ["","quests","writs"] or game._blocked(): return
			if action=="quests" and modal=="quests":
				open("")
				return
			show_history = false
			quest_site = choice if action=="quest_at" and Campaign.Winter.lead(game.plot,choice) else Campaign.Winter.current(game).site
			toast_left = 0
			open("quests")
			return
		"quest_history":
			if modal=="quests" and game.plot.step>0: show_history = not show_history
			return
		"quest_cargo":
			if modal!="quests" or show_history or choice!=quest_site or not Campaign.Winter.lead(game.plot,choice): return
			var origin:int = game.march.site
			if origin<6 or Campaign.Strategy.site(game,origin).get("delivery",-1)!=choice: return
			if Campaign.Strategy.reason(game,origin,1): return
			say(Campaign.Strategy.act(game,origin,1))
			_store()
			command("quest_focus/%d"%choice)
			return
		"quest_focus","quest_fight":
			if modal!="quests" or show_history or choice!=quest_site or not Campaign.Winter.lead(game.plot,choice) or game._blocked(): return
			if action=="quest_focus":
				open("")
				atlas._select_site(choice)
				atlas.follow = false
				atlas.center = atlas.destination
				atlas._bound()
				return
			if choice!=game.march.site: return
			if choice<6:
				place = choice
				open("")
				command("start")
				return
			var job := Campaign.Winter.mission(game,choice)
			if not job or not job.available: return
			fight.start(game.quest_party(choice),job)
			_deploy()
		"quest_choice":
			if modal!="quests" or show_history or quest_site!=game.march.site or not Campaign.Winter.choice(game,choice): return
			quest_site = Campaign.Winter.current(game).site
			mixer.fx("level")
		"save_game","load_game":
			saves.show(self,action=="save_game")
			return
		"slot":
			saves.choose(self,choice)
			return
		"commit_slot":
			saves.commit(self)
			return
		"retry_battle":
			saves.retry_battle(self)
			return
		"withdraw":
			if modal!="engage" or not atlas.caught or not field_options: return
			var guard := Campaign.War.party(game.war,atlas.selected)
			if not guard or guard.kind=="bandit" or guard.id!=field_options[0].target: return
			var message := Campaign.Encounters.evade(game,guard)
			if game.contacts.parties.get(guard.id,0)>game.war.hour:
				atlas.caught = false
				atlas.recenter()
				open("")
				_store()
				_pending()
			say(message)
			return
		"engage":
			open_field(choice)
			return
		"side":
			if modal=="engage" and choice>=0 and choice<field_options.size(): field_side = choice
			return
		"track_band":
			if modal!="engage" or field_side<0: return
			var job := Campaign.Contracts.for_battle(game,field_options[field_side])
			if not job or not job.accepted or job.kind!="hunt": return
			open("")
			atlas._walk(Campaign.War.party(game.war,job.target).pos,-1,job.target)
			return
		"approach":
			if modal!="engage" or field_time<=0: return
			if field_side>=0 and Campaign.Service.field_block(game,field_options[field_side]): return
			open("")
			atlas.approach(field_options[0],field_side)
			return
		"deploy":
			if modal!="engage" or field_side<0 or field_side>=field_options.size() or field_time!=0: return
			var why := Campaign.Service.field_block(game,field_options[field_side])
			if why:
				say(why)
				return
			if not game.begin_field(field_options[field_side],fight):
				say("This battle is no longer within reach.")
				return
			atlas.caught = false
			atlas.chasing = -1
			_deploy()
		"war_page":
			if modal=="war":
				atlas.active_fronts = not atlas.active_fronts
				atlas.news_page = 0
			return
		"dispatch":
			if modal=="war":
				var count:int = Field.active(game.war,game.march.pos).size() if atlas.active_fronts else game.war.news.size()
				var pages := ceili(count/float(panel.WarRoom.PER_PAGE))
				atlas.news_page = clampi(atlas.news_page+choice,0,maxi(0,pages-1))
			return
		"locate":
			if modal!="war" or choice<0 or choice>=6: return
			open("")
			atlas._select_site(choice)
			atlas.follow = false
			atlas.center = atlas.Geo.PLACES[choice]
			atlas._bound()
			return
		"inventory":
			if modal=="inventory": _back()
			else: _open_pack(parts[1] if parts.size()>1 else "stash")
			return
		"spoils":
			browse_spoils = true
			open("")
			_pending()
			return
		"post":
			if in_battle or modal: return
			say(Campaign.Strategy.act(game, place, choice))
		"rpg":
			if modal != "hero" or parts.size() != 3 or hero < 0 or hero >= game.roster.size():
				return
			var member_id: int = game.roster[hero].id
			match parts[1]:
				"tab":
					rpg_tab = clampi(int(parts[2]), 0, 3)
					return
				"train":
					say(game.train(member_id, parts[2]))
				"origin":
					if parts[2] not in ["0","1"]: return
					say(game.choose_origin(member_id, int(parts[2])))
				_: return
			mixer.fx("level")
		"hero":
			hero = choice
			open("hero")
			return
		"camp","recruit","help","log","menu","confirm","retreat":
			open(action)
			return
		"supplies":
			if not in_battle: open("recruit")
			return
		"next":
			page = mini(_pages()-1,page+1)
			return
		"prev":
			page = maxi(0,page-1)
			return
		"back":
			_back()
			return
		"accept":
			open("")
			_pending()
			return
		"audio":
			muted = not muted
			mixer.mute(muted)
			say("Sound off" if muted else "Sound on")
			return
		"full":
			_fullscreen()
			return
		"quit":
			_quit_game()
			return
		"continue_company":
			if game.status!="won": return
			game.continue_company()
			open("")
			_store()
			_open_pack("loot" if game.last_loot else "stash")
			return
		"new":
			_resume_game(Campaign.new(),Combat.new())
			transition = 0.38
		"rest":
			say(game.rest())
			transition = 0.38
			open("")
		"hire":
			say(game.recruit())
			mixer.fx("coin")
			open("")
		"food":
			say(game.buy_food())
			mixer.fx("coin")
		"upgrade":
			say(game.upgrade(game.roster[hero].id,parts[1]))
			mixer.fx("coin")
		"learn":
			say(game.learn(game.roster[hero].id,parts[1]))
			mixer.fx("level")
		"resolve":
			say(game.resolve(choice))
			open("")
		"start":
			if place<0 or place>=6 or not game.contract(place).available or in_battle: return
			pledge = 0
			champion = -1
			if game.contract(game.location).kind=="final":
				command("sign")
			else:
				open("oath")
			return
		"oath":
			pledge = choice
			return
		"champion":
			pledge = 3
			champion = choice
			return
		"swap":
			if replace_slot and _can_order():
				order = "attack" if order=="swap" else "swap"
			return
		"sign":
			if place<0 or place>=6: return
			var job := game.contract(place)
			if not job.available or in_battle: return
			atlas.pause()
			fight.start(game.quest_party(place),job)
			var oaths := game.oaths(champion)
			if not game.take_oath(oaths[pledge].key,champion): return
			_deploy()
		"hex":
			_battle_action(Vector2i(choice,int(parts[2])))
			return
		"unit":
			if _can_order() and fight.is_player(choice) and fight.units[choice].alive: _select(choice)
			return
		"attack","skill":
			if _can_order() and fight.units[actor].ap>=fight.order_cost(actor,action):
				order=action
			return
		"guard":
			if _can_order() and fight.act(actor,"guard",fight.units[actor].pos):
				order="attack"
				_consume()
			return
		"end":
			if not _can_order(): return
			order="attack"
			replace_slot = false
			fight.end_turn()
			busy = 0.36
			mixer.fx("start")
		"flee":
			open("")
			fight.retreat()
			_consume()
			return
		_: return
	_store()
	if not modal and not in_battle: _pending()
	_ignore_frame = Engine.get_process_frames()
