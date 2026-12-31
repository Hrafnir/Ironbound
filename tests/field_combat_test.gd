extends SceneTree
## Autonomous allies, convoy and gate objectives, and exact tactical resumes.
const Combat = preload("res://combat.gd")
const Field = preload("res://field_orders.gd")
const War = preload("res://war.gd")


func _initialize() -> void:
	if not OS.is_debug_build() or DisplayServer.get_name() != "headless":
		quit(1)
		return
	var ok = _deployments() and _initiative() and _losses() and _objectives() and _saves() and _simulate()
	if ok:
		print("PASS  Field combat · direct attacks, both sides of clashes and sieges, autonomous allies, objectives, losses and resumes")
	quit(0 if ok else 1)


func _company(size := 4, weapon := "") -> Array:
	var members := []
	for i in size:
		var arm: String = weapon if weapon else ["sword","bow","axe","spear","sword","bow"][i]
		members.append({"id":i+31, "name":"Wolf %d" % i, "weapon":arm, "portrait":i, "level":1,
			"hp":48, "max_hp":48, "armor":14, "skill":74, "defense":10, "power":2, "morale":73})
	return members


func _mission(mode: String, ally: String, foe: String, tier := 3) -> Dictionary:
	return {"kind":"field", "mode":mode, "name":"Field test", "site":2, "seed":217, "difficulty":tier,
		"assault":mode == "siege" and foe == "garrison", "enemy_kind":foe, "ally_kind":ally,
		"enemy":-1 if foe == "garrison" else 1, "ally":-1 if ally in ["","garrison"] else 2,
		"enemy_name":"Highland Guard", "ally_name":"Stoneford Watch" if ally else "",
		"ally_strength":64 if ally else 0, "enemy_strength":20 * tier}


func _battle(mode: String, ally: String, foe: String):
	var f := Combat.new()
	f.start(_company(), _mission(mode, ally, foe))
	return f


func _operations() -> Array:
	var w := War.fresh(54)
	var ops := []
	var seen := {}
	for p in w.parties:
		if not seen.has(p.kind):
			ops.append_array(Field.choices(w, p.id, 121))
			seen[p.kind] = p.id
	var cart := War.party(w, seen.caravan)
	var outlaw := War.party(w, seen.bandit)
	cart.fight = 3
	cart.enemy = outlaw.id
	outlaw.fight = 3
	outlaw.enemy = cart.id
	ops.append_array(Field.choices(w, cart.id, 121))
	var column := War.party(w, seen.army)
	w.sieges[2] = {"leader":column.id, "progress":10, "faction":column.faction, "strength":column.strength}
	ops.append_array(Field.choices(w, -3, 121))
	ops.append(_mission("clash","army","mercenary",4))
	ops.append(_mission("clash","mercenary","army",5))
	return ops


func _deployments():
	var ops := _operations()
	assert(ops.size() == 10)
	var f := Combat.new()
	for op in ops:
		for weapon in ["", "sword", "bow"]:
			f.start(_company(6, weapon), op)
			assert(f.operation == op and f.objective == Combat.field_objective(op))
			assert(f.result.is_empty() and f.turn == 0 and not f.allies_acting)
			assert(Combat.valid_state(f.dump()), "Invalid initial deployment for " + op.name)
			assert(f.report().party.size() == 6 and f.units.size() <= 16)
			var guests := 0
			var leader := false
			for u in f.units:
				assert(f.unit_at(u.pos) == u.id and f.tiles[u.pos] != "rock")
				assert(f.is_player(u.id) == (u.id < 6))
				if f.is_player(u.id):
					assert(u.party_id == 31 + u.id)
					continue
				assert(u.portrait in [8,9,10,11] and u.party_id == -1)
				if u.team == 0:
					guests += 1
					assert(f.reachable(u.id).is_empty())
					assert(not f.preview(u.id, "guard", u.pos).ok)
					assert(not f.act(u.id, "guard", u.pos))
					for action in f.actions(u.id):
						assert(not action.enabled)
				elif u.leader:
					leader = true
			assert(leader and (guests > 0) == (op.mode != "attack"))
			if op.mode == "siege":
				assert(f.gate == Vector2i(6 if op.assault else 3, 3))
				assert(f.tiles[f.gate] == "cover")
				for y in [0,1,5,6]:
					assert(f.tiles[Vector2i(f.gate.x,y)] == "rock")
			elif "caravan" in [op.ally_kind, op.enemy_kind]:
				for x in Combat.WIDTH:
					assert(f.tiles[Vector2i(x,3)] == "plain")
	var rivalry := _mission("clash", "army", "army", 4)
	rivalry.ally_faction = 1
	rivalry.enemy_faction = 2
	f.start(_company(), rivalry)
	assert(f.units[4].leader and f.units[7].leader and f.units[4].name != f.units[7].name)
	f.start(_company(), {"kind":"hunt", "difficulty":1, "seed":54})
	assert(f.operation.is_empty() and not f.dump().has("operation") and f.gate.x == -1)
	return true


func _initiative():
	var f = _battle("clash","mercenary","army")
	var guest: Dictionary = f.units[4]
	var foe: Dictionary = f.units[7]
	assert(guest.team == 0 and foe.team == 1)
	foe.guard = true
	foe.snared = true
	f.end_turn()
	assert(f.turn == 1 and f.allies_acting and foe.guard and foe.snared)
	assert(not f.act(guest.id, "guard", guest.pos) and not f.act(0, "guard", f.units[0].pos))
	var saw_guests := false
	var saw_enemies := false
	for step in 50:
		var restored := Combat.new()
		assert(restored.restore(JSON.parse_string(JSON.stringify(f.dump()))))
		assert(restored.dump() == f.dump() and restored.events.is_empty())
		f.events.clear()
		f.enemy_step()
		restored.enemy_step()
		assert(f.dump() == restored.dump() and f.events == restored.events)
		if f.turn == 0:
			break
		assert(not f.events.is_empty())
		var actor: Dictionary = f.units[f.events[0].id]
		assert(not f.is_player(actor.id))
		if actor.team == 0:
			assert(not saw_enemies and f.allies_acting and foe.guard and foe.snared)
			saw_guests = true
		else:
			assert(saw_guests and not f.allies_acting and not foe.snared)
			saw_enemies = true
	assert(saw_guests and saw_enemies and f.turn == 0 and f.round_no == 2)
	assert(not f.allies_acting and guest.ap == guest.max_ap)
	return true


func _drop(u: Dictionary):
	u.alive = false
	u.hp = 0
	u.ap = 0


func _losses():
	var f = _battle("clash","army","mercenary")
	_drop(f.units[4])
	_drop(f.units[-1])
	f._check_end()
	assert(f.result == "" and f.report().allied_losses == 1 and f.report().enemy_losses == 1)
	for u in f.units:
		if f.is_player(u.id):
			_drop(u)
	f._check_end()
	assert(f.units[5].alive and f.result == "defeat" and f.report().party.size() == 4)
	for member in f.report().party:
		assert(member.id >= 31 and member.hp == 0)
	f = _battle("clash","army","bandit")
	for u in f.units:
		if u.team == 1:
			_drop(u)
	f._check_end()
	assert(f.result == "victory" and f.report().enemy_losses > 0 and f.report().allied_losses == 0)
	f = _battle("siege","garrison","army")
	f.retreat()
	assert(f.report().result == "retreat" and f.report().party.size() == 4)
	return true


func _pass_turn(f) -> String:
	f.end_turn()
	for i in 55:
		if f.turn == 0:
			break
		f.enemy_step()
	return f.result


func _objectives():
	for target in ["bandit", "caravan"]:
		var direct = _battle("attack", "", target)
		_drop(direct.units[4])
		direct._check_end()
		assert(direct.result == "victory" and direct.units[-1].alive)
	var f = _battle("attack", "", "caravan")
	f.round_no = Combat.CONVOY_ROUNDS
	assert(_pass_turn(f) == "defeat" and f.units[4].alive)
	f = _battle("clash", "caravan", "bandit")
	_drop(f.units[4])
	f._check_end()
	assert(f.result == "defeat" and f.units[0].alive)
	f = _battle("clash", "caravan", "bandit")
	f.round_no = Combat.HOLD_ROUNDS
	assert(_pass_turn(f) == "victory" and f.units[4].pos == Vector2i(0,3))
	f = _battle("siege","army","garrison")
	f.units[0].pos = f.gate
	f.units[0].armor = 1000
	f._check_end()
	assert(not f.result)
	assert(_pass_turn(f) == "victory" and f.units[-1].alive)
	f = _battle("siege","garrison","army")
	f.units[7].pos = f.gate
	f.units[7].armor = 1000
	f._check_end()
	assert(not f.result)
	assert(_pass_turn(f) == "defeat" and f.units[0].alive)
	f = _battle("siege","garrison","army")
	f.round_no = Combat.DEFEND_ROUNDS
	assert(_pass_turn(f) == "victory")
	return true


func _saves():
	var f = _battle("siege","army","garrison")
	f.end_turn()
	f.enemy_step()
	var pristine: Dictionary = f.dump()
	var copy := Combat.new()
	assert(copy.restore(pristine) and copy.gate == f.gate and copy.allies_acting)
	for key in ["operation","allies_acting"]:
		var bad := pristine.duplicate(true)
		bad.erase(key)
		assert(not copy.restore(bad) and copy.dump() == pristine)
	for changes in [{"mode":"attack"}, {"assault":false}, {"ally_kind":""}, {"enemy_kind":"other"}, {"site":-1}]:
		var bad := pristine.duplicate(true)
		bad.operation.merge(changes, true)
		assert(not Combat.valid_state(bad))
	var broken := pristine.duplicate(true)
	broken.units[4].leader = false
	broken.units[5].leader = true
	assert(not Combat.valid_state(broken))
	broken = pristine.duplicate(true)
	broken.units[4].party_id = 31
	assert(not Combat.valid_state(broken))
	broken = pristine.duplicate(true)
	broken.turn = 0
	assert(not Combat.valid_state(broken))
	pristine.operation.name = "Modified copy"
	assert(f.operation.name != pristine.operation.name and copy.operation == f.operation)
	return true


func _simulate():
	var samples := 8 if OS.get_cmdline_user_args().has("--balance") else 1
	var trials := _operations()
	# A first-day company need not defeat a field army. Check that a
	# trained, fully staffed company can win the same engagement.
	var veteran_trial: Dictionary = trials[0].duplicate(true)
	veteran_trial.veterans = true
	trials.append(veteran_trial)
	for op in trials:
		var veterans: bool = op.get("veterans", false)
		var wolves := _company(6 if veterans else 4)
		if veterans:
			for member in wolves:
				member.hp = 56
				member.max_hp = 56
				member.armor = 24
				member.skill = 87
				member.defense = 15
				member.power = 7
				member.traits = ["stride", "parry"]
		var wins := 0
		var rounds := 0
		for seed_value in range(1, samples + 1):
			var f := Combat.new()
			f.start(wolves, op, seed_value)
			while f.result == "" and f.round_no <= 26:
				for i in wolves.size():
					for move in 3:
						if f.result != "" or not f.units[i].alive or f.units[i].ap < 2:
							break
						var order := f._choose_order(f.units[i])
						if order.is_empty():
							break
						assert(f.act(i, order.key, order.pos))
				_pass_turn(f)
				assert(f.turn == 0 and Combat.valid_state(f.dump()))
			assert(f.result in ["victory","defeat"], "Stalemate in " + op.name)
			wins += int(f.result == "victory")
			rounds += f.round_no
		if samples > 1:
			if veterans:
				assert(wins > 0 and op.enemy_kind == "army")
			var side: String = "veterans" if veterans else op.ally_kind
			print("%s %s vs %s · wins %d/%d · %.1f rounds" % [op.mode, side, op.enemy_kind, wins, samples, float(rounds)/samples])
	return true
