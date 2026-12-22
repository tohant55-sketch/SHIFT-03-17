extends Node
## CaptureMenu — приёмочный снимок главного меню (V6): main.tscn живёт в
## SubViewport (как в capture_views — надёжное чтение кадра), меню включается
## форсированно через SHIFT_MENU_FORCE=1. Пишет SHOTS_DIR/menu.png.

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	OS.set_environment("SHIFT_MENU_FORCE", "1")
	OS.set_environment("SHIFT_NO_PAUSE", "1")
	var vp := SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var main: Node = load("res://main.tscn").instantiate()
	vp.add_child(main)
	for i in range(40):
		await get_tree().process_frame
	var img := vp.get_texture().get_image()
	var dir := OS.get_environment("SHOTS_DIR")
	if dir == "":
		dir = "res://_shots"
	DirAccess.make_dir_recursive_absolute(dir)
	var err := img.save_png(dir + "/menu.png")
	print("MENU_SHOT rc=", err, " size=", img.get_width(), "x", img.get_height())
	var f := FileAccess.open(dir + "/menu_report.json", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"menu_shot": err == OK}))
	get_tree().quit()
