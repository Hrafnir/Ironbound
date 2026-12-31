extends RefCounted
## The notice board reads a single snapshot of the hourly war. The selected
## contract keeps the same ID when signing changes the order.
const War = preload("res://war.gd")
const WarRoom = preload("res://war_room.gd")
const BANNERS = preload("res://art/encounter_banners.png")
const PAGE_SIZE := 6
const ART := {"hunt":0, "supply":1, "siege":3}
const MARK := {"hunt":"skull", "supply":"food", "siege":"battle"}
const TYPES := {"hunt":"BANDIT HUNT", "supply":"PROVISIONS", "siege":"SIEGE RELIEF"}


static func render(h) -> void:
	var orders: Array = h.g.open_writs()
	var hour: int = h.g.war.hour
	var signed_count := 0
	for job in orders:
		if job.accepted: signed_count += 1
	h._box(Rect2(143, 53, 1314, 794), false)
	h.icon("quill", 197, 103, 39)
	h.tx("War contracts", 231, 116, 36, h.PALE, h.title, 316)
	h.line(549, 86, 549, 119)
	h.tx("Day %d   ·   %02d:00" % [hour / 24 + 1, hour % 24], 579, 112, 21, h.GOLD, h.strong, 204)
	h.tx("%d listed   ·   %d signed" % [orders.size(), signed_count], 766, 111, 18,
		h.MINT if signed_count else h.TEXT, h.strong, 182, h.R)
	h.button(Rect2(972, 80, 181, 45), "service", "Factions", "crown", false, true, "Long-term contracts and standing   [R]")
	h.button(Rect2(1170, 80, 179, 45), "quests", "Quests", "book", false, true, "Open the quest journal.")
	h.button(Rect2(1379, 80, 44, 45), "back", "", "close", false, true, "Close  [Esc]")
	h.rule(176, 141, 1248, true)
	if orders.is_empty():
		_empty(h, hour)
	else:
		var pages := ceili(float(orders.size()) / PAGE_SIZE)
		var page := clampi(h.ui.writ_page, 0, pages - 1)
		var first := page * PAGE_SIZE
		var visible := orders.slice(first, first + PAGE_SIZE)
		var selected: Dictionary = visible[0]
		for job in visible:
			if job.id == h.ui.writ_id: selected = job
		h.line(637, 165, 637, 770)
		h.lozenge(637, 165, 3, h.BRASS)
		h.lozenge(637, 770, 3, h.BRASS)
		h.tx("NOTICE BOARD", 177, 181, 15, h.GOLD, h.small, 191)
		h.tx("Signed first, then nearest", 371, 181, 17, h.MUTED, h.body, 241, h.R)
		for i in visible.size():
			_row(h, visible[i], 196 + i * 80, visible[i].id == selected.id)
		if pages == 1 and visible.size() <= 3:
			_terms(h)
		h.button(Rect2(177, 700, 135, 46), "writ_page/%d" % (page - 1), "Previous", "",
			false, page > 0, "Previous page", 18)
		h.tx("%d   /   %d" % [page + 1, pages], 321, 730, 19, h.GOLD, h.strong, 147, h.C)
		h.button(Rect2(477, 700, 135, 46), "writ_page/%d" % (page + 1), "Next", "",
			false, page + 1 < pages, "Next page", 18)
		_detail(h, selected)
	h.rule(176, 785, 1248, true)
	var news: Array = h.g.writ_news
	h.icon("book", 188, 810, 22)
	h.tx("LATEST" if news else "TERMS", 210, 816, 14, h.GOLD, h.small, 89)
	var note := "You may sign several contracts. A field battle pays one contract bonus, and only on victory."
	h.tx(news[0] if news else note, 310, 816, 18, h.TEXT, h.body, 1112)


static func _remaining(hours: int) -> String:
	if hours < 24: return "%d h left" % maxi(0, hours)
	if hours % 24 == 0: return "%d d left" % (hours / 24)
	return "%d d %d h left" % [hours / 24, hours % 24]


static func _timing(h, job: Dictionary) -> Dictionary:
	if job.kind == "siege":
		var siege: Dictionary = h.g.war.sieges[job.site]
		var progress: int = siege.get("progress", 0)
		return {"text":"Siege %d%%" % progress, "value":progress, "total":100, "urgent":progress >= 70}
	var hours: int = maxi(0, job.expires - h.g.war.hour)
	var span: int = maxi(1, job.expires - job.created)
	return {"text":_remaining(hours), "value":hours, "total":span, "urgent":hours <= 24}


static func _row(h, job: Dictionary, y: int, selected: bool) -> void:
	var r := Rect2(177, y, 435, 74)
	var tip: String = ("Signed   ·   " if job.accepted else "") + job.objective
	var over: bool = h.hot(r, "writ_select/%d" % job.id, tip)
	var tint: Color = WarRoom.TINTS[job.faction]
	if selected or over:
		h.panel(r, Color("514633") if selected else Color("363d36"), Color("252825"))
		h.frame(r, h.GOLD if selected else h.BRASS, selected)
		if selected:
			h.draw_rect(Rect2(177,y + 4,3,66), h.GOLD)
			h.lozenge(178, y + 37, 6, h.GOLD)
			h.lozenge(612, y + 37, 5, h.GOLD)
	else:
		h.line(181, y + 77, 608, y + 77, Color("66533588"))
	h.icon(MARK[job.kind], 207, y + 28, 31)
	h.lozenge(207, y + 53, 5, tint)
	h.tx(job.title, 234, y + 30, 20, h.MUTED if job.forbidden else (h.PALE if selected else h.TEXT), h.strong, 281)
	var place: String = War.NAMES[job.site]
	if job.kind == "hunt": place += " road"
	h.tx("%s   ·   %s" % [War.FACTIONS[job.faction], place], 234, y + 55, 16, tint, h.strong, 264)
	h.icon("lock" if job.forbidden else "coin", 545, y + 23, 22)
	h.tx(job.gold, 555, y + 30, 19, h.GOLD, h.strong, 42, h.R)
	var timing := _timing(h, job)
	h.tx(timing.text, 501, y + 55, 16, h.CORAL if timing.urgent else h.MUTED, h.strong, 96, h.R)
	if job.accepted:
		h.draw_circle(Vector2(216, y + 36), 10, h.INK)
		h.draw_circle(Vector2(216, y + 36), 8, Color("265344"))
		h.draw_polyline(PackedVector2Array([Vector2(212,y + 36), Vector2(215,y + 39),
			Vector2(221,y + 32)]), h.MINT, 2, true)


static func _banner(h, row: int, area: Rect2) -> void:
	# The four strips share an aspect ratio. Crop horizontally rather than
	# stretching the soldiers when the wider empty board is on screen.
	var width := minf(1536.0, 250.0 * area.size.x / area.size.y)
	h.draw_texture_rect_region(BANNERS, area, Rect2((1536 - width) * 0.5, row * 256 + 3, width, 250))
	h.grad(area, Color("081011c8"), Color.TRANSPARENT, true)
	h.grad(area, Color.TRANSPARENT, Color("091012ed"))
	h.frame(area, h.BRASS)


static func _detail(h, job: Dictionary) -> void:
	var delivery: bool = job.kind == "supply"
	var siege: bool = job.kind == "siege"
	var timing := _timing(h, job)
	var color: Color = h.CORAL if timing.urgent else h.GOLD
	var mark: String = TYPES[job.kind] + ("    /    SIGNED" if job.accepted else "    /    OPEN")
	_banner(h, ART[job.kind], Rect2(663, 166, 760, 155))
	WarRoom._standard(h, 1365, 167, WarRoom.INKS[job.faction], WarRoom.EMBLEMS[job.faction])
	h.tx(mark, 687, 202, 15, h.MINT if job.accepted else h.GOLD, h.small, 599, h.L, true)
	h.tx(job.title, 685, 260, 36, h.PALE, h.title, 627, h.L, true)
	h.icon("pin", 698, 291, 23)
	var place: String = War.NAMES[job.site]
	if job.kind == "hunt": place = "Road to " + place
	h.tx(place + "    ·    " + War.FACTIONS[job.faction], 718, 298, 19, h.TEXT, h.strong, 464, h.L, true)
	var eta: int = h.ui.writ_eta
	var late: bool = job.expires > 0 and eta >= job.expires - h.g.war.hour
	var reach := "In reach" if job.near else "No route"
	if eta > 0: reach = ("March" if delivery else "Forced march") + "   ·   ~%d h" % eta
	h.tx(reach, 1191, 298, 18, h.CORAL if late else (h.MINT if job.near else h.PALE), h.strong, 210, h.R, true)
	var target: Dictionary = War.party(h.g.war, job.target)
	h.tx("SITUATION", 664, 355, 14, h.GOLD, h.small)
	var summary := "Your stores   ·   %d rations" % h.g.food
	if target: summary = "%s   ·   %d strength" % [target.name, target.strength]
	h.tx(summary, 854, 355, 18, h.MUTED, h.strong, 568, h.R)
	var situation: String = job.reason
	if siege:
		situation += " The garrison has %d defenders and %d stores." % [h.g.war.garrison[job.site], h.g.war.stock[job.site]]
	elif job.kind == "hunt" and target.fight and target.enemy == job.source:
		situation += " The caravan is holding out for another %d h." % target.fight
	h.para(situation, 664, 387, 758, 20, h.TEXT, h.body, 1.24)
	h.tx("OBJECTIVE", 664, 453, 14, h.GOLD, h.small)
	var next: int = h.para(job.objective, 664, 484, 758, 22, h.PALE, h.strong, 1.16)
	h.tx(job.effect, 664, next + 6, 19, h.MUTED, h.body, 758)
	h.rule(664, 561, 758, true)
	h.tx("ON DELIVERY" if delivery else "VICTORY BONUS", 664, 592, 14, h.GOLD, h.small)
	h.icon("coin", 675, 621, 24)
	h.tx("%d gold" % job.gold, 695, 629, 20, h.MINT, h.strong, 96)
	h.icon("fame", 807, 621, 25)
	h.tx("%d renown" % job.fame, 827, 629, 20, h.MINT, h.strong, 123)
	if delivery:
		h.icon("food", 979, 621, 24)
		h.tx("−%d rations" % job.food, 999, 629, 19, h.CORAL, h.strong, 115)
	h.line(1128, 579, 1128, 635, h.EDGE)
	var deadline := "Until the siege ends" if siege else "Day %d   ·   %02d:00" % [job.expires / 24 + 1, job.expires % 24]
	h.tx(timing.text, 1150, 596, 19, color, h.strong, 102)
	h.tx(deadline, 1256, 596, 17, h.TEXT, h.strong, 166, h.R)
	h.bar(1151, 615, 270, 8, timing.value, timing.total, color)
	var status := "Accept before fighting to earn the bonus."
	if delivery: status = "Allow extra rations for your company on the road."
	if job.accepted:
		status = "Review the battle orders before committing your company."
		if delivery: status = "The quartermaster is ready to receive your shipment."
		if not job.ready: status = job.blocked
	if delivery and not job.near:
		status = "Choose Show on map to plan the journey. Reopen this contract on arrival."
	elif siege and not job.near:
		status = "The siege may end before you reach the walls. Check the garrison above."
	elif job.kind == "hunt" and target.fight and eta >= target.fight:
		status = "You will miss this clash. You can still track the band if it survives."
	if late:
		status = "A normal march would miss the deadline. Check the forced route." if delivery else "Even a forced march may miss the deadline at this distance."
	if job.forbidden: status = job.blocked + "   ·   Open Diplomacy [P] to review the current treaties."
	h.tx(status, 664, 676, 19, h.CORAL if late or job.forbidden else (h.MINT if job.accepted and job.ready else h.TEXT), h.body, 758)
	var enabled: bool = job.accepted and job.ready
	var tip := "Hand over %d rations." % job.food if delivery else "Open the field briefing and review your orders."
	if not enabled: tip = job.blocked if job.accepted else "Accept the contract first."
	var action := "writ_drop/" if job.accepted else "writ_sign/"
	h.button(Rect2(664, 700, 250, 62), action + str(job.id), "Release contract" if job.accepted else "Accept contract",
		"lock" if job.forbidden else "quill", not job.accepted and not job.forbidden, not job.forbidden, "Give up this contract." if job.accepted else "Add this contract to your signed orders.", 20)
	h.button(Rect2(929, 700, 226, 62), "writ_focus/%d" % job.id, "Show on map", "pin", false, true,
		"Locate the target on the map.", 20)
	h.button(Rect2(1170, 700, 253, 62), "writ_act/%d" % job.id, "Deliver %d rations" % job.food if delivery else "Review battle", "food" if delivery else "battle",
		job.accepted, enabled, tip, 22)


static func _terms(h) -> void:
	h.rule(178, 478, 434, true)
	h.tx("FROM THE FRONT", 181, 517, 14, h.GOLD, h.small)
	h.para("A siege can end before you reach the walls. A band on the run may scatter. Check the board again when the clock advances.",
		181, 550, 414, 19, h.MUTED, h.body, 1.31)
	h.icon("quill", 191, 652, 23)
	h.tx("You can sign more than one contract.", 214, 658, 18, h.TEXT, h.strong, 392)


static func _empty(h, hour: int) -> void:
	_banner(h, 2, Rect2(177, 166, 1246, 224))
	h.tx("THE NOTICE BOARD", 213, 290, 16, h.GOLD, h.small, 850, h.L, true)
	h.tx("No open contracts", 211, 352, 43, h.PALE, h.title, 1000, h.L, true)
	h.tx("Back on the road", 214, 454, 28, h.PALE, h.title)
	var first := "Let the first hour pass on the map." if hour == 0 else "Let time pass on the map."
	h.para(first + " As the war unfolds, factions can ask you to lift a siege, hunt bandits or replenish their stores.",
		214, 499, 970, 23, h.TEXT, h.body)
	h.tx("Close the board and press Space to run the clock. Press K to check for new contracts.", 214, 618, 20,
		h.MUTED, h.strong, 1145)
	h.button(Rect2(214, 676, 362, 60), "back", "Return to the map", "move", true, true,
		"Check the board again with K.", 22)
