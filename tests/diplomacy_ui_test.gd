extends "res://tests/war_contracts_ui_test.gd"
## Hit the real map and dialog controls, then read the same copy that the
## production renderer draws. All treaties come from hourly council votes.
const Council = preload("res://diplomacy.gd")
const Service = preload("res://service.gd")


class Transcript:
	extends "res://dialogs.gd"
	var labels := PackedStringArray()

	func _draw():
		labels.clear()
		super._draw()

	func tx(s, _x, _y, _sz: int = 18, _col: Color = TEXT, _face: Font = null,
			_w: float = -1, _align: int = L, _shade := false):
		labels.append(str(s))


func _read():
	var copy := Transcript.new()
	copy.bind(m)
	m.add_child(copy)
	await process_frame
	await process_frame
	var text := " ".join(copy.labels)
	copy.queue_free()
	return text


func _run():
	path = "user://council-%d-%d.sav" % [OS.get_process_id(), Time.get_ticks_usec()]
	var files := [path, path + ".tmp"]
	for file in files:
		if FileAccess.file_exists(file):
			quit(1)
			return
	var ok = await _navigation() and await _treaties() and await _offer("alliance") and await _offer("quiet")
	if is_instance_valid(m): m.mixer.stop()
	await create_timer(0.2).timeout
	for file in files:
		if FileAccess.file_exists(file): DirAccess.remove_absolute(file)
	if ok:
		print("PASS  Diplomacy UI · %d clicks, three pairs, council notices, review dates, signing and live changes of allegiance" % clicks)
	quit(0 if ok else 1)


func _navigation():
	assert(await _attach())
	var original: Dictionary = m.game._save_data().duplicate(true)
	_key(KEY_P)
	assert(m.modal == "diplomacy" and not m.atlas.running)
	for i in Council.PAIRS.size():
		assert(await _click("treaty/%d" % i) and m.treaty_index == i)
		var text: String = await _read()
		assert(Council.OPENING[i] in text and "Earliest review" in text)
		var council_day: int = 1 + m.game.war.diplomacy.next_review / 24
		assert("Day %d" % council_day in text and "No changes" in text)
	assert(await _click("service") and m.modal == "service")
	assert(await _click("diplomacy") and m.modal == "diplomacy")
	assert(await _click("war") and m.modal == "war")
	assert(await _click("diplomacy") and m.modal == "diplomacy")
	_key(KEY_P)
	assert(not m.modal and original == m.game._save_data())
	return true


# Find a real pair rather than assuming which armies will make peace,
# or on what date. Only provision the company for the long observation.
func _seek(state: String) -> Dictionary:
	var g = m.game
	g.gold = 1800
	g.food = 270
	for hour in 60 * 24:
		g.March.tick(g)
		for i in Council.PAIRS.size():
			var pair: Array = Council.PAIRS[i]
			var treaty: Dictionary = g.war.diplomacy.pairs[i]
			if treaty.state == state:
				return {"index":i, "patron":pair[1], "other":pair[0]}
			if state != "quiet" or treaty.state == "war": continue
			for faction in pair:
				var third: int = 3 - pair[0] - pair[1]
				if not Council.at_war(g.war, faction, third):
					return {"index":i, "patron":faction, "other":3 - faction - third}
	return {}


func _treaties():
	assert(await _attach())
	var peace := _seek("peace")
	assert(peace)
	var g = m.game
	var treaty: Dictionary = g.war.diplomacy.pairs[peace.index]
	_key(KEY_P)
	assert(await _click("treaty/%d" % peace.index))
	var text: String = await _read()
	assert("Peace" in text and "made peace" in text and treaty.reason in text)
	# Sign a long retainer to see the next realignment without renewing.
	g._repute(War.FACTIONS[peace.patron], 2)
	assert(await _click("service"))
	assert(await _click("service_select/%d" % peace.patron) and await _click("term/2"))
	assert(await _click("sign_service"))
	text = await _read()
	assert("At peace" in text and not g.service)
	assert(await _click("sign_service"))
	assert(Service.status(g, peace.other) == "At peace")
	assert(await _attach(true))
	g = m.game
	assert(Service.employer(g) == peace.patron)
	_key(KEY_R)
	assert(await _click("service_select/%d" % peace.other))
	text = await _read()
	assert("at peace with" in text and not await _region("break_service"))
	assert(await _click("back"))
	var before := Service.enemies(g)
	while g.war.hour < g.service.end - 1 and Service.enemies(g) == before:
		g.March.tick(g)
	assert(g.service and Service.enemies(g) != before)
	var elapsed: int = g.war.hour - g.service.start
	assert(g.service.paid == (elapsed / 24) * g.service.rate)
	_key(KEY_P)
	for i in Council.PAIRS.size():
		if peace.patron not in Council.PAIRS[i]: continue
		assert(await _click("treaty/%d" % i))
		text = await _read()
		var now: Dictionary = g.war.diplomacy.pairs[i]
		assert(now.reason in text)
		var due := "Eligible for review" if g.war.hour >= now.until else "Earliest review"
		assert(due in text)
		for faction in 3: assert(Service.status(g, faction) in text)
	return true


func _offer(state: String):
	assert(await _attach())
	var choice := _seek(state)
	assert(choice, "No council example found for " + state)
	_key(KEY_P)
	assert(await _click("treaty/%d" % choice.index))
	assert(await _click("service") and await _click("service_select/%d" % choice.patron))
	assert(await _click("term/0") and await _click("sign_service"))
	var text: String = await _read()
	if state == "quiet":
		assert("Daily pay continues" in text and "No enemies today" in text)
	else:
		assert("Ally" in text)
	assert(await _click("sign_service"))
	var snapshot: Dictionary = m.game.war.diplomacy.duplicate(true)
	assert(await _attach(true) and snapshot == m.game.war.diplomacy)
	_key(KEY_P)
	assert(await _click("treaty/%d" % choice.index))
	text = await _read()
	if state == "quiet":
		assert(not Service.enemies(m.game))
		assert(await _click("service"))
		text = await _read()
		assert("Daily pay continues" in text and "PEACETIME SERVICE" in text and "ENEMY TERRITORY" not in text)
	else:
		assert("Alliance" in text and "protected ally" in text)
		assert(await _click("service") and await _click("service_select/%d" % choice.other))
		text = await _read()
		assert("allied with your employer" in text and "Ally" in text)
	return true
