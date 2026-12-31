extends RefCounted
## Permanent choices belong to a warrior, never to a piece of equipment.
## Weapon practice follows the weapon family across upgrades and exchanges.
const MAX_LEVEL := 12
const MAX_RANK := 5
const WEAPONS := ["sword", "axe", "bow", "spear", "dagger"]
const MILESTONES := [4, 10, 18]
const ATTRIBUTES := {
	"might": {"name":"Might", "desc":"+1 damage", "stats":{"power":1}},
	"vigor": {"name":"Vigor", "desc":"+4 current and maximum HP", "stats":{}},
	"finesse": {"name":"Finesse", "desc":"+2 accuracy, +3% armor penetration", "stats":{"skill":2, "piercing":3}},
	"agility": {"name":"Agility", "desc":"+2 defense", "stats":{"defense":2}},
	"nerve": {"name":"Nerve", "desc":"+5 morale, +2% critical chance", "stats":{"morale":5, "crit":2}},
}
# Each pair answers a question from the fighter's own history.
const ORIGINS := [
	["What did Ivar carry away from Brookstead?",
		["The villagers’ trust", "He led the families through the ford.", "+8 morale", {"morale":8}],
		["His old discipline", "He still drills before sunrise.", "+2 defense", {"defense":2}]],
	["What did Runa learn on the reindeer trails?",
		["Read the wind", "Watch the snow just above the ground.", "+4 accuracy", {"skill":4}],
		["Wait for the heart", "Let the deer turn broadside.", "+5% critical chance", {"crit":5}]],
	["Which tool did Torvald keep from the shipyard?",
		["The splitting maul", "One blow opens the grain.", "+1 damage", {"power":1}],
		["The caulking iron", "There is a seam in every hull.", "+8% armor penetration", {"piercing":8}]],
	["What does Leif remember of the wolf?",
		["His sister’s voice", "She called out and he stood his ground.", "+8 morale", {"morale":8}],
		["The first lunge", "The shoulders always give it away.", "+2 defense", {"defense":2}]],
	["What kept Signe at the west gate?",
		["Orders from home", "Her father taught her to hold a doorway.", "+2 defense", {"defense":2}],
		["A familiar face", "Her old nurse was among the refugees.", "+8 morale", {"morale":8}]],
	["How did Aslak evade the gamekeepers?",
		["A quiet step", "Few could follow him into the thickets.", "+2 defense", {"defense":2}],
		["A narrow window", "He learned to shoot between the branches.", "+4 accuracy", {"skill":4}]],
	["How did Eira cross the strait under fire?",
		["Pull harder", "She broke an oar on the final crossing.", "+1 damage", {"power":1}],
		["Read the current", "A reed adrift showed her the way.", "+4 accuracy", {"skill":4}]],
	["What saved Hallvard beneath Iron Crag?",
		["A fault in the rock", "He drove his pick through a hairline crack.", "+8% armor penetration", {"piercing":8}],
		["A miner’s ear", "He heard the timber groan and rolled clear.", "+2 defense", {"defense":2}]],
]
# A core talent opens a discipline at level 3. Each has two mutually
# exclusive finishes. Fighters can combine disciplines across the company.
const DISCIPLINES := [
	{"name":"Warden", "root":"parry", "nodes":[
		{"key":"brace", "name":"Brace", "desc":"Guard absorbs 3 extra damage."},
		{"key":"riposte", "name":"Riposte", "desc":"Melee counters deal 6 extra damage.", "stat":"might"},
		{"key":"shelter", "name":"Shield Wall", "desc":"While guarding, give adjacent allies +8 defense.", "stat":"vigor"}]},
	{"name":"Raider", "root":"stride", "nodes":[
		{"key":"ambush", "name":"Pincer", "desc":"Flanking attacks deal 3 extra damage."},
		{"key":"execute", "name":"Finisher", "desc":"+5 damage to foes at half HP or less.", "stat":"might"},
		{"key":"pursuit", "name":"Pursuit", "desc":"Recover 2 AP on a kill during your turn.", "stat":"agility"}]},
	{"name":"Hunter", "root":"eagle", "nodes":[
		{"key":"reach", "name":"Long Reach", "desc":"+2 damage from at least 2 hexes away."},
		{"key":"deadeye", "name":"Deadeye", "desc":"+5 damage when striking from higher ground.", "stat":"finesse"},
		{"key":"hamstring", "name":"Hamstring", "desc":"Special hits cost the foe 2 AP next turn. Does not stack.", "stat":"nerve"}]},
	{"name":"Captain", "root":"rally", "nodes":[
		{"key":"steadfast", "name":"Steadfast", "desc":"Take no morale loss from wounds or fallen allies."},
		{"key":"terror", "name":"Dread", "desc":"Each kill costs all surviving foes 14 extra morale.", "stat":"nerve"},
		{"key":"surgeon", "name":"Field Medic", "desc":"Heal adjacent allies for 3 HP at the start of each round.", "stat":"vigor"}]},
]


static func fresh(level: int) -> Dictionary:
	var ranks := {}
	for key in ATTRIBUTES:
		ranks[key] = 0
	var practice := {}
	for key in WEAPONS:
		practice[key] = 0
	return {"points":level + 1, "origin":-1, "ranks":ranks, "practice":practice}


static func requirement(s: Dictionary, path: Dictionary, branch: int) -> String:
	var node: Dictionary = path.nodes[branch]
	if node.key in s.traits:
		return "Learned"
	if branch == 0:
		if path.root not in s.traits:
			return "Requires the core talent"
		if s.level < 3:
			return "Requires level 3"
	else:
		if path.nodes[3 - branch].key in s.traits:
			return "Other branch chosen"
		if path.nodes[0].key not in s.traits:
			return "Requires " + path.nodes[0].name
		if s.level < 4:
			return "Requires level 4"
		if s.training.ranks[node.stat] < 2:
			return "Requires %s 2" % ATTRIBUTES[node.stat].name
	return ""


static func available(s: Dictionary) -> Array:
	var out := []
	for path in DISCIPLINES:
		for branch in 3:
			if requirement(s, path, branch).is_empty():
				out.append(path.nodes[branch])
	return out


static func validate(s: Dictionary, core: Array) -> bool:
	if s.level < 1 or s.level > MAX_LEVEL or not s.training is Dictionary:
		return false
	var t: Dictionary = s.training
	if not t.get("points") is int or t.points < 0 or t.points > s.level + 1:
		return false
	if not t.get("origin") is int or t.origin not in [-1, 0, 1]:
		return false
	if not t.get("ranks") is Dictionary or t.ranks.size() != ATTRIBUTES.size():
		return false
	var spent: int = 0
	for key in ATTRIBUTES:
		if not t.ranks.get(key) is int or t.ranks[key] < 0 or t.ranks[key] > MAX_RANK:
			return false
		spent += t.ranks[key]
	if spent + t.points != s.level + 1:
		return false
	if not t.get("practice") is Dictionary or t.practice.size() != WEAPONS.size():
		return false
	for key in WEAPONS:
		if not t.practice.get(key) is int or t.practice[key] < 0 or t.practice[key] > MILESTONES[-1]:
			return false
	# Recheck prerequisites in purchase order, including exclusive choices.
	var learned := []
	var view := {"traits":learned, "training":t, "level":s.level}
	var common := []
	for talent in core:
		common.append(talent.key)
	for key in s.traits:
		if not key is String or key in learned:
			return false
		if key not in common:
			var found := false
			for talent in available(view):
				if talent.key == key:
					found = true
					break
			if not found:
				return false
		learned.append(key)
	return true


static func train(s: Dictionary, stat: String) -> bool:
	if not ATTRIBUTES.has(stat) or s.training.points < 1 or s.training.ranks[stat] >= MAX_RANK:
		return false
	s.training.points -= 1
	s.training.ranks[stat] += 1
	# Other bonuses are derived. Apply health once so gear changes never heal.
	if stat == "vigor":
		s.max_hp += 4
		s.hp += 4
	return true


static func practice(s: Dictionary, hits: int) -> void:
	var scores: Dictionary = s.training.practice
	scores[s.weapon] = mini(MILESTONES[-1], scores[s.weapon] + clampi(hits, 0, 3))


static func apply(s: Dictionary, bonus: Dictionary) -> void:
	if not s.has("training"):
		return
	var t: Dictionary = s.training
	for key in ATTRIBUTES:
		var gains: Dictionary = ATTRIBUTES[key].stats
		for stat in gains:
			bonus[stat] += gains[stat] * t.ranks[key]
	if t.origin >= 0:
		var choice: Dictionary = ORIGINS[s.portrait][t.origin + 1][3]
		for stat in choice:
			bonus[stat] += choice[stat]
	var hits: int = t.practice[s.weapon]
	if hits >= MILESTONES[0]:
		bonus.skill += 2
	if hits >= MILESTONES[1]:
		bonus.crit += 3
	if hits >= MILESTONES[2]:
		bonus.power += 1
