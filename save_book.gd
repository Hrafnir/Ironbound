extends RefCounted
## The autosave stays at the original path. Every other entry is a complete
## campaign, so no later autosave can overwrite a player's manual save.
const Campaign = preload("res://campaign.gd")
const Combat = preload("res://combat.gd")
const SLOTS := 6
const START := -1
const AUTO := 0
var rows := {}
var selected := 0
var origin := ""
var retry := false
var can_retry := false
var warning := ""

static func path(base:String, id:int) -> String:
	if id==START: return base+".battle"
	if id==AUTO: return base
	return base+".slot%d"%id if id>=1 and id<=SLOTS else ""

static func label(id:int) -> String:
	if id==START: return "Battle start"
	if id==AUTO: return "Autosave"
	return "Slot %d"%id

static func describe(g:Campaign) -> Dictionary:
	var b:Dictionary = g.battle
	var heading:String = Campaign.Strategy.here(g)
	var detail := "Campaign map"
	var art := g.location
	var banner := 2
	if b:
		var field:bool = b.kind=="field"
		heading = b.operation.name if field else g.current_job().name
		art = b.operation.site if field else g.current_job().get("region",g.location)
		if field:
			if b.operation.mode=="siege": banner = 3
			elif "caravan" in [b.operation.ally_kind,b.operation.enemy_kind]: banner = 1
			elif b.operation.enemy_kind=="bandit": banner = 0
		var turn := "Your turn" if b.turn==0 else ("Allied turn" if b.get("allies_acting",false) else "Enemy turn")
		detail = "Round %d   ·   %s"%[b.round_no,turn] if not b.result else "Battle ended"
		if b.get("can_deploy",false):
			detail = "Deployment"
		elif not b.result and b.turn==0:
			var u:Dictionary = b.units[b.get("actor",0)]
			if u.alive: detail = "Round %d   ·   %s   ·   %d AP"%[b.round_no,u.name,u.ap]
	elif g.status!="active":
		detail = "Campaign won" if g.status=="won" else "Company disbanded"
	elif g.event:
		detail = g.event.title
	elif g.march.moving:
		detail = "On the march"
		if g.march.dest>=0:
			heading = "To "+Campaign.Strategy.site(g,g.march.dest).name
	elif g.march.site<0:
		heading = "Near "+g.sites[Campaign.Field.nearby_town(g.march.pos)].name
	return {"available":true, "name":heading, "day":"Day %d   ·   %02d:00"%[g.day,g.war.hour%24],
		"detail":detail,"site":art,"banner":banner,"battle":not b.is_empty(),"gold":g.gold,"count":g.roster.size()}

static func _read(file:String) -> Dictionary:
	if not FileAccess.file_exists(file): return {}
	var candidate := Campaign.new()
	if not candidate.load_game(file): return {"available":false}
	var row := describe(candidate)
	var stamp := FileAccess.get_modified_time(file)
	var local := stamp + int(Time.get_time_zone_from_system().bias)*60
	row.date = Time.get_datetime_string_from_unix_time(local,true).left(16) if stamp else ""
	return row

func refresh(ui):
	# Decode once per visit, never during drawing. Invalid slots are still
	# occupied and require explicit overwrite confirmation.
	rows.clear()
	for id in range(START,SLOTS+1):
		rows[id] = _read(ui.slot_path(id))

func show(ui, saving:bool):
	if ui.modal not in ["","menu","report","ending","event","corrupt"]: return
	if saving and (ui.modal not in ["","menu"] or (ui.in_battle and ui.fight.result)): return
	origin = ui.modal
	retry = false
	warning = ""
	ui.toast_left = 0
	ui.open("save_game" if saving else "load_game")
	refresh(ui)

func back(ui):
	warning = ""
	if not retry and ui.modal in ["save_confirm","load_confirm"]:
		ui.open("save_game" if ui.modal=="save_confirm" else "load_game")
	else:
		ui.open(origin)

func retry_battle(ui):
	if not can_retry or not (ui.modal=="report" or (ui.modal=="menu" and ui.in_battle)): return
	origin = ui.modal
	retry = true
	ui.toast_left = 0
	warning = ""
	selected = START
	rows[START] = _read(ui.slot_path(START))
	if not rows[START].get("available",false):
		show(ui,false)
		warning = "The battle start is unavailable. Choose another save."
		return
	ui.open("load_confirm")

func choose(ui, id:int):
	if not rows.has(id): return
	warning = ""
	selected = id
	if ui.modal=="save_game" and id>0:
		if rows[id]:
			ui.open("save_confirm")
		else:
			_write(ui)
	elif ui.modal=="load_game" and rows[id].get("available",false):
		ui.open("load_confirm")

func commit(ui):
	if ui.modal=="save_confirm" and selected>0:
		_write(ui)
	elif ui.modal=="load_confirm":
		_load(ui)

func _write(ui):
	ui._capture()
	var file:String = ui.slot_path(selected)
	if ui.modal=="save_game" and FileAccess.file_exists(file):
		rows[selected] = _read(file)
		ui.open("save_confirm")
		return
	if not ui.game.save_game(file):
		warning = "Could not write this save. Check your storage and try again."
		return
	# Keep startup in step with a manual save, even before the first map order.
	ui.save_failed = not ui.game.save_game(ui.save_path)
	ui.open("")
	ui.say("Game saved in slot %d."%selected if OS.is_userfs_persistent() else "Saved for this session only. Browser storage is unavailable.")

func _load(ui):
	# Never swap out the running world until both halves of the save work.
	var candidate := Campaign.new()
	var combat := Combat.new()
	if not candidate.load_game(ui.slot_path(selected)) or (candidate.battle and not combat.restore(candidate.battle)):
		ui.open("load_game")
		refresh(ui)
		warning = "Could not read this save. Your current game is unchanged."
		return
	if selected==START:
		if not candidate.battle.get("can_deploy",false) or candidate.battle.has("opening"):
			warning = "This is not a valid deployment. Your current game is unchanged."
			return
		candidate.battle.opening = candidate.battle.duplicate(true)
	if selected!=AUTO and not candidate.save_game(ui.save_path):
		warning = "Could not update the autosave. Your current game is unchanged."
		return
	ui._resume_game(candidate,combat)
	ui.say("Battle restarted." if retry else label(selected)+" loaded.")

func checkpoint(ui):
	# While the tactical controller is active, the campaign itself stays
	# frozen. Only the opening board needs to travel inside a mid-battle save.
	# Loading an older fight therefore also restores its own retry point.
	var game:Campaign = ui.game
	var now := game.battle
	can_retry = false
	if not now.has("opening"): return
	game.battle = now.opening
	can_retry = game.save_game(ui.slot_path(START))
	game.battle = now
	if not can_retry: ui.say("Could not save the battle start. Check your storage.")
