extends RefCounted
## Modal drawn into the existing dialog layer, sharing its fonts and hit testing.
const P = preload("res://progression.gd")
const Campaign = preload("res://campaign.gd")
const Combat = preload("res://combat.gd")
const GREEN := Color("31453b")
const SLATE := Color("282e2a")


static func render(h) -> void:
	var s: Dictionary = h.g.roster[h.ui.hero]
	h._box(Rect2(152, 76, 1296, 750))
	h.tx("THE GREY WOLVES", 185, 125, 17, h.GOLD, h.small, 195)
	h.button(Rect2(389, 98, 170, 44), "inventory", "Inventory  [ I ]", "armor", false, true, "Equip " + s.name, 17)
	for i in h.g.roster.size():
		var other: Dictionary = h.g.roster[i]
		var r := Rect2(608 + i * 63, 94, 50, 50)
		var over: bool = h.hot(r, "hero/%d" % i, other.name)
		h.portrait(other.portrait, r)
		h.frame(r, h.GOLD if over or s == other else h.EDGE, s == other)
		if other.points or other.training.points or other.training.origin < 0:
			h.icon("star", r.end.x, r.position.y + 4, 18)
	h.coins(1213, 126, h.g.gold)
	h.rule(183, 157, 1234, true)
	h.line(478, 179, 478, 798)
	_profile(h, s)
	var tab: int = h.ui.rpg_tab
	var learn: String = "  ·  %d" % s.points if s.points else ""
	var train: String = "  ·  %d" % s.training.points if s.training.points else ""
	if s.training.origin == -1:
		train += "  ✦" if h.strong.has_char(0x2726) else "  +"
	var tabs := ["Training" + train, "Talents" + learn, "Disciplines", "Weapon mastery"]
	for i in tabs.size():
		var r := Rect2(503 + 231 * i, 177, 219, 45)
		h.button(r, "rpg/tab/%d" % i, tabs[i], ["book","star","battle","sword"][i], tab == i, true, "", 18)
	match tab:
		0: _training(h, s)
		1: _talents(h, s)
		2: _paths(h, s)
		3: _practice(h, s)
	h.rule(503, 681, 912, true)
	_upgrades(h, s)


static func _profile(h, s: Dictionary) -> void:
	var face := Rect2(223, 182, 204, 204)
	h.portrait(s.portrait, face)
	h.frame(face, h.GOLD, true)
	h.tx(s.name, 180, 423, 32, h.PALE, h.title, 290, h.C)
	h.tx("%s   ·   %s" % [s.background, h.ROLE[s.weapon]], 180, 450, 17, h.GOLD, h.strong, 290, h.C)
	h.tx("Level %d" % s.level, 190, 484, 18, h.PALE, h.strong)
	var progress := "%d / %d XP" % [s.xp, s.xp_next] if s.level < P.MAX_LEVEL else "Maximum level"
	h.tx(progress, 280, 484, 17, h.MUTED, h.strong, 178, h.R)
	h.bar(190, 496, 268, 6, s.xp if s.level < P.MAX_LEVEL else s.xp_next, s.xp_next, h.GOLD)
	var values := [
		["hp","Health","%d / %d" % [s.hp, s.max_hp]], ["armor","Armor",s.armor],
		["morale","Morale",s.morale], ["cover","Defense",s.defense],
		["sword","Accuracy",s.skill], ["battle","Damage",Combat.WEAPONS[s.weapon].damage + s.power],
		["star","Critical","%d%%" % s.crit], ["move","Action points",s.max_ap]]
	for i in values.size():
		var x := 190 + 142 * (i % 2)
		var y := 532 + 48 * (i / 2)
		h.icon(values[i][0], x + 10, y + 3, 21)
		h.tx(values[i][1], x + 27, y, 16, h.MUTED, h.strong, 106)
		h.tx(values[i][2], x + 27, y + 21, 19, h.PALE, h.strong, 104)
	h.rule(189, 715, 268)
	h.tx(("%d kill" if s.kills == 1 else "%d kills") % s.kills + "   ·   %d gold/day" % s.wage, 180, 748, 17, h.TEXT, h.strong, 290, h.C)
	h.tx("Scarred · Next fall is fatal" if s.scars else "No lasting wounds", 180, 782, 17, h.CORAL if s.scars else h.MINT, h.strong, 290, h.C)


static func _upgrades(h, s: Dictionary) -> void:
	for i in 2:
		var slot: String = ["weapon", "armor"][i]
		var price: int = h.g.upgrade_cost(s.id, slot)
		var x := 503 + i * 470
		var item: String = s.weapon_name if i == 0 else s.gear.get("body", {}).get("name", "No armor")
		var tier: int = s[slot + "_level"]
		var gain := ("+2 damage" if i == 0 else "+5 armor") if price else "Max tier"
		h.icon(s.weapon if i == 0 else slot, x + 16, 752, 30)
		h.tx(item, x + 42, 742, 19, h.PALE, h.strong, 197)
		h.tx("Tier %d   ·   %s" % [tier, gain] if tier else "Empty slot", x + 42, 771, 16, h.MUTED, h.body, 197)
		var label := "Upgrade  ·  %d gold" % price if price else ("Max tier" if tier else "No item")
		h.button(Rect2(x + 250, 724, 190, 54), "upgrade/" + slot, label, "", false, price > 0 and h.g.gold >= price, "Not enough gold." if h.g.gold < price else "", 17)


static func _training(h, s: Dictionary) -> void:
	var t: Dictionary = s.training
	h.tx("Attributes", 503, 267, 25, h.PALE, h.title)
	h.tx("%d unspent" % t.points, 720, 266, 18, h.GOLD if t.points else h.MUTED, h.strong, 212, h.R)
	h.line(953, 249, 953, 652)
	var i := 0
	for key in P.ATTRIBUTES:
		var stat: Dictionary = P.ATTRIBUTES[key]
		var y := 286 + i * 68
		var rank: int = t.ranks[key]
		h.rule(503, y, 429)
		h.tx(stat.name, 504, y + 25, 19, h.PALE, h.strong, 144)
		h.tx(stat.desc, 504, y + 51, 16, h.TEXT, h.body, 356)
		for j in P.MAX_RANK:
			h.lozenge(704 + 24 * j, y + 20, 6, h.GOLD if j < rank else h.EDGE)
		h.tx("%d/%d" % [rank, P.MAX_RANK], 812, y + 26, 16, h.MUTED, h.strong, 48, h.R)
		var can: bool = rank < P.MAX_RANK and t.points > 0
		var tip: String = "Spend 1 point on " + stat.name + " permanently." if can else ("Maximum rank" if rank == P.MAX_RANK else "No attribute points left.")
		h.button(Rect2(880, y + 10, 51, 47), "rpg/train/" + key, "", "plus" if rank < P.MAX_RANK else "star", false, can, tip)
		i += 1
	h.tx("Gain one attribute point and one talent point per level." if s.level < P.MAX_LEVEL else "Maximum level reached.", 504, 651, 16, h.MUTED, h.body, 427)
	var story: Array = P.ORIGINS[s.portrait]
	h.tx("A memory", 978, 267, 25, h.PALE, h.title)
	h.tx("CHOOSE ONE" if t.origin < 0 else "REMEMBERED", 1171, 265, 15, h.GOLD if t.origin < 0 else h.MINT, h.small, 240, h.R)
	h.para(s.bio, 978, 299, 429, 17, h.TEXT, h.body, 1.18)
	h.tx(story[0], 978, 376, 18, h.GOLD, h.strong, 432)
	for n in 2:
		var entry: Array = story[n + 1]
		var r := Rect2(976, 395 + n * 119, 439, 106)
		var chosen: bool = t.origin == n
		var can: bool = t.origin < 0
		var over: bool = h.hot(r, "rpg/origin/%d" % n, "Choose this memory permanently." if can else "This choice is final.", can)
		h.panel(r, GREEN if chosen or over else SLATE, h.NIGHT)
		h.frame(r, h.GOLD if can or chosen else h.EDGE, chosen)
		h.tx(entry[0], 993, r.position.y + 28, 19, h.PALE if can or chosen else h.MUTED, h.strong, 360)
		h.icon("star" if chosen else ("plus" if can else "lock"), 1384, r.position.y + 26, 20)
		h.tx(entry[1], 993, r.position.y + 57, 16, h.TEXT, h.body, 402)
		h.tx(entry[2], 993, r.position.y + 87, 17, h.MINT if chosen else (h.GOLD if can else h.MUTED), h.strong, 400)
	h.tx("A memory is permanent and costs no points.", 978, 651, 16, h.MUTED, h.body, 428)


static func _talents(h, s: Dictionary) -> void:
	h.tx("Core talents", 503, 266, 25, h.PALE, h.title)
	h.tx(_talent_status(s), 770, 265, 17, h.GOLD, h.strong, 643, h.R)
	for i in Campaign.TALENTS.size():
		var t: Dictionary = Campaign.TALENTS[i]
		var r := Rect2(503 + 309 * (i % 3), 289 + 167 * (i / 3), 294, 151)
		var learned: bool = t.key in s.traits
		var can: bool = not learned and s.points > 0
		var tip := "Learned" if learned else ("Spend one talent point." if can else "Requires one talent point.")
		var over: bool = h.hot(r, "learn/" + t.key, tip, can)
		h.panel(r, GREEN if over or learned else SLATE, h.NIGHT)
		h.frame(r, h.GOLD if over or can else h.EDGE, learned)
		var x := r.position.x + 17
		var y := r.position.y
		h.tx(t.name, x, y + 33, 22, h.MINT if learned else h.PALE, h.title, 212)
		if learned or can:
			h.icon("star" if learned else "plus", r.end.x - 25, y + 25, 21)
		h.para(t.desc, x, y + 63, 260, 17, h.TEXT, h.body, 1.18)
		var label := "Learned" if learned else "Core talent"
		for path in P.DISCIPLINES:
			if path.root == t.key:
				label = "Opens " + path.name + " at level 3"
		h.tx(label, x, y + 130, 16, h.GOLD if can or learned else h.MUTED, h.strong, 255)
	h.tx("Spend talent points here or save them for a discipline. All choices are permanent.", 503, 650, 17, h.MUTED, h.body, 908)


static func _talent_status(s: Dictionary) -> String:
	return ("1 talent point available" if s.points == 1 else "%d talent points available" % s.points) if s.points or s.level >= P.MAX_LEVEL else "Next talent point at level %d" % (s.level + 1)


static func _paths(h, s: Dictionary) -> void:
	h.tx("Disciplines", 503, 264, 25, h.PALE, h.title)
	h.tx(_talent_status(s), 760, 263, 17, h.GOLD, h.strong, 654, h.R)
	h.tx("Learn the first talent at level 3, then choose one of its two branches at level 4. Each costs one talent point.", 503, 292, 16, h.TEXT, h.body, 912)
	for i in P.DISCIPLINES.size():
		var path: Dictionary = P.DISCIPLINES[i]
		var y := 307 + 91 * i
		var root := ""
		for core in Campaign.TALENTS:
			if core.key == path.root:
				root = core.name
		h.tx(path.name, 503, y + 28, 19, h.PALE, h.title, 113)
		h.tx(root, 503, y + 56, 16, h.MINT if path.root in s.traits else h.GOLD, h.strong, 115)
		h.line(619, y + 41, 1410, y + 41, h.BRASS, 2)
		for j in 3:
			var node: Dictionary = path.nodes[j]
			var r := Rect2(629 + j * 267, y, 252, 82)
			var req := P.requirement(s, path, j)
			var learned := req == "Learned"
			var can: bool = s.points > 0 and req.is_empty()
			var cost: String = "Level 3 · " + root if j == 0 else "Level 4 · %s 2" % P.ATTRIBUTES[node.stat].name
			if req == "Requires the core talent":
				req = "Requires " + root
			var tip := req if req else ("Spend one talent point." if can else "Requires one talent point.")
			var over: bool = h.hot(r, "learn/" + node.key, tip + "  ·  " + node.desc, can)
			h.panel(r, GREEN if over or learned else SLATE, h.NIGHT)
			h.frame(r, h.GOLD if over or can else h.EDGE)
			var x := r.position.x + 10
			h.tx(node.name, x, y + 22, 17, h.MINT if learned else h.PALE, h.strong, 113)
			var hint: String = "Learned" if learned else ("Closed" if req == "Other branch chosen" else cost)
			h.tx(hint, x + 115, y + 21, 14, h.MINT if learned else (h.GOLD if req.is_empty() else h.MUTED), h.strong, 115, h.R)
			h.para(node.desc, x, y + 46, 232, 15, h.TEXT, h.body, 1.15)


static func _practice(h, s: Dictionary) -> void:
	h.tx("Weapon mastery", 503, 267, 25, h.PALE, h.title)
	h.tx("Equipped   ·   " + s.weapon_name, 811, 265, 17, h.GOLD, h.strong, 602, h.R)
	h.tx("Each hit in a victory earns one mark, up to three per battle. Bonuses apply only while using that weapon type.", 503, 300, 17, h.TEXT, h.body, 910)
	for n in 3:
		h.tx(["+2 accuracy", "+3% critical chance", "+1 damage"][n], 734 + 230 * n, 347, 17, h.GOLD, h.strong, 218, h.C)
	for i in P.WEAPONS.size():
		var weapon: String = P.WEAPONS[i]
		var score: int = s.training.practice[weapon]
		var y := 362 + i * 55
		h.rule(503, y, 908)
		h.icon(weapon, 524, y + 29, 25)
		h.tx(h.WEAPON[weapon], 548, y + 34, 18, h.MINT if weapon == s.weapon else h.TEXT, h.strong, 104)
		h.tx("%d / %d" % [score, P.MILESTONES[-1]], 654, y + 34, 16, h.PALE, h.strong, 66, h.R)
		for n in 3:
			var high: int = P.MILESTONES[n]
			var low: int = P.MILESTONES[n - 1] if n > 0 else 0
			var x := 746 + 230 * n
			h.bar(x, y + 25, 144, 8, mini(score, high) - low, high - low, h.MINT if score >= high else h.GOLD)
			h.tx("Earned" if score >= high else str(high), x + 149, y + 34, 15, h.MINT if score >= high else h.MUTED, h.strong, 52, h.R)
	h.tx("Bonuses accumulate at 4, 10 and 18 marks. Progress stays with the warrior when weapons change.", 503, 658, 16, h.MUTED, h.body, 905)
