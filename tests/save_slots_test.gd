extends SceneTree
## Exercise Main's command routing in an empty, per-run user directory.
var folder := "user://slot-check-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()]
var m

func _initialize():
	if not OS.is_debug_build() or DisplayServer.get_name()!="headless":
		quit(1)
		return
	_run.call_deferred()

func _run():
	if DirAccess.make_dir_absolute(folder)!=OK:
		quit(1)
		return
	var ok = await _attach() and _manual() and await _combat() and await _recovery() and await _defeat()
	await _detach()
	for filename in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(filename))
	DirAccess.remove_absolute(folder)
	if ok: print("PASS  Save slots · six slots, overwrite, cancel, autosave, deployment, battle restart, report and corruption recovery")
	quit(0 if ok else 1)

func _detach():
	if is_instance_valid(m):
		m.mixer.stop()
		m.queue_free()
		await process_frame

func _attach():
	await _detach()
	m = load("res://main.tscn").instantiate()
	m.save_path = folder.path_join("trial.save")
	m.muted = true
	m.mixer.mute(true)
	var paths := []
	for i in range(-1,7):
		var path:String = m.slot_path(i)
		assert(path.get_base_dir()==folder and path not in paths)
		paths.append(path)
	assert(m.slot_path(0)==m.save_path)
	root.add_child(m)
	m.set_process(false)
	await process_frame
	return not m.save_failed

func _pick(action:String,i:int):
	if not m.modal: m.command("menu")
	if m.modal!=action: m.command(action)
	assert(m.modal==action)
	m.command("slot/%d"%i)
	return true

func _load_slot(i:int):
	assert(_pick("load_game",i) and m.modal=="load_confirm")
	m.command("commit_slot")
	assert(not m.modal and not m.save_failed)
	for layer in [m.atlas,m.header,m.hud,m.board,m.inventory,m.panel]:
		assert(layer.g==m.game and layer.f==m.fight)
	assert(m.board.visible==m.in_battle and m.atlas.visible!=m.in_battle)
	return true

func _manual():
	assert(not m.modal and not m.in_battle)
	for i in [1,2,4,5,6]:
		if i!=1:
			m.command("supplies")
			m.command("food")
			m.command("back")
		assert(_pick("save_game",i) and not m.modal)
		assert(FileAccess.file_exists(m.slot_path(i)))
	var before := FileAccess.get_file_as_bytes(m.slot_path(6))
	m.command("camp")
	m.command("rest")
	assert(m.game.day==2 and _pick("save_game",6) and m.modal=="save_confirm")
	m.command("back")
	assert(FileAccess.get_file_as_bytes(m.slot_path(6))==before)
	assert(_pick("save_game",6) and m.modal=="save_confirm")
	m.command("commit_slot")
	assert(not m.modal and FileAccess.get_file_as_bytes(m.slot_path(6))!=before)
	assert(_pick("load_game",1) and m.modal=="load_confirm")
	m.command("back")
	assert(m.game.day==2 and _load_slot(1))
	assert(m.game.day==1 and m.game.food==28)
	assert(_load_slot(2) and m.game.food==46)
	assert(_load_slot(1) and m.game.food==28)
	return true

func _retreat():
	m.busy = 0
	m.command("retreat")
	m.command("flee")
	m.busy = 0
	m._process(0)
	return m.modal=="report" and not m.in_battle and m.game.battle.is_empty()

func _combat():
	m.command("start")
	m.command("champion/2")
	m.command("sign")
	assert(m.in_battle and m.replace_slot and FileAccess.file_exists(m.slot_path(-1)))
	var deployed:Dictionary = m.fight.dump()
	m.busy = 0
	m.command("unit/2")
	m.command("guard")
	m.busy = 0
	assert(m.fight.units[2].guard and not m.replace_slot)
	var guarded:Dictionary = m.fight.dump()
	assert(_pick("save_game",3) and not m.modal)
	assert(await _attach() and m.in_battle and m.fight.dump()==guarded)
	assert(m.actor==2 and not m.replace_slot and m.game.oath=="champion")
	assert(_retreat() and _load_slot(-1))
	assert(m.in_battle and m.fight.dump()==deployed and m.replace_slot)
	assert(_retreat())
	m.command("accept")
	assert(not m.modal and _load_slot(3))
	assert(m.in_battle and m.fight.dump()==guarded and m.actor==2)
	assert(_load_slot(1) and not m.in_battle and not m.game.battle and not m.fight.units)
	# A field deployment replaces the last contract checkpoint.
	m.game.war.parties[13].pos = m.game.march.pos+Vector2(20,0)
	m.command("engage/14")
	m.command("deploy")
	assert(m.in_battle and m.fight.operation.enemy==14)
	var field:Dictionary = m.fight.dump()
	assert(_retreat() and _load_slot(-1) and m.fight.dump()==field)
	assert(_load_slot(6) and m.game.day==2)
	assert(await _attach() and not m.in_battle and m.game.day==2)
	return true

func _damage(i:int):
	var file := FileAccess.open(m.slot_path(i),FileAccess.WRITE)
	assert(file!=null)
	file.store_var({"version":-1},false)
	file.close()
	return true

func _recovery():
	assert(_load_slot(0) and m.game.day==2)
	var live:Dictionary = m.game._save_data().duplicate(true)
	assert(_pick("load_game",5) and m.modal=="load_confirm")
	assert(_damage(5))
	m.command("commit_slot")
	assert(m.game._save_data()==live)
	assert(_damage(0) and await _attach() and m.modal=="corrupt")
	assert(_load_slot(1) and m.game.day==1)
	assert(await _attach() and not m.modal and m.game.day==1)
	m.game._next_event()
	assert(not m.game.event and m.game.plot.step==0)
	m.command("start")
	m.command("sign")
	assert(m.in_battle)
	m.fight.result = "victory"
	m.busy = 0
	m._process(0)
	assert(m.modal=="report" and m.game.plot.step==1)
	m.command("accept")
	assert(m.modal=="event" and m.game.event.title=="The Stitched Purse")
	assert(_load_slot(2) and not m.game.event and m.game.plot.step==0 and m.game.contract(0).available)
	m.game.food = 0
	m.game.gold = 0
	m.game._spirits(-70)
	m.command("camp")
	m.command("rest")
	assert(m.modal=="ending" and _load_slot(4) and m.game.status=="active")
	return true

func _defeat():
	# Let a real field army wipe out a scarred company. The report and
	# the game-over screen must both offer a way back to deployment.
	assert(_load_slot(1))
	for unit in m.game.roster:
		unit.hp = 1
		unit.scars = 1
	m.game.war.parties[0].pos = m.game.march.pos + Vector2(20,0)
	m.command("engage/1")
	m.command("deploy")
	assert(m.in_battle and m.saves.can_retry)
	var initial:Dictionary = m.game._save_data().duplicate(true)
	for i in 300:
		if not m.in_battle: break
		m.busy = 0
		if m.fight.turn==0 and not m.fight.result: m.command("end")
		m._process(0)
	assert(m.modal=="report" and m.game.status=="lost" and m.game.fallen.size()==4)
	m.command("retry_battle")
	assert(m.modal=="load_confirm")
	m.command("back")
	assert(m.modal=="report")
	m.command("accept")
	assert(m.modal=="ending")
	assert(await _attach() and m.modal=="ending")
	assert(_load_slot(-1) and m.game._save_data()==initial)
	# Loading an older tactical save must switch Retry to its own opening,
	# even after the most recent deployment changed.
	assert(_load_slot(3) and m.fight.units[2].guard)
	m.command("menu")
	m.command("retry_battle")
	m.command("commit_slot")
	assert(m.in_battle and m.replace_slot and not m.fight.units[2].guard and m.game.oath=="champion")
	return true
