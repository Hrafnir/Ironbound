extends SceneTree
## Military interception is an order on the real hour clock. It must neither
## reroll the campaign nor change the terms of the existing bandit roadblock.
const War = preload("res://war.gd")
const Contact = preload("res://encounters.gd")
const Game = preload("res://campaign.gd")
const March = preload("res://march.gd")
const Geo = preload("res://geography.gd")
const START := Vector2(1160,1060)
var path := "user://patrol-%d-%d.sav" % [OS.get_process_id(),Time.get_ticks_usec()]
var m

func _initialize():
	if not OS.is_debug_build() or DisplayServer.get_name()!="headless":
		quit(1)
		return
	_run.call_deferred()

func _run():
	var ok = _movement() and _commitment() and _road() and _allegiance() and _expiry() and await _ambush()
	if is_instance_valid(m):
		m.mixer.stop()
		m.queue_free()
		await process_frame
	for file in [path,path+".battle"]:
		if FileAccess.file_exists(file): DirAccess.remove_absolute(file)
	if ok: print("PASS  Enemy patrols · diversions, cooldowns, diplomacy, pacts, safe towns, sieges, expiration, battle and reload")
	quit(0 if ok else 1)

func _solo(id:int) -> Dictionary:
	var w := War.fresh(441)
	for q in w.parties:
		if q.id!=id: War.scatter(w,q.id,160)
	var p := War.party(w,id)
	p.pos=START
	War._order(p,4,"patrol")
	assert(War.valid(w))
	return w

func _movement():
	for id in [3,8]:
		var w := _solo(id)
		var company := START-Vector2(175,0)
		var plain := w.duplicate(true)
		War.tick(plain)
		for mode in ["neutral","allied","protected","town","distant"]:
			var safe := w.duplicate(true)
			match mode:
				"neutral": War.tick(safe,company,[])
				"allied": War.tick(safe,company,[0,2])
				"protected": War.tick(safe,company,[1],{id:5})
				"town": War.tick(safe,Vector2.INF,[1])
				"distant": War.tick(safe,Vector2(-1100,-1300),[1])
			assert(safe==plain,mode)
		War.tick(w,company,[1])
		var p := War.party(w,id)
		assert(p.pos.distance_to(company)<START.distance_to(company))
		assert(p.pos.distance_to(START)<=War.SPEED[p.kind]*Geo.speed(START)+0.01)
		assert(p.action=="patrol" and p.target==4 and p.route[-1]==Geo.PLACES[4])
		assert(War.valid(w) and w.rng==plain.rng and w.frontier_rng==plain.frontier_rng)
		var restored:Dictionary=bytes_to_var(var_to_bytes(w))
		var diverted:Vector2=p.pos
		War.tick(w,company,[])
		War.tick(restored)
		assert(w==restored and p.pos.distance_to(company)>diverted.distance_to(company))
	return true

func _commitment():
	var w := War.fresh(441)
	for i in 7: War.tick(w)
	var leader := War.party(w,w.sieges[2].leader)
	var pos:Vector2=leader.pos
	assert(not War.free_patrol(w,leader))
	War.tick(w,pos+Vector2(60,0),[leader.faction])
	assert(leader.pos==pos and w.sieges[2].leader==leader.id and War.valid(w))
	var other := _solo(3)
	var foe := War.party(other,1)
	foe.strength=50
	foe.pos=START+Vector2(30,0)
	War._order(foe,4,"patrol")
	War._contacts(other)
	assert(foe.fight and not War.free_patrol(other,foe))
	var old:Vector2=foe.pos
	War.tick(other,START+Vector2(110,0),[0,1])
	assert(foe.pos==old and foe.fight and War.valid(other))
	return true

func _road():
	var g := Game.new()
	g.war=_solo(3)
	var p := War.party(g.war,3)
	p.pos=g.march.pos+Vector2(35,0)
	g.Service.sign(g,0,0)
	assert(g.Service.employer(g)==0 and not Contact.interceptor(g))
	g.march.site=-1
	assert(Contact.interceptor(g)==p)
	g.strategy.pacts.append(6)
	assert(not Contact.interceptor(g))
	p.pos.x-=15
	assert(Contact.interceptor(g)==p)
	var funds := g.gold
	var spirit := g.morale
	assert("No enemy" in Contact.evade(g,War.party(g.war,1)) and g.morale==spirit)
	g._spirits(4-spirit)
	assert("5 morale" in Contact.evade(g,p) and g.morale==4 and not g.contacts.parties)
	g._spirits(spirit-4)
	g.contacts.parties[8]=24
	assert("Slipped past" in Contact.evade(g,p))
	assert(g.morale==spirit-4 and g.gold==funds and g.contacts.parties[8]==24)
	assert(g.contacts.parties[p.id]==12 and not Contact.interceptor(g))
	assert(not g.contacts.parties.has(1) and not g.contacts.parties.has(14))
	assert("No enemy" in Contact.evade(g,p) and g.morale==spirit-4)
	g.war.hour=11
	assert(not Contact.interceptor(g))
	g.war.hour=12
	assert(Contact.interceptor(g)==p)
	g.war.hour=0
	g.contacts.parties.clear()
	p.faction=0
	assert(not Contact.interceptor(g))
	p.faction=1
	p.strength=0
	assert(not Contact.interceptor(g))
	return true

func _allegiance():
	var g := Game.new()
	g.Service.sign(g,0,0)
	for id in [3,8,12]:
		var p := War.party(g.war,id)
		p.pos=g.march.pos
		var before:=g._save_data().duplicate(true)
		var actions := Contact.actions(g,p)
		assert(not actions.is_empty())
		for i in actions.size():
			assert(not actions[i].enabled and "enemy" in Contact.act(g,p,i))
		assert(g._save_data()==before)
	var own := War.party(g.war,7)
	own.pos=g.march.pos
	assert(Contact.actions(g,own)[0].enabled)
	Contact.act(g,own,0)
	var buff:int=g.party()[0].skill
	own.faction=2
	assert(g.party()[0].skill==buff-5)
	assert("withdrew" in Contact.settle(g) and not g.contacts.support)
	# Two patrons at the same walls. Only the employer can receive aid.
	var town:={"kind":"town","target":0}
	g.war.sieges[0]={"faction":1,"progress":25,"strength":60,"leader":3}
	var offers := Contact.actions(g,town)
	assert(offers[0].enabled and not offers[1].enabled and "Commons −1" in offers[0].desc)
	assert("enemy" in Contact.act(g,town,1) and g.contacts.towns[0]==0)
	Contact.act(g,town,0)
	assert(g.reputation["The Commons"]==-1)
	g.location=2
	g.war.sieges[2]={"faction":0,"progress":15,"strength":60,"leader":1}
	offers=Contact.actions(g,{"kind":"town","target":2})
	assert(not offers[0].enabled and offers[1].enabled)
	return true

func _expiry():
	var g := Game.new()
	g.war=_solo(3)
	g.food=200
	g.gold=1200
	g.Service.sign(g,0,0)
	for h in 7*24: March.tick(g)
	assert(g.status=="active" and g.service.is_empty())
	var p := War.party(g.war,3)
	p.strength=48
	p.fight=0
	p.pos=g.march.pos
	War._order(p,4,"patrol")
	g.march.site=-1
	assert(not Contact.interceptor(g) and Contact.actions(g,p)[0].enabled)
	g._repute("The Commons",-1)
	assert(not Contact.interceptor(g))
	g._repute("The Commons",-1)
	assert(Contact.interceptor(g)==p and not Contact.actions(g,p)[0].enabled)
	g.Service.amends(g,1)
	assert(not Contact.interceptor(g) and Contact.actions(g,p)[0].enabled)
	return true

func _ambush():
	m=load("res://main.tscn").instantiate()
	m.save_path=path
	m.muted=true
	m.mixer.mute(true)
	root.add_child(m)
	m.set_process(false)
	await process_frame
	var g:Game=m.game
	g.war=_solo(3)
	g.Service.sign(g,0,0)
	var p := War.party(g.war,3)
	assert(not March.start(g,Geo.PLACES[1],0,1))
	p.pos=March.next_pos(g)-Vector2(50,0)
	p.route=Geo.path(p.pos,Geo.PLACES[4])
	assert(not Contact.interceptor(g))
	m.atlas._resume()
	m.atlas._hour()
	assert(m.atlas.caught and not m.atlas.running and m.atlas.selected==3)
	assert(m.modal=="engage" and m.field_side==0 and m.field_time==0)
	assert(m.field_options[0].enemy==3 and g.march.moving and not m.save_failed)
	var save:=Game.new()
	assert(save.load_game(path) and save._save_data()==g._save_data())
	m._resume_game(save,Game.Combat.new())
	assert(m.atlas.caught and not m.atlas.running and m.modal=="engage" and m.field_options[0].enemy==3)
	# Escaping the dialog cannot advance the clock or bypass the patrol.
	m.command("back")
	assert(m.atlas.caught)
	m.atlas._resume()
	assert(m.modal=="engage" and not m.atlas.running)
	var morale:=save.morale
	var route:=save.march.duplicate(true)
	m.command("withdraw")
	assert(not m.modal and not m.atlas.caught and not m.atlas.running)
	assert(save.morale==morale-4 and save.march==route and save.contacts.parties[3]==save.war.hour+12)
	var resumed:=Game.new()
	assert(resumed.load_game(path) and resumed._save_data()==save._save_data())
	m._resume_game(resumed,Game.Combat.new())
	assert(not m.modal and not m.atlas.caught)
	m.atlas._resume()
	m.atlas._hour()
	assert(m.atlas.running and resumed.march.pos!=route.pos and not m.modal)
	m.atlas.pause()
	# Return to the pre-escape snapshot and choose the other branch.
	m._resume_game(g,Game.Combat.new())
	assert(m.atlas.caught and m.modal=="engage")
	m.command("deploy")
	assert(m.in_battle and not m.atlas.caught and m.fight.operation.enemy==3)
	m.busy=0
	m.command("retreat")
	m.command("flee")
	m.busy=0
	m._process(0)
	assert(m.modal=="report" and not m.in_battle and not Contact.interceptor(m.game))
	assert(m.game.contacts.parties[3]>m.game.war.hour)
	return true
