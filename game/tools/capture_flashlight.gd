extends Node
## CaptureFlashlight — съёмка фонаря в реальной игре (W1.5).
## Запускает main.tscn, гасит свет генераторной рубильником и снимает пару
## кадров «фонарь выкл / вкл» с проверкой, что луч реально осветил геометрию
## (яркость кадра растёт). Также: батарея, нулевой заряд, луч в архиве.
##
## Запуск: godot --path game --rendering-method gl_compatibility
##         res://tools/capture_flashlight.tscn
## Каталог вывода: SHOTS_DIR (по умолчанию res://_shots).

const MainScene := preload("res://main.tscn")
const Config := preload("res://systems/flashlight/flashlight_config.gd")
const SHOT_SIZE := Vector2i(1280, 720)
const WATCHDOG_SEC := 240.0

var _main: Node
var _player: PlayerController
var _controller: InteractionController
var _flashlight: FlashlightSystem
var _prompt: CanvasLayer
var _report: Array = []
var _saved: Dictionary = {}
var _light_ok: bool = false
var _battery_ok: bool = false
var _started_ms: int = 0

func _ready() -> void:
	_started_ms = Time.get_ticks_msec()
	Engine.max_fps = 0
	var watchdog := Timer.new()
	watchdog.wait_time = WATCHDOG_SEC
	watchdog.one_shot = true
	watchdog.timeout.connect(_finish)
	add_child(watchdog)
	watchdog.start()
	get_window().size = SHOT_SIZE
	_main = MainScene.instantiate()
	add_child(_main)
	await _settle(8)
	_player = _main.get_node_or_null("Player")
	_controller = get_tree().get_first_node_in_group("interaction_controller")
	_flashlight = get_tree().get_first_node_in_group("flashlight_system")
	_prompt = _main.get_node_or_null("InteractionPrompt")
	_diag("SETUP", {"player": _player != null, "controller": _controller != null,
		"flashlight": _flashlight != null})
	if _player == null or _flashlight == null:
		_finish()
		return
	await _capture_all()
	_finish()

func _capture_all() -> void:
	var dir := _out_dir()
	# 1–2. Тёмная генераторная: рубильник выкл, фонарь выкл → вкл.
	var sw := _switch("main_breaker")
	if sw:
		sw.set_state(false)
	await _aim(Vector3(2.40, 0.0, -5.00), Vector3(2.40, 1.30, -7.00))
	_flashlight.turn_off()
	await _settle(12)
	var off_mean := await _shoot(dir, "flashlight_off_dark", false)
	_flashlight.try_turn_on()
	await _settle(12)
	var on_mean := await _shoot(dir, "flashlight_on_lit", false)
	_light_ok = on_mean > off_mean + 0.02
	_diag("LIGHT_CHECK", {"off": off_mean, "on": on_mean, "brighter": _light_ok})
	# 3–4. Батарея: подсказка, затем подбор с реальным пополнением.
	_flashlight.set_state({"charge": 40.0, "is_on": true})
	await _aim(Vector3(-1.60, 0.0, 5.50), Vector3(-1.60, 0.55, 6.60))
	await _settle(12)
	await _shoot(dir, "battery_prompt", true)
	var before := _flashlight.charge
	if _controller:
		_controller.try_interact()
	await _settle(8)
	_battery_ok = _flashlight.charge > before
	_diag("BATTERY", {"before": before, "after": _flashlight.charge, "recharged": _battery_ok})
	await _shoot(dir, "battery_taken", false)
	# 5. Нулевой заряд: фонарь гаснет, включение невозможно.
	_flashlight.set_state({"charge": 0.0, "is_on": true})
	await _aim(Vector3(2.40, 0.0, -5.00), Vector3(2.40, 1.30, -7.00))
	await _settle(8)
	await _shoot(dir, "flashlight_zero", false)
	_diag("ZERO", {"charge": _flashlight.charge, "is_on": _flashlight.is_on,
		"turn_on_refused": not _flashlight.try_turn_on()})
	# 6. Луч в архиве на стеллажах.
	_flashlight.set_state({"charge": 80.0, "is_on": true})
	await _aim(Vector3(-1.00, 0.0, -3.60), Vector3(-2.55, 1.10, -4.60))
	await _settle(12)
	await _shoot(dir, "archive_beam", false)

func _switch(id: String) -> SwitchInteractable:
	for node in get_tree().get_nodes_in_group("interactables"):
		if node is SwitchInteractable and node.switch_id == id:
			return node
	return null

## Тангаж — после оседания игрока на пол, из фактической позиции камеры.
func _aim(pos: Vector3, look: Vector3) -> void:
	_player.velocity = Vector3.ZERO
	_player.global_position = pos
	var flat := Vector3(look.x, pos.y, look.z)
	if flat.distance_to(pos) > 0.01:
		_player.look_at(flat, Vector3.UP)
	await _settle(12)
	var cam := _player.get_camera()
	if cam:
		var dir := (look - cam.global_position).normalized()
		cam.get_parent().rotation.x = atan2(dir.y, Vector2(dir.x, dir.z).length())
	if _controller:
		_controller.set_input_enabled(false)
		_controller.set_input_enabled(true)

func _shoot(dir: String, tag: String, expect_prompt: bool) -> float:
	await RenderingServer.frame_post_draw
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var mean := _mean(img)
	var prompt_text := ""
	var prompt_shown := false
	if _prompt and _prompt.has_method("get_prompt_text"):
		prompt_text = _prompt.get_prompt_text()
		prompt_shown = _prompt.is_shown()
	var diag := {"tag": tag, "w": img.get_width() if img else 0,
		"h": img.get_height() if img else 0, "mean": snappedf(mean, 0.001),
		"prompt": prompt_text, "prompt_shown": prompt_shown,
		"charge": snappedf(_flashlight.charge, 0.1), "is_on": _flashlight.is_on,
		"ms": Time.get_ticks_msec() - _started_ms}
	_report.append(diag)
	_diag("SHOT", diag)
	var ok := img != null and not img.is_empty() and img.get_width() >= 640
	if expect_prompt:
		ok = ok and prompt_shown and prompt_text != ""
	if not ok:
		printerr("CAPTURE FAIL: ", tag)
		return mean
	if img.save_png(dir.path_join(tag + ".png")) == OK:
		_saved[tag] = true
		print("SHOT ", tag, " -> ", dir.path_join(tag + ".png"))
	return mean

## Средняя яркость по сетке 64×36 (как в capture_views).
func _mean(img: Image) -> float:
	if img == null or img.is_empty():
		return 0.0
	var w := img.get_width()
	var h := img.get_height()
	var lum := 0.0
	var samples := 0
	for gy in range(36):
		for gx in range(64):
			var x := int((float(gx) + 0.5) / 64.0 * float(w))
			var y := int((float(gy) + 0.5) / 36.0 * float(h))
			lum += img.get_pixel(mini(x, w - 1), mini(y, h - 1)).get_luminance()
			samples += 1
	return lum / float(maxi(samples, 1))

func _settle(frames: int) -> void:
	for i in range(frames):
		await get_tree().process_frame

func _out_dir() -> String:
	var dir := OS.get_environment("SHOTS_DIR")
	if dir == "":
		dir = "res://_shots"
	DirAccess.make_dir_recursive_absolute(dir)
	return dir

func _diag(tag: String, data: Dictionary) -> void:
	print("::warning::%s_DIAG %s" % [tag, JSON.stringify(data)])

func _finish() -> void:
	var required := ["flashlight_off_dark", "flashlight_on_lit", "battery_prompt",
		"battery_taken", "flashlight_zero", "archive_beam"]
	var missing: Array = []
	for tag: String in required:
		if not _saved.has(tag):
			missing.append(tag)
	_diag("RESULT", {"saved": _saved.keys(), "missing": missing,
		"light_ok": _light_ok, "battery_ok": _battery_ok})
	var f := FileAccess.open(_out_dir().path_join("flashlight_report.json"), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"missing": missing, "light_ok": _light_ok,
			"battery_ok": _battery_ok, "shots": _report}, "\t"))
		f.close()
	var failed := missing.size() > 0 or not _light_ok or not _battery_ok
	print("CAPTURE DONE, missing=", missing.size(), " light_ok=", _light_ok)
	get_tree().quit(1 if failed else 0)
