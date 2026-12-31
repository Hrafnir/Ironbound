extends SceneTree
## Run with --headless -s res://tests/progression_test.gd. Uses a private save.
const Campaign = preload("res://campaign.gd")
const P = preload("res://progression.gd")
const Armory = preload("res://armory.gd")
const Combat = preload("res://combat.gd")

var path := "user://progression-%d-%d.save" % [OS.get_process_id(), Time.get_ticks_usec()]


func _initialize() -> void:
	if not OS.is_debug_build() or DisplayServer.get_name() != "headless":
		quit(1)
		return
	_run.call_deferred()


func _run():
	var passed = _choices() and _builds() and _mastery() and _tactics() and _migration()
	if passed:
		passed = await _sheet()
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	if passed:
		print("PASS  Progression · 16 memories, 5 attributes, 4 disciplines, 12 combat talents, mastery, legacy saves and character sheet")
	quit(0 if passed else 1)


func _choices():
	var g := Campaign.new()
	for face in Campaign.PEOPLE.size():
		for i in 2:
			var fighter := g._soldier(face)
			g.roster[0] = fighter
			var initial := fighter.duplicate(true)
			g.choose_origin(fighter.id, i)
			assert(fighter.training.origin == i and fighter.training.points == 2)
			var gains: Dictionary = P.ORIGINS[face][i + 1][3]
			for stat in gains:
				assert(fighter[stat] == initial[stat] + gains[stat])
			var after := fighter.duplicate(true)
			g.choose_origin(fighter.id, 1 - i)
			assert(fighter == after)
	g.reset()
	var s: Dictionary = g.roster[0]
	g.battle = {"ongoing":true}
	g.train(s.id, "might")
	g.choose_origin(s.id, 0)
	g.battle.clear()
	g.train(s.id, "invalid")
	g.choose_origin(s.id, 42)
	assert(s.training == P.fresh(1))
	s.hp -= 6
	var hp: int = s.hp
	g.train(s.id, "vigor")
	g.train(s.id, "might")
	g.train(s.id, "might")
	assert(s.hp == hp + 4 and s.max_hp - s.hp == 6 and s.power == 2 and s.training.points == 0)
	g._experience(s, 100000)
	assert(s.level == 12 and s.points == 11 and s.training.points == 11)
	for i in 6:
		g.train(s.id, "might")
	assert(s.training.ranks.might == 5 and s.power == 6 and s.training.points == 7)
	for stat in ["finesse", "agility", "nerve"]:
		g.train(s.id, stat)
	assert(s.crit == 2 and s.piercing == 3 and s.skill == s.base.skill + 2 and s.defense == s.base.defense + 2)
	assert(s.morale == g.morale + s.base.morale + 5)
	var snapshot := s.duplicate(true)
	for i in 20:
		Armory.refresh(s, g.morale)
		g._experience(s, 30)
	assert(s == snapshot and g._valid_save(g._save_data()))
	return true


func _builds():
	for discipline in P.DISCIPLINES:
		for branch in [1, 2]:
			var g := Campaign.new()
			var s: Dictionary = g.roster[0]
			var first: String = discipline.nodes[0].key
			var node: Dictionary = discipline.nodes[branch]
			var other: Dictionary = discipline.nodes[3 - branch]
			g._experience(s, 50)
			g.learn(s.id, first)
			assert(s.traits.is_empty() and s.points == 1)
			g.learn(s.id, discipline.root)
			g._experience(s, 75)
			assert(s.level == 3 and s.points == 1)
			g.learn(s.id, first)
			assert(first in s.traits and P.requirement(s, discipline, branch) == "Requires level 4")
			g._experience(s, 100)
			g.learn(s.id, node.key)
			assert(s.points == 1)
			for i in 2:
				g.train(s.id, node.stat)
			g.learn(s.id, node.key)
			assert(s.points == 0 and node.key in s.traits)
			g._experience(s, 125)
			for i in 2:
				g.train(s.id, other.stat)
			g.learn(s.id, other.key)
			assert(s.points == 1 and other.key not in s.traits)
			assert(g.save_game(path))
			var loaded := Campaign.new()
			assert(loaded.load_game(path) and loaded.roster[0] == s)
			var bad := g._save_data().duplicate(true)
			bad.roster[0].traits.append(other.key)
			assert(not loaded._valid_save(bad))
	return true


func _mastery():
	var g := Campaign.new()
	var s: Dictionary = g.roster[0]
	var f := Combat.new()
	f.start(g.party(), g.contract(0))
	var target := f.units[g.roster.size()]
	var attacker := f.units[0]
	f._hit(attacker, target, f._outcomes(attacker, target, 5, false), false)
	assert(f.report().party[0].hits == 1)
	var data := f.dump()
	assert(f.restore(data) and f.units[0].hits == 1)
	data.units[0].erase("hits")
	assert(f.restore(data) and f.report().party[0].hits == 0)
	data.units[0].hits = -1
	assert(not f.restore(data))
	var report := f.report()
	report.result = "victory"
	report.party[0].hits = 8
	g.finish_battle(report)
	assert(s.training.practice.sword == 3 and g.roster[1].training.practice.bow == 0)
	g.event.clear()
	var base_skill: int = s.skill
	var base_power: int = s.power
	for i in 15:
		P.practice(s, 1)
		Armory.refresh(s, g.morale)
		assert(s.skill == base_skill + 2)
		assert(s.crit == (3 if i >= 6 else 0))
		assert(s.power == base_power + (1 if i == 14 else 0))
	var sword_id: int = s.gear.main.id
	var before := s.duplicate(true)
	var plan := g.preview_gear(s.id, 0, "main")
	assert(plan.ok and plan.after.skill == base_skill and plan.after.crit == 0)
	g.unequip(s.id, "main")
	assert(s == plan.after and s.weapon == "dagger" and s.power == base_power)
	g.equip(s.id, sword_id)
	assert(s == before)
	assert(g.save_game(path))
	var loaded := Campaign.new()
	assert(loaded.load_game(path) and loaded.roster[0] == before)
	return true


func _tactics():
	var g := Campaign.new()
	var f := Combat.new()
	f.start(g.party(), g.contract(0))
	for pos in f.tiles:
		f.tiles[pos] = "plain"
	var a := f.units[0]
	var friend := f.units[1]
	var b := f.units[g.roster.size()]
	var foe := f.units[g.roster.size()+1]
	a.pos = Vector2i(3, 2)
	friend.pos = Vector2i(3, 1)
	b.pos = Vector2i(4, 2)
	foe.pos = Vector2i(5, 2)
	b.hp = 40
	b.max_hp = 80
	b.armor = 0
	a.skill = 54
	var basic := f.preview(0, "attack", b.pos)
	a.traits.assign(["ambush", "execute"])
	assert(f.preview(0, "attack", b.pos).damage == basic.damage + 8)
	b.traits.append("brace")
	b.guard = true
	foe.traits.append("shelter")
	foe.guard = true
	var guarded := f.preview(0, "attack", b.pos)
	assert(guarded.damage == basic.damage + 1 and guarded.chance == basic.chance - 26)
	a.armor = 0
	b.traits.append("riposte")
	var hp: int = a.hp
	f._attack(a, b, {"chance":0}, false)
	assert(hp - a.hp == 13 + b.power)
	b.guard = false
	a.weapon = "bow"
	a.pos = Vector2i(2, 2)
	f.tiles[a.pos] = "high"
	a.traits.clear()
	var shot := f.preview(0, "skill", b.pos)
	a.traits.assign(["reach","deadeye","hamstring"])
	var aimed := f.preview(0, "skill", b.pos)
	assert(aimed.damage == shot.damage + 7)
	aimed.chance = 100
	f._attack(a, b, aimed, true)
	assert(b.snared)
	f._begin(1)
	assert(b.ap == b.max_ap - 2)
	a.pos = Vector2i(3, 2)
	friend.traits.append("surgeon")
	hp = a.hp
	f._begin(0)
	assert(a.hp == hp + 3)
	foe.traits.append("steadfast")
	hp = foe.morale
	f._hit(a, foe, f._outcomes(a, foe, foe.armor + 1, false), false)
	assert(foe.morale == hp)
	var witness := f.units[-1]
	var morale: int = witness.morale
	b.hp = 1
	a.skill = 200
	a.traits.assign(["pursuit", "terror"])
	for seed_value in range(1, 100):
		f._rng.seed = seed_value
		if f._rng.randi_range(1,100) <= 95:
			f._rng.seed = seed_value
			break
	assert(f.act(0, "attack", b.pos) and not b.alive and a.ap == a.max_ap - 1)
	assert(witness.morale == maxi(0, morale - 30) and foe.morale == hp)
	return true


func _migration():
	var g := Campaign.new()
	g._experience(g.roster[0], 125)
	g.learn(g.roster[0].id, "oak")
	var legacy := g._save_data().duplicate(true)
	for warrior in legacy.roster:
		warrior.erase("training")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_var(legacy, false)
	file.close()
	var loaded := Campaign.new()
	assert(loaded.load_game(path) and loaded.roster == g.roster)
	for key in ["points", "origin", "ranks", "practice"]:
		var bad := g._save_data().duplicate(true)
		bad.roster[0].training.erase(key)
		assert(not loaded._valid_save(bad))
	var invalid := g._save_data().duplicate(true)
	invalid.roster[0].training.ranks.might = 2
	assert(not loaded._valid_save(invalid))
	return true


func _sheet():
	var m = load("res://main.tscn").instantiate()
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	m.save_path = path
	m.muted = true
	m.mixer.mute(true)
	root.add_child(m)
	await process_frame
	var s: Dictionary = m.game.roster[0]
	m.game._experience(s, 225)
	m.command("hero/0")
	for key in ["rpg/train/vigor", "rpg/train/vigor", "rpg/origin/1", "rpg/tab/1", "learn/parry", "rpg/tab/2", "learn/brace", "learn/shelter", "rpg/tab/3", "hero/1", "rpg/tab/0"]:
		await process_frame
		await process_frame
		var found := false
		for region in m.panel.regions:
			if region.key == key and region.enabled:
				var at: Dictionary = m._area(region.rect.get_center())
				assert(at.key == key)
				found = true
				break
		assert(found, "Missing character sheet control " + key)
		m.command(key)
	assert(s.training.ranks.vigor == 2 and s.training.origin == 1)
	assert("shelter" in s.traits and m.hero == 1 and m.rpg_tab == 0)
	var saved := Campaign.new()
	assert(saved.load_game(path) and saved.roster[0] == s)
	m.queue_free()
	await process_frame
	return true
