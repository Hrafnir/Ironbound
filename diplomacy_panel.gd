extends RefCounted
## The council records relations between realms. A free company's personal
## standing is independent of that record until it takes a retainer.
const Diplomacy = preload("res://diplomacy.gd")
const War = preload("res://war.gd")
const Service = preload("res://service.gd")
const Room = preload("res://war_room.gd")
const BANNERS = preload("res://art/encounter_banners.png")
const LETTERS = preload("res://art/tithe.png")
const STATES := {"war":"War", "alliance":"Alliance", "peace":"Peace"}
const SYMBOLS := {"war":"battle", "alliance":"armor", "peace":"quill"}
const POLICY := {
	"war":"Their armies can clash and besiege one another.",
	"alliance":"Both banners pledge mutual defence and military aid.",
	"peace":"The two factions have agreed to end hostilities."
}


static func render(h) -> void:
	var w: Dictionary = h.g.war
	var council: Dictionary = w.diplomacy
	var index: int = clampi(h.ui.treaty_index, 0, Diplomacy.PAIRS.size() - 1)
	h._box(Rect2(143, 53, 1314, 794), false)
	h.icon("crown", 197, 103, 39)
	h.tx("Diplomacy", 230, 116, 36, h.PALE, h.title, 250)
	h.line(471, 86, 471, 119)
	h.tx(_stamp(w.hour), 498, 111, 20, h.GOLD, h.strong, 198)
	h.button(Rect2(755, 80, 220, 45), "envoy_at/%d" % index, "Missions  [N]", "book", true, true,
		"Review diplomatic missions for the selected banners.", 19)
	h.button(Rect2(988, 80, 184, 45), "service", "Relations  [R]", "quill", false, true,
		"Check your standing or sign a retainer.", 17)
	h.button(Rect2(1185, 80, 177, 45), "war", "War room", "battle", false, true,
		"Inspect garrisons, sieges and active battles.", 17)
	h.button(Rect2(1379, 80, 44, 45), "back", "", "close", false, true, "Close  [Esc]")
	h.rule(176, 141, 1248, true)
	for i in Diplomacy.PAIRS.size():
		_pair(h, i, council.pairs[i], i == index)
	h.line(963, 325, 963, 808)
	h.lozenge(963, 325, 3, h.BRASS)
	h.lozenge(963, 808, 3, h.BRASS)
	_agreement(h, index, council.pairs[index])
	_company(h, index, council.pairs[index].state)
	_history(h, council)


static func _stamp(hour: int) -> String:
	return "Day %d   ·   %02d:00" % [hour / 24 + 1, hour % 24]


static func _color(h, state: String) -> Color:
	if state == "war": return h.CORAL
	if state == "alliance": return h.MINT
	return h.GOLD


static func _pair(h, index: int, treaty: Dictionary, selected: bool) -> void:
	var pair: Array = Diplomacy.PAIRS[index]
	var a: int = pair[0]
	var b: int = pair[1]
	var x := 177 + index * 421
	var r := Rect2(x, 163, 405, 134)
	var tint := _color(h, treaty.state)
	var over: bool = h.hot(r, "treaty/%d" % index, POLICY[treaty.state])
	h.panel(r, Color("454238") if selected else (Color("363e38") if over else Color("252a27")), h.NIGHT)
	h.grad(r, Color(Room.INKS[a], 0.32), Color.TRANSPARENT, true)
	h.grad(r, Color.TRANSPARENT, Color(Room.INKS[b], 0.27), true)
	h.frame(r, h.GOLD if selected or over else h.EDGE, selected)
	Room._standard(h, x + 49, 180, Room.INKS[a], Room.EMBLEMS[a])
	Room._standard(h, x + 356, 180, Room.INKS[b], Room.EMBLEMS[b])
	h.tx(War.FACTIONS[a], x + 89, 200, 21, Room.TINTS[a], h.title, 227, h.C, true)
	h.tx(War.FACTIONS[b], x + 89, 274, 21, Room.TINTS[b], h.title, 227, h.C, true)
	h.line(x + 107, 230, x + 139, 230, h.BRASS)
	h.line(x + 266, 230, x + 298, 230, h.BRASS)
	h.lozenge(x + 107, 230, 3, h.BRASS)
	h.lozenge(x + 298, 230, 3, h.BRASS)
	h.tx(STATES[treaty.state].to_upper(), x + 142, 236, 16, tint, h.small, 121, h.C, true)
	if selected:
		h.lozenge(x + 202, 297, 8, h.GOLD)
		h.lozenge(x + 202, 297, 4, h.INK)


static func _agreement(h, index: int, treaty: Dictionary) -> void:
	var pair: Array = Diplomacy.PAIRS[index]
	var state: String = treaty.state
	var tint := _color(h, state)
	var area := Rect2(177, 325, 759, 154)
	var source := LETTERS if state == "alliance" else BANNERS
	var row := 1 if state == "peace" else 2
	h.draw_texture_rect_region(source, area, Rect2(152, row * 256 + 3, 1232, 250))
	h.grad(area, Color("081011de"), Color.TRANSPARENT, true)
	h.grad(area, Color.TRANSPARENT, Color("081011e6"))
	h.frame(area, h.BRASS)
	h.icon(SYMBOLS[state], 213, 357, 27)
	h.tx("%s   /   %s" % [War.FACTIONS[pair[0]].to_upper(), War.FACTIONS[pair[1]].to_upper()],
		238, 363, 15, h.PALE, h.small, 668, h.L, true)
	h.tx(STATES[state], 199, 418, 40, tint, h.title, 690, h.L, true)
	h.tx(POLICY[state], 202, 456, 19, h.TEXT, h.strong, 700, h.L, true)
	h.tx("Since " + _stamp(treaty.since), 177, 518, 18, h.TEXT, h.strong, 286)
	var due := "Eligible for review" if h.g.war.hour >= treaty.until else "Earliest review    " + _stamp(treaty.until)
	h.tx(due, 478, 518, 18, h.GOLD, h.strong, 458, h.R)
	h.para(treaty.reason, 177, 556, 758, 20, h.PALE, h.body, 1.24)
	h.rule(177, 627, 759, true)


static func _company(h, index: int, state: String) -> void:
	var patron := Service.employer(h.g)
	h.tx("THE GREY WOLVES", 177, 663, 15, h.GOLD, h.small, 271)
	var banner: String = "Independent" if patron < 0 else "Serving " + War.FACTIONS[patron]
	h.tx(banner, 459, 663, 19, h.MINT if patron >= 0 else h.TEXT, h.strong, 477, h.R)
	if patron < 0:
		var effect: String = {
			"war":"Sign with either faction and the other becomes your enemy. Its patrols can intercept you on the road.",
			"peace":"Serve either faction and you must respect the peace. You can trade with the other and defend it against bandits.",
			"alliance":"Serve either faction and the other becomes your ally. You may take orders from both and fight in their defence."
		}[state]
		h.para(effect, 177, 701, 758, 20, h.TEXT, h.body, 1.28)
		h.tx("Until you sign, your own standing determines who is hostile.", 177, 800, 18, h.MUTED, h.strong, 758)
		return
	for i in 3:
		var x := 177 + 256 * i
		h.lozenge(x + 6, 697, 5, Room.TINTS[i])
		h.tx(War.FACTIONS[i], x + 21, 703, 19, h.PALE, h.strong, 217)
		h.tx(Service.status(h.g, i), x + 21, 729, 18, Room.standing_ink(h, i), h.strong, 217)
	var pair: Array = Diplomacy.PAIRS[index]
	var effect := "Your employer is outside this pair. Its own treaties determine which banners you may aid or attack."
	if patron in pair:
		var other: String = War.FACTIONS[pair[1] if patron == pair[0] else pair[0]]
		match state:
			"war":
				effect = "%s is your enemy. You earn %d gold per field victory against its forces. Its patrols can intercept you." % [other, Service.BONUS]
			"alliance":
				effect = "%s is a protected ally. You may take its orders, trade in its towns and fight alongside its forces." % other
			"peace":
				effect = "%s is protected by the peace. Trade and defend civilians against bandits, but stay out of this faction’s wars." % other
	h.para(effect, 177, 771, 758, 19, h.TEXT, h.body, 1.23)


static func _history(h, council: Dictionary) -> void:
	h.tx("COUNCIL RECORD", 990, 348, 15, h.GOLD, h.small, 418)
	if council.news.is_empty():
		var letter := Rect2(990, 374, 433, 108)
		h.draw_texture_rect_region(LETTERS, letter, Rect2(483, 515, 1002, 250))
		h.frame(letter, h.EDGE)
		h.para("No changes have been recorded yet. The first dispatch will appear here when terms change.",
			990, 518, 428, 19, h.MUTED, h.body, 1.25)
	else:
		var count := mini(4, council.news.size())
		h.line(997, 380, 997, 380 + 94 * (count - 1), h.EDGE)
		for i in count:
			var y := 386 + 94 * i
			var news: String = council.news[i]
			var parts := news.split("   ", false, 1)
			if parts.size() == 1: parts = news.split("·", false, 1)
			var stamp := parts[0].strip_edges() if parts.size() == 2 else "Dispatch"
			var body := parts[1].strip_edges() if parts.size() == 2 else news
			h.lozenge(997, y - 6, 5, h.GOLD if i == 0 else h.BRASS)
			h.tx(stamp, 1016, y, 16, h.GOLD if i == 0 else h.MUTED, h.strong, 406)
			h.para(body, 1016, y + 23, 407, 17, h.PALE if i == 0 else h.TEXT, h.body, 1.19)
	if council.news.size() <= 2:
		h.tx("MINIMUM TERMS", 990, 606, 14, h.GOLD, h.small)
		for i in 3:
			var state: String = ["war", "peace", "alliance"][i]
			var y := 639 + 36 * i
			var hours: int = Diplomacy.MIN_HOURS[state]
			h.icon(SYMBOLS[state], 1001, y - 6, 22)
			h.tx(STATES[state], 1026, y, 18, _color(h, state), h.strong, 160)
			var wait := "%d days" % (hours / 24) if hours % 24 == 0 else "%d hours" % hours
			h.tx(wait, 1200, y, 18, h.TEXT, h.strong, 221, h.R)
	h.rule(990, 749, 433, true)
	h.tx("Next council", 990, 779, 19, h.PALE, h.strong, 199)
	h.tx(_stamp(council.next_review), 1194, 779, 18, h.GOLD, h.strong, 228, h.R)
	h.tx("A review can leave the current terms in place.", 990, 808, 17, h.MUTED, h.body, 433)
