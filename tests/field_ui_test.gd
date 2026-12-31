extends SceneTree
## Drive actual map and dialog hit regions, including restoring a side chosen
## on the march. Use a temporary save so this test never plays a user's run.
const War = preload("res://war.gd")
const Geo = preload("res://geography.gd")
var m
var path := "user://sortie-%d-%d.sav"%[OS.get_process_id(),Time.get_ticks_usec()]
var clicks := 0

func _initialize():
	if not OS.is_debug_build() or DisplayServer.get_name()!="headless":
		quit(1)
		return
	_run.call_deferred()

func _attach(resume:=false):
	if is_instance_valid(m):
		m.queue_free()
		await process_frame
	if not resume and FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	m = load("res://main.tscn").instantiate()
	m.save_path = path
	m.muted = true
	m.mixer.mute(true)
	m.game._seed = 441
	m.game.war = War.fresh(441)
	root.add_child(m)
	m.set_process(false)
	await process_frame
	return not m.modal and not m.save_failed

func _click(key:String):
	m._process(0.0)
	await process_frame
	await process_frame
	for layer in ([m.panel] if m.modal else [m.hud,m.board,m.atlas]):
		if not layer.visible: continue
		for area in layer.regions:
			if area.key!=key or not area.enabled: continue
			for fraction in [Vector2(.5,.5),Vector2(.25,.5),Vector2(.75,.5),Vector2(.5,.2)]:
				var p:Vector2 = area.rect.position + area.rect.size*fraction
				var hit:Dictionary = m._area(p)
				if hit.get("key")!=key or not hit.enabled: continue
				var ev := InputEventMouseButton.new()
				ev.button_index = MOUSE_BUTTON_LEFT
				ev.position = p
				ev.pressed = true
				m._input(ev)
				ev.pressed = false
				m._input(ev)
				clicks += 1
				return true
	push_error("Unreachable "+key+" on "+m.modal)
	return false

func _run():
	var ok = await _attacks() and await _clash() and await _siege() and await _expired()
	m.mixer.stop()
	await create_timer(.2).timeout
	if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	if ok: print("PASS  Field UI · %d clicks, direct attacks, ambush, pursuit, side choice, ally turn restore, retreat, siege, expiry"%clicks)
	quit(0 if ok else 1)

func _attacks():
	for id in [14,7,11,2]:
		assert(await _attach())
		var g = m.game
		var p := War.party(g.war,id)
		if id!=14: p.pos=g.march.pos+Vector2(90,0)
		assert(await _click("party/%d"%id))
		assert(await _click("engage/%d"%id))
		assert(m.modal=="engage" and m.field_time==0 and m.field_side==0)
		assert(await _click("back"))
		assert(not g.battle and not m.modal and not g.war.hour)
		assert(await _click("engage/%d"%id))
		assert(await _click("deploy"))
		assert(m.in_battle and m.fight.operation.enemy==id and not m.save_failed)
		var copy:Dictionary = m.fight.dump()
		assert(await _attach(true))
		assert(m.in_battle and m.fight.dump()==copy)
		assert(await _click("retreat") and await _click("flee"))
		m.busy = 0
		m._process(0)
		assert(m.modal=="report" and m.game.war.hour==3 and m.game.battle.is_empty())
		assert(m.game.morale==(60 if id==11 else 65))
		assert(await _click("accept"))
		assert(not m.modal and not m.atlas.running and m.place==0)
	# A bandit roadblock still lets the player choose a full tactical fight.
	assert(await _attach())
	var b := War.party(m.game.war,15)
	b.pos = m.game.march.pos+Vector2(38,0)
	b.wait = 4
	m.atlas._walk(m.game.march.pos+Vector2(250,0),-1)
	m.atlas._hour()
	assert(m.atlas.caught)
	assert(await _click("engage/15") and await _click("back") and m.atlas.caught)
	assert(await _click("engage/15") and await _click("deploy"))
	assert(m.in_battle and not m.atlas.caught and not m.game.march.moving)
	return true

func _clash():
	assert(await _attach())
	assert(await _click("play"))
	m.atlas._hour()
	assert(not m.atlas.running and m.game.war.hour==1)
	assert(await _click("fronts") and await _click("engage/11"))
	assert(m.modal=="engage" and m.field_side==-1)
	m.command("deploy")
	assert(not m.in_battle)
	assert(await _click("side/1") and await _click("side/0"))
	assert(await _click("deploy"))
	assert(m.fight.operation.ally==11 and m.fight.operation.enemy==14)
	m.busy = 0
	var guest = m.fight.units[m.game.roster.size()]
	assert(guest.team==0 and guest.party_id==-1)
	m._battle_action(guest.pos)
	assert(m.actor==0)
	assert(await _click("end"))
	assert(m.fight.turn==1 and m.fight.allies_acting)
	var state:Dictionary = m.fight.dump()
	assert(await _attach(true))
	assert(m.fight.dump()==state and m.in_battle)
	for n in 100:
		m.busy = 0
		m._process(0)
		if m.fight.turn==0: break
	assert(not m.save_failed and m.fight.round_no==2 and m.fight.turn==0)
	return true

func _siege():
	assert(await _attach())
	var g = m.game
	for i in 9: g.March.tick(g)
	assert(g.war.sieges[2])
	g.march.pos = Geo.PLACES[2]+Vector2(237,0)
	g.march.site = -1
	m.atlas.recenter()
	assert(await _click("site/2") and await _click("engage/-3"))
	assert(m.field_time>0 and m.field_time<6)
	assert(await _click("side/1") and await _click("approach"))
	assert(g.march.moving and m.atlas.running)
	m.atlas._hour()
	m.atlas.pause()
	assert(await _attach(true))
	assert(m.game.march.has("intent") and m.game.march.intent.side==1)
	m.command("play")
	for n in 12:
		if not m.atlas.running: break
		m.atlas._hour()
	assert(m.modal=="engage" and m.field_time==0 and m.field_side==1)
	assert(not m.in_battle and not m.game.march.moving)
	assert(await _click("side/0") and await _click("deploy"))
	assert(m.fight.operation.mode=="siege" and not m.fight.operation.assault)
	assert(m.fight.gate==Vector2i(3,3) and not m.save_failed)
	return true

func _expired():
	assert(await _attach())
	for i in 9: m.game.March.tick(m.game)
	assert(await _click("fronts") and await _click("engage/-3") and await _click("approach"))
	for step in 50:
		if not m.atlas.running: break
		m.atlas._hour()
	assert(not m.in_battle and not m.game.march.moving and not m.game.war.sieges[2])
	return true
