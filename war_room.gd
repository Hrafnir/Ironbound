extends RefCounted
## The war room reads the same hourly snapshot as the atlas.
## Selecting a battle opens a preview without advancing the clock.
const Field = preload("res://field_orders.gd")
const War = preload("res://war.gd")
const Service = preload("res://service.gd")
const INKS := [Color("bc4135"), Color("437ebd"), Color("d39b37")]
const TINTS := [Color("ffa18a"), Color("8acfff"), Color("ffd983")]
const EMBLEMS := ["crown", "axe", "day"]
const PER_PAGE := 6


static func render(h) -> void:
	var w: Dictionary = h.g.war
	h._box(Rect2(143, 68, 1314, 764))
	h.icon("battle", 197, 110, 36)
	h.tx("War room", 233, 122, 35, h.PALE, h.title, 285)
	h.line(421, 96, 421, 126)
	h.tx("Day %d   ·   %02d:00" % [1 + w.hour / 24, w.hour % 24], 446, 118, 20, h.GOLD, h.strong, 173)
	var sieges := 0
	for siege in w.sieges:
		if siege:
			sieges += 1
	var report := "%d %s    ·    %d %s    ·    %d %s" % [
		w.battles, "battle" if w.battles == 1 else "battles",
		w.captures, "capture" if w.captures == 1 else "captures",
		sieges, "siege" if sieges == 1 else "sieges"]
	h.tx(report, 623, 117, 18, h.TEXT, h.strong, 349, h.R)
	h.button(Rect2(995, 89, 183, 43), "service", "Relations  [R]", "quill", false, true,
		"Select a banner to review relations and terms of service.", 17)
	h.button(Rect2(1190, 89, 185, 43), "diplomacy", "Diplomacy  [P]", "crown", false, true,
		"Review wars, peace agreements and alliances.", 17)
	h.rule(176, 143, 1248, true)
	for i in 3:
		_faction(h, w, i)
	h.line(885, 302, 885, 794)
	h.lozenge(885, 302, 3, h.BRASS)
	h.lozenge(885, 794, 3, h.BRASS)
	_cities(h, w)
	if h.ui.atlas.active_fronts: _fronts(h,w)
	else: _dispatches(h, w.news)


static func _faction(h, w: Dictionary, faction: int) -> void:
	var x := 176 + 421 * faction
	var r := Rect2(x, 161, 406, 118)
	var ink: Color = INKS[faction]
	var tint: Color = TINTS[faction]
	var text := standing(h.g, faction)
	var tip := "%s   ·   %s. Review relations and terms of service." % [War.FACTIONS[faction], text]
	var over: bool = h.hot(r, "service_at/%d" % faction, tip)
	h.panel(r, Color("484b3e") if over else Color("30342f"), h.NIGHT)
	h.grad(r, Color(ink, 0.32 if over else 0.23), Color.TRANSPARENT, true)
	h.frame(r, h.GOLD if over else h.EDGE, over)
	_standard(h, x + 47, 171, ink, EMBLEMS[faction])
	h.tx(War.FACTIONS[faction], x + 96, 201, 26, h.PALE, h.title, 188)
	h.icon("coin", x + 321, 192, 23)
	h.tx(w.treasury[faction], x + 337, 199, 20, h.GOLD, h.strong, 49, h.R)
	var cities := 0
	var posts := 0
	# Six wider city marks, then four small groups of regional outposts.
	var mark := x + 97
	for i in w.owners.size():
		var mine: bool = w.owners[i] == faction
		if mine:
			if i < 6:
				cities += 1
			else:
				posts += 1
		if i in [6, 16, 24, 32]:
			mark += 5
		var tile := Rect2(mark, 248, 6 if i < 6 else 4, 7)
		mark += 7 if i < 6 else 5
		h.draw_rect(tile.grow(1), h.INK)
		h.draw_rect(tile, tint if mine else Color("47453c"))
	var count := "%d %s   ·   %d %s" % [cities, "city" if cities == 1 else "cities",
		posts, "outpost" if posts == 1 else "outposts"]
	h.tx(count, x + 97, 231, 17, h.TEXT, h.strong, 160)
	h.tx(text, x + 261, 231, 17, standing_ink(h, faction), h.strong, 125, h.R)
	h.tx("%d/%d" % [cities + posts, w.owners.size()], x + 332, 257, 15, tint, h.strong, 40, h.R)
	h.icon("arrow", x + 387, 251, 17, Color.WHITE if over else h.GOLD)


static func standing(g, faction: int) -> String:
	var rank: int = g.reputation[War.FACTIONS[faction]]
	return "%s  %s" % [Service.status(g, faction), "%+d" % rank if rank else "0"]


static func standing_ink(h, faction: int) -> Color:
	if Service.hostile(h.g, faction): return h.CORAL
	if h.g.service: return h.GOLD if Service.status(h.g, faction) == "At peace" else h.MINT
	var rank: int = h.g.reputation[War.FACTIONS[faction]]
	return h.GOLD if rank == 0 else (h.MINT if rank > 0 else h.CORAL)


static func _standard(h, x: int, y: int, ink: Color, emblem: String) -> void:
	# A stitched, pointed pennant on a brass spar.
	for layer in [[0, h.BRASS], [2, ink.darkened(0.22)], [5, ink.lightened(0.28)], [6, ink]]:
		var inset: int = layer[0]
		var a: int = 30 - inset
		var b: int = y + 72 - inset
		h.draw_colored_polygon(PackedVector2Array([Vector2(x - a, y), Vector2(x + a, y),
			Vector2(x + a, b), Vector2(x, b + a * 0.66), Vector2(x - a, b)]), layer[1])
	h.grad(Rect2(x - 23, y, 46, 64), Color("0a070655"), Color.TRANSPARENT)
	h.line(x - 34, y + 1, x + 34, y + 1, h.BRASS, 3)
	h.lozenge(x - 35, y + 1, 4)
	h.lozenge(x + 35, y + 1, 4)
	h.icon(emblem, x, y + 36, 37)
	h.lozenge(x, y + 69, 4, h.GOLD)


static func _cities(h, w: Dictionary) -> void:
	h.tx("Cities", 176, 326, 26, h.PALE, h.title, 114)
	h.tx("Select to locate", 288, 325, 17, h.MUTED, h.body, 165)
	h.tx("Garrison", 463, 325, 17, h.GOLD, h.strong, 95, h.C)
	h.tx("Stores", 571, 325, 17, h.GOLD, h.strong, 88, h.C)
	h.tx("Siege", 673, 325, 17, h.GOLD, h.strong, 141, h.C)
	for site in 6:
		var y := 346 + site * 76
		var faction: int = w.owners[site]
		var tint: Color = TINTS[faction]
		var siege: Dictionary = w.sieges[site]
		var r := Rect2(176, y, 684, 67)
		var hint := "Locate %s on the map." % War.NAMES[site]
		if siege:
			hint += "   %s attacks with %d strength." % [War.FACTIONS[siege.faction], siege.strength]
		var over: bool = h.hot(r, "locate/%d" % site, hint)
		h.panel(r, Color("454c41") if over else Color("2b302c"), Color("1b201e"))
		h.grad(r, Color(INKS[faction], 0.17), Color.TRANSPARENT, true)
		h.frame(r, h.GOLD if over else h.EDGE)
		var art := Rect2(184, y + 8, 115, 51)
		h.scene_art(site, art)
		h.frame(art, h.GOLD if over else h.BRASS)
		h.tx(War.NAMES[site], 314, y + 28, 21, h.PALE, h.title, 143)
		h.lozenge(319, y + 46, 4, tint)
		h.tx(War.FACTIONS[faction], 330, y + 52, 16, tint, h.strong, 125)
		_value(h, 510, y, w.garrison[site], 120)
		_value(h, 615, y, w.stock[site], 60)
		if siege:
			var enemy: Color = TINTS[siege.faction]
			h.tx("%s  %d%%" % [War.FACTIONS[siege.faction].trim_prefix("The "), siege.progress],
				673, y + 32, 17, enemy, h.strong, 141, h.C)
			h.bar(683, y + 44, 121, 6, siege.progress, 100, enemy)
		else:
			h.tx("Clear", 673, y + 40, 18, h.MUTED, h.body, 141, h.C)
		h.icon("pin", 835, y + 34, 23, Color.WHITE if over else Color("c0baac"))


static func _value(h, x: int, y: int, value: int, limit: int) -> void:
	var low := value * 5 < limit
	h.tx(value, x - 40, y + 32, 20, h.CORAL if low else h.PALE, h.strong, 80, h.C)
	h.bar(x - 36, y + 44, 72, 6, value, limit, h.CORAL if low else h.MINT)


static func _dispatches(h, news: Array) -> void:
	var pages := maxi(1, ceili(float(news.size()) / PER_PAGE))
	var page := clampi(h.ui.atlas.news_page, 0, pages - 1)
	h.tx("Dispatches", 913, 325, 21, h.PALE, h.title, 121)
	h.button(Rect2(1036,296,119,39),"war_page","Battles  %d"%Field.active(h.g.war,h.g.march.pos).size(),"",false,true,"Choose a battle or siege to join.",17)
	h.button(Rect2(1167, 296, 92, 39), "dispatch/-1", "Newer", "", false, page > 0, "Newer dispatches", 17)
	h.tx("%d / %d" % [page + 1, pages], 1263, 322, 17, h.GOLD, h.strong, 65, h.C)
	h.button(Rect2(1332, 296, 92, 39), "dispatch/1", "Older", "", false, page + 1 < pages, "Older dispatches", 17)
	if news.is_empty():
		h.tx("No dispatches have arrived.", 913, 388, 19, h.MUTED, h.body, 500)
		return
	var first := page * PER_PAGE
	var count := mini(news.size() - first, PER_PAGE)
	h.line(921, 361, 921, 361 + 76 * (count - 1), h.EDGE)
	for row in count:
		var y := 346 + 76 * row
		var entry: String = news[first + row]
		var parts := entry.split("   ", false, 1)
		var stamp: String = parts[0] if parts.size() == 2 else "Field report"
		var text: String = parts[1] if parts.size() == 2 else entry
		var top: bool = first + row == 0
		h.lozenge(921, y + 15, 6, h.GOLD if top else h.BRASS)
		if not top:
			h.lozenge(921, y + 15, 3, h.NIGHT)
		h.tx(stamp, 942, y + 20, 16, h.GOLD if top else h.MUTED, h.strong, 470)
		_lines(h, text, y + 44)


# Reserve two baselines for each report so long names never displace a row.
static func _lines(h, text: String, y: int) -> void:
	var first := ""
	for word in text.split(" ", false):
		var more := first + " " + word if first else word
		if first and h.body.get_string_size(more, h.L, -1, 18).x > 480:
			break
		first = more
	h.tx(first, 942, y, 18, h.TEXT, h.body, 480)
	var tail := text.substr(first.length()).strip_edges()
	if tail:
		h.tx(tail, 942, y + 21, 18, h.TEXT, h.body, 480)


static func _fronts(h, w:Dictionary):
	var rows := Field.active(w,h.g.march.pos)
	var pages := maxi(1,ceili(float(rows.size())/PER_PAGE))
	var page := clampi(h.ui.atlas.news_page,0,pages-1)
	h.tx("Battles",913,325,23,h.PALE,h.title,114)
	h.button(Rect2(1036,296,119,39),"war_page","Dispatches","",false,true,"Read recent news.",17)
	h.button(Rect2(1167,296,92,39),"dispatch/-1","Prev","",false,page>0,"Previous page",17)
	h.tx("%d / %d"%[page+1,pages],1263,322,17,h.GOLD,h.strong,65,h.C)
	h.button(Rect2(1332,296,92,39),"dispatch/1","Next","",false,page+1<pages,"Next page",17)
	if rows.is_empty():
		h.icon("battle",1163,478,64)
		h.tx("No battles in progress",921,556,27,h.PALE,h.title,500,h.C)
		h.para("Let time pass on the map, or select a party and attack it directly.",959,607,415,20,h.TEXT,h.body,1.3)
	for i in mini(PER_PAGE,rows.size()-page*PER_PAGE):
		var row:Dictionary = rows[i+page*PER_PAGE]
		var y := 346+76*i
		var r := Rect2(912,y,512,67)
		var over:bool = h.hot(r,"engage/%d"%row.id,"Review the battle and choose your side.")
		h.panel(r,Color("494539") if over else Color("2b302c"),Color("191e1c"))
		h.frame(r,h.GOLD if over else h.EDGE)
		h.icon("battle",939,y+32,27)
		h.tx(row.first+"  vs  "+row.second,965,y+27,18,h.PALE,h.strong,444)
		var close:bool = row.distance<=Field.BATTLE_REACH
		var range_text := "In reach" if close else "%d steps away"%roundi(row.distance)
		h.tx(row.time+"   ·   "+range_text,965,y+53,16,h.MINT if close else h.MUTED,h.strong,285)
		h.tx("Choose side" if close else "Review",1244,y+53,16,h.GOLD,h.strong,162,h.R)
