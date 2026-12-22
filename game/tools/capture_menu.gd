extends Node
## CaptureMenu — приёмочный снимок главного меню (V6): main.tscn добавляется
## прямо в корень дерева (меню-режим), ждём кадры, пишем SHOTS_DIR/menu.png.
## Узел работает при paused-дереве, поэтому process_mode = ALWAYS.

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	OS.set_environment("SHIFT_NO_PAUSE", "1")
	var main: Node = load("res://main.tscn").instantiate()
	get_tree().root.add_child(main)
	for i in range(40):
		await get_tree().process_frame
	var img := get_tree().root.get_texture().get_image()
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
