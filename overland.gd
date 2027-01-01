extends "res://canvas.gd"
## Camera and input live outside the simulation. The saved world advances
## only in whole hours. Rendering interpolates the distance between ticks.
const Geo = preload("res://geography.gd")
const Strategy = preload("res://strategy.gd")
const Field = preload("res://field_orders.gd")
const War = preload("res://war.gd")
const March = preload("res://march.gd")
const Contact = preload("res://encounters.gd")
const MAP := Rect2(0,78,1190,664)
const SPEEDS := [1.6,3.2,6.4]
const MIN_ZOOM := MAP.size.y / Geo.SIZE.y
const MAX_ZOOM := 1.54
var _land_art := preload("res://terrain.gd").new()
var zoom := 0.59
var center := Geo.PLACES[0]
var follow := false
var pace := 0
var running := false
var rate := 0
var fraction := 0.0
var last_pos := {}
var last_player := Vector2.ZERO
var selected := -1
var chasing := -1
var caught := false
var destination := Vector2.ZERO
var dragging := false
var pointer := Vector2.ZERO
var grab := Vector2.ZERO
var held := 0
var view_plan := {}
var last_key := []
var news_page := 0
var active_fronts := false
var ledger := false
var shifts := {}

func reset_map():
	running = false
	rate = 0
	selected = -1
	chasing = g.march.chase
	pace = g.march.pace
	shifts.clear()
	caught = false
	last_pos.clear()
	last_key.clear()
	fraction = 0
	held = 0
	zoom = 0.59
	ledger = false
	recenter()
	selected = chasing
	var guard := Contact.interceptor(g)
	if guard:
		selected = guard.id
		caught = true
		if guard.kind!="bandit": ui.open_field(guard.id,0)

func recenter():
	if caught:
		center = g.march.pos
		_bound()
		return
	selected = -1
	ui.place = g.march.dest if g.march.moving else g.march.site
	destination = g.march.path[-1] if g.march.moving else g.march.pos
	follow = true
	center = g.march.pos
	_bound()

func _terrain(rect:Rect2, shape:Rect2):
	_land_art.paint(self, rect, shape)

func _terrain_crop(pos:Vector2, rect:Rect2):
	var size := rect.size*1.48
	var origin := (pos-size*0.5).clamp(Geo.ORIGIN,Geo.LIMIT-size)
	_terrain(rect,Rect2(origin,size))

func _bound():
	var extent := (MAP.size*0.5/zoom).min(Geo.SIZE*0.5)
	center = center.clamp(Geo.ORIGIN+extent,Geo.LIMIT-extent)

func _find_company():
	if zoom<0.30:
		zoom = 0.47
	recenter()

func screen(pos:Vector2)->Vector2:
	return MAP.get_center()+(pos-center)*zoom

func world(pos:Vector2)->Vector2:
	return center+(pos-MAP.get_center())/zoom

func magnify(at:Vector2, multiplier:float):
	var old := world(at)
	zoom = clampf(zoom*multiplier,MIN_ZOOM,MAX_ZOOM)
	center += old-world(at)
	follow = false
	_bound()

func pause():
	if running: ui._store()
	running = false
	fraction = 0
	last_pos.clear()

# Keep the live march intact so loading a roadblock cannot bypass it and
# an evading company can continue on the original paid route.
func _challenge(p:Dictionary):
	selected = p.id
	caught = true
	if running: pause()
	else: ui._store()
	ui.open_field(p.id,0)

func _resume():
	if g._blocked(): return
	var guard := Contact.interceptor(g)
	if guard and guard.kind!="bandit":
		_challenge(guard)
		return
	if caught:
		ui.say("Choose how to deal with the bandits first.")
		return
	running = true
	if g.march.moving:
		ui.place = g.march.dest
		destination = g.march.path[-1]
		selected = chasing

func _toggle():
	if running: pause()
	else: _resume()

func _walk(pos:Vector2, site:int, intercept := -1):
	if caught: return
	var reason := March.start(g,pos,pace if intercept<0 else 0,site)
	if reason:
		ui.say(reason)
		return
	destination = pos
	ui.place = site
	selected = intercept
	chasing = intercept
	g.march.chase = chasing
	follow = true
	ui.toast_left = 0
	ui.mixer.fx("travel")
	_resume()
	ui._store()

func _stop():
	if caught: return
	pause()
	March.stop(g)
	chasing = -1
	recenter()
	ui._store()

func _target()->Dictionary:
	var p := War.party(g.war,selected)
	return p if p and p.strength>0 else {}

func _select_site(i:int):
	if caught or i<0 or i>=Geo.PLACES.size(): return
	pause()
	selected = -1
	pace = 0
	ui.place = i
	destination = Geo.PLACES[i]
	var overview := zoom < 0.30
	if overview:
		zoom = 0.41
	if overview or not MAP.grow(-105).has_point(screen(destination)):
		center = destination
		follow = false
		_bound()

func _envoy_site() -> int:
	return g.envoy.active.get("site",-1)

func _envoy_left() -> int:
	return maxi(0,g.envoy.active.expires-g.war.hour)

func _envoy_tip() -> String:
	var job:Dictionary = g.envoy.active
	var mission:String = Campaign.Envoy.TITLES[job.state][job.pair]
	return "%s   ·   Stop %d of 2 at %s   ·   %d h left   ·   Before day %d, %02d:00   [N]"%[
		mission,job.step+1,War.NAMES[job.site],_envoy_left(),job.expires/24+1,job.expires%24]

# Look up the next stop without cancelling a paid march or responding
# on the captain’s behalf. Travel and the mission are separate orders.
func focus_envoy(site:int):
	if caught or site<0 or site>=Geo.PLACES.size(): return
	_select_site(site)
	follow = false
	zoom = clampf(zoom,0.48,0.85)
	center = destination
	_bound()


func focus_writ(row:Dictionary):
	pause()
	follow = false
	zoom = clampf(zoom,0.48,0.85)
	if row.kind=="hunt":
		selected = row.target
		center = War.party(g.war,row.target).pos
	else:
		_select_site(row.site)
		center = destination
	_bound()


func _plan()->Dictionary:
	if selected>=0 or g.march.site==ui.place and ui.place>=0: return {}
	if g.march.moving and ui.place==g.march.dest and g.march.path[-1]==destination: return {}
	if ui.place<0 and destination==g.march.pos: return {}
	var key := [g.war.hour, g.march.pos, destination, ui.place, pace, g.gold, g.food, g.roster.size(), g.wages(),hash(g.strategy.pacts)]
	if key != last_key:
		last_key = key
		view_plan = March.plan(g,destination,pace,ui.place)
	return view_plan

func _ground(at:Vector2):
	if caught: return
	var point := world(at)
	if Geo.speed(point)==0:
		ui.say("Choose a destination on land.")
		return
	for i in Geo.PLACES.size():
		if point.distance_to(Geo.PLACES[i])<26:
			_select_site(i)
			return
	_walk(point,-1)

# Interception is an order to catch up, never consent to start a fight.
# The target and intended side survive a pause, a roadblock and a reload.
func approach(op:Dictionary, side:int):
	if caught: return
	var point := Field.point(g.war,g.march.pos,op)
	var town:int = op.site if op.mode=="siege" else -1
	var reason := March.start(g,point,2,town)
	if reason:
		ui.say(reason)
		return
	chasing = maxi(-1,op.target)
	g.march.chase = chasing
	g.march.intent = {"target":op.target, "side":side, "mode":op.mode, "opponent":op.enemy}
	pace = 2
	follow = true
	ui.toast_left = 0
	ui.mixer.fx("travel")
	_resume()
	ui._store()


func _arrived_at_fight(intent:Dictionary) -> bool:
	var options := Field.choices(g.war,intent.target,g._seed)
	var changed:bool = not options or options[0].mode!=intent.mode
	if not changed and intent.mode in ["clash","siege"]:
		changed = options[0].enemy!=intent.opponent
	if not options or changed and intent.mode!="attack":
		_stop()
		ui.say("The siege is over." if intent.mode=="siege" else ("The battle ended before you arrived." if intent.mode=="clash" else "The party has scattered."))
		return true
	var op:Dictionary = options[0]
	if not Field.close(g.war,g.march.pos,op):
		if changed:
			_stop()
			ui.say("The target entered another battle. Choose a side before continuing.")
			ui.open_field(op.target)
			return true
		return false
	_stop()
	ui.open_field(op.target,-1 if changed else intent.side)
	return true


func _hour():
	last_pos.clear()
	last_player = g.march.pos
	for p in g.war.parties:
		if p.strength: last_pos[p.id] = p.pos
	var intent:Dictionary = g.march.get("intent",{})
	if intent and _arrived_at_fight(intent): return
	if intent and intent.mode=="attack":
		var next:Vector2 = War.party(g.war,intent.target).pos
		if next!=g.march.path[-1]:
			var reason := March.start(g,next,2)
			if reason:
				_stop()
				ui.say(reason)
				return
			g.march.chase = chasing
			g.march.intent = intent
			destination = next
	elif not intent and chasing>0:
		var mark := War.party(g.war,chasing)
		if not mark or not mark.strength:
			_stop()
			ui.say("The party has scattered.")
			return
		var err := March.redirect(g,mark.pos)
		if err:
			_stop()
			ui.say(err)
			return
		if g.march.moving: g.march.chase = chasing
	# Give a waiting captain time to react, without interrupting a march.
	var nearby := {}
	if not g.march.moving:
		for row in Field.active(g.war,g.march.pos): nearby[row.id] = true
	var was_waiting:bool = not g.march.moving
	var accepted:int = g.signed_writs.size()
	var patron:int = g.Service.employer(g)
	var council:int = g.war.diplomacy.changes
	var envoy := _envoy_site()
	var result := March.tick(g)
	var notice := ""
	if envoy>=0 and not g.envoy.active:
		notice = g.envoy.news[0] if g.envoy.news else "Diplomatic mission lapsed. Review the council record.  [N]"
	elif envoy>=0 and not was_waiting and g.march.site==envoy:
		notice = "Open your diplomatic mission to continue.  [N]"
	var change := ""
	if council!=g.war.diplomacy.changes:
		if intent and not g.march.moving:
			chasing = -1
			intent = {}
		if patron>=0 and g.service:
			for pair in g.Diplomacy.PAIRS:
				if patron not in pair: continue
				var other:int = pair[1] if pair[0]==patron else pair[0]
				var record:Dictionary = g.war.diplomacy.pairs[g.Diplomacy.index(patron,other)]
				if record.since==g.war.hour:
					if change: change += "   ·   "
					change += War.FACTIONS[other]+" — "+g.Service.status(g,other)
			if change: change = "New orders   ·   "+change+"   [P]"
		elif not g.service: ui.say(g.war.diplomacy.news[0]+"   [P]")
	if accepted>g.signed_writs.size() and g.writ_news:
		ui.say(g.writ_news[0])
	if g.status!="active":
		pause()
		ui._pending()
		return
	# A hostile patrol has the initiative even when we were tracking
	# another target. Normal bandits retain the ordinary roadblock panel.
	var guard := Contact.interceptor(g)
	if guard and guard.kind!="bandit":
		_challenge(guard)
		return
	if intent and _arrived_at_fight(intent): return
	if not intent and chasing>0:
		var mark := War.party(g.war,chasing)
		if mark.strength<=0:
			_stop()
			ui.say("The party has scattered.")
			return
		if g.march.pos.distance_to(mark.pos)<=Contact.RANGE:
			pause()
			March.stop(g)
			selected = chasing
			chasing = -1
			ui.say("Caught up to "+mark.name+".")
			ui._store()
			return
		if result=="Destination reached.": result = ""
	if guard:
		pause()
		selected = guard.id
		caught = true
		ui.say("Bandits block the road. Choose your response.")
		return
	if notice:
		pause()
		if result:
			recenter()
			pace = 0
		if change: notice += "   ·   "+change
		elif patron>=0 and not g.service: notice += "   ·   Service complete.  [R]"
		elif council!=g.war.diplomacy.changes: notice += "   ·   New treaty.  [P]"
		ui.say(result+"  "+notice if result else notice)
		return
	if change:
		pause()
		ui.say(change)
		return
	if patron>=0 and not g.service:
		pause()
		ui.say("Service to %s complete. Press R to review new offers."%War.FACTIONS[patron] + ("  "+result if result else ""))
		return
	if not result and was_waiting:
		for row in Field.active(g.war,g.march.pos):
			if row.id not in nearby and row.distance<=Field.BATTLE_REACH:
				pause()
				ui.say("%s and %s are fighting nearby. Open Battles to join."%[row.first,row.second])
				return
	if result:
		pause()
		recenter()
		pace = 0
		ui.say(result)
	elif selected>0 and not _target():
		selected = -1
		ui.place = g.march.site
	if g.war.hour%3==0 and running: ui._store()

func interpolated(p:Dictionary)->Vector2:
	if not running or not last_pos.has(p.id): return p.pos
	var start:Vector2 = last_pos[p.id]
	return start.lerp(p.pos,fraction) if start.distance_to(p.pos)<100 else p.pos

func player_pos()->Vector2:
	if not running or last_pos.is_empty(): return g.march.pos
	return last_player.lerp(g.march.pos,fraction)

func advance(delta:float):
	var move := Vector2(
		int(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))-int(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),
		int(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN))-int(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)))
	if move != Vector2.ZERO:
		follow = false
		center += move.normalized()*delta*680/zoom
	if running:
		fraction += minf(delta,0.25)*SPEEDS[rate]
		while fraction>=1 and running:
			fraction -= 1
			_hour()
	if follow:
		var aim := player_pos()
		center = center.lerp(aim,1.0-exp(-delta*9))
	_bound()

func handle(event)->bool:
	if event is InputEventMagnifyGesture and MAP.has_point(event.position):
		magnify(event.position,event.factor)
		return true
	if event is InputEventPanGesture and MAP.has_point(event.position):
		follow = false
		center += event.delta*25/zoom
		_bound()
		return true
	if event is InputEventMouseMotion and held:
		if (pointer-event.position).length()>4: dragging = true
		if dragging:
			follow = false
			center = grab+(pointer-event.position)/zoom
			_bound()
		return true
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE: _toggle()
			KEY_HOME,KEY_F: _find_company()
			KEY_MINUS,KEY_KP_SUBTRACT: magnify(MAP.get_center(),1/1.22)
			KEY_EQUAL,KEY_PLUS,KEY_KP_ADD: magnify(MAP.get_center(),1.22)
			KEY_G: command_map("war",0)
			KEY_ESCAPE:
				if caught: return true
				if selected>0: recenter()
				elif running: pause()
				else: return false
			_: return false
		return true
	if not event is InputEventMouseButton: return false
	var key:int = event.button_index
	if not event.pressed:
		if key==held:
			held = 0
			if not dragging and key==MOUSE_BUTTON_LEFT and MAP.has_point(event.position): _ground(event.position)
			return true
		return false
	if key==MOUSE_BUTTON_RIGHT:
		_stop()
		return true
	if not MAP.has_point(event.position): return false
	if key in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		magnify(event.position,pow(1.16,(1 if key==MOUSE_BUTTON_WHEEL_UP else -1)*clampf(event.factor,0.1,2.0)))
		return true
	if key==MOUSE_BUTTON_MIDDLE or key==MOUSE_BUTTON_LEFT and ui._area(event.position).is_empty():
		held = key
		dragging = false
		pointer = event.position
		grab = center
		return true
	return false

func command_map(action:String,choice:int)->bool:
	if caught and action not in ["engage","contact","zoom","audio","full","help","menu","save_game","load_game","quit","back","home_map"]:
		ui.say("Choose a response to the ambush.")
		return true
	match action:
		"site": _select_site(choice)
		"map_speed":
			rate = clampi(choice,0,2)
			_resume()
		"play": _toggle()
		"zoom":
			if choice==0:
				zoom = MIN_ZOOM
				follow = false
				_bound()
			else: magnify(MAP.get_center(),1.25 if choice>0 else 0.8)
		"home_map":
			_find_company()
		"halt": _stop()
		"pace":
			if choice in [0,1,2]: pace = choice
		"travel": _walk(destination,ui.place)
		"war","fronts":
			pause()
			active_fronts = action=="fronts"
			news_page = 0
			ui.open("war")
		"ledger": ledger = not ledger
		"party":
			pause()
			selected = choice
			ui.toast_left = 0
		"pursue":
			var p := _target()
			if p: _walk(p.pos,-1,p.id)
		"contact":
			var target := _target() if selected>0 else {"kind":"town","target":ui.place}
			var choices := Contact.actions(g,target)
			if choice<0 or choice>=choices.size() or not choices[choice].enabled: return true
			pause()
			var message := Contact.act(g,target,choice)
			if caught or not _target() and selected>0:
				caught = false
				recenter()
			ui.say(message)
			ui._store()
			ui._pending()
		_: return false
	return true
