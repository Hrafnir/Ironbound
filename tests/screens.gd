extends SceneTree
# Render the live game in an isolated save for visual QA.
var main
var out := "/private/tmp/ironbound_" if OS.get_name()=="macOS" else "user://ironbound_"
func _initialize():
	_run.call_deferred()

func snap(label:String):
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	print(label, " ", image.get_size())
	image.save_png(out+label+".png")

func _run():
	main = load("res://main.tscn").instantiate()
	main.save_path = "user://screens-%s.save"%Time.get_ticks_usec()
	main.muted = false
	main.mixer.mute(false)
	root.add_child(main)
	await snap("map")
	if "extra" in OS.get_cmdline_user_args():
		main.command("site/1")
		await snap("travel")
		main.command("site/0")
		for k in ["hero/0","camp","recruit","help","menu","log"]:
			main.command(k)
			await snap(k.get_slice("/",0))
			main.open("")
	main.command("start")
	main.command("champion/2")
	if "extra" in OS.get_cmdline_user_args(): await snap("oath")
	main.command("sign")
	await create_timer(0.42).timeout
	await snap("battle")
	if "extra" in OS.get_cmdline_user_args():
		main.command("unit/1")
		main.mouse = main.board.center(main.fight.units[4].pos)
		main.command("skill")
		await snap("skill")
		main.fight.result = "victory"
		await create_timer(0.2).timeout
		await snap("report")
		main.command("accept")
		await snap("event")
		main.command("resolve/1")
		main.command("hero/2")
		await create_timer(3).timeout
		await snap("talent")
		main.open("")
		main.game.fame = 60
		main.game.recruit()
		main.game.recruit()
		await snap("company")
		for id in [4,5]:
			main.game.location = id
			main.place = id
			main.command("start")
			if main.modal: main.command("sign")
			await create_timer(.55).timeout
			await snap("coast" if id==4 else "fort")
			main.command("flee")
			await create_timer(.8).timeout
			main.command("accept")
	main.mixer.stop()
	DirAccess.remove_absolute(main.save_path)
	await create_timer(0.18).timeout
	quit()
