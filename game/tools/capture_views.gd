extends Node
## CaptureViews — служебная съёмка зон станции для отчёта W1.3.
## Запуск (нужен реальный рендер, не --headless):
##   godot --path game --rendering-method gl_compatibility res://tools/capture_views.tscn
## Каталог вывода задаётся переменной окружения SHOTS_DIR (по умолчанию res://_shots).
## Каждый кадр проверяется: пустой/однотонный кадр = провал съёмки (exit 1).
## Диагностика уходит в лог CI аннотациями ::warning:: — читается через Check Runs API.

const StationScene := preload("res://world/station.tscn")
const L := preload("res://world/station_layout.gd")
const SHOT_SIZE := Vector2i(800, 450)
const FRAMES_PER_SHOT := 2
const TIME_BUDGET_MS := 240000
const WATCHDOG_SEC := 420.0
const LIGHTS_PER_SHOT := 3

var _vp: SubViewport
var _station: Node3D
var _cam: Camera3D
var _failures: int = 0
var _report: Array = []
var _use_root: bool = false
var _started_ms: int = 0
var _lights: Array = []

func _ready() -> void:
	_started_ms = Time.get_ticks_msec()
	Engine.max_fps = 0
	# Сторож: даже если кадр не дорисуется, шаг завершится и отдаст диагностику.
	var watchdog := Timer.new()
	watchdog.wait_time = WATCHDOG_SEC
	watchdog.one_shot = true
	watchdog.timeout.connect(_on_watchdog)
	add_child(watchdog)
	watchdog.start()
	# Явный «сигнальный» цвет очистки: если кадр залит им — сцена не рисуется.
	RenderingServer.set_default_clear_color(Color(1.0, 0.0, 1.0))
	_diag("ENV", {
		"display": DisplayServer.get_name(),
		"driver": RenderingServer.get_current_rendering_driver_name(),
		"method": RenderingServer.get_current_rendering_method(),
		"adapter": RenderingServer.get_video_adapter_name(),
	})
	_vp = SubViewport.new()
	_vp.size = SHOT_SIZE
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.msaa_3d = Viewport.MSAA_DISABLED
	add_child(_vp)
	_station = StationScene.instantiate()
	_diag("STATION_SCRIPT", {
		"has_script": _station.get_script() != null,
		"class": _station.get_class(),
		"has_build": _station.has_method("build"),
	})
	_vp.add_child(_station)
	if _station.has_method("build"):
		_station.call("build")
	if _station.get_child_count() == 0:
		# Сцена не собрала станцию — строим напрямую из класса (тот же код).
		_diag("REBUILD", {"mode": "Station.new"})
		_station.queue_free()
		_station = Station.new()
		_vp.add_child(_station)
	_cam = Camera3D.new()
	_cam.fov = 72.0
	_cam.far = 220.0
	_vp.add_child(_cam)
	_cam.make_current()
	await get_tree().process_frame
	var lights := _disable_shadows(_station)
	_lights = _collect_lights(_station)
	_diag("SCENE", {
		"lights_no_shadow": lights,
		"station_children": _station.get_child_count(),
		"in_tree": _station.is_inside_tree(),
		"meshes": _count_meshes(_station),
		"vp_camera": _vp.get_camera_3d() != null,
		"vp_size": [_vp.size.x, _vp.size.y],
		"root_size": [get_window().size.x, get_window().size.y],
	})
	await _capture_all()
	_write_report()
	print("CAPTURE DONE, failures=", _failures)
	get_tree().quit(1 if _failures > 0 else 0)

func _on_watchdog() -> void:
	_diag("WATCHDOG", {"elapsed_ms": Time.get_ticks_msec() - _started_ms,
		"shots": _report.size()})
	_failures += 1
	_write_report()
	get_tree().quit(1)

func _collect_lights(root: Node) -> Array:
	var out: Array = []
	for child in root.get_children():
		if child is OmniLight3D or child is SpotLight3D:
			out.append(child)
		out.append_array(_collect_lights(child))
	return out

## На кадр оставляем только ближайшие источники: программный рендер иначе
## считает все ~20 ламп для каждого меша и кадр длится десятки секунд.
func _select_lights(pos: Vector3) -> void:
	var sorted := _lights.duplicate()
	sorted.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return a.global_position.distance_squared_to(pos) < b.global_position.distance_squared_to(pos))
	for i in range(sorted.size()):
		sorted[i].visible = i < LIGHTS_PER_SHOT

## Программный GL (llvmpipe) рисует тени очень долго — для съёмки они не нужны.
func _disable_shadows(root: Node) -> int:
	var n := 0
	for child in root.get_children():
		if child is Light3D:
			child.shadow_enabled = false
			n += 1
		n += _disable_shadows(child)
	return n

func _count_meshes(root: Node) -> int:
	var n := 0
	for child in root.get_children():
		if child is MeshInstance3D:
			n += 1
		n += _count_meshes(child)
	return n

func _diag(tag: String, data: Dictionary) -> void:
	print("::warning::%s_DIAG %s" % [tag, JSON.stringify(data)])

func _out_dir() -> String:
	var dir := OS.get_environment("SHOTS_DIR")
	if dir == "":
		dir = "res://_shots"
	DirAccess.make_dir_recursive_absolute(dir)
	return dir

func _capture_all() -> void:
	var dir := _out_dir()
	Engine.max_fps = 0
	var targets: Array = L.ZONES.duplicate()
	targets.append(L.ZONE_ARCHIVE)
	for zone_id: String in targets:
		if Time.get_ticks_msec() - _started_ms > TIME_BUDGET_MS:
			_diag("BUDGET", {"skipped": zone_id, "ms": Time.get_ticks_msec() - _started_ms})
			_failures += 1
			continue
		var v: Dictionary = L.VIEWPOINTS[zone_id]
		_cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		_cam.global_position = v["pos"]
		_cam.look_at(v["look"], Vector3.UP)
		_select_lights(_cam.global_position)
		await _shoot(dir, zone_id)
	await _capture_plan(dir)

## План сверху: ортографическая камера, перекрытия и крыша скрыты.
func _capture_plan(dir: String) -> void:
	for node in get_tree().get_nodes_in_group("ceilings"):
		if node is GeometryInstance3D:
			node.visible = false
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.size = 18.0
	_cam.global_position = Vector3(0.0, 24.0, 0.0)
	_cam.look_at(Vector3(0.0, 0.0, 0.0), Vector3(0, 0, -1))
	_select_lights(Vector3.ZERO)
	await _shoot(dir, "plan")

func _shoot(dir: String, tag: String) -> void:
	var t0 := Time.get_ticks_msec()
	var diag := await _grab()
	diag["ms"] = Time.get_ticks_msec() - t0
	# Если SubViewport не рисует — один раз переключаемся на главное окно.
	if diag["ok"] != true and not _use_root:
		_use_root = true
		_vp.remove_child(_station)
		_vp.remove_child(_cam)
		get_window().add_child(_station)
		get_window().add_child(_cam)
		get_window().size = SHOT_SIZE
		_cam.make_current()
		_diag("FALLBACK", {"mode": "root_window"})
		diag = await _grab()
	diag["tag"] = tag
	diag["root"] = _use_root
	_report.append(diag)
	_diag("SHOT", diag)
	if diag["ok"] != true:
		printerr("CAPTURE FAIL: ", tag, " ", JSON.stringify(diag))
		_failures += 1
		return
	var img := _current_image()
	var path := dir.path_join(tag + ".png")
	var err := img.save_png(path)
	if err != OK:
		printerr("CAPTURE FAIL (save ", err, "): ", path)
		_failures += 1
	else:
		print("SHOT ", tag, " -> ", path)

func _viewport() -> Viewport:
	return get_window() if _use_root else _vp

func _current_image() -> Image:
	return _viewport().get_texture().get_image()

func _grab() -> Dictionary:
	for i in range(FRAMES_PER_SHOT):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	return _diagnose(_current_image())

## Кадр годен, если он полноразмерный и содержит сцену, а не однотонную заливку.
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
	var ok := w >= 640 and h >= 360 and colors >= 24 and mean > 0.01
	return {
		"ok": ok, "w": w, "h": h, "colors": colors,
		"mean": snappedf(mean, 0.001),
		"px0": img.get_pixel(0, 0).to_html(false),
		"pxc": img.get_pixel(w / 2, h / 2).to_html(false),
	}

func _write_report() -> void:
	var path := _out_dir().path_join("capture_report.json")
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"failures": _failures, "shots": _report}, "\t"))
		f.close()
