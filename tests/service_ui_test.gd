extends "res://tests/war_contracts_ui_test.gd"
## The real campaign, modal hit regions and saved retainer share the same
## clock. Signing partway through a day separates payroll from retainer pay.
const Service = preload("res://service.gd")


func _run():
	path = "user://relations-%d-%d.sav" % [OS.get_process_id(), Time.get_ticks_usec()]
	var files := [path, path + ".tmp"]
	for file in files:
		if FileAccess.file_exists(file):
			quit(1)
			return
	var ok = await _relations() and await _retainer() and await _longer_terms() and await _expiry_notice()
	if is_instance_valid(m): m.mixer.stop()
	await create_timer(0.2).timeout
	for file in files:
		if FileAccess.file_exists(file): DirAccess.remove_absolute(file)
	if ok:
		print("PASS  Relations UI · %d clicks, banners, terms, signing, pay, reload, departure, cooldown and amends" % clicks)
	quit(0 if ok else 1)


func _relations():
	assert(await _attach())
	assert(await _click("service") and m.modal == "service")
	for i in 3:
		assert(await _click("war") and m.modal == "war")
		assert(await _click("service_at/%d" % i))
		assert(m.modal == "service" and m.service_faction == i)
		assert(Service.status(m.game, i) == "Neutral")
	assert(await _click("war") and await _click("service"))
	assert(m.modal == "service" and await _click("back"))
	_key(KEY_R)
	assert(m.modal == "service" and not m.atlas.running)
	assert(await _click("service_select/0"))
	for term in [1, 2]:
		assert(await _click("term/%d" % term) and m.service_term == term)
		var sign = await _region("sign_service")
		assert(sign and not sign.enabled and not m.game.service)
	assert(await _click("term/0") and await _click("sign_service"))
	assert(m.service_confirm == "sign" and not m.game.service)
	assert(await _click("cancel_service") and not m.service_confirm and not m.game.service)
	assert(await _click("back") and not m.modal)
	return true


func _retainer():
	assert(await _attach())
	var g = m.game
	g.March.tick(g)
	var hunt := _find("hunt")
	assert(hunt and hunt.faction == 0)
	# The Crown's bounty conflicts with an oath to the Commons. It survives
	# the preview, but signing releases it before the first hour of service.
	assert(await _click("writs") and await _select(hunt.id))
	assert(await _click("writ_sign/%d" % hunt.id) and await _click("back"))
	assert(g.signed_writs == [hunt.id])
	_key(KEY_R)
	var before: int = g.gold
	var wages: int = g.wages()
	assert(await _click("service_select/1") and await _click("term/0"))
	assert(await _click("sign_service") and g.signed_writs == [hunt.id])
	assert(await _click("sign_service"))
	assert(not g.signed_writs and Service.employer(g) == 1)
	assert(Service.enemies(g) == [0, 2] and Service.status(g, 0) == "Enemy")
	assert(g.service.start == 1 and g.service.end == 169 and g.service.rate == 10)
	assert(g.gold == before and g.service.paid == 0 and not m.save_failed)
	var contract: Dictionary = g.service.duplicate(true)
	assert(await _attach(true))
	g = m.game
	assert(g.service == contract and not g.signed_writs)
	for hour in 23: g.March.tick(g)
	assert(g.war.hour == 24 and g.gold == before - wages and not g.service.paid)
	g.March.tick(g)
	assert(g.service.paid == 10 and g.gold == before - wages + 10)
	m._store()
	assert(await _attach(true))
	g = m.game
	assert(g.service.paid == 10 and g.war.hour == 25 and g.gold == before - wages + 10)
	_key(KEY_R)
	assert(m.service_faction == 1 and await _click("service_select/0"))
	assert(not await _region("break_service"))
	assert(not await _region("amends"))
	assert(await _click("service_select/1"))
	assert(not await _region("sign_service"))
	assert(await _click("break_service") and m.service_confirm == "break")
	assert(await _click("cancel_service") and not m.service_confirm and g.service)
	var morale: int = g.morale
	assert(await _click("break_service") and await _click("break_service"))
	assert(not g.service and g.service_until == 97 and g.morale == morale - 8)
	assert(Service.status(g, 1) == "Hostile" and Service.amends_cost(g, 1) == 90)
	assert(await _attach(true))
	g = m.game
	assert(g.service_until == 97 and Service.hostile(g, 1))
	_key(KEY_R)
	assert(await _click("service_select/1") and await _click("amends"))
	assert(m.service_confirm == "amends")
	var purse: int = g.gold
	assert(await _click("cancel_service") and g.gold == purse and Service.hostile(g, 1))
	assert(await _click("amends") and await _click("amends"))
	assert(g.gold == purse - 90 and Service.status(g, 1) == "Neutral")
	assert(await _attach(true))
	g = m.game
	assert(g.gold == purse - 90 and not Service.enemies(g))
	for hour in 71: g.March.tick(g)
	_key(KEY_R)
	assert(await _click("term/0"))
	var sign = await _region("sign_service")
	assert(sign and not sign.enabled and g.service_until == g.war.hour + 1)
	assert(await _click("back"))
	g.March.tick(g)
	_key(KEY_R)
	assert(await _click("term/0"))
	sign = await _region("sign_service")
	assert(sign and sign.enabled and g.war.hour == 97)
	return true


func _longer_terms():
	for i in [1, 2]:
		assert(await _attach())
		var g = m.game
		g._repute(War.FACTIONS[2], i)
		_key(KEY_R)
		assert(await _click("service_select/2") and await _click("term/%d" % i))
		assert(await _click("sign_service") and not g.service)
		assert(await _click("sign_service"))
		assert(g.service.faction == 2 and g.service.term == i)
		assert(g.service.rate == Service.BASE[i] + i and g.service.end == Service.DAYS[i] * 24)
	return true


func _expiry_notice():
	assert(await _attach())
	var g = m.game
	g.food = 150
	Service.sign(g, 0, 0)
	for hour in 167: g.March.tick(g)
	assert(g.service and not g._blocked())
	m.atlas._resume()
	m.atlas._hour()
	assert(not m.atlas.running and not g.service and "Service to The Crown complete" in m.toast)
	assert(await _attach(true) and not m.game.service and m.game.war.hour == 168)
	return true
