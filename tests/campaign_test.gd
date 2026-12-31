extends SceneTree
## godot --headless --path Ironbound -s res://tests/campaign_test.gd
const Campaign = preload("res://campaign.gd")
const Combat = preload("res://combat.gd")

var path := "user://campaign-test-%d-%d.save" % [OS.get_process_id(), Time.get_ticks_usec()]


func _init() -> void:
	if not OS.is_debug_build() or DisplayServer.get_name() != "headless":
		quit(1)
		return
	var passed = _economy() and _resume() and _oaths() and _injuries() and _finite() and _camp_events() and _progress() and _morale()
	if passed and OS.get_cmdline_user_args().has("--balance"):
		passed = _expeditions(48)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	if passed:
		print("PASS  Campaign · economy, tactical save/restore, 3 oaths, losses, 6 events, finale and dissolution")
	quit(0 if passed else 1)


func _economy():
	var g := Campaign.new()
	assert(g.location == 0 and g.roster.size() == 4 and g.wages() == 21)
	assert(g.contract(0).available and not g.contract(5).available)
	assert(g.contract(0).kind == "hunt" and g.contract(0).difficulty == 1)
	var roster_copy := g.party()
	roster_copy[0].hp = 0
	assert(g.roster[0].hp == g.roster[0].max_hp)
	var first: int = g.roster[0].id
	g.upgrade(first, "weapon")
	g.upgrade(first, "weapon")
	assert(g.upgrade_cost(first, "weapon") == 0 and g.roster[0].power == 5)
	var left := g.gold
	g.upgrade(first, "weapon")
	assert(g.gold == left)
	g.buy_food()
	assert(g.food == 46 and g.gold == left - 27)
	g.roster[0].hp = 10
	var quote := Campaign.Strategy.route(g, 1)
	g.travel(1)
	assert(g.war.hour == quote.hours and g.march.site == 1)
	assert(g.food == 42 and g.day == 2 and g.roster[0].hp == 14)
	g.rest()
	assert(g.war.hour == quote.hours + 24)
	assert(g.day == 3 and g.roster[0].hp == 32)
	assert(not g.recruit_offer(1).available)
	g.reset()
	g.recruit()
	g.recruit()
	assert(g.roster.size() == 6 and g.roster[4].name == "Signe" and g.roster[5].name == "Aslak")
	g.recruit()
	assert(g.roster.size() == 6)
	g.reset()
	g.travel(5)
	assert(not g.contract(5).available)
	return true


func _resume():
	var g := Campaign.new()
	assert(not g.load_game(path))
	var duel := Combat.new()
	duel.start(g.party(), g.contract(0))
	duel.end_turn()
	duel.enemy_step()
	g.battle = duel.dump()
	assert(g.save_game(path))
	g.rest()
	assert(g.day == 1)
	var saved := Campaign.new()
	assert(saved.load_game(path) and saved.battle == g.battle)
	var bad := g._save_data().duplicate(true)
	bad.battle.units[0].party_id = 99
	assert(not g._valid_save(bad))
	bad = g._save_data().duplicate(true)
	bad.battle.tiles.clear()
	assert(not g._valid_save(bad))
	var resumed := Combat.new()
	resumed.restore(saved.battle)
	assert(duel.dump() == resumed.dump())
	for step in 80:
		if duel.turn == 0:
			break
		duel.enemy_step()
		resumed.enemy_step()
	assert(duel.turn == 0 and duel.dump() == resumed.dump())
	resumed.retreat()
	saved.finish_battle(resumed.report())
	assert(saved.day == 2 and saved.morale == 65 and saved.battle.is_empty())
	assert(saved.save_game(path))
	assert(g.load_game(path) and g.day == 2 and g.battle.is_empty())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_var({"version":-1})
	f.close()
	assert(not g.load_game(path) and g.day == 2)
	return true


func _report(g, outcome: String, fallen_ids: Array = []) -> Dictionary:
	var units := []
	for s in g.roster:
		units.append({"id":s.id, "hp":0 if s.id in fallen_ids else s.hp, "kills":1})
	return {"result":outcome, "party":units, "rounds":3}


func _oaths():
	# Each row specifies the oath, town, battle report and expected adjudication.
	for row in [
		["none",0,"victory",4,[],0,false],
		["mercy",0,"victory",9,[],0,true],
		["mercy",0,"victory",3,[2],1,false],
		["mercy",0,"retreat",1,[],0,false],
		["swift",0,"victory",4,[1],1,true],
		["swift",0,"victory",5,[],1,false],
		["swift",2,"victory",4,[],1,true],
		["swift",2,"victory",5,[],1,false],
		["swift",2,"defeat",3,[],1,false],
		["champion",0,"victory",5,[1],1,true],
		["champion",0,"victory",5,[2],1,false],
		["champion",0,"victory",5,[],0,false],
	]:
		var g := Campaign.new()
		var choices := g.oaths(2)
		assert(choices.size() == 4 and choices[3].member == 2)
		assert(not g.take_oath("champion", 99))
		if row[1] != 0:
			g.travel(row[1])
		var mission := g.contract(row[1])
		assert(mission.available and g.oath == "none")
		var duel := Combat.new()
		duel.start(g.party(),mission)
		assert(g.take_oath(row[0],2))
		assert(not g.take_oath("none"))
		g.battle = duel.dump()
		assert(g.save_game(path))
		g.reset()
		assert(g.load_game(path) and g.oath == row[0])
		var pledge := g.current_oath()
		assert(pledge.key == row[0])
		if row[0] == "champion":
			assert(pledge.member == 2)
		if row[0] == "swift" and row[1] == 2:
			assert(pledge.limit == 4 and pledge.gold == choices[2].gold + 10)
		var report := _report(g,row[2],row[4])
		report.rounds = row[3]
		report.party[1].kills = row[5]
		var expected_gold: int = g.gold - g.wages() + (mission.reward if row[2] == "victory" else 0)
		var expected_fame: int = mission.fame if row[2] == "victory" else 0
		var expected_morale: int = g.morale + {"victory":6,"retreat":-7,"defeat":-15}[row[2]]
		var result := g.finish_battle(report)
		assert(g.oath == "none" and g.battle.is_empty())
		if row[6]:
			assert(g.oaths_kept == 1 and "Oath kept" in result)
			expected_gold += pledge.gold
			expected_fame += pledge.fame
		elif row[0] != "none":
			assert(g.oaths_broken == 1 and "Oath broken" in result)
			expected_morale -= pledge.penalty
		assert(g.gold == expected_gold and g.fame == expected_fame and g.morale == expected_morale)
	var final := Campaign.new()
	final.fame = 60
	final.travel(5)
	assert(final.march.site == 5 and not final.contract(5).available and not final.take_oath("none"))
	final.plot.step = 8
	assert(final.contract(5).available and final.oaths().size() == 1 and not final.take_oath("mercy"))
	return true


func _injuries():
	var g := Campaign.new()
	g.finish_battle(_report(g, "victory", [1]))
	assert(g.roster[0].scars == 1 and g.roster[0].hp == 8)
	assert(g.roster[0].level == 2 and g.roster[0].points == 1)
	assert(g.roster[0].max_hp == 49)
	g.resolve(1)
	g.learn(1, "oak")
	assert(g.roster[0].hp == 20 and g.roster[0].points == 0)
	g.learn(1, "parry")
	assert(g.roster[0].traits == ["oak"])
	g.travel(2)
	assert(g.contract(2).available)
	g.finish_battle(_report(g, "retreat", [1]))
	assert(g.roster.size() == 3 and g.fallen[0].name == "Ivar")
	for i in g.sites.size():
		assert(g.recruit_offer(i).name != "Ivar")
	assert(g.save_game(path))
	g.reset()
	assert(g.load_game(path))
	assert(g.roster.size() == 3 and g.fallen.size() == 1)
	return true


func _finite():
	var g := Campaign.new()
	# A first victory elsewhere cannot reveal the purse at Stoneford.
	g.travel(2)
	assert(g.contract(2).available)
	g.finish_battle(_report(g,"victory"))
	assert(not g.event and g._chapter == 0 and g.plot.step == 0 and not g.contract(2).available)
	g.travel(0)
	g.finish_battle(_report(g,"victory"))
	assert(g.event.title == "The Stitched Purse" and g.plot.step == 1)
	g.resolve(0)
	assert(not g.contract(0).available)
	g.travel(2)
	assert(g.contract(2).available and g.contract(2).kind=="raid")
	g.finish_battle(_report(g,"victory"))
	if g.event: g.resolve(0)
	assert(g._wins[2]==2 and g.contract(2).kind=="cleared" and not g.contract(2).available)
	var done := g._save_data().duplicate(true)
	assert(not g.take_oath("none"))
	g.finish_battle(_report(g,"victory"))
	assert(g._save_data()==done)
	g.travel(0)
	assert(not g.contract(0).available)
	g.plot.step = 3
	assert(g.contract(0).available and g.contract(0).kind=="hold")
	return true


func _progress():
	for choice in [0,1]:
		var g := Campaign.new()
		# Test both story branches with the same patrons, even if
		# another faction would capture Grey Abbey in a different campaign.
		g._seed = 441
		g.war = Campaign.War.fresh(g._seed)
		var branch := 0
		var basic_armor: int = g.roster[0].armor
		var basic_power: int = g.roster[0].power
		for town in [0,2,4,3,1]:
			g.travel(town)
			assert(g.contract(town).available)
			var patron:String = Campaign.War.FACTIONS[g.war.owners[town]]
			var standing:int = g.reputation[patron]
			assert(g.contract(town).faction == patron)
			g.finish_battle(_report(g, "victory"))
			assert(g.reputation[patron] == mini(3, standing + 1))
			assert(g.status == "active")
			if not g.event.is_empty():
				assert(g.event.options.size() == 2)
				assert(g.save_game(path))
				var before := g.day
				g.reset()
				assert(g.load_game(path) and not g.event.is_empty())
				g.rest()
				assert(g.day == before)
				g.resolve(choice)
				branch += 1
			if g.food < 12:
				g.buy_food()
		assert(branch == 3 and g.fame >= 60)
		if choice == 0:
			assert(g.roster[0].armor == basic_armor + 5 and g.rest_heal() == 30)
		else:
			assert(g.roster[0].power == basic_power + 1 and g.upgrade_cost(1,"weapon") == 33)
		g.travel(5)
		assert(g.march.site==5 and g.plot.step==1 and not g.contract(5).available)
		g.plot.step = 8
		assert(g.contract(5).available and g.contract(5).kind == "final")
		g.recruit()
		var extra: Dictionary = g.roster.back()
		assert(extra.level == 3 and extra.points == 2)
		assert(extra.armor == Campaign.PEOPLE[extra.portrait][4] + (5 if choice == 0 else 0))
		g.finish_battle(_report(g, "victory"))
		assert(g.status == "won" and g.plot.step == 9 and not g.contract(5).available)
		var final_day := g.day
		g.travel(2)
		assert(g.day == final_day)
	return true


func _camp_events():
	for choice in [0, 1]:
		var g := Campaign.new()
		g.upgrade(2,"weapon")
		g.upgrade(2,"weapon")
		g.finish_battle(_report(g,"victory",[1]))
		assert(g.event.title=="The Stitched Purse" and not g.event.has("kind"))
		g.resolve(0)
		g.travel(2)
		assert(g.contract(2).available)
		var health: int = g.roster[0].hp
		g.finish_battle(_report(g,"retreat"))
		assert(g.event.kind == "wound" and g.event.member == 1 and g.event.desc.length() < 170)
		assert(g.save_game(path))
		g.reset()
		assert(g.load_game(path))
		g.resolve(choice)
		assert(g.roster[0].hp == health + (15 if choice == 0 else 0))
		g.finish_battle(_report(g,"retreat",[1]))
		assert(g.event.kind == "loss" and g.event.desc.length() < 170)
		var gold := g.gold
		g.resolve(choice)
		assert(g.gold == gold + (40 if choice == 1 else 0))
		g.finish_battle(_report(g,"retreat"))
		assert(g.event.kind == "rune" and g.event.member == 2 and g.event.desc.length() < 170)
		assert(g.save_game(path))
		g.reset()
		assert(g.load_game(path))
		var power: int = g.roster[0].power
		g.resolve(choice)
		assert(g.roster[0].power == power + (2 if choice == 1 else 0))
		var steel: Dictionary = g.roster[0].gear.main
		assert(steel.stats.power == (6 if choice == 1 else 4))
		var owner: int = g.roster[0].id
		var other: int = g.roster[1].id
		var innate: int = g.roster[1].base.power
		g.equip(other, steel.id)
		assert(g.roster[0].power == power - 4 and g.roster[1].power == innate + steel.stats.power)
		g.equip(owner, steel.id)
		assert(g.roster[0].power == power + (2 if choice == 1 else 0))
		g.finish_battle(_report(g,"retreat"))
		assert(g.event.is_empty())
	return true


func _morale():
	var g := Campaign.new()
	g.food = 0
	g.gold = 0
	g.roster[0].hp = 12
	g.rest()
	assert(g.morale == 42 and g.roster[0].hp == 12)
	g.rest()
	g.rest()
	assert(g.status == "lost")
	g.reset()
	g.finish_battle(_report(g,"defeat",[1,2,3,4]))
	assert(g.status == "active")
	g.resolve(0)
	g.finish_battle(_report(g,"defeat",[1,2,3,4]))
	assert(g.status == "lost" and g.fallen.size() == 4)
	assert(g.save_game(path))
	g.reset()
	assert(g.load_game(path) and g.status == "lost")
	return true


# Compare the same six town battles using real upkeep, casualties and battle AI.
# Skip the separate story missions only after verifying the final gate.
func _expeditions(count: int):
	var victories := [0, 0, 0, 0, 0, 0]
	var purse := 0
	var days := 0
	var deaths := 0
	for sample in count:
		var g := Campaign.new()
		g._seed = sample + 1
		g.war = Campaign.War.fresh(g._seed)
		for town in [0, 2, 4, 3, 1, 5]:
			if g.status != "active":
				break
			while g.food < 18 and g.gold >= g.food_cost():
				g.buy_food()
			while town != 0 and g.recruit_offer(g.location).available and g.gold > 180:
				g.recruit()
			g.travel(town)
			if g.status != "active":
				break
			var health_gap := 0
			for s in g.roster:
				for ability in ["eagle", "oak", "pierce", "parry"]:
					if s.points > 0:
						g.learn(s.id, ability)
				health_gap = maxi(health_gap, s.max_hp - s.hp)
			if health_gap > 17 and g.gold >= g.wages() and g.food >= g.roster.size():
				g.rest()
			for slot in ["weapon","armor"]:
				for s in g.roster:
					if g.gold > g.upgrade_cost(s.id, slot) + g.wages() * 2 and s[slot + "_level"] == 1:
						g.upgrade(s.id, slot)
			if town == 5:
				assert(g.march.site==5 and g.fame>=60 and not g.contract(5).available)
				g.plot.step = 8
				purse += g.gold
				days += g.day
			assert(g.contract(town).available)
			var f := Combat.new()
			f.start(g.quest_party(town), g.contract(town))
			while f.result == "" and f.round_no <= 30:
				for i in g.roster.size():
					for step in 3:
						if f.result != "" or not f.units[i].alive or f.units[i].ap < 2:
							break
						var order: Dictionary = f._choose_order(f.units[i])
						if order.is_empty():
							break
						assert(f.act(i, order.key, order.pos))
				f.end_turn()
				while f.turn == 1 and f.result.is_empty():
					f.enemy_step()
			assert(not f.result.is_empty())
			g.finish_battle(f.report())
			if f.result != "victory":
				break
			victories[town] += 1
			if not g.event.is_empty():
				g.resolve((sample >> g._chapter) % 2)
		deaths += g.fallen.size()
	print("Campaigns: %d · wins by site %s · entering Wolfscar on day %.1f with %.1f gold · %.2f deaths" % [
		count, victories, float(days) / maxi(victories[1],1), float(purse) / maxi(victories[1],1), float(deaths) / count
	])
	return victories[5] > 0
