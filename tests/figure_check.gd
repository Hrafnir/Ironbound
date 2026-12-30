extends SceneTree
## Desktop visual test with isolated inventory, plus the real tactical board.
var m
var path := "user://gear-figures-%d-%d.save"%[OS.get_process_id(),Time.get_ticks_usec()]
var out := "/private/tmp/ironbound_" if OS.get_name()=="macOS" else "user://ironbound_"

func _initialize():
	_run.call_deferred()

func snap(label:String):
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	print(label, " ", image.get_size())
	image.save_png(out+label+".png")

func _run():
	m = load("res://main.tscn").instantiate()
	m.save_path = path
	m.muted = true
	m.mixer.mute(true)
	root.add_child(m)
	var g = m.game
	g._seed = 21
	g._restock()
	m.command("inventory")
	await snap("wardrobe")
	var prior = g.roster[0].gear.duplicate(true)
	m.command("try")
	m.command("inspect")
	assert(m.trying and m.inspected.gear.has("charm") and prior==g.roster[0].gear)
	await snap("fitting")
	m.command("back")
	assert(m.modal=="inventory")
	m.command("tab/stash")
	m.command("target/1")
	m.command("inspect")
	await snap("archer")
	m.command("back")
	m.command("back")
	var kits = [
		[53,77,89,96,110,118,127,132,139,145,151,160,166,176,188,193],
		[7,11,85,100,102,117,122,130,135,143,149,157,163,174,181,190],
		[59,17,19,22,25,28,29,31,34,36,39,42,45,46],
		[62,74,92,97,105,119,126,133,138,144,152,161,167,177,185,195]]
	for i in 4:
		var s:Dictionary = g.roster[i]
		for id in kits[i]:
			var item:Dictionary = g._issue([g.Catalog._item(id)])[0]
			g.stash.append(item)
			g.equip(s.id,item.id)
	m.hero=0
	m.command("inventory")
	await snap("full")
	m.command("inspect")
	await snap("plate")
	m.command("back")
	m.command("target/1")
	m.command("inspect")
	await snap("forest")
	m.command("back")
	m.command("target/2")
	m.command("inspect")
	await snap("mail")
	m.command("back")
	m.command("back")
	m.command("start")
	m.command("sign")
	await create_timer(0.5).timeout
	await snap("equipped_battle")
	m.command("inspect")
	assert(m.modal=="inspect" and m.inspected.id==m.fight.units[m.actor].party_id)
	await snap("battle_inspect")
	m.command("back")
	assert(not m.modal and m.in_battle)
	m.mixer.stop()
	await create_timer(.22).timeout
	if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	quit()
