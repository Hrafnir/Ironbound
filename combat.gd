extends RefCounted
## Ironbound • turn-based battles on an odd-row, point-up hex grid.
##
## start(party, mission) copies the living party. All commands use the index
## unit.id, never the persistent party_id. UI may read units, tiles, turn,
## objective, round_no, log and result directly. Send only preview(...).ok
## orders to act(). An empty result means the battle is still being fought.
## On the enemy turn, call enemy_step() once per animation until turn == 0
## or result != "". Read and clear events between commands. dump/restore
## round-trip as JSON between commands; pending animation events are transient.

const WIDTH := 10
const HEIGHT := 7
const HOLD_ROUNDS := 5
const MAX_AP := 6
const GEAR_STATS := ["crit", "ward", "piercing", "mend", "weight"]
const WEAPONS := {
	"dagger": {"attack":"Stab", "damage":8, "reach":1, "skill":"Quick thrust",
		"desc":"A swift stab between the plates. −4 damage, +75% armor penetration."},
	"sword": {"attack":"Slash", "damage":15, "reach":1, "skill":"Guarded strike",
		"desc":"+12 to hit. Take guard even on a miss."},
	"axe": {"attack":"Cleave", "damage":18, "reach":1, "skill":"Sunder armor",
		"desc":"+6 damage. Break up to 8 extra armor. −8 to hit."},
	"spear": {"attack":"Thrust", "damage":13, "reach":2, "skill":"Hook",
		"desc":"+10 to hit. On a hit, the target loses 2 AP next turn."},
	"bow": {"attack":"Shoot", "damage":12, "reach":5, "skill":"Long shot",
		"desc":"Range 6. +18 to hit. Ignores cover."}
}
const GUARD_DESC := "Enemies suffer −18 to hit and −4 damage. Melee fighters counter adjacent foes who miss."
const COST := {"attack":3, "skill":4, "guard":2}
const ENEMY_PORTRAIT := {"sword":8, "axe":9, "bow":10, "spear":11}
const ENEMY_NAMES := {"sword":"Raider", "axe":"Axeman", "bow":"Poacher", "spear":"Spearman"}
const MAPS := [
	# c = cover, h = high ground, m = mud, r = impassable rock.
	["....hh....","..c....c..","...r..m...","....mm....","...m..r...","..c....c..","....hh...."],
	["....cc....","...hh.r...","....mc....","...c..c...","....cm....","...r.hh...","....cc...."],
	["....rm....","...c.mm...","...h..h...","....cc....","...h..h...","...mm.c...","....mr...."],
	["...m..m...","..h.cr.h..","....m.....","...c..c...",".....m....","..h.rc.h..","...m..m..."],
]
# The quarries offer commanding high ground, coastal paths flood and the
# mountain gate forces an approach between rows of sharpened stakes.
const LOCAL_MAPS := {
	20:["....cc....","....rr....","...h..c...","...cc.....","...h..c...","....rr....","....cc...."],
	28:["...rrr....","...c.ch...","...hm.....","...m.mm...","....h.c...","...c..r...","...rrr...."],
	29:["...cc.h...","....h.....","....r.....","....c.h...","....r.....","....h.....","...cc.h..."],
	39:["....rr....","...cmm....","...rmmr...","..hhcc.h..","...rmmr...","...cmm....","....rr...."],
	1:["...hh.r...","...r.c....","...h..h...","....rr....","...h..h...","....c.r...","...r.hh..."],
	4:["..mm..mm..","...m..c...","....cc....","...m..m...","....hh....","...c..m...","...r..r..."],
	5:["....rr....","...c..c...","....h.....","...r..r...",".....h....","...c..c...","....rr...."],
}
const TERRAIN := {".":"plain", "h":"high", "m":"mud", "c":"cover", "r":"rock"}
const DIRECTIONS := [
	[Vector2i(-1, 0), Vector2i(1, 0), Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 1), Vector2i(0, 1)],
	[Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(1, -1), Vector2i(0, 1), Vector2i(1, 1)]
]

# The gatehouse overlooks a single covered road. The defenders always
# deploy on their own side of the wall, regardless of who hired the Wolves.
const GATEHOUSE := [
	"....m.rh..", "....m.rh..", "...c..hh..", "......c...",
	"...c..hh..", "....m.rh..", "....m.rh..",
]
const CART_ROAD := [
	"...rh..m..", "...cc..h..", "...m..c...", "..........",
	"...c..m...", "..h..cc...", "..m..hr...",
]
const FIELD_MAPS := {
	"bandit":["...hr..c..","..h..m....","....r.h...","...c..c...","...m..r...","....h.h...","..r..m...."],
	"mercenary":["...hh.....","..c..r....","....m.h...","...c..c...","...h.m....","....r..c..",".....hh..."],
	"army":["...h..h...","...c..c...","....mm....","..........","....mm....","...c..c...","...h..h..."],
}
# Slots in a detachment are drawn from the left. Slot zero is the leader.
const COMPANIES := {
	"army":{
		"weapons":["sword","spear","bow","sword","spear","bow","axe"],
		"names":["Captain","Pikeman","Longbowman","Man-at-arms","Lancer","Arbalester","Sergeant"],
		"armor":5, "accuracy":0, "hp":2, "max":7},
	"mercenary":{
		"weapons":["axe","bow","spear","sword","bow","axe","spear"],
		"names":["Free captain","Outrider","Pikeman","Duelist","Bowyer","Hewer","Veteran"],
		"armor":1, "accuracy":4, "hp":0, "max":6},
	"bandit":{
		"weapons":["axe","sword","bow","axe","bow","spear","sword"],
		"names":["Bandit chief","Footpad","Poacher","Woodcutter","Hunter","Outlaw","Brigand"],
		"armor":-3, "accuracy":-2, "hp":0, "max":6},
	"caravan":{
		"weapons":["spear","sword","bow","spear","axe","bow","sword"],
		"names":["Wagonmaster","Escort","Lookout","Drover","Teamster","Bowman","Retainer"],
		"armor":-2, "accuracy":-2, "hp":-2, "max":5},
	"garrison":{
		"weapons":["spear","bow","sword","spear","bow","sword","axe"],
		"names":["Castellan","Bowman","Gate guard","Watchman","Arbalester","Sergeant","Axeman"],
		"armor":3, "accuracy":0, "hp":1, "max":7},
}
# Two field armies can meet on the same board. Distinct ranks keep
# their casualties and orders legible in the battle log.
const ARMY_NAMES := {
	1:["Reeve","Militiaman","Huntsman","Freeman","Levyman","Fowler","Forester"],
	2:["Preceptor","Warden","Marksman","Templar","Halberdier","Crossbowman","Lay brother"],
}
const DEFEND_ROUNDS := 6
const CONVOY_ROUNDS := 7
var operation: Dictionary = {}
var allies_acting := false
var gate := Vector2i(-1, -1)
var _ai_actor := -1
var units: Array[Dictionary] = []
var tiles: Dictionary = {}
var events: Array[Dictionary] = []
var log: Array[String] = []
var turn := 0
var round_no := 1
var result := ""
var objective := ""
var kind := "hunt"
var _rng := RandomNumberGenerator.new()


static func field_objective(op: Dictionary) -> String:
	if op.mode == "siege":
		if op.assault:
			return "Hold the gate through the enemy turn or defeat the garrison"
		return "Defend for %d rounds. Retake the gate on your next turn or lose" % DEFEND_ROUNDS
	if op.ally_kind == "caravan":
		return "Keep the wagonmaster alive for %d rounds or defeat all foes" % HOLD_ROUNDS
	if op.enemy_kind == "caravan":
		return "Kill the wagonmaster before the convoy escapes after round %d" % CONVOY_ROUNDS
	if op.mode == "attack" and op.enemy_kind == "bandit":
		return "Slay the bandit chief to scatter the camp"
	return "Defeat " + op.enemy_name


func is_player(id: int) -> bool:
	return id >= 0 and id < units.size() and units[id].team == 0 and units[id].party_id >= 0


func _field_map() -> Array:
	if operation.mode == "siege":
		gate = Vector2i(6 if operation.assault else 3, 3)
		var rows := []
		for row in GATEHOUSE:
			rows.append(row if operation.assault else row.reverse())
		return rows
	if operation.enemy_kind == "caravan" or operation.ally_kind == "caravan":
		return CART_ROAD
	return FIELD_MAPS.get(operation.enemy_kind, FIELD_MAPS.army)


static func _squad_size(op: Dictionary, allied: bool) -> int:
	if allied:
		return 0 if op.ally_kind == "" else clampi(1 + int(op.ally_strength) / 22, 1, 3)
	var count := 2 + int(op.difficulty) + (0 if op.mode == "attack" else 1)
	return mini(COMPANIES[op.enemy_kind].max, count)


func _detachment(team: int) -> void:
	var allied := team == 0
	var faction: String = operation.ally_kind if allied else operation.enemy_kind
	if faction.is_empty():
		return
	var squad: Dictionary = COMPANIES[faction]
	var strength: int = operation.ally_strength if allied else operation.enemy_strength
	var tier: int = clampi(1 + strength / 22, 1, 4) if allied else operation.difficulty
	var count := _squad_size(operation, allied)
	var names: Array = squad.names
	if faction == "army":
		var banner: int = operation.get("ally_faction" if allied else "enemy_faction", -1)
		names = ARMY_NAMES.get(banner, names)
	if allied:
		_note("%s sends %d to fight beside us." % [operation.ally_name, count])
	for i in count:
		var weapon: String = squad.weapons[i]
		var hp: int = 22 + tier * 5 + mini(6, strength / 16) + squad.hp
		var armor: int = tier * 3 + squad.armor
		var skill: int = 53 + tier * 4 + squad.accuracy
		var traits: Array[String] = []
		if i == 0:
			hp += 10
			armor += 4
			skill += 3
			if faction == "army": traits.append("rally")
			if faction == "garrison": traits.append("brace")
		if weapon == "bow":
			hp -= 4
			armor -= 4
		if faction == "bandit" and weapon != "bow": traits.append("stride")
		if faction == "mercenary" and weapon == "bow": traits.append("reach")
		var rank: String = names[i]
		if allied and operation.ally_kind == operation.enemy_kind and faction != "army":
			rank = "Allied " + rank.to_lower()
		_spawn({
			"name":rank, "leader":i == 0, "weapon":weapon, "portrait":ENEMY_PORTRAIT[weapon],
			"level":tier, "hp":hp, "max_hp":hp, "armor":maxi(0, armor), "skill":skill,
			"defense":3 + tier * 2, "power":tier - 1 + (2 if i == 0 else 0),
			"morale":47 + tier * 5, "traits":traits,
		}, team, allied)


func start(party: Array, mission: Dictionary, seed_value: int = 0) -> void:
	units.clear()
	tiles.clear()
	events.clear()
	log.clear()
	round_no = 1
	turn = 0
	result = ""
	kind = mission.get("kind", "hunt")
	operation = mission.duplicate(true) if kind == "field" else {}
	allies_acting = false
	_ai_actor = -1
	gate = Vector2i(-1, -1)
	_rng.seed = seed_value if seed_value != 0 else int(mission.get("seed", 1))
	var terrain: Array = MAPS[_rng.randi_range(0, MAPS.size() - 1)]
	var site := int(mission.get("site",-1))
	if kind == "field":
		terrain = _field_map()
	elif LOCAL_MAPS.has(site):
		terrain = LOCAL_MAPS[site]
	for y in HEIGHT:
		for x in WIDTH:
			tiles[Vector2i(x, y)] = TERRAIN[terrain[y][x]]

	match kind:
		"field": objective = field_objective(operation)
		"raid": objective = "Slay the chieftain"
		"hold": objective = "Hold for %d rounds or defeat all foes" % HOLD_ROUNDS
		_: objective = "Defeat all enemies"
	if mission.has("order"): objective=mission.order
	_note(objective + ".")
	for member in party:
		if member.hp > 0 and units.size() < 6:
			_spawn(member, 0)
	if kind == "field":
		_detachment(0)
		_detachment(1)
		_check_end()
		return
	var difficulty := clampi(int(mission.get("difficulty", 1)), 1, 5)
	var weapons := ["sword", "axe", "bow", "spear", "axe", "bow"]
	# Different lines of battle, but the first opponent is always a swordsman.
	if _rng.randi_range(0, 1) == 1:
		weapons[1] = "spear"
		weapons[3] = "axe"
	# The last bell musters the household guard. An older campaign that
	# reaches Wolfscar without the bell preserves its old garrison.
	var household:bool = kind=="final" and mission.get("household",false)
	for i in clampi(mini(6,difficulty+2)+mission.get("guards",0),2,6):
		var weapon: String = weapons[i]
		var leader := i == 0 and kind in ["raid", "final"]
		var hp := 22 + 6 * difficulty + (12 if leader else 0)
		var armor := 4 * difficulty + (8 if leader else 0)
		if weapon == "bow":
			hp -= 5
			armor = maxi(0, armor - 6)
		var accuracy := 51 + difficulty*5
		var defense := 2 + difficulty*2
		var power := difficulty-1 + (3 if leader else 0)
		var name:String = ENEMY_NAMES[weapon]
		if household:
			name = "Household bowman" if weapon=="bow" else "Household guard"
			hp += 20 if leader else 10
			armor += 6
			accuracy += 6
			defense += 4
			power += 3 if leader else 2
		if mission.get("seal",false) and not leader: armor=maxi(0,armor-6)
		if weapon=="bow" and mission.get("dark",false): accuracy-=12
		_spawn({
			"name": ("Jarl" if kind == "final" else mission.get("leader","Chieftain")) if leader else name, "leader":leader,
			"weapon":weapon, "portrait":ENEMY_PORTRAIT[weapon], "level":difficulty,
			"hp":hp, "max_hp":hp, "armor":armor, "skill":accuracy,
			"defense":defense, "power":power,
			"morale":43 + difficulty * 6,
		}, 1)
	_check_end()


func _spawn(data: Dictionary, team: int, guest := false) -> void:
	var weapon: String = data.get("weapon", "dagger")
	if weapon.is_empty():
		weapon = "dagger"
	var rear := weapon == "bow"
	var rank := 0
	for friend in units:
		if friend.team == team and (friend.weapon == "bow") == rear:
			rank += 1
	var x := 1 if rear else 2
	var y: int = [3, 2, 4, 1, 5, 0, 6][rank % HEIGHT]
	var pos := Vector2i(x if team == 0 else WIDTH - 1 - x, y)
	if guest:
		# A full six-person company may already occupy every forward
		# file. Fill gaps behind them without displacing any player.
		for row in [3, 2, 4, 1, 5, 0, 6]:
			pos = Vector2i(x, row)
			if unit_at(pos) >= 0:
				pos.x = 3 - x
			if unit_at(pos) < 0:
				break
	if kind == "field" and data.get("leader", false):
		if (operation.ally_kind if guest else operation.enemy_kind) == "caravan":
			pos = Vector2i(0 if guest else WIDTH - 1, 3)
	if kind == "raid" and team == 1 and data.get("leader", false):
		pos = Vector2i(WIDTH - 1, 3)
	var capacity := clampi(int(data.get("max_ap", MAX_AP)), 4, MAX_AP)
	var unit := {
		"id":units.size(), "party_id":int(data.get("id", -1)), "name":str(data.name),
		"pos":pos, "team":team, "alive":true, "leader":bool(data.get("leader", false)),
		"weapon":weapon, "level":int(data.get("level", 1)), "portrait":int(data.portrait),
		"hp":int(data.hp), "max_hp":int(data.max_hp), "armor":int(data.armor),
		"max_armor":int(data.armor), "skill":int(data.skill), "defense":int(data.defense),
		"power":int(data.power), "morale":int(data.morale), "traits":data.get("traits", []).duplicate(),
		"ap":capacity, "max_ap":capacity, "guard":false, "snared":false, "kills":0, "hits":0,
	}
	_copy_gear(unit, data)
	units.append(unit)


# Campaign attributes already include equipment. Freeze only the remaining
# combat effects here so a resumed battle never depends on a live inventory.
func _copy_gear(unit: Dictionary, data: Dictionary) -> void:
	var fallback: String = "Belt knife" if unit.weapon == "dagger" else unit.weapon.capitalize()
	unit.weapon_name = data.get("weapon_name", fallback)
	for key in GEAR_STATS:
		unit[key] = maxi(0, int(data.get(key, 0)))
	unit.crit = mini(unit.crit, 100)
	unit.piercing = mini(unit.piercing, 100)
	unit.mend = mini(unit.mend, unit.max_hp)


func penetration(actor: Dictionary, special: bool = false) -> int:
	var bonus := 50 if "pierce" in actor.traits else 0
	if special and actor.weapon == "dagger":
		bonus += 75
	return mini(100, actor.piercing + bonus)


func order_cost(id: int, key: String) -> int:
	if key == "skill" and units[id].weapon == "dagger":
		return 2
	return COST[key]


func unit_at(p: Vector2i) -> int:
	for unit in units:
		if unit.alive and unit.pos == p:
			return unit.id
	return -1


func neighbors(p: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for offset in DIRECTIONS[p.y & 1]:
		if tiles.has(p + offset):
			cells.append(p + offset)
	return cells


func _cube(p: Vector2i) -> Vector3i:
	var x := p.x - (p.y >> 1)
	return Vector3i(x, -x - p.y, p.y)


func distance(a: Vector2i, b: Vector2i) -> int:
	var d := (_cube(a) - _cube(b)).abs()
	return maxi(d.x, maxi(d.y, d.z))


# Nudge ties consistently when a shot runs exactly along a hex edge.
func _clear_line(a: Vector2i, b: Vector2i) -> bool:
	var n := distance(a, b)
	for i in range(1, n):
		var v := Vector3(_cube(a)).lerp(Vector3(_cube(b)), i / float(n)) + Vector3(0.0001, 0.0001, -0.0002)
		var r := v.round()
		var d := (v - r).abs()
		if d.x > d.y and d.x > d.z:
			r.x = -r.y - r.z
		elif d.z > d.y:
			r.z = -r.x - r.y
		var p := Vector2i(int(r.x) + (int(r.z) >> 1), int(r.z))
		if tiles.get(p) == "rock":
			return false
	return true


func _can_act(id: int) -> bool:
	if result != "" or id < 0 or id >= units.size() or not units[id].alive:
		return false
	if kind == "field":
		return is_player(id) if turn == 0 else id == _ai_actor
	return units[id].team == turn


func _adjacent_to(p: Vector2i, team: int, exclude: int = -1) -> bool:
	for unit in units:
		if unit.team == team and unit.id != exclude and unit.alive and distance(unit.pos, p) == 1:
			return true
	return false


# Dijkstra within this unit's AP budget. Leaving a threatened hex costs
# extra. A different, longer path can therefore be cheaper than a straight one.
func reachable(id: int, previous: Dictionary = {}) -> Dictionary:
	previous.clear()
	if not _can_act(id) or units[id].ap < 2:
		return {}
	var actor := units[id]
	var start_pos: Vector2i = actor.pos
	var frontier: Array[Vector2i] = [start_pos]
	var costs := {start_pos:0}
	var swift: bool = "stride" in actor.traits
	while not frontier.is_empty():
		var current := frontier[0]
		for cell in frontier:
			if costs[cell] < costs[current]:
				current = cell
		frontier.erase(current)
		var leave := 1 if not swift and _adjacent_to(current, 1 - actor.team) else 0
		for to in neighbors(current):
			if tiles[to] == "rock" or unit_at(to) >= 0:
				continue
			var rough: bool = tiles[to] == "mud" or (tiles[to] == "high" and tiles[current] != "high")
			var cost := int(costs[current]) + leave + (3 if rough and not swift else 2)
			if cost > actor.ap or cost >= costs.get(to, MAX_AP + 1):
				continue
			previous[to] = current
			costs[to] = cost
			if not frontier.has(to):
				frontier.append(to)
	costs.erase(start_pos)
	return costs


func path_to(id: int, p: Vector2i) -> Array[Vector2i]:
	var previous := {}
	var path: Array[Vector2i] = []
	if not reachable(id, previous).has(p):
		return path
	path.append(p)
	while previous.has(p):
		p = previous[p]
		path.push_front(p)
	return path


func _guard_desc(actor: Dictionary) -> String:
	if "brace" not in actor.traits:
		return GUARD_DESC
	var reaction := "Counter adjacent misses." if actor.weapon != "bow" else ""
	if "riposte" in actor.traits and actor.weapon != "bow":
		reaction = "Counter adjacent misses for +6 damage."
	if "shelter" in actor.traits:
		reaction += " Adjacent allies gain +8 defense."
	return ("Enemies suffer −18 to hit and −7 damage. " + reaction).strip_edges()


func actions(id: int) -> Array[Dictionary]:
	var orders: Array[Dictionary] = []
	if id < 0 or id >= units.size():
		return orders
	var actor := units[id]
	var spec: Dictionary = WEAPONS[actor.weapon]
	for key in ["attack", "skill", "guard"]:
		var label := "Guard"
		var desc := _guard_desc(actor)
		if key != "guard":
			label = spec[key]
			desc = spec.desc if key == "skill" else "Damage %d · Range %d" % [spec.damage + actor.power, spec.reach]
		if key == "skill" and actor.weapon != "spear" and "hamstring" in actor.traits:
			desc += " On a hit, the target loses 2 AP next turn."
		var cost := order_cost(id, key)
		var enabled: bool = _can_act(id) and actor.ap >= cost and not (key == "guard" and actor.guard)
		orders.append({"key":key, "name":label, "desc":desc, "cost":cost, "enabled":enabled})
	return orders


func _invalid(reason: String, cost: int = 0) -> Dictionary:
	return {"ok":false, "reason":reason, "chance":0, "damage":0, "cost":cost, "desc":reason}


func preview(id: int, key: String, p: Vector2i) -> Dictionary:
	if not _can_act(id):
		return _invalid("This fighter cannot act now.")
	var actor := units[id]
	if not tiles.has(p) or tiles[p] == "rock":
		return _invalid("Impassable.")
	if key == "move":
		if unit_at(p) >= 0:
			return _invalid("That hex is occupied.")
		var cost: int = reachable(id).get(p, -1)
		if cost == -1:
			return _invalid("Out of range.")
		return {"ok":true, "reason":"", "chance":100, "damage":0, "cost":cost, "desc":"Move · %d AP" % cost}
	if not COST.has(key):
		return _invalid("Unknown order.")
	var ap_cost := order_cost(id, key)
	if actor.ap < ap_cost:
		return _invalid("Not enough AP.", ap_cost)
	if key == "guard":
		if p != actor.pos or actor.guard:
			return _invalid("Choose an ally who is not already guarding.", ap_cost)
		return {"ok":true, "reason":"", "chance":100, "damage":0, "cost":ap_cost, "desc":_guard_desc(actor)}
	var target := unit_at(p)
	if target < 0 or units[target].team == actor.team:
		return _invalid("Select an enemy.", ap_cost)
	return _attack_stats(actor, units[target], actor.pos, key)


# Nearby effects do not stack. Fallen warriors cannot lend aid.
func _supported(target: Dictionary, trait_key: String, guarding := false) -> bool:
	for ally in units:
		if ally.alive and ally.team == target.team and trait_key in ally.traits:
			if (not guarding or ally.guard) and distance(target.pos, ally.pos) == 1:
				return true
	return false


# Preview and execution share every roll modifier and armor calculation.
func _attack_stats(actor: Dictionary, target: Dictionary, origin: Vector2i, key: String) -> Dictionary:
	var spec: Dictionary = WEAPONS[actor.weapon]
	var special := key == "skill"
	var bow: bool = actor.weapon == "bow"
	var reach: int = spec.reach + (1 if bow and special else 0)
	var ap_cost := order_cost(actor.id, key)
	var dist := distance(origin, target.pos)
	if dist > reach:
		return _invalid("Out of range (max %d)." % reach, ap_cost)
	if dist > 1 and not _clear_line(origin, target.pos):
		return _invalid("Rocks block the line of sight.", ap_cost)
	var chance: int = actor.skill - target.defense
	var damage: int = spec.damage + actor.power
	var notes: Array[String] = []
	if tiles[origin] == "high" and tiles[target.pos] != "high":
		chance += 10
		notes.append("High ground +10")
		if "deadeye" in actor.traits:
			damage += 5
			notes.append("Deadeye +5 dmg")
	if dist >= 2 and "reach" in actor.traits:
		damage += 2
		notes.append("Long Reach +2 dmg")
	if "execute" in actor.traits and target.hp * 2 <= target.max_hp:
		damage += 5
		notes.append("Finisher +5 dmg")
	if _supported(target, "shelter", true):
		chance -= 8
		notes.append("Shield Wall −8")
	if bow:
		if _adjacent_to(origin, target.team):
			chance -= 25
			notes.append("Engaged −25")
		if tiles[target.pos] == "cover" and not special:
			chance -= 20
			notes.append("Cover −20")
	elif _adjacent_to(target.pos, actor.team, actor.id):
		chance += 12
		damage += 3
		notes.append("Flanking +12")
		if "ambush" in actor.traits:
			damage += 3
			notes.append("Pincer +3 dmg")
	if actor.morale >= 75:
		chance += 5
		notes.append("Morale +5")
	elif actor.morale < 35:
		chance -= 12
		damage -= 2
		notes.append("Fear −12")
	if target.guard:
		chance -= 18
		notes.append("Guard −18")
		if "brace" in target.traits:
			notes.append("Brace −3 dmg")
	if special:
		if "hamstring" in actor.traits and actor.weapon != "spear":
			notes.append("Hamstring −2 AP")
		var mod: int = {"sword":12, "axe":-8, "bow":18, "spear":10, "dagger":0}[actor.weapon]
		chance += mod
		if mod:
			notes.append("%s %+d" % [spec.skill, mod])
		if actor.weapon == "axe":
			damage += 6
		elif actor.weapon == "dagger":
			damage -= 4
	var stats := _outcomes(actor, target, damage, special)
	stats.ok = true
	stats.reason = ""
	stats.chance = clampi(chance, 10, 95)
	stats.cost = ap_cost
	if stats.piercing and target.armor:
		notes.append("Pierce %d%%" % stats.piercing)
	if stats.ward:
		notes.append("Ward −%d" % stats.ward)
	stats.desc = " · ".join(notes) if notes else "Direct attack"
	return stats


# Critical damage is calculated before Guard and Ward. The latter also
# protects against counterstrikes and attacks that bypass the armor pool.
func _outcomes(actor: Dictionary, target: Dictionary, base: int, special: bool) -> Dictionary:
	var pierce := penetration(actor, special)
	var shred := mini(8, target.armor) if special and actor.weapon == "axe" else 0
	var stats := _damage_split(target, base, pierce, shred)
	stats.crit = actor.crit
	if actor.crit:
		stats.critical = _damage_split(target, base + (base >> 1), pierce, shred)
	return stats


func _damage_split(target: Dictionary, base: int, pierce: int, shred: int) -> Dictionary:
	var reduction := 7 if "brace" in target.traits else 4
	var damage := maxi(1, base - (reduction if target.guard else 0))
	var ward := mini(target.ward, damage - 1)
	damage -= ward
	var bypass := floori(damage * pierce / 100.0)
	var absorbed := mini(damage - bypass, target.armor - shred)
	var hp_loss := mini(target.hp, damage - absorbed)
	var armor_loss := shred + absorbed
	return {
		"damage":hp_loss + armor_loss, "hp_loss":hp_loss, "armor_loss":armor_loss,
		"ward":ward, "piercing":pierce, "bypass":mini(hp_loss, mini(damage, target.armor - shred) - absorbed),
	}


func act(id: int, key: String, p: Vector2i) -> bool:
	var order := preview(id, key, p)
	if not order.ok:
		return false
	var actor := units[id]
	var old_kills: int = actor.kills
	if key == "move":
		events.append({"type":"move", "id":id, "from":actor.pos, "to":p, "path":path_to(id, p)})
		actor.pos = p
	elif key == "guard":
		_guard(actor)
	else:
		_attack(actor, units[unit_at(p)], order, key == "skill")
	actor.ap = maxi(0, actor.ap - order.cost)
	if actor.kills > old_kills and "pursuit" in actor.traits:
		actor.ap = mini(actor.max_ap, actor.ap + 2)
		_note("%s pursues the foe and regains 2 AP." % actor.name)
	_check_end()
	return true


func _guard(actor: Dictionary) -> void:
	if actor.guard:
		return
	actor.guard = true
	events.append({"type":"guard", "id":actor.id, "to":actor.pos})
	_note("%s stands guard." % actor.name)


func _attack(actor: Dictionary, target: Dictionary, order: Dictionary, special: bool) -> void:
	if _rng.randi_range(1, 100) <= order.chance:
		_hit(actor, target, order, special)
		if special and (actor.weapon == "spear" or "hamstring" in actor.traits) and target.alive:
			target.snared = true
			var effect := "hooked" if actor.weapon == "spear" else "hamstrung"
			_note("%s is %s and loses 2 AP next turn." % [target.name, effect])
	else:
		_strike_event(actor, target, 0, 0, special)
		_note("%s misses %s." % [actor.name, target.name])
		if target.guard and target.weapon != "bow" and distance(target.pos, actor.pos) == 1:
			var counter_bonus := 6 if "riposte" in target.traits else 0
			var riposte := _outcomes(target, actor, 7 + target.power + counter_bonus, false)
			_hit(target, actor, riposte, false, true)
	if special and actor.weapon == "sword" and actor.alive:
		_guard(actor)


func _strike_event(actor: Dictionary, target: Dictionary, damage: int, armor: int, special: bool, critical: bool = false) -> void:
	events.append({
		"type":"hit" if damage + armor > 0 else "miss", "id":actor.id, "target":target.id,
		"from":actor.pos, "to":target.pos, "damage":damage, "armor":armor,
		"value":damage + armor, "skill":special, "critical":critical
	})


func _hit(actor: Dictionary, target: Dictionary, outcomes: Dictionary, special: bool, counter: bool = false) -> void:
	# No extra RNG draw for unequipped fighters or legacy saves.
	var critical: bool = outcomes.crit > 0 and _rng.randi_range(1, 100) <= outcomes.crit
	var hit: Dictionary = outcomes.critical if critical else outcomes
	var damage: int = hit.hp_loss
	var armor: int = hit.armor_loss
	actor.hits = actor.get("hits", 0) + 1
	target.hp -= damage
	target.armor -= armor
	_strike_event(actor, target, damage, armor, special, critical)
	var verb := "counters" if counter else "hits"
	if hit.ward:
		_note("%s’s ward absorbs %d damage." % [target.name, hit.ward])
	if hit.bypass:
		_note("%d damage bypasses %s’s armor." % [hit.bypass, target.name])
	var impact := "Critical! " if critical else ""
	_note(impact + "%s %s %s for %d." % [actor.name, verb, target.name, damage + armor])
	if target.hp > 0:
		if damage > 0 and "steadfast" not in target.traits:
			target.morale = maxi(0, target.morale - 6)
		return
	target.alive = false
	target.ap = 0
	target.guard = false
	actor.kills += 1
	actor.morale = mini(100, actor.morale + 10)
	events.append({"type":"death", "id":target.id, "to":target.pos})
	_note("%s falls." % target.name)
	for unit in units:
		if not unit.alive:
			continue
		if unit.team == target.team:
			if "steadfast" not in unit.traits:
				unit.morale = maxi(0, unit.morale - (30 if "terror" in actor.traits else 16))
		elif "rally" in actor.traits:
			unit.morale = mini(100, unit.morale + 12)


func _note(msg: String) -> void:
	log.append(msg)
	if log.size() > 80:
		log.pop_front()


func _check_end() -> void:
	var friends := 0
	var foes := 0
	var leader_alive := false
	var escort_alive := false
	for unit in units:
		if not unit.alive:
			continue
		if unit.team == 0:
			if kind != "field" or is_player(unit.id):
				friends += 1
			elif unit.leader:
				escort_alive = true
		else:
			foes += 1
			leader_alive = leader_alive or unit.leader
	if friends == 0:
		_finish("defeat")
	elif kind == "field" and operation.ally_kind == "caravan" and not escort_alive:
		_note("The wagonmaster has fallen.")
		_finish("defeat")
	elif foes == 0 or (kind == "raid" and not leader_alive):
		_finish("victory")
	elif kind == "field" and not leader_alive:
		if operation.enemy_kind == "caravan" or (operation.mode == "attack" and operation.enemy_kind == "bandit"):
			_finish("victory")


func _finish(outcome: String) -> void:
	result = outcome
	turn = 0
	allies_acting = false
	events.append({"type":"end", "result":outcome})


func retreat() -> void:
	if result == "" and turn == 0:
		_finish("retreat")


func _begin(team: int) -> void:
	turn = team
	for unit in units:
		if team == 0 and unit.alive and unit.hp < unit.max_hp:
			var aid := 3 if _supported(unit, "surgeon") else 0
			var heal := mini(unit.mend + aid, unit.max_hp - unit.hp)
			if heal > 0:
				unit.hp += heal
				_note("%s recovers %d health." % [unit.name, heal])
				events.append({"type":"heal", "id":unit.id, "to":unit.pos, "value":heal})
		if unit.team == team and unit.alive:
			unit.guard = false
			unit.ap = unit.max_ap - (2 if unit.snared else 0)
			unit.snared = false


func end_turn() -> void:
	if turn != 0 or result != "":
		return
	if kind == "field":
		# Guests share the Wolves' round. They spend their own remaining
		# AP before enemy guards drop and enemy turn effects refresh.
		for unit in units:
			if unit.alive and unit.team == 0 and unit.party_id == -1:
				turn = 1
				allies_acting = true
				return
		if _gate_lost():
			return
	_begin(1)


func _occupies_gate(team: int) -> bool:
	var id := unit_at(gate)
	return id != -1 and units[id].team == team


func _gate_lost() -> bool:
	if kind != "field" or operation.mode != "siege" or operation.assault:
		return false
	if _occupies_gate(1):
		_note("The besiegers control the gate.")
		_finish("defeat")
	elif round_no > DEFEND_ROUNDS:
		_finish("victory")
	return result != ""


func _field_round_end() -> void:
	if operation.mode == "siege":
		if operation.assault and _occupies_gate(0):
			_note("The gate is ours.")
			_finish("victory")
		elif not operation.assault:
			if _occupies_gate(1):
				_note("Retake the gate before the enemy acts again!")
			elif round_no >= DEFEND_ROUNDS:
				_finish("victory")
	elif operation.ally_kind == "caravan" and round_no >= HOLD_ROUNDS:
		_note("The wagons have reached safety.")
		_finish("victory")
	elif operation.enemy_kind == "caravan" and round_no >= CONVOY_ROUNDS:
		_note("The convoy has slipped away.")
		_finish("defeat")


# AP, initiative phase and the random stream are sufficient to resume at
# any animation boundary. No pending command or loop cursor is implicit.
func _ai_step(guests: bool) -> bool:
	for actor in units:
		if not actor.alive or actor.ap < 2:
			continue
		if guests:
			if actor.team != 0 or actor.party_id != -1:
				continue
		elif actor.team != 1:
			continue
		_ai_actor = actor.id
		var choice := _choose_order(actor)
		var acted := not choice.is_empty() and act(actor.id, choice.key, choice.pos)
		_ai_actor = -1
		if acted:
			return true
		actor.ap = 0
	return false


func enemy_step() -> void:
	if result != "" or turn != 1:
		return
	if allies_acting:
		if _ai_step(true):
			return
		allies_acting = false
		if _gate_lost():
			return
		_begin(1)
	if _ai_step(false):
		return
	if kind == "hold" and round_no >= HOLD_ROUNDS:
		_finish("victory")
		return
	if kind == "field":
		_field_round_end()
		if result != "":
			return
	round_no += 1
	_begin(0)
	events.append({"type":"round", "value":round_no})


func _choose_order(actor: Dictionary) -> Dictionary:
	# In a raid the chieftain sends his escort into the breach first.
	# Reaching him quickly with a flanking party can still end the fight.
	if kind == "raid" and actor.leader and round_no == 1 and not _adjacent_to(actor.pos, 0):
		return {} if actor.guard else {"key":"guard", "pos":actor.pos}
	var siege: bool = kind == "field" and operation.mode == "siege"
	var wagon: bool = kind == "field" and actor.leader and (operation.ally_kind if actor.team == 0 else operation.enemy_kind) == "caravan"
	var holding: bool = siege and actor.pos == gate
	var moves := {} if wagon or holding else reachable(actor.id)
	if siege and actor.weapon != "bow" and moves.has(gate):
		return {"key":"move", "pos":gate}
	moves[actor.pos] = 0
	var best := {}
	var best_score := -INF
	var advance := actor.pos as Vector2i
	var advance_score := -INF
	for pos in moves:
		var after: int = actor.ap - moves[pos]
		var advantage := 0.0
		if tiles[pos] in ["high", "cover"]:
			advantage += 2.0
		for target in units:
			if not target.alive or target.team == actor.team:
				continue
			var dist := distance(pos, target.pos)
			var progress := advantage - dist * 6.0 - float(moves[pos]) * 0.2
			if siege and actor.weapon != "bow":
				progress -= distance(pos, gate) * 5.0
			if progress > advance_score:
				advance_score = progress
				advance = pos
			for key in ["attack", "skill"]:
				if after < order_cost(actor.id, key):
					continue
				var stats := _attack_stats(actor, target, pos, key)
				if not stats.ok:
					continue
				var utility: float = stats.damage + (30.0 if stats.hp_loss == target.hp else 0.0)
				if stats.crit:
					var crit_utility: float = stats.critical.damage + (30.0 if stats.critical.hp_loss == target.hp else 0.0)
					utility = lerpf(utility, crit_utility, stats.crit / 100.0)
				var score: float = utility * stats.chance / 100.0 + advantage
				if siege and target.pos == gate:
					score += 18.0
				if kind == "field" and target.leader and "caravan" in [operation.enemy_kind, operation.ally_kind]:
					score += 12.0
				if key == "attack" and after >= 6:
					score += 9.0
				if key == "skill" and actor.weapon == "spear" and not target.snared:
					score += 3.0
				if score > best_score:
					best_score = score
					best = {"key":key if pos == actor.pos else "move", "pos":target.pos if pos == actor.pos else pos}
	if not best.is_empty():
		return best
	if advance != actor.pos and not _adjacent_to(actor.pos, 1 - actor.team):
		return {"key":"move", "pos":advance}
	if not actor.guard:
		return {"key":"guard", "pos":actor.pos}
	return {}


func report() -> Dictionary:
	var party := []
	var allied_losses := 0
	var enemy_losses := 0
	for unit in units:
		if unit.team == 0 and (kind != "field" or is_player(unit.id)):
			party.append({"id":unit.party_id, "hp":unit.hp, "kills":unit.kills, "hits":unit.get("hits", 0)})
		elif not unit.alive:
			if unit.team == 0:
				allied_losses += 1
			else:
				enemy_losses += 1
	var summary := {"result":result, "rounds":round_no, "party":party,
		"allied_losses":allied_losses, "enemy_losses":enemy_losses}
	if kind=="field": summary.field_seed=operation.seed
	return summary


func dump() -> Dictionary:
	var grid := []
	for y in HEIGHT:
		for x in WIDTH:
			grid.append(tiles[Vector2i(x, y)])
	var roster := units.duplicate(true)
	for unit in roster:
		unit.pos = [unit.pos.x, unit.pos.y]
	var data := {
		"kind":kind, "round_no":round_no, "turn":turn, "result":result, "objective":objective,
		"rng":str(_rng.state), "units":roster, "tiles":grid, "log":log.duplicate(),
	}
	if kind == "field":
		data.operation = operation.duplicate(true)
		data.allies_acting = allies_acting
	return data


static func _valid_operation(op: Variant) -> bool:
	if not op is Dictionary or op.get("kind") != "field" or not op.get("assault") is bool:
		return false
	for key in ["mode", "name", "ally_kind", "enemy_kind", "ally_name", "enemy_name"]:
		if not op.get(key) is String:
			return false
	for key in ["site", "difficulty", "seed", "ally", "enemy", "ally_strength", "enemy_strength"]:
		if not _whole(op.get(key)):
			return false
	if op.site < 0 or op.site >= 6 or op.difficulty < 1 or op.difficulty > 5:
		return false
	if op.ally_strength < 0 or op.enemy_strength < 0 or not COMPANIES.has(op.enemy_kind):
		return false
	if op.mode == "attack":
		return op.ally_kind == "" and not op.assault and op.enemy_kind != "garrison"
	if not COMPANIES.has(op.ally_kind):
		return false
	if op.mode == "clash":
		return not op.assault and "garrison" not in [op.ally_kind, op.enemy_kind]
	if op.mode == "siege":
		return (op.enemy_kind == "garrison") == op.assault and (op.ally_kind == "garrison") != op.assault
	return false


# Deployment order is also the boundary between the persistent roster,
# temporarily attached troops and enemies. Each detachment has one leader.
static func _valid_deployment(data: Dictionary) -> bool:
	var op: Dictionary = data.operation
	var guests := _squad_size(op, true)
	var enemies := _squad_size(op, false)
	var heroes: int = data.units.size() - guests - enemies
	if heroes < 0 or heroes > 6 or (data.allies_acting and guests == 0):
		return false
	var ids := {}
	var survivor := false
	for unit in data.units:
		var index := int(unit.id)
		if index < heroes:
			if unit.team != 0 or unit.party_id < 0 or unit.portrait >= 8 or ids.has(unit.party_id) or unit.leader:
				return false
			ids[unit.party_id] = true
			survivor = survivor or unit.alive
			continue
		var allied := index < heroes + guests
		if unit.team != (0 if allied else 1) or unit.party_id != -1:
			return false
		var slot := index - heroes - (0 if allied else guests)
		var group: Dictionary = COMPANIES[op.ally_kind if allied else op.enemy_kind]
		if unit.leader != (slot == 0) or unit.weapon != group.weapons[slot]:
			return false
		if unit.portrait != ENEMY_PORTRAIT[unit.weapon]:
			return false
	return survivor or data.result == "defeat"


## Reject incomplete or out-of-bounds saves before mutating the current battle.
## JSON round-trips integers as floats while FileAccess.store_var preserves them.
static func valid_state(data: Dictionary) -> bool:
	for field in ["kind", "objective", "result", "rng"]:
		if not data.get(field) is String:
			return false
	for field in ["tiles", "units", "log"]:
		if not data.get(field) is Array:
			return false
	if data.kind not in ["hunt", "raid", "hold", "final", "field"] or not data.rng.is_valid_int():
		return false
	if data.result not in ["", "victory", "defeat", "retreat"]:
		return false
	if not _whole(data.get("turn")) or int(data.turn) not in [0, 1]:
		return false
	if not _whole(data.get("round_no")) or data.round_no < 1:
		return false
	if data.kind == "field":
		if not _valid_operation(data.get("operation")) or not data.get("allies_acting") is bool:
			return false
		if data.allies_acting and (data.turn != 1 or data.result != ""):
			return false
	elif data.has("operation") or data.has("allies_acting"):
		return false
	var limit := 16 if data.kind == "field" else 12
	if data.tiles.size() != WIDTH * HEIGHT or data.units.is_empty() or data.units.size() > limit:
		return false
	var allowed := TERRAIN.values()
	for tile in data.tiles:
		if tile not in allowed:
			return false
	for text in data.log:
		if not text is String:
			return false
	var occupied := {}
	for i in data.units.size():
		var u = data.units[i]
		if not u is Dictionary or not u.get("name") is String or not WEAPONS.has(u.get("weapon")):
			return false
		for field in ["alive", "leader", "guard", "snared"]:
			if not u.get(field) is bool:
				return false
		for field in ["id", "party_id", "team", "level", "portrait", "hp", "max_hp", "armor",
				"max_armor", "skill", "defense", "power", "morale", "ap", "max_ap", "kills"]:
			if not _whole(u.get(field)):
				return false
		if int(u.id) != i or int(u.team) not in [0, 1] or u.portrait < 0 or u.portrait >= 12:
			return false
		if u.alive != (u.hp > 0) or u.hp < 0 or u.hp > u.max_hp or u.armor < 0 or u.armor > u.max_armor:
			return false
		if u.ap < 0 or u.ap > u.max_ap or u.max_ap < 4 or u.max_ap > MAX_AP or not u.get("traits") is Array:
			return false
		for key in GEAR_STATS:
			if key in u and (not _whole(u[key]) or u[key] < 0):
				return false
		if "hits" in u and (not _whole(u.hits) or u.hits < 0):
			return false
		if not u.get("weapon_name", "") is String:
			return false
		if not u.get("pos") is Array or u.pos.size() != 2 or not _whole(u.pos[0]) or not _whole(u.pos[1]):
			return false
		var p := Vector2i(int(u.pos[0]), int(u.pos[1]))
		if p.x < 0 or p.y < 0 or p.x >= WIDTH or p.y >= HEIGHT or data.tiles[p.y * WIDTH + p.x] == "rock":
			return false
		if u.alive:
			if occupied.has(p):
				return false
			occupied[p] = true
	return data.kind != "field" or _valid_deployment(data)


static func _whole(value: Variant) -> bool:
	return value is int or (value is float and is_finite(value) and floorf(value) == value)


func restore(data: Dictionary) -> bool:
	if not valid_state(data):
		return false
	kind = data.kind
	operation = data.get("operation", {}).duplicate(true)
	for key in operation:
		if typeof(operation[key]) == TYPE_FLOAT and _whole(operation[key]):
			operation[key] = int(operation[key])
	allies_acting = data.get("allies_acting", false)
	_ai_actor = -1
	gate = Vector2i(-1, -1)
	if kind == "field" and operation.mode == "siege":
		gate = Vector2i(6 if operation.assault else 3, 3)
	round_no = int(data.round_no)
	turn = int(data.turn)
	result = data.result
	objective = data.objective
	_rng.state = int(data.rng)
	events.clear()
	log.assign(data.log)
	units.clear()
	for source in data.units:
		var unit: Dictionary = source.duplicate(true)
		unit.pos = Vector2i(int(source.pos[0]), int(source.pos[1]))
		for key in unit:
			if typeof(unit[key]) == TYPE_FLOAT:
				unit[key] = int(unit[key])
		_copy_gear(unit, unit)
		units.append(unit)
	tiles.clear()
	for y in HEIGHT:
		for x in WIDTH:
			tiles[Vector2i(x, y)] = data.tiles[y * WIDTH + x]
	return true
