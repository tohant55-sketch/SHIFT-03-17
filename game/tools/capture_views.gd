extends Node
## CaptureViews — служебная съёмка зон станции для отчёта W1.3.
## Запуск (нужен реальный рендер, не --headless):
##   godot --path game --rendering-method gl_compatibility res://tools/capture_views.tscn
## Каталог вывода задаётся переменной окружения SHOTS_DIR (по умолчанию res://_shots).
##
## Два прохода: сначала плоское освещение (быстро, программный GL), затем полное
## освещение с ближними лампами, если остаётся бюджет времени. Lit-кадр перезаписывает
## flat-кадр только когда он прошёл самопроверку. Пустой кадр никогда не считается успехом.
## Диагностика уходит в лог CI аннотациями ::warning:: (Check Runs API).

const StationScene := preload("res://world/station.tscn")
const L := preload("res://world/station_layout.gd")
const SHOT_SIZE := Vector2i(1280, 720)
const FRAMES_PER_SHOT := 3
const LIT_MAX_FLAT_MS := 90000
const LIT_SIZE := Vector2i(1280, 720)
const WATCHDOG_SEC := 400.0
const LIGHTS_PER_SHOT := 8
const MIN_COLORS := 5

var _vp: SubViewport
var _station: Node3D
var _cam: Camera3D
var _report: Array = []
var _saved: Dictionary = {}
var _lights: Array = []
var _meshes: Array = []
var _orig_mats: Dictionary = {}
var _flat_mats: Dictionary = {}
var _env: Environment
var _started_ms: int = 0
var _lit_mode: bool = false

func _ready() -> void:
	_started_ms = Time.get_ticks_msec()
	Engine.max_fps = 0
	var watchdog := Timer.new()
	watchdog.wait_time = WATCHDOG_SEC
	watchdog.one_shot = true
	watchdog.timeout.connect(_on_watchdog)
	add_child(watchdog)
	watchdog.start()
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
	_vp.add_child(_station)
	# Всё удешевление рендера — ДО первого кадра: иначе первый же кадр считает
	# тени и все ~20 ламп на программном GL и длится минуты (сторож его не прервёт).
	_lights = _collect(_station, "light")
	_meshes = _collect(_station, "mesh")
	_env = _find_env(_station)
	for light in _lights:
		light.shadow_enabled = false
	_set_flat(true)
	_cam = Camera3D.new()
	_cam.fov = 72.0
	_cam.far = 220.0
	_vp.add_child(_cam)
	_cam.make_current()
	await get_tree().process_frame
	_diag("SCENE", {
		"station_children": _station.get_child_count(),
		"meshes": _meshes.size(),
		"lights": _lights.size(),
		"env": _env != null,
	})
	await _capture_all()
	_finish()

func _capture_all() -> void:
	var dir := _out_dir()
	await _pass(dir, "flat")
	var flat_ms := Time.get_ticks_msec() - _started_ms
	# Полный свет пробуем только если плоский проход оказался быстрым.
	if flat_ms < LIT_MAX_FLAT_MS:
		_vp.size = LIT_SIZE
		_set_flat(false)
		await _pass(dir, "lit")
	else:
		_diag("BUDGET", {"lit_skipped": true, "flat_ms": flat_ms})

func _pass(dir: String, mode: String) -> void:
	var targets: Array = L.ZONES.duplicate()
	targets.append(L.ZONE_ARCHIVE)
	for zone_id: String in targets:
		var v: Dictionary = L.VIEWPOINTS[zone_id]
		_cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		_cam.global_position = v["pos"]
		_cam.look_at(v["look"], Vector3.UP)
		_select_lights(_cam.global_position)
		await _shoot(dir, zone_id, mode)
	await _capture_plan(dir, mode)

## План сверху: ортографическая камера, перекрытия и крыша скрыты.
func _capture_plan(dir: String, mode: String) -> void:
	var hidden: Array = []
	for node in get_tree().get_nodes_in_group("ceilings"):
		if node is GeometryInstance3D:
			node.visible = false
			hidden.append(node)
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.size = 18.0
	_cam.global_position = Vector3(0.0, 24.0, 0.0)
	_cam.look_at(Vector3(0.0, 0.0, 0.0), Vector3(0, 0, -1))
	_select_lights(Vector3.ZERO)
	await _shoot(dir, "plan", mode)
	# Потолки возвращаются: следующие проходы (lit) снимают комнаты целиком.
	for node in hidden:
		(node as GeometryInstance3D).visible = true

func _shoot(dir: String, tag: String, mode: String) -> void:
	var t0 := Time.get_ticks_msec()
	for i in range(FRAMES_PER_SHOT):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := _vp.get_texture().get_image()
	var diag := _diagnose(img)
	diag["tag"] = tag
	diag["mode"] = mode
	diag["ms"] = Time.get_ticks_msec() - t0
	_report.append(diag)
	_diag("SHOT", diag)
	if diag["ok"] != true:
		printerr("CAPTURE FAIL: ", tag, " ", mode)
		return
	var path := dir.path_join(tag + ".png")
	if img.save_png(path) != OK:
		printerr("CAPTURE SAVE FAIL: ", path)
		return
	_saved[tag] = mode
	print("SHOT ", tag, " (", mode, ") -> ", path)

# --- Освещение ---

## Плоский проход: unshaded-материалы, без тумана и ламп — дешёвый рендер,
## гарантированный даже на программном GL. Геометрия и пропорции видны полностью.
func _set_flat(on: bool) -> void:
	_lit_mode = not on
	if _env:
		_env.fog_enabled = not on
		_env.ambient_light_energy = 0.45 if not on else 1.0
	for mi: MeshInstance3D in _meshes:
		if on:
			var src := mi.material_override as StandardMaterial3D
			_orig_mats[mi] = mi.material_override
			mi.material_override = _flat_material(src)
		else:
			mi.material_override = _orig_mats.get(mi)
	for light in _lights:
		light.visible = not on

func _flat_material(src: StandardMaterial3D) -> StandardMaterial3D:
	var key := src.get_instance_id() if src else 0
	if _flat_mats.has(key):
		return _flat_mats[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if src:
		m.albedo_color = src.albedo_color
		m.transparency = src.transparency
		m.cull_mode = src.cull_mode
	else:
		m.albedo_color = Color(0.55, 0.58, 0.62)
	_flat_mats[key] = m
	return m

## На кадр оставляем только ближайшие лампы: иначе программный рендер считает
## все ~20 источников для каждого меша и кадр длится десятки секунд.
func _select_lights(pos: Vector3) -> void:
	if not _lit_mode:
		return
	var sorted := _lights.duplicate()
	sorted.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		var da := a.global_position.distance_squared_to(pos)
		var db := b.global_position.distance_squared_to(pos)
		return da < db)
	for i in range(sorted.size()):
		sorted[i].visible = i < LIGHTS_PER_SHOT

func _collect(root: Node, kind: String) -> Array:
	var out: Array = []
	for child in root.get_children():
		if kind == "light" and child is Light3D:
			out.append(child)
		elif kind == "mesh" and child is MeshInstance3D:
			out.append(child)
		out.append_array(_collect(child, kind))
	return out

func _find_env(root: Node) -> Environment:
	for child in root.get_children():
		if child is WorldEnvironment:
			return child.environment
		var found := _find_env(child)
		if found:
			return found
	return null

# --- Проверка кадров и отчёт ---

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
	var ok := w >= 640 and h >= 360 and colors >= MIN_COLORS and mean > 0.01
	return {
		"ok": ok, "w": w, "h": h, "colors": colors,
		"mean": snappedf(mean, 0.001),
		"px0": img.get_pixel(0, 0).to_html(false),
	}

## Диагностика уходит в лог CI аннотацией — читается через Check Runs API.
func _diag(tag: String, data: Dictionary) -> void:
	print("::warning::%s_DIAG %s" % [tag, JSON.stringify(data)])

func _out_dir() -> String:
	var dir := OS.get_environment("SHOTS_DIR")
	if dir == "":
		dir = "res://_shots"
	DirAccess.make_dir_recursive_absolute(dir)
	return dir

func _on_watchdog() -> void:
	_diag("WATCHDOG", {"elapsed_ms": Time.get_ticks_msec() - _started_ms,
		"saved": _saved.size()})
	_finish()

func _finish() -> void:
	var required: Array = L.ZONES.duplicate()
	required.append(L.ZONE_ARCHIVE)
	required.append("plan")
	var missing: Array = []
	for tag: String in required:
		if not _saved.has(tag):
			missing.append(tag)
	_diag("RESULT", {"saved": _saved, "missing": missing,
		"elapsed_ms": Time.get_ticks_msec() - _started_ms})
	var path := _out_dir().path_join("capture_report.json")
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"saved": _saved, "missing": missing,
			"shots": _report}, "\t"))
		f.close()
	print("CAPTURE DONE, missing=", missing.size())
	get_tree().quit(1 if missing.size() > 0 else 0)
