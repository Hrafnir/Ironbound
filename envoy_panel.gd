extends RefCounted
## The journal and the map draw the same mission. Displaying an option never
## chooses it, advances the clock or changes a treaty.
const Envoy = preload("res://envoy.gd")
const War = preload("res://war.gd")
const Council = preload("res://diplomacy.gd")
const Room = preload("res://war_room.gd")
const LETTERS = preload("res://art/tithe.png")
const ROADS = preload("res://art/encounter_banners.png")


const RELATION := {"war":"War", "peace":"Peace", "alliance":"Alliance"}
const MANDATE := {"broker":"PEACE TALKS", "provoke":"PROVOCATION", "sabotage":"SABOTAGE"}


static func render(h) -> void:
	var selected: int = clampi(h.ui.envoy_pair, 0, Council.PAIRS.size() - 1)
	var detail := {}
	var result: Dictionary = h.ui.envoy_result
	var complete: bool = result.get("pair", -1) == selected
	_header(h, complete)
	h.tx("FACTIONS", 177, 181, 15, h.GOLD, h.small)
	h.tx("Select a mission", 341, 181, 17, h.MUTED, h.body, 220, h.R)
	for i in Council.PAIRS.size():
		var job := Envoy.view(h.g, i)
		_card(h, job, i == selected)
		if i == selected: detail = job
	_stores(h)
	if complete:
		_result(h, result)
		return
	_banner(h, detail)
	_briefing(h, detail)
	_choices(h, detail)
	_orders(h, detail)


static func _time(hour: int) -> String:
	return "Day %d   ·   %02d:00" % [hour / 24 + 1, hour % 24]


static func _span(hours: int) -> String:
	if hours <= 0: return "Time is up"
	if hours < 24: return "%d h left" % hours
	if hours % 24 == 0: return "%d d left" % (hours / 24)
	return "%d d %d h left" % [hours / 24, hours % 24]


static func _header(h, complete: bool) -> void:
	h._box(Rect2(143, 53, 1314, 794), false)
	h.icon("book", 197, 103, 38)
	h.tx("Diplomatic missions", 230, 116, 35, h.PALE, h.title, 363)
	h.line(610, 86, 610, 119)
	h.tx(_time(h.g.war.hour), 632, 111, 20, h.GOLD, h.strong, 177)
	if not complete:
		h.button(Rect2(1148, 80, 214, 45), "diplomacy", "Diplomacy  [P]", "crown", false, true,
			"Review the council record and current treaties.", 18)
	h.button(Rect2(1379, 80, 44, 45), "back", "", "close", false, true, "Close  [Esc]")
	h.rule(176, 141, 1248, true)
	h.line(588, 166, 588, 813)
	h.lozenge(588, 166, 3, h.BRASS)
	h.lozenge(588, 813, 3, h.BRASS)
	var active: Dictionary = h.g.envoy.active
	var duty: String = "No mission in progress"
	if active:
		var here: bool = h.g.march.site == active.site and not h.g.march.moving
		duty = ("At " if here else "Bound for ") + War.NAMES[active.site]
	if complete:
		duty = "The Grey Wolves   ·   Mission report"
	h.tx(duty, 820, 111, 19, h.MINT if active or complete else h.MUTED, h.strong, 532 if complete else 304, h.R)


static func _card(h, job: Dictionary, selected: bool) -> void:
	var y: int = 198 + 112 * job.pair
	var r := Rect2(177, y, 385, 101)
	var pair: Array = Council.PAIRS[job.pair]
	var tip := "%s   ·   %s to %s" % [job.title, War.NAMES[job.first], War.NAMES[job.second]]
	var over: bool = h.hot(r, "envoy_select/%d" % job.pair, tip)
	h.panel(r, Color("4b4434") if selected else (Color("383e36") if over else Color("292f2c")), h.NIGHT)
	h.grad(r, Color(Room.INKS[pair[0]], 0.19), Color.TRANSPARENT, true)
	h.grad(r, Color.TRANSPARENT, Color(Room.INKS[pair[1]], 0.15), true)
	h.frame(r, h.GOLD if selected or over else h.EDGE, selected)
	if selected:
		h.lozenge(562, y + 50, 7, h.GOLD)
		h.lozenge(562, y + 50, 3, h.INK)
	for i in 2:
		var x := 202 + i * 335
		var faction: int = pair[i]
		h.draw_circle(Vector2(x, y + 25), 14, h.INK)
		h.draw_circle(Vector2(x, y + 25), 12, Room.INKS[faction].darkened(0.23))
		h.icon(Room.EMBLEMS[faction], x, y + 25, 19)
	var parties := "%s   ·   %s" % [War.FACTIONS[pair[0]], War.FACTIONS[pair[1]]]
	h.tx(parties, 222, y + 31, 17, h.TEXT, h.strong, 295, h.C)
	h.tx(job.title, 193, y + 61, 22, h.PALE, h.title, 353, h.C)
	var status := "Available"
	var color: Color = h.GOLD
	if job.active:
		status = "Stop %d of 2" % (job.step + 1)
		color = h.MINT
	elif job.finished:
		status = "Locked   ·   " + _span(h.g.envoy.locks[job.pair] - h.g.war.hour)
		color = h.MUTED
	elif job.blocked:
		status = "Unavailable"
		color = h.MUTED
	var relation: Color = h.CORAL if job.state == "war" else (h.MINT if job.state == "alliance" else h.GOLD)
	h.tx(RELATION[job.state], 196, y + 85, 16, relation, h.strong, 135)
	h.tx(status, 334, y + 85, 16, color, h.strong, 209, h.R)


static func _stores(h) -> void:
	h.rule(177, 546, 385, true)
	var icons := ["coin", "food", "morale", "fame"]
	var values := [h.g.gold, h.g.food, h.g.morale, h.g.fame]
	var labels := ["Gold", "Rations", "Morale", "Renown"]
	for i in 4:
		var x := 177 + i * 97
		if i: h.line(x - 5, 561, x - 5, 615, h.EDGE)
		h.icon(icons[i], x + 17, 587, 26)
		h.tx(values[i], x + 34, 584, 21, h.PALE, h.strong, 54)
		h.tx(labels[i], x + 34, 606, 15, h.MUTED, h.body, 55)
	h.rule(177, 633, 385, true)
	h.tx("MISSION JOURNAL", 177, 666, 14, h.GOLD, h.small)
	var news: Array = h.g.envoy.news
	var note := "Choose a pair of banners and review the terms. One mission can be active at a time."
	if news: note = news[0]
	h.para(note, 177, 698, 385, 18, h.TEXT if news else h.MUTED, h.body, 1.2)
	h.tx("A council vote can end a mission early.", 177, 804, 17, h.GOLD, h.strong, 385)


static func _banner(h, job: Dictionary) -> void:
	var r := Rect2(614, 165, 810, 143)
	var texture := LETTERS
	var row := 2
	if job.kind == "provoke":
		texture = ROADS
		row = 0 if job.step == 0 else 2
	elif job.kind == "broker":
		row = 0 if job.step == 0 else 2
	elif job.step == 1:
		texture = ROADS
		row = 1
	h.draw_texture_rect_region(texture, r, Rect2(60, row * 256 + 3, 1416, 250))
	h.grad(r, Color("061015d6"), Color.TRANSPARENT, true)
	h.grad(r, Color.TRANSPARENT, Color("0c1013f5"))
	h.frame(r, h.BRASS)
	h.tx(MANDATE[job.kind], 638, 201, 15, h.GOLD, h.small, 405, h.L, true)
	h.tx(job.title, 635, 251, 36, h.PALE, h.title, 753, h.L, true)
	var remaining: int = job.expires - h.g.war.hour
	var window := _span(remaining) if job.active else "%d h from acceptance" % remaining
	if job.finished: window = "Locked   ·   " + _span(h.g.envoy.locks[job.pair] - h.g.war.hour)
	h.tx(window, 1065, 202, 19, h.CORAL if job.active and remaining <= 24 else h.PALE, h.strong, 335, h.R, true)
	for leg in 2:
		var x := 650 + leg * 341
		var color: Color = h.MINT if leg < job.step else (h.GOLD if leg == job.step else h.MUTED)
		var place: String = War.NAMES[job.first if leg == 0 else job.second]
		h.lozenge(x, 283, 14, color)
		h.lozenge(x, 283, 12, h.INK)
		h.tx(leg + 1, x - 10, 289, 16, color, h.strong, 20, h.C)
		h.tx(place, x + 23, 290, 20, color, h.strong, 222, h.L, true)
	h.line(887, 283, 942, 283, h.BRASS)
	h.lozenge(945, 283, 4, h.GOLD)
	if not job.finished:
		h.tx("Here" if job.here else "Travel", 1260, 290, 18, h.MINT if job.here else h.MUTED, h.strong, 138, h.R, true)


static func _briefing(h, job: Dictionary) -> void:
	h.para(job.brief, 615, 339, 807, 20, h.TEXT, h.body, 1.19)
	h.icon("quill", 627, 401, 24)
	h.para(job.effect, 651, 407, 771, 18, h.MINT, h.strong, 1.18)
	h.rule(615, 442, 807, true)


static func _choices(h, job: Dictionary) -> void:
	var place: String = War.NAMES[job.site]
	var both: bool = job.step == 0 and not job.second_choices.is_empty()
	h.tx("STOP %d    /    %s" % [job.step + 1, place.to_upper()], 615, 468, 14, h.GOLD, h.small, 480)
	var live: bool = job.active and job.here and not job.finished
	var label := "Choose one" if live else "Preview"
	if job.finished: label = "Preview"
	h.tx(label, 1110, 468, 18, h.MINT if live else h.MUTED, h.strong, 312, h.R)
	for index in job.choices.size():
		var option: Dictionary = job.choices[index]
		var enabled: bool = live and not h.ui.envoy_confirm and not option.blocked
		var height := 58 if both else 82
		var y: int = 482 + (height + 7) * index
		var r := Rect2(615, y, 808, height)
		var tip: String = option.effect
		if option.blocked: tip = option.blocked
		elif not live: tip = "Choose at " + place + " during this mission."
		var over: bool = h.hot(r, "envoy_choice/%d" % index, tip, enabled)
		h.panel(r, Color("57503e") if over else (Color("3d4237") if enabled else Color("262d29")), h.NIGHT)
		h.frame(r, h.GOLD if over else (h.BRASS if enabled else h.EDGE), over)
		h.icon("lock" if option.blocked else ("quill" if enabled else "book"), 644, y + height / 2, 25)
		var title_y: int = y + (24 if both else 34)
		h.tx(option.label, 669, title_y, 19 if both else 21, h.PALE, h.strong, 460)
		var status: String = option.blocked if option.blocked else ("Choose" if enabled else "")
		h.tx(status, 1137, title_y, 17, h.CORAL if option.blocked else h.MINT, h.strong, 265, h.R)
		h.tx(option.effect, 669, title_y + (22 if both else 27), 17 if both else 19, h.TEXT, h.body, 732)
	if both: _next_stop(h, job)


static func _next_stop(h, job: Dictionary) -> void:
	h.tx("STOP 2    /    " + War.NAMES[job.second].to_upper(), 615, 629, 14, h.GOLD, h.small, 565)
	h.tx("Preview", 1181, 629, 17, h.MUTED, h.strong, 241, h.R)
	h.line(1019, 638, 1019, 693, h.EDGE)
	for i in job.second_choices.size():
		var option: Dictionary = job.second_choices[i]
		var x: int = 615 + 419 * i
		h.tx(option.label, x, 652, 18, h.PALE, h.strong, 387)
		# The final cost must remain visible even for the longest choice.
		# Use two bounded baselines, leaving the deadline and buttons clear.
		var line: String = option.effect
		while h.body.get_string_size(line, h.L, -1, 16).x > 387:
			var split := line.rfind(" ")
			if split < 1: break
			line = line.left(split).strip_edges()
		h.tx(line, x, 672, 16, h.TEXT, h.body, 387)
		var rest: String = option.effect.substr(line.length()).strip_edges()
		if rest: h.tx(rest, x, 691, 16, h.TEXT, h.body, 387)


static func _orders(h, job: Dictionary) -> void:
	if job.active and h.ui.envoy_confirm:
		h.tx("Abandon this mission? The route closes for %d hours. No costs are refunded." % Envoy.LAPSED,
			615, 720, 20, h.CORAL, h.strong, 807)
		h.button(Rect2(615, 748, 309, 61), "envoy_cancel", "Keep mission", "", false, true,
			"Continue your current assignment.", 20)
		h.button(Rect2(939, 748, 484, 61), "envoy_drop", "Confirm abandonment", "close", true, true,
			"End the mission now.", 21)
		return
	var note := "Time starts when you accept. Missing the deadline closes this route for %d hours." % Envoy.LAPSED
	if job.active:
		note = "Deadline   ·   " + _time(job.expires)
		if job.step == 1 and job.here:
			note += "     ·     Choosing now closes affected missions for %d days." % (Envoy.SETTLED / 24)
	elif job.blocked: note = job.blocked
	h.tx(note, 615, 721, 18, h.TEXT if job.active or not job.blocked else h.CORAL, h.strong, 807)
	h.button(Rect2(615, 748, 357, 61), "envoy_focus/%d" % job.pair, "Show on map", "pin",
		job.active and not job.here, not job.finished, "Locate " + War.NAMES[job.site] + " on the map.", 20)
	if job.active:
		h.button(Rect2(988, 748, 435, 61), "envoy_drop", "Abandon mission", "", false, true,
			"Review before abandoning the mission.", 20)
	else:
		h.button(Rect2(988, 748, 435, 61), "envoy_accept/%d" % job.pair, "Accept mission", "quill",
			not job.finished, not job.blocked and not job.finished, job.blocked, 21)


static func _result(h, result: Dictionary) -> void:
	var pair: Array = Council.PAIRS[result.pair]
	var war: bool = h.g.war.diplomacy.pairs[result.pair].state == "war"
	var r := Rect2(614, 165, 810, 211)
	var texture := ROADS if war else LETTERS
	h.draw_texture_rect_region(texture, r, Rect2(448, 515, 960, 250))
	h.grad(r, Color("081011cf"), Color.TRANSPARENT, true)
	h.grad(r, Color.TRANSPARENT, Color("071012f4"))
	h.frame(r, h.GOLD, true)
	h.icon("star", 653, 207, 26)
	h.tx("MISSION COMPLETE", 678, 213, 16, h.GOLD, h.small, 515, h.L, true)
	for i in 2:
		var faction: int = pair[i]
		Room._standard(h, 1280 + i * 87, 179, Room.INKS[faction], Room.EMBLEMS[faction])
	h.tx(result.title, 639, 287, 36, h.PALE, h.title, 598, h.L, true)
	h.tx(result.outcome, 641, 342, 26, h.CORAL if war else h.MINT, h.strong, 754, h.L, true)
	h.para(result.story, 615, 416, 805, 21, h.TEXT, h.body, 1.25)
	h.rule(615, 493, 807, true)
	h.icon("fame", 628, 524, 25)
	h.tx("THE COMPANY", 652, 530, 14, h.GOLD, h.small)
	h.para(result.reward, 652, 561, 769, 20, h.MINT, h.strong, 1.23)
	h.icon("crown", 628, 623, 26)
	h.tx("THE REALM", 652, 629, 14, h.GOLD, h.small)
	h.para(result.impact, 652, 660, 769, 20, h.TEXT, h.body, 1.23)
	h.rule(615, 717, 807, true)
	h.button(Rect2(615, 748, 365, 61), "diplomacy", "Diplomacy  [P]", "crown", false, true,
		"See the new terms between these banners.", 20)
	h.button(Rect2(996, 748, 427, 61), "envoy_done", "View missions", "book", true, true,
		"Review new proposals and the latest journal entry.", 22)
