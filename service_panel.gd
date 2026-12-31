extends RefCounted
## Every quotation and permission is read from the campaign. The panel never
## signs on behalf of the company, even when a term is already selected.
const Service = preload("res://service.gd")
const War = preload("res://war.gd")
const Room = preload("res://war_room.gd")
const SCENES := [0, 2, 3]
const RIGHTS := [
	"Gear prices change by 5 gold per rank.",
	"Ration prices change by 4 gold per rank.",
	"Rest heals 4 extra HP per positive rank and 4 fewer per negative rank."
]


static func render(h) -> void:
	var g = h.g
	var selected: int = h.ui.service_faction
	var patron := Service.employer(g)
	var term: int = h.ui.service_term
	var hour: int = g.war.hour
	h._box(Rect2(143, 53, 1314, 794), false)
	h.icon("quill", 196, 102, 39)
	h.tx("Under Contract", 231, 115, 36, h.PALE, h.title, 314)
	h.line(560, 86, 560, 119)
	h.tx(_stamp(hour), 586, 111, 20, h.GOLD, h.strong, 187)
	var allegiance: String = "Independent" if patron < 0 else "Serving " + War.FACTIONS[patron]
	h.tx(allegiance, 783, 111, 19, h.MINT if patron >= 0 else h.TEXT, h.strong, 202, h.C)
	h.icon("coin", 1031, 104, 24)
	h.tx("%d gold" % g.gold, 1051, 111, 19, h.GOLD, h.strong, 108)
	h.button(Rect2(1172, 80, 177, 45), "war", "War room", "battle", false, true, "Review garrisons, sieges and field battles.")
	h.button(Rect2(1379, 80, 44, 45), "back", "", "close", false, true, "Close  [Esc]")
	h.rule(176, 141, 1248, true)
	h.line(601, 166, 601, 813)
	h.lozenge(601, 166, 3, h.BRASS)
	h.lozenge(601, 813, 3, h.BRASS)
	h.tx("STANDING", 177, 182, 15, h.GOLD, h.small)
	h.tx("Select a banner", 361, 182, 18, h.MUTED, h.body, 214, h.R)
	for faction in 3:
		_card(h, faction, faction == selected)
	_rights(h)
	_banner(h, selected, patron)
	var offer := {}
	if patron < 0:
		offer = _terms(h, selected, term)
	else:
		_account(h, hour)
	_obligations(h, selected if patron < 0 else patron, patron >= 0)
	_actions(h, selected, patron, offer)


static func _stamp(hour: int) -> String:
	return "Day %d   ·   %02d:00" % [hour / 24 + 1, hour % 24]


static func _span(hours: int) -> String:
	if hours < 24: return "%d h" % hours
	if hours % 24 == 0: return "%d d" % (hours / 24)
	return "%d d %d h" % [hours / 24, hours % 24]


static func _number(rank: int) -> String:
	return "%+d" % rank if rank else "0"


static func _effect(faction: int, rank: int) -> String:
	if rank == 0: return ["Gear at base price", "Rations at base price", "Normal healing"][faction]
	match faction:
		0: return "Gear   ·   %s gold" % _number(-5 * rank)
		1: return "Rations   ·   %s gold" % _number(-4 * rank)
		_: return "Rest   ·   %s HP" % _number(4 * rank)


static func _card(h, faction: int, selected: bool) -> void:
	var y := 199 + 143 * faction
	var r := Rect2(177, y, 398, 131)
	var rank: int = h.g.reputation[War.FACTIONS[faction]]
	var ink: Color = Room.INKS[faction]
	var color := Room.standing_ink(h, faction)
	var over: bool = h.hot(r, "service_select/%d" % faction, RIGHTS[faction])
	h.panel(r, Color("3c4037") if selected or over else Color("252a27"), h.NIGHT)
	h.grad(r, Color(ink, 0.42 if selected else 0.20), Color.TRANSPARENT, true)
	h.frame(r, h.GOLD if selected or over else h.EDGE, selected)
	if selected:
		h.lozenge(575, y + 65, 7)
		h.lozenge(575, y + 65, 3, h.INK)
	Room._standard(h, 227, y + 14, ink, Room.EMBLEMS[faction])
	h.tx(War.FACTIONS[faction], 277, y + 37, 26, h.PALE, h.title, 271)
	h.tx(Room.standing(h.g, faction), 278, y + 67, 18, color, h.strong, 119)
	var effect := _effect(faction, rank)
	if rank > 0 and Service.hostile(h.g, faction): effect = "Benefits suspended"
	h.tx(effect, 402, y + 67, 17, h.TEXT, h.strong, 151, h.R)
	# Seven fixed marks retain the actual reputation when an allegiance
	# temporarily changes the diplomatic status above.
	h.tx("−3", 277, y + 106, 16, h.CORAL, h.strong, 24)
	h.tx("+3", 528, y + 106, 16, h.MINT, h.strong, 25, h.R)
	h.line(307, y + 100, 523, y + 100, h.EDGE, 2)
	h.line(415, y + 100, 415 + rank * 36, y + 100, color, 2)
	for tick in range(-3, 4):
		var x := 415 + tick * 36
		h.lozenge(x, y + 100, 9 if tick == rank else 5, color if tick == rank else h.BRASS)
		h.lozenge(x, y + 100, 5 if tick == rank else 3, h.INK)
		if tick == rank: h.lozenge(x, y + 100, 3, color)


static func _rights(h) -> void:
	h.rule(177, 641, 398, true)
	h.tx("ENEMY TERRITORY", 177, 679, 14, h.GOLD, h.small)
	h.para("Patrols can intercept the company. Fight or slip away at a cost of 4 morale.",
		177, 711, 398, 18, h.TEXT, h.body, 1.22)
	h.para("Enemy rations cost 12 extra gold. You lose access to gear, recruits and war contracts.",
		177, 768, 398, 18, h.MUTED, h.body, 1.22)


static func _banner(h, faction: int, patron: int) -> void:
	var r := Rect2(628, 166, 795, 143)
	var scene: int = SCENES[faction]
	var src := Rect2(768 * (scene % 2) + 3, 341.33 * (scene / 2) + 73, 762, 137)
	h.draw_texture_rect_region(h.SITES, r, src)
	h.grad(r, Color("0c1215df"), Color.TRANSPARENT, true)
	h.grad(r, Color.TRANSPARENT, Color("0c1215e6"))
	h.frame(r, h.BRASS)
	var tag := "FACTION   /   " + Service.status(h.g, faction).to_upper()
	h.tx(tag, 653, 202, 15, h.GOLD, h.small, 535, h.L, true)
	h.tx(War.FACTIONS[faction], 651, 251, 38, h.PALE, h.title, 525, h.L, true)
	var controlled: int = h.g.war.owners.count(faction)
	var caption := "%d holdings    ·    %d gold in the treasury" % [controlled, h.g.war.treasury[faction]]
	h.tx(caption, 654, 286, 19, h.TEXT, h.strong, 568, h.L, true)
	# The double spar marks the company’s current employer.
	var x := 1361
	if faction == patron:
		h.line(x - 39, 175, x + 39, 175, h.GOLD, 3)
		h.lozenge(x - 39, 175, 4)
		h.lozenge(x + 39, 175, 4)
	Room._standard(h, x, 182, Room.INKS[faction], Room.EMBLEMS[faction])


static func _terms(h, faction: int, term: int) -> Dictionary:
	h.tx("LENGTH OF SERVICE", 629, 346, 15, h.GOLD, h.small)
	h.tx("Sign by messenger   ·   First pay after 24 hours", 907, 346, 18, h.MUTED, h.strong, 515, h.R)
	var selected := {}
	for i in 3:
		var offer := Service.offer(h.g, faction, i)
		var x := 629 + i * 269
		var r := Rect2(x, 364, 255, 100)
		var chosen := i == term
		var hint := "Review these terms." if not offer.blocked else str(offer.blocked)
		var over: bool = h.hot(r, "term/%d" % i, hint)
		if chosen: selected = offer
		h.panel(r, Color("504735") if chosen else (Color("363e35") if over else Color("2b302c")), h.NIGHT)
		h.frame(r, h.GOLD if chosen or over else h.EDGE, chosen)
		if chosen: h.lozenge(x + 127, 364, 5, h.GOLD)
		h.tx("%d days" % offer.days, x + 17, 398, 23, h.PALE, h.title, 114)
		if offer.blocked: h.icon("lock", x + 159, 392, 19)
		h.tx("Rank %s" % _number(offer.need), x + 171, 397, 16, h.CORAL if offer.blocked else h.MUTED, h.strong, 66, h.R)
		h.icon("coin", x + 28, 431, 23)
		h.tx("%d / day" % offer.rate, x + 46, 437, 19, h.MINT, h.strong, 87)
		h.tx("%d total" % (offer.rate * offer.days), x + 132, 437, 17, h.TEXT, h.strong, 105, h.R)
	return selected


static func _account(h, hour: int) -> void:
	var s: Dictionary = h.g.service
	var left: int = maxi(0, s.end - hour)
	var next: int = mini(left, 24 - (hour - s.start) % 24)
	h.tx("IN SERVICE", 629, 346, 15, h.GOLD, h.small)
	h.tx(War.FACTIONS[s.faction], 773, 346, 20, h.PALE, h.strong, 229)
	h.tx("%s left    ·    Ends %s" % [_span(left), _stamp(s.end)], 1004, 346, 19, h.TEXT, h.strong, 418, h.R)
	h.bar(629, 364, 793, 8, hour - s.start, s.end - s.start, Room.TINTS[s.faction])
	var values := ["%d gold" % s.rate, "in %s" % _span(next), "%d gold" % s.paid, str(s.wins)]
	for i in 4:
		var x := 629 + i * 200
		if i > 0: h.line(x - 16, 393, x - 16, 458)
		h.tx(["DAILY RATE", "NEXT PAY", "TOTAL EARNED", "FIELD WINS"][i], x, 411, 14, h.GOLD, h.small, 179)
		h.tx(values[i], x, 450, 24, h.PALE, h.title, 176)


static func _obligations(h, patron: int, serving: bool) -> void:
	var rivals := PackedStringArray()
	for i in 3:
		if i != patron: rivals.append(War.FACTIONS[i])
	h.rule(629, 485, 793, true)
	h.icon("battle", 642, 514, 25)
	h.tx("Enemies" if serving else "New enemies", 664, 521, 19, h.CORAL, h.strong, 149)
	h.tx("   ·   ".join(rivals), 819, 521, 20, h.PALE, h.strong, 603, h.R)
	h.tx("You cannot fight your employer or aid either rival while in service.", 629, 557, 20, h.TEXT, h.body, 792)
	h.icon("coin", 641, 590, 24)
	h.tx("Earn %d gold for each field victory against a rival." % Service.BONUS, 665, 597, 19, h.MINT, h.strong, 748)
	h.icon("fame", 641, 622, 24)
	var honor := "Win at least once to gain 1 standing when the term ends."
	if serving and h.g.service.wins > 0: honor = "Victory secured. Complete the term for 1 standing."
	if h.g.reputation[War.FACTIONS[patron]] == 3: honor = "You already hold the highest standing with " + War.FACTIONS[patron] + "."
	h.tx(honor, 665, 629, 19, h.MINT, h.strong, 748)
	h.rule(629, 650, 793, true)


# Signing can void a promise even before the first battle.
static func _conflicts(g, faction: int) -> String:
	var count := 0
	for job in g.Contracts.signed(g):
		if job.faction != faction: count += 1
	var losses := PackedStringArray()
	if count: losses.append("%d rival %s" % [count, "order" if count == 1 else "orders"])
	if g.contacts.support:
		for party in g.war.parties:
			if party.name == g.contacts.support and party.faction >= 0 and party.faction != faction:
				losses.append("support from " + party.name)
				break
	return "Signing cancels " + " and ".join(losses) + "." if losses else ""


static func _actions(h, faction: int, patron: int, offer: Dictionary) -> void:
	var pending: String = h.ui.service_confirm
	if pending:
		_confirmation(h, pending, faction, patron, offer)
		return
	if patron >= 0 and patron != faction:
		h.tx("Your agreement with %s makes %s an enemy." % [War.FACTIONS[patron], War.FACTIONS[faction]],
			629, 687, 20, h.PALE, h.strong, 793)
		h.tx("When service ends, your standing with this faction will determine how it treats you.",
			629, 720, 19, h.MUTED, h.body, 793)
		h.button(Rect2(629, 747, 793, 62), "service_select/%d" % patron,
			"View contract with " + War.FACTIONS[patron], "quill", false, true, "Return to your employer’s terms.", 21)
		return
	if patron >= 0:
		h.tx("Leaving early costs 2 standing with %s and 8 morale." % War.FACTIONS[patron],
			629, 687, 20, h.PALE, h.strong, 793)
		var notice := "You must wait %d hours before signing another retainer." % Service.NOTICE
		if h.g.morale <= 8: notice = "The loss of morale will disband your company."
		h.tx(notice, 629, 720, 19, h.CORAL, h.body, 793)
		h.button(Rect2(629, 747, 382, 62), "back", "Return to map", "move", false, true, "Keep your agreement.", 20)
		h.button(Rect2(1027, 747, 395, 62), "break_service", "Break contract", "quill", false, true, "Review the cost of leaving early.", 20)
		return
	var debt := Service.amends_cost(h.g, faction)
	var name: String = War.FACTIONS[faction]
	var reason: String = offer.blocked
	var terms := "Serve %s for %d days   ·   %d gold in daily payments" % [name, offer.days, offer.rate * offer.days]
	h.tx(terms, 629, 687, 20, h.PALE, h.strong, 793)
	var conflicts := _conflicts(h.g, faction)
	var note := "Local recruits cost 5 gold less per friendly rank. Your daily rate stays fixed."
	if conflicts: note = conflicts
	if reason: note = reason
	if h.g.service_until > h.g.war.hour:
		note = "No new contract for %s. You may sign again on %s." % [_span(h.g.service_until - h.g.war.hour), _stamp(h.g.service_until)]
	h.tx(note, 629, 720, 19, h.CORAL if reason or conflicts else h.MUTED, h.body, 793)
	var x := 629
	if debt > 0:
		var block := Service.amends_block(h.g, faction)
		h.button(Rect2(x, 747, 382, 62), "amends", "Make amends   ·   %d gold" % debt, "coin",
			false, not block, block if block else "Restore neutral standing with " + name + ".", 20)
		x = 1027
	h.button(Rect2(x, 747, 1422 - x, 62), "sign_service", "Sign for %d days" % offer.days, "quill",
		true, not reason, reason if reason else "Review the retainer before signing.", 22)


static func _confirmation(h, pending: String, faction: int, patron: int, offer: Dictionary) -> void:
	var question := ""
	var consequence := ""
	var action := ""
	var label := ""
	match pending:
		"sign":
			question = "Serve %s for %d days at %d gold a day?" % [War.FACTIONS[faction], offer.days, offer.rate]
			consequence = _conflicts(h.g, faction)
			if not consequence: consequence = "Both rivals become enemies. Leaving early costs 2 standing and 8 morale."
			action = "sign_service"
			label = "Seal contract"
		"break":
			question = "Leave %s before your term ends?" % War.FACTIONS[patron]
			consequence = "Lose 2 standing and 8 morale. No new retainer for %d hours." % Service.NOTICE
			if h.g.morale <= 8: consequence = "Your morale will fall to zero. Breaking this contract ends the campaign."
			action = "break_service"
			label = "Confirm departure"
		"amends":
			var price := Service.amends_cost(h.g, faction)
			question = "Pay %d gold to make amends with %s?" % [price, War.FACTIONS[faction]]
			consequence = "Your standing returns to neutral. The company will have %d gold left." % (h.g.gold - price)
			action = "amends"
			label = "Pay %d gold" % price
	h.tx(question, 629, 687, 22, h.PALE, h.title, 793)
	h.tx(consequence, 629, 720, 19, h.CORAL if pending != "amends" else h.MINT, h.body, 793)
	h.button(Rect2(629, 747, 253, 62), "cancel_service", "Cancel", "", false, true, "Leave matters unchanged.", 20)
	h.button(Rect2(899, 747, 523, 62), action, label, "quill", true, true, question, 22)
