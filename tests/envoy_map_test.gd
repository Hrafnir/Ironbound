extends "res://tests/field_ui_test.gd"
## Exercise real map hit regions at each scale. The campaign remains in a
## private save throughout, including the autosaves at departure and arrival.

func _run():
	path = "user://envoy-map-%d-%d.sav"%[OS.get_process_id(),Time.get_ticks_usec()]
	var files := [path,path+".tmp"]
	for file in files:
		if FileAccess.file_exists(file):
			quit(1)
			return
	var ok = await _mission()
	for pair in 3:
		if ok: ok = await _expiry(pair)
	if is_instance_valid(m): m.mixer.stop()
	await create_timer(0.2).timeout
	for file in files:
		if FileAccess.file_exists(file): DirAccess.remove_absolute(file)
	if ok: print("PASS  Envoy map · %d clicks, tracker, marked stops at every scale, march, reload, arrival and lapse"%clicks)
	quit(0 if ok else 1)


func _redraw():
	m._process(0.0)
	await process_frame
	await process_frame


func _map_button(sidebar:bool) -> Dictionary:
	for area in m.atlas.regions:
		if area.key!="envoy" or not area.enabled: continue
		if (area.rect.position.x>m.atlas.MAP.end.x)!=sidebar: continue
		if m._area(area.rect.get_center())==area: return area
	return {}


func _tap(area:Dictionary):
	var ev:=InputEventMouseButton.new()
	ev.button_index=MOUSE_BUTTON_LEFT
	ev.position=area.rect.get_center()
	for down in [true,false]:
		ev.pressed=down
		m._input(ev)
	clicks+=1


func _marked(site:int):
	var a=m.atlas
	for scale in [a.MIN_ZOOM,0.31,0.42,0.6,a.MAX_ZOOM]:
		a.zoom=scale
		a.center=Geo.PLACES[site]
		a.follow=false
		a._bound()
		await _redraw()
		var button:=_map_button(false)
		assert(button and War.NAMES[site] in button.tip and " h left" in button.tip)
		var marker:Dictionary=m._area(a.screen(Geo.PLACES[site]))
		assert(marker.get("key")=="site/%d"%site and " h left" in marker.tip)
		var found:=false
		for label in a.names:
			if label[3]!=site: continue
			var r:Rect2=label[0]
			assert(a.MAP.encloses(r) and r.position.y>140 and r.end.y<677)
			# The letter and the name select the same town. Neither the
			# player counter nor a local writ may cover the hit area.
			for x in [r.position.x+15,r.get_center().x,r.end.x-20]:
				var hit:Dictionary=m._area(Vector2(x,r.get_center().y))
				assert(hit.get("key")=="site/%d"%site and " h left" in hit.tip)
			found=true
		assert(found)
	return true


func _mission():
	assert(await _attach())
	await _redraw()
	var bounds:=Rect2(0,747,1190,44)
	var seen:=[]
	for button in m.atlas.regions:
		if not bounds.encloses(button.rect): continue
		for prior in seen: assert(not button.rect.intersects(prior))
		seen.append(button.rect)
	assert(seen.size()>=4)
	assert(await _click("envoy") and m.modal=="envoy")
	assert(await _click("envoy_select/0") and await _click("envoy_accept/0"))
	assert(m.game.envoy.active and m.game.envoy.active.site==0)
	assert(await _click("back") and await _marked(0))
	_tap(_map_button(true))
	assert(m.modal=="envoy" and await _click("envoy_choice/0"))
	var job:Dictionary=m.game.envoy.active.duplicate(true)
	assert(job.step==1 and job.site!=0 and await _click("envoy_focus/0"))
	var a=m.atlas
	assert(not m.modal and not a.running and not a.follow and m.place==job.site)
	assert(a.selected==-1 and a.destination==Geo.PLACES[job.site] and a.MAP.has_point(a.screen(a.destination)))
	assert(not m.game.march.moving and await _marked(job.site))
	assert(await _click("home_map") and await _click("zoom/0"))
	await _redraw()
	var tag:Rect2=a.names.back()[0]
	_tap({"rect":tag})
	assert(m.place==job.site and a.zoom>a.MIN_ZOOM and not m.game.march.moving)
	# Isolate travel from bandit interceptions without altering the war.
	for p in m.game.war.parties: m.game.contacts.parties[p.id]=job.expires
	assert(await _click("travel") and a.running and m.game.march.dest==job.site)
	var journey:Dictionary=m.game.march.duplicate(true)
	assert(await _click("envoy") and not a.running and await _click("envoy_focus/0"))
	assert(m.game.march==journey and m.game.envoy.active==job)
	assert(await _click("play"))
	for hour in journey.hours:
		if not a.running: break
		a._hour()
	assert(not a.running and m.game.march.site==job.site and not m.modal)
	assert("mission" in m.toast and m.game.envoy.active==job and not m.save_failed)
	assert(await _attach(true) and m.game.envoy.active==job and not m.modal)
	await _redraw()
	assert(_map_button(true))
	_tap(_map_button(true))
	assert(m.modal=="envoy" and m.game.envoy.active==job)
	return true


func _expiry(pair:int):
	assert(await _attach())
	var g=m.game
	g.gold=1800
	g.food=300
	g.Envoy.accept(g,pair)
	assert(g.envoy.active)
	var until:int=g.envoy.active.expires
	for h in until:
		m.atlas.running=true
		m.atlas._hour()
		if not g.envoy.active: break
		if g.war.hour==until-1:
			assert(m.atlas._envoy_tint()==m.atlas.CORAL)
			assert("1 h left" in m.atlas._envoy_tip())
	assert(not g.envoy.active and not m.atlas.running and not m.modal and g.envoy.news)
	assert(g.envoy.news[0] in m.toast)
	if g.war.hour<until:
		assert(g.war.diplomacy.changes and "[P]" in m.toast)
	await _redraw()
	assert(_map_button(false) and not _map_button(true))
	return true
