extends Node
## CaptureViews — служебная съёмка зон станции для отчёта W1.3.
## Запуск (нужен реальный рендер, не --headless):
##   godot --path game --rendering-method gl_compatibility res://tools/capture_views.tscn
## Каталог вывода задаётся переменной окружения SHOTS_DIR (по умолчанию res://_shots).
## Рендер идёт в SubViewport с фиксированным размером — не зависит от размера окна.
## Каждый кадр проверяется на непустоту: пустой/однотонный кадр = провал съёмки.

const StationScene := preload("res://world/station.tscn")
const L := preload("res://world/station_layout.gd")
const SHOT_SIZE := Vector2i(1280, 720)

var _vp: SubViewport
var _cam: Camera3D
var _failures: int = 0
var _report: Array = []

func _ready() -> void:
	_vp = SubViewport.new()
	_vp.size = SHOT_SIZE
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.msaa_3d = Viewport.MSAA_2X
	add_child(_vp)
	var station := StationScene.instantiate()
	_vp.add_child(station)
	_cam = Camera3D.new()
	_cam.fov = 72.0
	_cam.far = 220.0
	_vp.add_child(_cam)
	_cam.make_current()
	await _capture_all()
	_write_report()
	print("CAPTURE DONE, failures=", _failures)
	get_tree().quit(1 if _failures > 0 else 0)

func _out_dir() -> String:
	var dir := OS.get_environment("SHOTS_DIR")
	if dir == "":
		dir = "res://_shots"
	DirAccess.make_dir_recursive_absolute(dir)
	return dir

func _capture_all() -> void:
	var dir := _out_dir()
	var targets: Array = L.ZONES.duplicate()
	targets.append(L.ZONE_ARCHIVE)
	for zone_id: String in targets:
		var v: Dictionary = L.VIEWPOINTS[zone_id]
		_cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		_cam.global_position = v["pos"]
		_cam.look_at(v["look"], Vector3.UP)
		await _shoot(dir, zone_id)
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
	await _shoot(dir, "plan")

func _shoot(dir: String, tag: String) -> void:
	for i in range(10):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := _vp.get_texture().get_image()
	var diag := _diagnose(img)
	diag["tag"] = tag
	_report.append(diag)
	# Диагностика уходит в лог CI как аннотация — читается через Check Runs API.
	print("::warning::SHOT_DIAG %s" % JSON.stringify(diag))
	if diag["ok"] != true:
		printerr("CAPTURE FAIL: ", tag, " ", JSON.stringify(diag))
		_failures += 1
		return
	var path := dir.path_join(tag + ".png")
	var err := img.save_png(path)
	if err != OK:
		printerr("CAPTURE FAIL (save ", err, "): ", path)
		_failures += 1
	else:
		print("SHOT ", tag, " -> ", path)

## Кадр считается годным, если он полноразмерный и содержит реальную сцену
## (много различных цветов), а не однотонную заливку/чёрный экран.
func _diagnose(img: Image) -> Dictionary:
	if img == null or img.is_empty():
		return {"ok": false, "reason": "empty", "w": 0, "h": 0, "colors": 0}
	var w := img.get_width()
	var h := img.get_height()
	var seen: Dictionary = {}
	var lum := 0.0
	var samples := 0
	for gy in range(36):
		for gx in range(64):
			var x := int((float(gx) + 0.5) / 64.0 * float(w))
			var y := int((float(gy) + 0.5) / 36.0 * float(h))
			var c := img.get_pixel(mini(x, w - 1), mini(y, h - 1))
			var key := int(c.r * 15.0) * 256 + int(c.g * 15.0) * 16 + int(c.b * 15.0)
			seen[key] = true
			lum += c.get_luminance()
			samples += 1
	var colors := seen.size()
	var mean := lum / float(maxi(samples, 1))
	var ok := w >= SHOT_SIZE.x and h >= SHOT_SIZE.y and colors >= 24 and mean > 0.01
	return {"ok": ok, "w": w, "h": h, "colors": colors, "mean": snappedf(mean, 0.001)}

func _write_report() -> void:
	var path := _out_dir().path_join("capture_report.json")
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"failures": _failures, "shots": _report}, "\t"))
		f.close()
