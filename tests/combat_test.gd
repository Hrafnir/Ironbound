extends SceneTree
## Run: Godot --headless --path Ironbound -s res://tests/combat_test.gd
## Add -- --balance to simulate larger samples in addition to regression tests.

const Combat := preload("res://combat.gd")

var failures := 0


func _check(condition: bool, details: String) -> void:
	if not condition:
		failures += 1
		push_error(details)


func _party(size: int = 4, levels: int = 0) -> Array:
	var members := []
	var data := [
		["Ivar", "sword", 51, 20, 74, 13, 1, 76], ["Runa", "bow", 42, 10, 77, 7, 2, 73],
		["Torvald", "axe", 55, 14, 69, 6, 4, 78], ["Leif", "spear", 45, 12, 73, 10, 1, 67],
		["Signe", "sword", 52, 20, 76, 12, 2, 76], ["Aslak", "bow", 43, 10, 76, 8, 3, 70],
	]
	for i in size:
		var p: Array = data[i]
		# The last two recruits have had fewer battles. For a well-equipped
		# final company, assume the smiths' banner and one weapon upgrade.
		var level_boost := maxi(0, levels - (1 if i >= 4 else 0))
		var final := levels == 2
		members.append({
			"id":i + 10, "name":p[0], "weapon":p[1], "portrait":i,
			"hp":p[2] + level_boost * 2, "max_hp":p[2] + level_boost * 2,
			"armor":p[3] + (10 if final else levels * 3),
			"skill":p[4] + level_boost * 2 + (7 if level_boost else 0),
			"defense":p[5] + level_boost, "power":p[6] + levels, "morale":p[7] + 6 * levels,
			"level":1 + level_boost, "traits":["eagle", "stride"].slice(0, level_boost),
		})
	return members


func _battle(kind: String = "hunt", seed_value: int = 27):
	var f := Combat.new()
	f.start(_party(), {"name":"Trial", "difficulty":1, "kind":kind, "seed":seed_value})
	return f


func _initialize() -> void:
	_hex_and_movement()
	_attack_rules()
	_equipment()
	_gear_resume()
	_endings()
	_save()
	var sample := 48 if OS.get_cmdline_user_args().has("--balance") else 3
	for difficulty in range(1, 6):
		_simulate(difficulty, sample)
	print("Combat regression tests: ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)


func _hex_and_movement() -> void:
	var f = _battle()
	for p in f.tiles:
		for neighbor in f.neighbors(p):
			_check(f.distance(p, neighbor) == 1 and f.neighbors(neighbor).has(p), "Bad neighbor")
	_check(f.neighbors(Vector2i(5, 4)).size() == 6, "Six neighbors")
	_check(f.neighbors(Vector2i.ZERO).size() == 2, "Corner")
	_check(f.distance(Vector2i(1, 4), Vector2i(4, 6)) == 4, "Hex distance")
	_check(not f.act(0, "move", f.units[1].pos), "Can't pass through another unit")
	_check(not f.act(0, "attack", f.units[1].pos), "No friendly fire")
	_check(not f.act(6, "guard", f.units[6].pos), "Wrong team")
	_check(f.units[0].ap == 6 and f.events.is_empty(), "Rejected actions cannot mutate state")
	for seed_value in range(1, 20):
		f = _battle("hunt", seed_value)
		for who in 4:
			var costs: Dictionary = f.reachable(who)
			for cell in costs:
				var path: Array = f.path_to(who, cell)
				_check(path[0] == f.units[who].pos and path[-1] == cell, "Movement endpoints")
				var total := 0
				for step in range(1, path.size()):
					var c: Vector2i = path[step]
					var prev: Vector2i = path[step - 1]
					_check(f.distance(prev, c) == 1 and f.unit_at(c) == -1 and f.tiles[c] != "rock", "Legal steps")
					total += 3 if f.tiles[c] == "mud" or (f.tiles[c] == "high" and f.tiles[prev] != "high") else 2
				_check(total == costs[cell] and total <= 6, "Correct movement cost")
	var dest := Vector2i(3, 3)
	f.tiles[dest] = "mud"
	_check(f.reachable(0).get(dest) == 3, "Mud")
	f.units[4].pos = Vector2i(3, 4)
	_check(f.reachable(0).get(dest) == 4, "Leaving melee")
	f.units[0].traits.append("stride")
	_check(f.act(0, "move", dest) and f.units[0].ap == 4, "Swift feet")
	_check(f.events.size() == 1 and f.events[0].type == "move", "Move event")


func _attack_rules() -> void:
	var f = _battle()
	var actor: Dictionary = f.units[0]
	var bow: Dictionary = f.units[1]
	var target: Dictionary = f.units[4]
	target.pos = Vector2i(4, 3)
	f.tiles[target.pos] = "plain"
	var base: Dictionary = f.preview(1, "attack", target.pos)
	_check(base.ok and base.chance == bow.skill - target.defense, "Arrow accuracy")
	f.tiles[target.pos] = "cover"
	_check(f.preview(1, "attack", target.pos).chance == base.chance - 20, "Cover")
	_check(f.preview(1, "skill", target.pos).chance == base.chance + 18, "Long shot")
	f.tiles[Vector2i(3, 3)] = "rock"
	_check(not f.preview(1, "attack", target.pos).ok, "Line of sight")
	f.tiles[Vector2i(3, 3)] = "plain"
	_check(not f.preview(0, "attack", target.pos).ok, "Melee range")
	target.pos = Vector2i(3, 3)
	for i in [2, 3]:
		f.units[i].pos = Vector2i(0, i)
	actor.morale = 50
	base = f.preview(0, "attack", target.pos)
	_check(base.ok and base.chance == actor.skill - target.defense, "Melee accuracy")
	actor.morale = 15
	_check(f.preview(0, "attack", target.pos).chance == base.chance - 12, "Low morale")
	actor.morale = 50
	f.tiles[actor.pos] = "high"
	_check(f.preview(0, "attack", target.pos).chance == base.chance + 10, "High ground")
	f.tiles[actor.pos] = "plain"
	f.units[2].pos = Vector2i(3, 2)
	_check(f.preview(0, "attack", target.pos).chance == base.chance + 12, "Flank")
	target.guard = true
	_check(f.preview(0, "attack", target.pos).chance == base.chance + 12 - 18, "Guard")
	target.guard = false
	target.armor = 30
	_check(f.preview(0, "attack", target.pos).hp_loss == 0, "Armor absorbs")
	actor.traits.append("pierce")
	_check(f.preview(0, "attack", target.pos).hp_loss > 0, "Armor penetration")
	var chop: Dictionary = f.preview(2, "skill", target.pos)
	_check(chop.ok and chop.damage > f.preview(2, "attack", target.pos).damage, "Axe skill")
	_check(f.act(0, "skill", target.pos) and actor.guard and actor.ap == 2, "Sword parry")
	_check(not f.act(0, "guard", actor.pos), "Guard cannot stack")
	_check(not f.act(0, "attack", target.pos), "AP checks")
	for seed_value in range(1, 21):
		f = _battle("hunt", seed_value)
		f.units[4].pos = Vector2i(3, 3)
		f.units[3].skill = 100
		_check(f.act(3, "skill", f.units[4].pos), "Spear hook")
		if f.units[4].snared:
			f.end_turn()
			_check(f.units[4].ap == 4 and not f.units[4].snared, "Hook lasts one round")
			return
	_check(false, "Hook never hit")


func _equipment() -> void:
	var f := Combat.new()
	var party := _party()
	party[0].merge({"crit":100, "piercing":20, "ward":3, "mend":2, "max_ap":4,
		"weight":37, "weapon_name":"Veteran’s blade"})
	party[1].weapon = "dagger"
	party[2].weapon = "bow"
	party[2].max_ap = 5
	party[2].weight = 28
	party[3].mend = 3
	f.start(party, {"difficulty":2, "seed":47})
	var actor := f.units[0]
	var foe := f.units[4]
	var knife := f.units[1]
	_check(actor.ap == 4 and f.units[2].ap == 5, "Burden applies immediately")
	_check(actor.weapon_name == "Veteran’s blade" and knife.weapon_name == "Belt knife", "Weapon names")
	_check(f.units[2].pos.x == 1 and knife.pos.x == 2, "Deployment follows changed weapon")
	_check(f.actions(1)[1].cost == 2 and f.actions(1)[0].cost == 3, "Quick thrust costs less")
	foe.pos = Vector2i(3,3)
	knife.pos = Vector2i(3,2)
	f.tiles[foe.pos] = "plain"
	f.tiles[knife.pos] = "plain"
	foe.hp = 100
	foe.armor = 55
	foe.ward = 3
	actor.skill = 100
	actor.traits.append("pierce")
	# Ivar has +1 power, an adjacent ally, and 20% piercing from his kit.
	var info := f.preview(0, "attack", foe.pos)
	_check(info.ok and info.crit == 100 and info.piercing == 70, "Stacked penetration and crit")
	_check(info.damage == 16 and info.hp_loss == 11 and info.armor_loss == 5, "Ward and bypass")
	_check(info.critical.damage == 25 and info.critical.hp_loss == 17, "Crit before mitigation")
	_check(f.act(0, "attack", foe.pos) and f.events[0].critical, "Forced critical")
	_check(foe.hp == 100 - info.critical.hp_loss and foe.armor == 55 - info.critical.armor_loss, "Preview matches hit")
	_check(f.log.back().begins_with("Critical!"), "Combat log marks critical hits")
	actor.piercing = 60
	_check(f.penetration(actor) == 100, "Penetration capped")
	knife.ap = 2
	_check(not f.actions(1)[0].enabled and f.actions(1)[1].enabled, "Quick thrust with 2 AP")
	var jab := f.preview(1,"skill",foe.pos)
	_check(jab.ok and jab.piercing == 75 and jab.hp_loss > 0, "Quick thrust bypasses armor")
	_check(f.act(1,"skill",foe.pos) and knife.ap == 0, "Dagger AP consumed")
	actor.hp -= 1
	actor.snared = true
	f.units[3].hp = 0
	f.units[3].alive = false
	f.events.clear()
	f.end_turn()
	for u in f.units:
		if u.team:
			u.ap = 0
	f.enemy_step()
	_check(actor.hp == actor.max_hp and actor.ap == 2, "Mend caps and Hook stacks with burden")
	_check(f.units[3].hp == 0 and not f.units[3].alive, "Mend cannot revive the dead")
	_check(f.events[0].type == "heal" and f.events[0].value == 1, "Actual healing shown")
	_check(f.units[2].ap == 5, "New round respects burden")
	var reprise := f._outcomes(foe, actor, 7, false)
	_check(reprise.damage == 4 and reprise.ward == 3, "Ward reduces counterattacks")
	actor.guard = true
	_check(f._outcomes(foe, actor, 7, false).damage == 1, "Successful attack always deals a point")


func _gear_resume() -> void:
	var f := Combat.new()
	var party := _party()
	party[0].weapon = "dagger"
	party[0].merge({"crit":22, "piercing":15, "ward":2, "mend":1, "weight":32, "max_ap":5})
	f.start(party, {"difficulty":3, "seed":43})
	var snapshot := f.dump()
	var copy := Combat.new()
	_check(copy.restore(JSON.parse_string(JSON.stringify(snapshot))), "Equipped JSON resume")
	_check(copy.dump() == snapshot, "Every gear value survives a roundtrip")
	snapshot.units[0].ward = "invalid"
	_check(not copy.restore(snapshot), "Malformed gear rejected")
	# Active battles saved before inventories existed keep their original
	# combatant stats. Gear must not be reapplied from the current roster.
	f.start(_party(), {"difficulty":3, "seed":11})
	var legacy := f.dump()
	for unit in legacy.units:
		for key in Combat.GEAR_STATS:
			unit.erase(key)
		unit.erase("weapon_name")
	_check(copy.restore(legacy), "Legacy battle accepted")
	_check(copy.dump() == f.dump(), "Legacy battle receives neutral modifiers")


func _endings() -> void:
	var f = _battle("hold")
	for u in f.units:
		if u.team == 0:
			u.hp = 10000
	while f.result.is_empty() and f.round_no < 7:
		f.end_turn()
		_advance_enemies(f)
	_check(f.round_no == 5 and f.result == "victory", "Hold ends after enemy actions on round five")
	f = _battle("raid")
	f.units[4].pos = Vector2i(3, 3)
	f.units[4].hp = 1
	f.units[4].armor = 0
	f.units[0].traits.append("rally")
	for i in 4:
		f.units[i].skill = 100
		f.act(i, "attack", f.units[4].pos)
	_check(f.result == "victory" and f.units[5].alive, "Raid victory")
	_check(f.report().party[0].id == 10, "Persistent ID")
	_check(f.events.back().type == "end", "Final event")
	f = _battle()
	f.retreat()
	_check(f.report().result == "retreat" and not f.act(0, "guard", f.units[0].pos), "Retreat")
	f.start([], {"difficulty":1})
	_check(f.report().result == "defeat", "Empty party loses")


func _save() -> void:
	var f = _battle()
	f.act(0, "move", Vector2i(3, 3))
	f.end_turn()
	f.enemy_step()
	var copy := Combat.new()
	_check(copy.restore(JSON.parse_string(JSON.stringify(f.dump()))), "JSON state accepted")
	_check(copy.dump() == f.dump() and copy.events.is_empty(), "Mid-enemy-turn roundtrip")
	_advance_enemies(f)
	_advance_enemies(copy)
	_check(copy.dump() == f.dump(), "Random sequence survives load")
	_check(f.units[0].pos is Vector2i, "Export must not mutate live state")
	var bad: Dictionary = f.dump()
	bad.units[0].pos = [-1, 3]
	_check(not copy.restore(bad) and copy.dump() == f.dump(), "Reject bad position without mutating")
	bad.units[0].pos = bad.units[1].pos
	_check(not copy.restore(bad), "Reject overlap")
	_check(not copy.restore({"kind":"hunt"}), "Reject incomplete battle")


func _advance_enemies(f) -> void:
	var n := 0
	while f.result.is_empty() and f.turn == 1 and n < 25:
		f.enemy_step()
		n += 1
	_check(f.turn == 0, "Enemy phases terminate")


func _simulate(difficulty: int, sample: int) -> void:
	var deaths := 0
	var rounds := 0
	var wins := 0
	var casualties := 0
	var roster_size := mini(6, difficulty + 3)
	for seed_value in range(1, sample + 1):
		var f := Combat.new()
		var party := _party(roster_size, maxi(0, difficulty - 3))
		var kind := "final" if difficulty == 5 else "hunt"
		f.start(party, {"difficulty":difficulty, "kind":kind, "seed":seed_value})
		while f.result == "" and f.round_no <= 30:
			for i in roster_size:
				for step in 3:
					if f.result != "" or not f.units[i].alive or f.units[i].ap < 2:
						break
					var order: Dictionary = f._choose_order(f.units[i])
					if order.is_empty():
						break
					_check(f.act(i, order.key, order.pos), "Simulated action must be legal")
			f.end_turn()
			_advance_enemies(f)
		_check(f.result != "", "Simulation failed to end: difficulty=%d seed=%d" % [difficulty, seed_value])
		rounds += f.round_no
		wins += 1 if f.result == "victory" else 0
		for unit in f.units:
			_check(unit.hp >= 0 and unit.armor >= 0 and unit.ap >= 0, "No negative stats")
			_check(unit.alive == (unit.hp > 0), "Alive flag")
			if unit.team == 0 and not unit.alive:
				deaths += 1
			if unit.team == 0 and unit.hp < unit.max_hp:
				casualties += 1
	print("Tier %d: wins %d/%d, avg rounds %.1f, down %.2f, wounded %.2f" % [
		difficulty, wins, sample, float(rounds) / sample, float(deaths) / sample, float(casualties) / sample])
	if difficulty == 1:
		_check(wins >= sample * 0.95, "Opening mission is too punishing.")
