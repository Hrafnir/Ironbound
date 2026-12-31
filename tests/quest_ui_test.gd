extends "res://tests/ui_test.gd"
## Follow the main story through the real journal, using its hit regions.
## Simulate victory after deployment. winter_test covers the other fork.
const Winter = preload("res://winter.gd")
const Strategy = preload("res://strategy.gd")
const War = preload("res://war.gd")

func _run():
	if DisplayServer.get_name()!="headless" or not OS.is_debug_build():
		quit(1)
		return
	await _attach()
	var g = m.game
	g._seed = 441
	g.war = War.fresh(g._seed)
	for step in Winter.DONE:
		var q := Winter.current(g)
		assert(g.plot.step==step)
		if not m.modal: await _click("quests")
		assert(m.modal=="quests" and m.quest_site==q.site)
		if step==1:
			await _click("quest_at/22")
			assert(m.quest_site==22)
			await _click("quest_at/23")
			m.command("quest_choice/1")
			assert(g.plot.ash==-1 and g.plot.step==step)
		if step>0:
			await _click("quest_history")
			assert(m.show_history)
			await _click("quest_history")
			var origin:int = g.march.site
			if origin in [20,28,35,38]:
				var fee:int = Strategy.site(g,origin).fee
				var gold:int = g.gold
				await _click("quest_cargo/%d"%q.site)
				assert(g.strategy.freight==origin and g.gold==gold-fee)
			else:
				await _click("quest_focus/%d"%q.site)
			assert(not m.modal and not m.atlas.running and m.place==q.site and not g.march.moving)
			var plan:Dictionary = m.atlas._plan()
			assert(plan and plan.hours>0)
			while g.food < plan.food+g.roster.size():
				assert(g.gold>=g.food_cost())
				g.buy_food()
			# Bypass incidental map interceptions. Covered by overland_test.
			g.travel(q.site)
			assert(g.march.site==q.site and g.strategy.freight==-1)
			m.atlas.reset_map()
			m.atlas.caught = false
			m.atlas.recenter()
			await _click("quest_at/%d"%q.site if q.site>=6 else "quests")
		if q.has("options"):
			await _click("quest_choice/1")
			assert(m.modal=="quests" and not m.save_failed)
			continue
		await _click("quest_fight/%d"%q.site)
		if q.site==0: await _click("sign")
		assert(m.in_battle and m.replace_slot and not m.save_failed)
		assert(m.saves.describe(g).name==q.name)
		assert(g.battle.has("opening"))
		m.busy = 0
		m.transition = 0
		m.fight.result = "victory"
		await _click("accept")
		if m.modal=="event": await _click("resolve/1")
	assert(m.modal=="ending" and g.status=="won" and g.plot.step==Winter.DONE)
	await _click("continue_company")
	assert(m.modal=="inventory")
	m.command("back")
	await _click("quests")
	await _click("quest_history")
	await _click("quest_history")
	await _click("back")
	assert(not m.modal and not m.save_failed)
	m.mixer.stop()
	await create_timer(0.2).timeout
	done = true
	for i in [-1,0]:
		var file:String = m.slot_path(i)
		if FileAccess.file_exists(file): DirAccess.remove_absolute(file)
	print("PASS  Quest UI · %d clicks, four decisions, cargo, battle checkpoints and epilogue"%n)
	quit()
