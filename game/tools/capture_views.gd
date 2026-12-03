extends Node
## CaptureViews — служебная съёмка зон станции для отчёта W1.3.
## Запуск (нужен реальный рендер, не --headless):
##   godot --path game --rendering-method gl_compatibility res://tools/capture_views.tscn
## Каталог вывода задаётся переменной окружения SHOTS_DIR (по умолчанию res://_shots).
## В CI выполняется под Xvfb с программным OpenGL (llvmpipe).

const StationScene := preload("res://world/station.tscn")
const L := preload("res://world/station_layout.gd")

var _cam: Camera3D
var _failures: int = 0

func _ready() -> void:
	var station := StationScene.instantiate()
	add_child(station)
	_cam = Camera3D.new()
	_cam.fov = 72.0
	_cam.far = 220.0
	add_child(_cam)
	_cam.make_current()
	await _capture_all()
	print("CAPTURE DONE, failures=", _failures)
	get_tree().quit(1 if _failures > 0 else 0)

func _capture_all() -> void:
	var dir := OS.get_environment("SHOTS_DIR")
	if dir == "":
		dir = "res://_shots"
	DirAccess.make_dir_recursive_absolute(dir)
	var targets: Array = L.ZONES.duplicate()
	targets.append(L.ZONE_ARCHIVE)
	for zone_id: String in targets:
		var v: Dictionary = L.VIEWPOINTS[zone_id]
		_cam.global_position = v["pos"]
		_cam.look_at(v["look"], Vector3.UP)
		for i in range(8):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		if img == null or img.is_empty():
			printerr("CAPTURE FAIL (empty image): ", zone_id)
			_failures += 1
			continue
		var path := dir.path_join(zone_id + ".png")
		var err := img.save_png(path)
		if err != OK:
			printerr("CAPTURE FAIL (save ", err, "): ", path)
			_failures += 1
		else:
			print("SHOT ", zone_id, " -> ", path, " ", img.get_width(), "x", img.get_height())
	await _capture_plan(dir)

## План сверху: ортографическая камера, перекрытия и крыша скрыты.
func _capture_plan(dir: String) -> void:
	for node in get_tree().get_nodes_in_group("ceilings"):
		if node is GeometryInstance3D:
			node.visible = false
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.size = 30.0
	_cam.global_position = Vector3(0.0, 24.0, 0.0)
	_cam.look_at(Vector3(0.0, 0.0, 0.0), Vector3(0, 0, -1))
	for i in range(8):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		printerr("CAPTURE FAIL (empty plan)")
		_failures += 1
		return
	var err := img.save_png(dir.path_join("plan.png"))
	if err != OK:
		printerr("CAPTURE FAIL (plan save ", err, ")")
		_failures += 1
	else:
		print("SHOT plan -> ", dir.path_join("plan.png"))
