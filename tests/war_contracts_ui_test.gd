extends "res://tests/field_ui_test.gd"
## Drive real hit regions. Seed 441 starts with an empty notice board, then
## a merchant clash, the siege of Brookstead and a request for provisions.
const ContractsPanel = preload("res://war_contracts_panel.gd")


func _run():
	path = "user://war-orders-%d-%d.sav" % [OS.get_process_id(), Time.get_ticks_usec()]
	var files := [path, path + ".tmp", path + ".battle", path + ".battle.tmp"]
	for file in files:
		if FileAccess.file_exists(file):
			quit(1)
			return
	var ok = await _board() and await _relief() and await _delivery() and await _briefing()
	if is_instance_valid(m): m.mixer.stop()
	await create_timer(0.2).timeout
	for file in files:
		if FileAccess.file_exists(file): DirAccess.remove_absolute(file)
	if ok:
		print("PASS  War contracts UI · %d clicks, quests, sorting, signed orders, map focus, sides, delivery, briefing, battle restore" % clicks)
	quit(0 if ok else 1)


func _key(code: Key):
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.pressed = down
		m._input(ev)


func _region(key: String):
	m._process(0.0)
	await process_frame
	await process_frame
	for area in m.panel.regions:
		if area.key == key: return area
	return {}


func _find(kind: String, site := -1) -> Dictionary:
	for hour in 120:
		for row in m.game.open_writs():
			if row.kind == kind and (site == -1 or site == row.site): return row
		m.game.March.tick(m.game)
	return {}


func _select(id: int):
	var rows: Array = m.game.open_writs()
	for index in rows.size():
		if rows[index].id != id: continue
		var page := index / ContractsPanel.PAGE_SIZE
		while m.writ_page != page:
			var next: int = m.writ_page + (1 if m.writ_page < page else -1)
			assert(await _click("writ_page/%d" % next) and m.writ_page == next)
		assert(await _click("writ_select/%d" % id))
		return m.writ_id == id
	return false


func _board():
	assert(await _attach())
	assert(not m.game.open_writs())
	_key(KEY_K)
	assert(m.modal == "writs" and not m.writ_id and not m.writ_page)
	assert(await _click("quests") and m.modal == "quests")
	assert(await _click("writs") and m.modal == "writs")
	assert(await _click("back") and not m.modal)
	assert(await _click("play"))
	m.atlas._hour()
	var hunt := _find("hunt")
	assert(m.game.war.hour == 1 and hunt.target == 14 and hunt.near)
	_key(KEY_K)
	assert(m.modal == "writs" and not m.atlas.running and m.writ_id == hunt.id and m.writ_eta == 0)
	var button = await _region("writ_act/%d" % hunt.id)
	assert(button and not button.enabled and not m.game.signed_writs)
	m.command("writ_act/%d" % hunt.id)
	assert(m.modal == "writs" and not m.game.signed_writs)
	assert(await _click("writ_focus/%d" % hunt.id))
	assert(not m.modal and m.atlas.selected == hunt.target and not m.atlas.follow)
	assert(m.atlas.MAP.has_point(m.atlas.screen(hunt.position)))
	assert(await _click("writ_at/%d" % hunt.id))
	assert(m.modal == "writs" and m.writ_id == hunt.id)
	assert(await _click("writ_sign/%d" % hunt.id) and m.game.signed_writs == [hunt.id])
	assert(m.modal == "writs" and m.game.war.hour == 1 and not m.save_failed)
	assert(await _click("writ_act/%d" % hunt.id))
	assert(m.modal == "engage" and m.field_side >= 0 and m.field_time == 0)
	var op: Dictionary = m.field_options[m.field_side]
	assert(op.mode == "clash" and op.enemy == hunt.target and op.ally == hunt.source)
	assert(await _click("deploy"))
	assert(m.in_battle and m.fight.operation == op)
	m.busy = 0
	assert(await _click("end"))
	assert(m.fight.turn == 1 and m.fight.allies_acting)
	var state: Dictionary = m.fight.dump()
	assert(await _attach(true))
	assert(m.in_battle and m.fight.dump() == state and m.game.signed_writs == [hunt.id])
	assert(m.game.writ_order(hunt.id) == m.fight.operation)
	_key(KEY_K)
	assert(not m.modal and m.in_battle)
	return true


func _relief():
	assert(await _attach())
	var siege := _find("siege", 2)
	assert(siege and not siege.near)
	var rows: Array = m.game.open_writs()
	assert(rows.size() > ContractsPanel.PAGE_SIZE)
	for i in range(1, rows.size()): assert(rows[i - 1].distance <= rows[i].distance)
	var last: int = rows.back().id
	assert(await _click("writs") and m.modal == "writs")
	assert(m.writ_id == rows.front().id and await _select(last))
	assert(await _click("writ_sign/%d" % last))
	assert(m.game.open_writs()[0].id == last and m.writ_id == last and m.writ_page == 0)
	assert(await _click("writ_drop/%d" % last))
	assert(m.writ_id == last and m.writ_page > 0 and m.game.open_writs() == rows and not m.game.signed_writs)
	assert(await _select(siege.id))
	assert(await _click("writ_focus/%d" % siege.id))
	assert(not m.modal and not m.atlas.running and m.place == 2 and m.atlas.destination == Geo.PLACES[2])
	assert(await _click("writ_at/%d" % siege.id) and m.writ_id == siege.id)
	assert(await _click("writ_sign/%d" % siege.id))
	assert(await _click("writ_act/%d" % siege.id))
	assert(m.modal == "engage" and m.field_time > 0 and m.field_time == m.writ_eta and m.field_side >= 0)
	var op: Dictionary = m.field_options[m.field_side]
	assert(not op.assault and op.mode == "siege" and op.enemy == siege.target and op.ally_faction == siege.faction)
	assert(await _click("back") and not m.modal)
	_key(KEY_K)
	assert(m.writ_id == siege.id and m.game.signed_writs == [siege.id])
	_key(KEY_K)
	assert(not m.modal)
	return true


func _delivery():
	assert(await _attach())
	var job := _find("supply")
	assert(job and not job.near and m.game.food >= job.food)
	_key(KEY_K)
	assert(await _select(job.id) and await _click("writ_sign/%d" % job.id))
	var button = await _region("writ_act/%d" % job.id)
	assert(button and not button.enabled and m.writ_eta > 0)
	assert(await _click("writ_focus/%d" % job.id) and m.place == job.site)
	# Shorten the march only. Keep the same world, stock and offer.
	m.game.march = m.game.March.fresh(job.site)
	m.game.Strategy.arrive(m.game, job.site)
	m.atlas.recenter()
	_key(KEY_K)
	assert(m.writ_id == job.id and m.game.open_writs()[0].ready and m.writ_eta == 0)
	var food: int = m.game.food
	var gold: int = m.game.gold
	var fame: int = m.game.fame
	assert(await _click("writ_act/%d" % job.id))
	assert(not m.modal and not m.game.signed_writs and m.game.food == food - job.food)
	assert(m.game.gold == gold + job.gold and m.game.fame == fame + job.fame)
	assert(await _attach(true))
	assert(m.game.gold == gold + job.gold and not War.Writs.find(m.game.war, job.id))
	return true


func _briefing():
	assert(await _attach())
	assert(await _click("play"))
	m.atlas._hour()
	var hunt := _find("hunt")
	assert(await _click("fronts") and await _click("engage/11"))
	assert(m.modal == "engage" and m.field_side == -1 and not m.game.signed_writs)
	var sign := "writ_brief/%d" % hunt.id
	assert(not await _region(sign))
	assert(await _click("side/1") and not await _region(sign))
	m.command(sign)
	assert(not m.game.signed_writs)
	assert(await _click("side/0") and await _click(sign))
	assert(m.game.signed_writs == [hunt.id] and m.modal == "engage" and m.field_side == 0)
	assert(not await _region(sign))
	assert(await _click("back") and not m.modal and not m.in_battle)
	assert(await _attach(true) and m.game.signed_writs == [hunt.id])
	return true
