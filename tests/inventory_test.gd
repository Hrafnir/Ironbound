extends SceneTree
## godot --headless --path Ironbound -s res://tests/inventory_test.gd
const Campaign = preload("res://campaign.gd")
const Armory = preload("res://armory.gd")
const Catalog = preload("res://catalog.gd")
const Combat = preload("res://combat.gd")

var path := "user://inventory-test-%d-%d.save" % [OS.get_process_id(), Time.get_ticks_usec()]


func _init() -> void:
	if not OS.is_debug_build() or DisplayServer.get_name() != "headless":
		quit(1)
		return
	var passed = _starter() and _transfers() and _upgrades() and _trade() and _loot()
	passed = passed and _battle_stats() and _migration() and _validation()
	passed = passed and _sets() and _discovery()
	passed = passed and _relic_pairs() and _postgame()
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--legacy="):
			passed = passed and _legacy_file(argument.trim_prefix("--legacy="))
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	if passed:
		print("PASS  Inventory · %d items, 12 relics, 6 sets, 16 slots, transfers, growth, trade, loot, recovery, combat, v1 migration, validation, postgame" % Catalog.GEAR.size())
	quit(0 if passed else 1)


func _report(g, outcome: String, down: Array = []) -> Dictionary:
	var party := []
	for s in g.roster:
		party.append({"id":s.id, "hp":0 if s.id in down else s.hp, "kills":1})
	return {"result":outcome, "rounds":3, "party":party}


func _add(g, icon: int) -> Dictionary:
	var gift: Dictionary = g._issue([Catalog._item(icon)])[0]
	g.stash.append(gift)
	return gift


func _starter():
	var g := Campaign.new()
	assert(g._valid_save(g._save_data()))
	assert(g.stash.size() >= 8 and g.shop.size() >= 10)
	var source := g._save_data().duplicate(true)
	for face in Campaign.PEOPLE.size():
		var s := g._soldier(face)
		var p: Array = Campaign.PEOPLE[face]
		assert(s.weapon == p[2] and s.hp == p[3] and s.armor == p[4])
		assert(s.skill == p[5] and s.defense == p[6] and s.power == p[7])
		assert(s.morale == g.morale + p[8] and s.max_ap == 6)
		assert(s.base.armor == 0 and s.gear.main.name == s.weapon_name)
		assert(s.weapon_level == 1 and s.armor_level == 1)
	for i in 8:
		g.recruit_offer(i % 6)
	assert(source == g._save_data())
	g.recruit()
	g.recruit()
	assert(g._valid_save(g._save_data()) and g.roster.size() == 6)
	var stats: Dictionary = g.roster[0].duplicate(true)
	for icon in Catalog.GEAR.size():
		var piece := _add(g, icon)
		var id := 2 if piece.kind == "quiver" else 1
		var wearer: Dictionary = g._member(id)
		var before := wearer.duplicate(true)
		var previous: Dictionary = wearer.gear.get(piece.slot, {})
		var plan := g.preview_gear(id, piece.id)
		assert(plan.ok and plan.after.gear[piece.slot] == piece)
		g.equip(id, piece.id)
		assert(wearer == plan.after and g._valid_save(g._save_data()))
		if previous.is_empty():
			g.unequip(id, piece.slot)
		else:
			g.equip(id, previous.id)
		if before.gear.has("off") and not wearer.gear.has("off"):
			g.equip(id, before.gear.off.id)
		assert(before == wearer)
	assert(g.roster[0] == stats)
	return true


func _transfers():
	var g := Campaign.new()
	var ivar: Dictionary = g.roster[0]
	var runa: Dictionary = g.roster[1]
	var sword: int = ivar.gear.main.id
	var bow: int = runa.gear.main.id
	var quiver: int = runa.gear.off.id
	var shield: int = ivar.gear.off.id
	var before := g._save_data().duplicate(true)
	var denied := g.preview_gear(1, quiver)
	assert(not denied.ok and not denied.reason.is_empty())
	assert(not g.preview_gear(2, shield).ok and not g.preview_gear(3, shield).ok)
	assert(not g.preview_gear(2, bow).ok and not g.preview_gear(0, bow).ok)
	assert(not g.preview_gear(1, 0, "ring").ok)
	g.equip(2, shield)
	var preview := g.preview_gear(1, bow)
	assert(preview.ok and preview.returned.size() == 3)
	assert(preview.source_after.weapon == "dagger" and preview.after.weapon == "bow")
	assert(not preview.after.gear.has("off") and not preview.source_after.gear.has("off"))
	assert(before == g._save_data())
	g.equip(1, bow)
	assert(ivar == preview.after and runa == preview.source_after)
	for id in [sword, quiver, shield]:
		assert(g._find_item(g.stash, id).id == id)
	assert(g._valid_save(g._save_data()))
	g.equip(1, quiver)
	var remove := g.preview_gear(1, 0, "main")
	assert(remove.ok and remove.after.weapon_name == "Belt knife" and remove.returned.size() == 2)
	g.unequip(1, "main")
	assert(ivar == remove.after and g.upgrade_cost(1, "weapon") == 0)
	g.equip(1, shield)
	assert(ivar.weapon == "dagger" and ivar.gear.off.id == shield)
	g.equip(1, sword)
	g.equip(2, bow)
	g.equip(2, quiver)
	assert(g.roster == before.roster and g.stash == before.stash)
	return true


func _upgrades():
	var g := Campaign.new()
	g.gold = 600
	var ivar: Dictionary = g.roster[0]
	var s: Dictionary = g.roster[1]
	var weapon: int = ivar.gear.main.id
	var coat: int = ivar.gear.body.id
	g.upgrade(1, "weapon")
	g.upgrade(1, "main")
	g.upgrade(1, "body")
	g.upgrade(1, "armor")
	assert(ivar.power == 5 and ivar.gear.main.stats.power == 4 and ivar.gear.main.level == 3)
	assert(ivar.armor == 30 and ivar.gear.body.stats.armor == 20 and ivar.armor_level == 3)
	var start := g.gold
	g.upgrade(1, "weapon")
	assert(g.gold == start)
	g.equip(2, weapon)
	g.equip(2, coat)
	assert(ivar.power == 1 and ivar.armor == 10)
	assert(s.power == 6 and s.armor == 24 and g.upgrade_cost(2, "armor") == 0)
	var saved: Dictionary = s.duplicate(true)
	for i in 50:
		g.equip(1, coat)
		g.equip(1, weapon)
		g.equip(2, weapon)
		g.equip(2, coat)
	assert(saved == s and g._valid_save(g._save_data()))
	g.finish_battle(_report(g, "victory", [2]))
	g.resolve(0)
	g.learn(2, "eagle")
	var residual_hp: int = s.hp
	assert(s.skill == saved.skill + 9 and residual_hp == 8 and s.scars == 1)
	g._chapter = 2
	g.fame = 60
	g._next_event()
	g.resolve(0)
	g.unequip(2, "body")
	assert(s.armor == 9)
	g.equip(2, coat)
	assert(s.armor == 29 and s.skill == saved.skill + 9 and s.hp == residual_hp)
	assert(g.save_game(path))
	var other := Campaign.new()
	assert(other.load_game(path) and other._save_data() == g._save_data())
	return true


func _trade():
	var g := Campaign.new()
	var piece: Dictionary = g.shop[0]
	var preview := g.preview_gear(1, piece.id)
	assert(preview.ok)
	var source := g._save_data().duplicate(true)
	g.equip(1, piece.id)
	g.sell_item(piece.id)
	g.sell_item(g.roster[0].gear.main.id)
	assert(g._save_data() == source)
	g.gold = 0
	g.buy_item(piece.id)
	assert(g.shop == source.shop and g.stash == source.stash)
	g.gold = 800
	g.reputation[Campaign.CROWN] = 3
	var price := g.buy_price(piece)
	g.buy_item(piece.id)
	g.buy_item(piece.id)
	assert(g.gold == 800 - price and g.shop.size() == source.shop.size() - 1)
	g.equip(1, piece.id)
	assert(g.roster[0] == preview.after)
	g.unequip(1, piece.slot)
	assert(g.save_game(path))
	g.reset()
	assert(g.load_game(path))
	var value := g.sell_price(piece)
	g.sell_item(piece.id)
	g.sell_item(piece.id)
	assert(g.gold == 800 - price + value and g.gold < 800)
	var old: Array = g.shop.duplicate(true)
	g.travel(2)
	assert(g.shop != old and g.shop.size() >= 10)
	for item in old:
		assert(g._find_item(g.shop, item.id).is_empty())
	for day in 12:
		for item in g.shop:
			assert(g.sell_price(item) < g.buy_price(item))
		g.rest()
	return true


func _loot():
	var g := Campaign.new()
	assert(g.take_oath("mercy"))
	var gear_id: int = g.stash[0].id
	var shop_id: int = g.shop[0].id
	var previous := g._save_data().duplicate(true)
	g.equip(1, gear_id)
	g.unequip(2, "main")
	g.upgrade(3, "weapon")
	g.buy_item(shop_id)
	g.sell_item(gear_id)
	assert(g._save_data() == previous)
	g.finish_battle(_report(g, "victory"))
	assert(g.last_loot_kept and g.last_loot.size() == 3)
	assert(g.save_game(path))
	var after := Campaign.new()
	assert(after.load_game(path) and after.last_loot == g.last_loot and after.last_loot_kept)
	for id in after.last_loot:
		assert(after._find_item(after.stash, id).id == id)
	after.resolve(0)
	var id: int = after.last_loot[0]
	after.sell_item(id)
	assert(id not in after.last_loot and after._valid_save(after._save_data()))
	after.travel(2)
	assert(after.contract(2).available and after.take_oath("none"))
	assert(after.last_loot.is_empty() and not after.last_loot_kept)
	var gear: Array = after.roster[0].gear.values().duplicate(true)
	after.finish_battle(_report(after, "retreat", [1]))
	assert(after.last_loot.is_empty() and after.roster[0].gear.values() == gear)
	if after.event:
		after.resolve(0)
	after.finish_battle(_report(after, "defeat", [1]))
	assert(after.fallen[0].gear.is_empty() and after.last_loot.is_empty())
	for item in gear:
		assert(after._find_item(after.stash, item.id) == item)
	assert(after._valid_save(after._save_data()))
	return true


func _battle_stats():
	var g := Campaign.new()
	var s: Dictionary = g.roster[0]
	var pouch := _add(g, 46)
	pouch.stats = {"weight":25 - s.weight, "crit":9, "piercing":15, "mend":2, "morale":6, "ward":1}
	g.equip(s.id, pouch.id)
	assert(s.weight == 25 and s.max_ap == 6)
	var other := _add(g, 35)
	g.equip(s.id, other.id)
	assert(s.weight == 26 and s.max_ap == 5)
	var helmet := _add(g, 14)
	helmet.stats.weight = 11
	g.equip(s.id, helmet.id)
	assert(s.weight == 35 and s.max_ap == 5)
	var neck := _add(g, 22)
	g.equip(s.id, neck.id)
	assert(s.weight == 36 and s.max_ap == 4)
	s.points += 1
	g.learn(s.id, "pierce")
	assert(s.total_piercing == 65 and s.piercing == 15)
	g.rest()
	assert(s.morale == mini(100, g.morale + 4 + 6 + 5))
	var f := Combat.new()
	f.start(g.party(), g.contract(g.location))
	var u: Dictionary = f.units[0]
	for key in ["weapon_name","power","armor","skill","defense","max_ap","morale","crit","ward","piercing","mend","weight"]:
		assert(u[key] == s[key])
	assert(u.ap == 4 and f.penetration(u) == 65)
	g.battle = f.dump()
	assert(g.save_game(path))
	var restored := Campaign.new()
	assert(restored.load_game(path))
	assert(f.restore(restored.battle) and f.dump() == g.battle)
	f.retreat()
	restored.finish_battle(f.report())
	restored.unequip(s.id, "pouch")
	var soldier: Dictionary = restored.roster[0]
	assert(soldier.total_piercing == 50 and soldier.piercing == 0 and soldier.crit == 0)
	assert(soldier.morale == restored.morale + 9 and soldier.max_ap == 5)
	return true


func _migration():
	var g := Campaign.new()
	g.upgrade(1, "weapon")
	g.upgrade(1, "weapon")
	g.upgrade(1, "armor")
	g.finish_battle(_report(g, "victory", [1]))
	g.resolve(0)
	g.learn(1, "eagle")
	var f := Combat.new()
	g.travel(2)
	assert(g.contract(2).available)
	f.start(g.party(), g.contract(2))
	assert(g.take_oath("champion", 2))
	g.battle = f.dump()
	# Recreate the version 1 save schema, including the pre-equipment combatant.
	var old := g._save_data().duplicate(true)
	old.version = 1
	for field in Campaign.INVENTORY_FIELDS:
		old.erase(field)
	for soldier in old.roster:
		for k in soldier.keys():
			if not g._original_stats(0).has(k):
				soldier.erase(k)
	for unit in old.battle.units:
		for field in ["weapon_name","crit","weight","piercing","mend","ward"]:
			unit.erase(field)
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_var(old)
	file.close()
	var loaded := Campaign.new()
	assert(loaded.load_game(path) and loaded.oath == "champion")
	assert(loaded.battle == old.battle)
	assert(loaded.stash.size() == Catalog.reserve().size() and loaded.shop.size() >= 10)
	var s: Dictionary = loaded.roster[0]
	for key in old.roster[0]:
		assert(s[key] == old.roster[0][key])
	assert(s.gear.main.level == 3 and s.gear.main.stats.power == 4 and s.power == 5)
	assert(s.gear.body.level == 2 and s.armor == 25 and s.scars == 1)
	assert(f.restore(loaded.battle))
	f.retreat()
	loaded.finish_battle(f.report())
	if loaded.event:
		loaded.resolve(0)
	loaded.unequip(1,"main")
	loaded.unequip(1,"body")
	assert(s.power == 1 and s.armor == 10)
	assert(loaded.save_game(path))
	assert(g.load_game(path) and g._save_data() == loaded._save_data())
	return true


func _validation():
	var g := Campaign.new()
	var original := g._save_data().duplicate(true)
	for issue in ["duplicate","bad slot","unknown stat","incompatible","bad total","orphan","bad id","missing gear","bad region","missing pattern","bad trophy"]:
		var data := original.duplicate(true)
		match issue:
			"duplicate": data.shop[0].id = data.stash[0].id
			"bad slot": data.roster[0].gear.main.slot = "ring"
			"unknown stat": data.stash[0].stats.invalid_key = 1
			"incompatible": data.roster[0].gear.off.kind = "quiver"
			"bad total": data.roster[1].power += 1
			"orphan": data.last_loot = [data.shop[0].id]
			"bad id": data.next_item_id = 1
			"missing gear": data.roster[2].erase("gear")
			"bad region": data.stash[0].region = 17
			"missing pattern": data.stash[0].erase("base_id")
			"bad trophy": data.stash[0].trophy_id = 3
		var file := FileAccess.open(path,FileAccess.WRITE)
		file.store_var(data)
		file.close()
		assert(not g.load_game(path) and g._save_data() == original)
	return true


# Optional read-only verification against a save produced by the v1 build.
func _legacy_file(original_path: String):
	var source := FileAccess.open(original_path, FileAccess.READ)
	assert(source != null)
	var original: Dictionary = source.get_var(false)
	source.close()
	var g := Campaign.new()
	assert(original.version == 1 and g.load_game(original_path))
	assert(g._valid_save(g._save_data()) and g._save_data().version == 2)
	for key in original:
		if key not in ["roster", "fallen", "version"]:
			assert(g._save_data()[key] == original[key])
	for s in original.roster:
		var migrated := g._member(s.id)
		for key in s:
			assert(migrated[key] == s[key])
	if not g.battle.is_empty():
		var f := Combat.new()
		assert(f.restore(g.battle))
	assert(g.save_game(path))
	var copy := Campaign.new()
	assert(copy.load_game(path) and g._save_data() == copy._save_data())
	print("Verified original v1 save · day %d, %d warriors, %d equipped or stored items" % [g.day, g.roster.size(), g._next_item_id - g.shop.size() - 1])
	return true


func _sets():
	var g := Campaign.new()
	for region in Campaign.SETS.size():
		g.reset()
		var pieces := {}
		for id in Catalog.GEAR.size():
			var item := Catalog._item(id)
			if item.region == region and item.slot not in ["main", "off"]:
				pieces[item.slot] = item.base_id
		assert(pieces.size() >= 4)
		var def: Dictionary = Campaign.SETS[region]
		var ids := []
		var first: Dictionary = g.roster[0]
		var second: Dictionary = g.roster[1]
		for base_id in pieces.values():
			var piece := _add(g, base_id)
			ids.append(piece.id)
			var expected := {}
			if ids.size() >= 2:
				expected = def.two.duplicate()
			if ids.size() >= 4:
				for key in def.four:
					expected[key] = expected.get(key, 0) + def.four[key]
			var plan := g.preview_gear(first.id, piece.id)
			assert(plan.ok and plan.after.set_counts[region] == ids.size())
			assert(plan.after.set_bonus == expected)
			var without_set: Dictionary = plan.after.duplicate(true)
			for item in without_set.gear.values():
				item.region = -1
			Armory.refresh(without_set, g.morale)
			for key in expected:
				var cap: int = {"morale":100, "crit":40, "piercing":60, "ward":3, "mend":3}.get(key, 999)
				assert(plan.after[key] == mini(cap, without_set[key] + expected[key]))
			g.equip(first.id, piece.id)
			assert(first == plan.after)
			if ids.size() == 4:
				break
		assert(g._valid_save(g._save_data()))
		for i in 4:
			var plan := g.preview_gear(second.id, ids[i])
			assert(plan.source_after.set_counts[region] == 3 - i)
			assert(plan.after.set_counts[region] == i + 1)
			if i == 0:
				assert(plan.source_after.set_bonus == def.two and plan.after.set_bonus.is_empty())
			if i == 1:
				assert(plan.source_after.set_bonus == def.two and plan.after.set_bonus == def.two)
			g.equip(second.id, ids[i])
			assert(first == plan.source_after and second == plan.after)
		assert(first.set_bonus.is_empty() and second.set_counts[region] == 4)
		assert(g.save_game(path))
		var copy := Campaign.new()
		assert(copy.load_game(path) and copy.roster == g.roster)
	return true


func _discovery():
	var g := Campaign.new()
	var observed := {}
	for s in g.roster:
		for item in s.gear.values():
			observed[item.base_id] = true
	for item in g.stash:
		observed[item.base_id] = true
	assert(observed == g.discovered)
	var piece: Dictionary
	for base_id in Catalog.GEAR.size():
		if not observed.has(base_id):
			piece = g._issue([Catalog._item(base_id)], false)[0]
			g.shop.append(piece)
			break
	g.gold = 500
	g.preview_gear(1, piece.id)
	assert(g.discovered == observed)
	g.buy_item(piece.id)
	assert(g.discovered.has(piece.base_id))
	g.sell_item(piece.id)
	assert(g.discovered.has(piece.base_id))
	g.recruit()
	for item in g.roster.back().gear.values():
		assert(g.discovered.has(item.base_id))
	g.finish_battle(_report(g, "victory"))
	for id in g.last_loot:
		assert(g.discovered.has(g._find_item(g.stash,id).base_id))
	if g.event:
		g.resolve(0)
	for relic in g._issue(Catalog.relics()):
		g.stash.append(relic)
		assert(g.trophies.has(relic.trophy_id) and g.discovered.has(relic.base_id))
		var warrior := 2 if relic.kind == "quiver" else 1
		if relic.kind == "shield":
			g.unequip(warrior, "main")
		if relic.kind == "quiver" and g.roster[1].weapon != "bow":
			g.equip(2, _add(g, 6).id)
		g.equip(warrior, relic.id)
		assert(g._member(warrior).gear[relic.slot].id == relic.id)
		assert(g._valid_save(g._save_data()))
		g.unequip(warrior, relic.slot)
		g.sell_item(relic.id)
		assert(g.trophies.has(relic.trophy_id))
	assert(g.save_game(path))
	var copy := Campaign.new()
	assert(copy.load_game(path) and copy.discovered == g.discovered and copy.trophies == g.trophies)
	assert(copy.trophies.size() == 12)
	return true


func _relic_pairs():
	var g := Campaign.new()
	for relic in Catalog.relics():
		var partner := Catalog._trophy(relic.trophy_id ^ 1)
		var rolls := [relic]
		g.trophies.clear()
		g._prefer_new_relics(rolls)
		assert(rolls[0] == relic)
		g.trophies[relic.trophy_id] = true
		g._prefer_new_relics(rolls)
		assert(rolls[0] == partner and rolls[0].region == relic.region)
		var occupied := [Catalog._item(partner.base_id), relic]
		g._prefer_new_relics(occupied)
		assert(occupied[1] == relic)
		g.trophies[partner.trophy_id] = true
		rolls = [relic]
		g._prefer_new_relics(rolls)
		assert(rolls[0] == relic)
	return true


func _postgame():
	var g := Campaign.new()
	var untouched := g._save_data().duplicate(true)
	g.continue_company()
	assert(g._save_data() == untouched)
	# Fixed drops include both Wolfscar relics across the three finite jobs.
	g._seed = 441
	g.war = Campaign.War.fresh(g._seed)
	g.fame = 60
	g.food = 300
	g.travel(5)
	assert(g.march.site == 5 and not g.contract(5).available)
	g.plot.step = 8
	assert(g.contract(5).available and g.contract(5).kind == "final" and g.oaths().size() == 1)
	g.finish_battle(_report(g, "victory"))
	assert(g.status == "won" and g.plot.step == 9 and not g.contract(5).available)
	var trophy_id: int = g.last_loot[0]
	var relic := g._find_item(g.stash, trophy_id)
	assert(relic.region == 5 and relic.trophy_id in [10,11])
	assert(g.save_game(path))
	var active := Campaign.new()
	assert(active.load_game(path) and active.status == "won")
	active.continue_company()
	assert(active.status == "active" and "1 / 12" in active.goal())
	assert(active.sites[5].desc != g.sites[5].desc)
	active.equip(1, trophy_id)
	assert(active.roster[0].gear[relic.slot].id == trophy_id)
	assert(active.oaths().size() == 4)
	var f := Combat.new()
	f.start(active.party(), active.contract(5))
	assert(active.take_oath("mercy"))
	active.battle = f.dump()
	assert(active.save_game(path) and g.load_game(path) and g.oath == "mercy")
	assert(g.sites[5].desc == active.sites[5].desc)
	for kind in ["hunt","hold"]:
		var job := g.contract(5)
		assert(job.kind == kind and job.difficulty == 4)
		var pay:int = job.reward + (g.current_oath().gold if g._sworn else 0) - g.wages()
		var gold := g.gold
		g.finish_battle(_report(g, "victory"))
		assert(g.status == "active" and not g.event and g.gold == gold+pay)
		assert(g.contract(5).available == (kind=="hunt"))
	assert(g._wins[5]==3 and g.contract(5).kind=="cleared" and g.contract(5).reward==0)
	var completed := g._save_data().duplicate(true)
	assert(g.save_game(path) and g.load_game(path))
	assert(not g.take_oath("mercy"))
	g.finish_battle(_report(g, "victory"))
	assert(g._save_data()==completed)
	assert(g.trophies.has(10) and g.trophies.has(11) and "2 / 12" in g.goal())
	g.travel(0)
	assert(g.location == 0 and g.contract(0).available)
	g.reset()
	assert(g.sites[5].desc == Campaign.SITES[5].desc and g.contract(5).kind == "final")
	g.status = "lost"
	g.continue_company()
	assert(g.status == "lost")
	return true
