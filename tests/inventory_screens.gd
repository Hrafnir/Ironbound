extends SceneTree
## Exercise the active game views in a disposable campaign for visual review.
var m
var path := "user://kit-qa-%d-%d.save"%[OS.get_process_id(),Time.get_ticks_usec()]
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
	m.game._seed = 21
	m.game._restock()
	await snap("map")
	m.command("inventory")
	await snap("inventory")
	m.command("review")
	await snap("compare")
	m.command("review")
	m.command("tab/merchant")
	await snap("merchant")
	m.command("tab/ledger")
	await snap("collection")
	m.command("filter/1")
	await snap("weapons")
	m.command("back")
	m.command("hero/0")
	await snap("hero")
	m.command("back")
	m.command("recruit")
	await snap("trade")
	m.command("back")
	m.command("start")
	m.command("champion/2")
	m.command("sign")
	await create_timer(0.45).timeout
	await snap("battle")
	m.fight.units[1].kills = 3
	m.fight.result = "victory"
	await create_timer(1.1).timeout
	await snap("loot")
	m.command("spoils")
	while m.modal=="event": m.command("resolve/1")
	await snap("spoils")
	m.command("back")
	m.game.location=5
	m.place=5
	m.game.fame=60
	m.command("start")
	m.fight.result="victory"
	await create_timer(1.1).timeout
	m.command("accept")
	await snap("ending")
	m.command("continue_company")
	await snap("relic")
	m.mixer.stop()
	await create_timer(.18).timeout
	if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	quit()
