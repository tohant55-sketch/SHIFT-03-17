extends Node
## CaptureFigure — приёмочный снимок модели Неизвестного (V5): станция +
## фигура в коридоре, камера смотрит на силуэт; SHOTS_DIR/figure.png.

const StationScene := preload("res://world/station.tscn")
const FigureScript := preload("res://enemy/presence_figure.gd")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var station := StationScene.instantiate()
	add_child(station)
	var figure: PresenceFigure = FigureScript.new()
	add_child(figure)
	figure.show_at(Vector3(-2.0, 0.0, 0.0), "stand")
	figure.set_alpha(1.0)
	figure.face_toward(Vector3(-10.6, 1.65, 0.0))
	var cam := Camera3D.new()
	cam.fov = 62.0
	cam.far = 120.0
	add_child(cam)
	cam.global_position = Vector3(-9.2, 1.60, 0.0)
	cam.look_at(Vector3(-2.0, 1.30, 0.0), Vector3.UP)
	cam.make_current()
	for i in range(30):
		await get_tree().process_frame
	var img := get_tree().root.get_texture().get_image()
	var dir := OS.get_environment("SHOTS_DIR")
	if dir == "":
		dir = "res://_shots"
	DirAccess.make_dir_recursive_absolute(dir)
	var err := img.save_png(dir + "/figure.png")
	print("FIGURE_SHOT rc=", err, " size=", img.get_width(), "x", img.get_height())
	var f := FileAccess.open(dir + "/figure_report.json", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"figure_shot": err == OK}))
	get_tree().quit()
