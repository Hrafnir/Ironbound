extends "res://tests/diplomacy_ui_test.gd"
## Exercise actual mouse targets, keyboard shortcuts, rendered option text
## and autosaves. Only the two journeys are shortened in the branching cases.
const Envoy = preload("res://envoy.gd")


func _run():
	path = "user://messengers-%d-%d.sav" % [OS.get_process_id(), Time.get_ticks_usec()]
	var files := [path, path + ".tmp"]
	for file in files:
		if FileAccess.file_exists(file):
			quit(1)
			return
	var ok = await _preview() and await _abandon() and await _road()
	for state in ["war", "peace", "alliance"]:
		if ok: ok = await _mission(state)
	if is_instance_valid(m): m.mixer.stop()
	await create_timer(0.2).timeout
	for file in files:
		if FileAccess.file_exists(file): DirAccess.remove_absolute(file)
	if ok:
		print("PASS  Envoy UI · %d clicks, council links, previews, both stops, map, cooldown, autosaves and three outcomes" % clicks)
	quit(0 if ok else 1)


func _preview():
	assert(await _attach())
	var before: Dictionary = m.game._save_data().duplicate(true)
	_key(KEY_P)
	for pair in Council.PAIRS.size():
		assert(await _click("treaty/%d" % pair))
		assert(await _click("envoy_at/%d" % pair))
		assert(m.modal == "envoy" and m.envoy_pair == pair)
		var job := Envoy.view(m.game, pair)
		var text: String = await _read()
		assert(job.title in text and job.brief in text and job.effect in text)
		assert(War.NAMES[job.first].to_upper() in text and War.NAMES[job.second].to_upper() in text)
		for option in job.choices + job.second_choices:
			assert(option.label in text and option.effect in text, option.label)
		for index in 2:
			var preview = await _region("envoy_choice/%d" % index)
			assert(preview and not preview.enabled)
		assert(await _click("diplomacy") and m.modal == "diplomacy")
	assert(await _click("back") and await _click("envoy"))
	assert(await _click("envoy_select/2"))
	var offer := Envoy.view(m.game, 2)
	assert(await _click("envoy_focus/2"))
	assert(not m.modal and m.place == offer.site and m.atlas.destination == Geo.PLACES[offer.site])
	assert(not m.atlas.running and not m.game.envoy.active)
	_key(KEY_N)
	assert(m.modal == "envoy")
	_key(KEY_N)
	assert(not m.modal and m.game._save_data() == before)
	return true


func _arrival(site: int):
	var g = m.game
	if g.march.site != site:
		g.march = g.March.fresh(site)
		g.Strategy.arrive(g, site)
	m.atlas.recenter()
	return g.march.site == site


func _journal():
	if not m.modal:
		assert(await _click("envoy"))
	return m.modal == "envoy"


func _abandon():
	assert(await _attach())
	# Leave enough bread for the prisoners but no silver for a safe pass.
	m.game.gold = 0
	var bread: int = m.game.food
	assert(await _journal() and await _click("envoy_select/0"))
	assert(await _click("envoy_accept/0") and m.game.envoy.active)
	assert(await _journal())
	assert(await _click("envoy_select/1"))
	var competing = await _region("envoy_accept/1")
	assert(competing and not competing.enabled)
	assert(await _click("envoy_select/0"))
	var expensive = await _region("envoy_choice/1")
	var blocked: String = Envoy.view(m.game, 0).choices[1].blocked
	assert(expensive and not expensive.enabled and blocked and blocked in await _read())
	assert(await _click("envoy_choice/0") and m.game.food == bread - 6)
	assert(await _journal())
	var distant = await _region("envoy_choice/0")
	assert(distant and not distant.enabled)
	var before: Dictionary = m.game._save_data().duplicate(true)
	assert(await _click("envoy_drop") and m.envoy_confirm)
	assert(await _click("envoy_cancel") and not m.envoy_confirm)
	assert(m.game._save_data() == before)
	assert(await _click("envoy_drop") and await _click("envoy_drop"))
	assert(not m.game.envoy.active and not m.save_failed)
	assert(await _attach(true))
	assert(await _journal() and await _click("envoy_select/0"))
	var view := Envoy.view(m.game, 0)
	assert(m.game.food == bread - 6)
	assert(view.finished and view.blocked and m.game.envoy.locks[0] - m.game.war.hour == Envoy.LAPSED)
	var text: String = await _read()
	assert(view.blocked in text and m.game.envoy.news[0] in text)
	var repeat = await _region("envoy_accept/0")
	assert(repeat and not repeat.enabled)
	return true


func _road():
	# Complete a full mission with starter supplies via actual travel controls.
	assert(await _attach())
	var g = m.game
	var job := Envoy.view(g, 0)
	assert(job.first == g.march.site)
	assert(await _journal() and await _click("envoy_select/0"))
	assert(await _click("envoy_accept/0") and await _journal())
	assert(await _click("envoy_choice/0") and await _journal())
	assert(await _click("envoy_focus/0") and m.place == job.second)
	assert(await _click("pace/2") and await _click("travel"))
	assert(g.march.moving and m.atlas.running and g.march.hours < Envoy.HOURS)
	var duration: int = g.march.hours
	for hour in duration:
		assert(m.atlas.running)
		m.atlas._hour()
	assert(g.war.hour == duration and g.march.site == job.second and not g.march.moving)
	_key(KEY_N)
	assert(m.modal == "envoy" and m.envoy_pair == 0)
	var purse: int = g.gold
	assert(await _click("envoy_choice/0") and not g.envoy.active)
	assert(g.gold == purse - 35 and g.fame >= 8)
	assert(Council.relation(g.war, 0, 1) == "peace" and not m.save_failed)
	assert(await _report(job))
	assert(await _click("diplomacy") and m.modal == "diplomacy" and m.treaty_index == 0)
	return true


func _report(offer: Dictionary):
	assert(m.modal == "envoy" and m.envoy_result.pair == offer.pair)
	assert(m.envoy_result.title == offer.title)
	var text: String = await _read()
	assert("MISSION COMPLETE" in text)
	for field in ["title", "outcome", "story", "reward", "impact"]:
		assert(m.envoy_result[field] and m.envoy_result[field] in text, field)
	assert(not await _region("envoy_choice/0"))
	return true


func _mission(state: String):
	assert(await _attach())
	var g = m.game
	g.gold = 600
	g.food = 120
	g.fame = 100
	for faction in War.FACTIONS: g._repute(faction, 2)
	if state != "war":
		assert(Council.set_relation(g.war, 0, 1, "peace", "The two envoys reach an agreement."))
	if state == "alliance":
		assert(Council.set_relation(g.war, 0, 1, "alliance", "Their armies swear to defend one another."))
	War.realign(g.war)
	assert(await _journal() and await _click("envoy_select/0"))
	var offer := Envoy.view(g, 0)
	assert(offer.state == state and not offer.blocked)
	assert(await _click("envoy_accept/0"))
	assert(g.envoy.active.step == 0 and not m.save_failed)
	for step in 2:
		assert(await _attach(true))
		g = m.game
		assert(g.envoy.active.pair == 0 and g.envoy.active.step == step)
		var site: int = offer.first if step == 0 else offer.second
		assert(await _journal() and m.envoy_pair == 0)
		assert(await _click("envoy_focus/0") and m.place == site)
		assert(_arrival(site))
		assert(await _journal())
		var job := Envoy.view(g, 0)
		assert(job.active and job.here and job.step == step)
		var text: String = await _read()
		assert("At " + War.NAMES[site] in text)
		for choice in job.choices:
			assert(choice.label in text and choice.effect in text)
		var action := (step + int(state == "peace")) % 2
		assert(not job.choices[action].blocked)
		assert(await _click("envoy_choice/%d" % action))
		assert(not m.save_failed)
		if step == 0: assert(g.envoy.active.site == offer.second)
	assert(not g.envoy.active and g.envoy.locks[0] == g.war.hour + Envoy.SETTLED)
	var result: String = g.envoy.news[0]
	assert(await _report(offer))
	assert(await _click("envoy_done") and m.modal == "envoy")
	assert(not m.envoy_result and not g.envoy.active and "MISSION COMPLETE" not in await _read())
	assert(await _attach(true))
	assert(Council.relation(m.game.war, 0, 1) == ("war" if state == "peace" else "peace"))
	assert(await _journal() and await _click("envoy_select/0"))
	var summary: String = await _read()
	assert(result in summary and Envoy.view(m.game, 0).blocked in summary)
	return true
