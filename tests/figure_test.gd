extends SceneTree
## Compare rendered pixels with an empty slot at both scales. Needs a display.
const Catalog = preload("res://catalog.gd")

class Probe extends "res://canvas.gd":
	var kit := {}
	func _draw():
		var unit := {"portrait":0, "gear":kit}
		warrior(unit,Rect2(0,0,500,750))
		warrior(unit,Rect2(522,320,66,99))

var probe := Probe.new()
var view := SubViewport.new()

func _initialize():
	_run.call_deferred()

func _capture(kit:Dictionary) -> Array:
	probe.kit = kit
	probe.queue_redraw()
	await RenderingServer.frame_post_draw
	var picture := view.get_texture().get_image()
	return [hash(picture.get_region(Rect2i(0,0,500,750)).get_data()),
		hash(picture.get_region(Rect2i(504,300,104,140)).get_data())]

func _run():
	if DisplayServer.get_name()=="headless":
		printerr("Use a graphical Godot session to check rendered gear.")
		quit(1)
		return
	view.size = Vector2i(608,750)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	view.add_child(probe)
	var empty := await _capture({})
	var count := 0
	for item in Catalog.base_items()+Catalog.relics():
		var pixels := await _capture({item.slot:item})
		if empty[0]==pixels[0] or empty[1]==pixels[1]:
			printerr("No visible change: ", item.name, " at ", "large" if empty[0]==pixels[0] else "small", " scale")
		else:
			count += 1
	print("Visible items at both scales: ", count, " / 212")
	quit(0 if count==212 else 1)
