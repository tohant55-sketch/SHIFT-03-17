extends Node
## CaptureHud — съёмка базового HUD (W1.7) в реальной игре (main.tscn).
## Кадры: hud_initial (часы/заряд/цель/инвентарь начально), hud_drain_light
## (фонарь включён, заряд падает), hud_item (предмет в строке инвентаря).
## Тексты HUD читаются из API узла и сохраняются в hud_report.json.
## Запуск: godot --path game --rendering-method gl_compatibility
##         res://tools/capture_hud.tscn ; каталог вывода: SHOTS_DIR.

const MainScene := preload("res://main.tscn")
const SHOT_SIZE := Vector2i(1280, 720)
const SHOT_TAGS: Array[String] = ["hud_initial", "hud_drain_light", "hud_item"]

var _main: Node
var _player: PlayerController
var _controller: InteractionController
var _hud: Hud
var _flashlight: FlashlightSystem
var _shots: Array = []
var _checks: Dictionary = {}
var _missing: Array = []
var _done: bool = false
var _progress: FileAccess

func _ready() -> void:
	_prog("ready_start")
	Engine.max_fps = 0
	var watchdog := Timer.new()
	watchdog.wait_time = 240.0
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
	_hud = _main.get_node_or_null("Hud")
	_flashlight = get_tree().get_first_node_in_group("flashlight_system")
	_prog("nodes_ok")
	if _player == null or _controller == null or _hud == null or _flashlight == null:
		_finish()
		return
	await _capture_all()
	_prog("capture_all_done")
	_finish()

func _capture_all() -> void:
	# 1. Начальное состояние HUD.
	await _settle(10)
	_check(_hud.is_hud_visible(), "hud visible at start")
	_check(_hud.get_clock_text() == "23:00", "initial clock 23:00")
	_check(_hud.get_charge_percent() == 100, "initial charge 100")
	_check(_hud.get_objective_text().contains("генератор"), "initial objective canon")
	_check(_hud.get_inventory_text() == "Карманы пусты", "initial inventory empty")
	await _shot("hud_initial")
	# 2. Фонарь включён: заряд падает, HUD обновляется.
	_flashlight.try_turn_on()
	Engine.time_scale = 4.0
	await _settle(60)
	Engine.time_scale = 1.0
	_check(_hud.get_charge_percent() < 100, "charge drains on hud")
	_check(_hud.get_charge_percent() == int(roundf(_flashlight.charge)),
		"hud charge matches flashlight")
	await _shot("hud_drain_light")
	# 3. Подбор предохранителя: строка инвентаря.
	await _aim(Vector3(7.60, 0.0, 5.40), Vector3(7.30, 0.99, 7.10))
	_check(_controller.try_interact(), "E picks fuse with hud")
	_check(_hud.get_inventory_text().contains("Запасной предохранитель"),
		"inventory line shows fuse")
	await _shot("hud_item")
	for tag: String in SHOT_TAGS:
		var found := false
		for entry: Dictionary in _shots:
			if entry.get("tag") == tag:
				found = true
		if not found:
			_missing.append(tag)

func _check(cond: bool, what: String) -> void:
	_checks[what] = cond
	print("HUD_DIAG %s: %s" % ["OK" if cond else "FAIL", what])

func _prog(stage: String) -> void:
	print("HUD_PROG %s" % stage)
	if _progress == null:
		_progress = FileAccess.open("%s/progress.txt" % _out_dir(), FileAccess.WRITE)
	if _progress:
		_progress.store_line("%s t=%d" % [stage, Time.get_ticks_msec()])
		_progress.flush()

func _shot(tag: String) -> void:
	await _settle(6)
	if DisplayServer.get_name() == "Dummy":
		_shots.append(_report_entry(tag, -1.0))
		return
	var image := get_viewport().get_texture().get_image()
	var err := image.save_png("%s/%s.png" % [_out_dir(), tag])
	if err != OK:
		print("HUD_DIAG save error %s: %s" % [tag, err])
		return
	_shots.append(_report_entry(tag, _mean(image)))
	print("HUD_DIAG shot %s mean=%.4f" % [tag, _mean(image)])

func _report_entry(tag: String, mean: float) -> Dictionary:
	return {
		"tag": tag,
		"mean": roundf(mean * 1000.0) / 1000.0,
		"clock": _hud.get_clock_text(),
		"charge": _hud.get_charge_percent(),
		"objective": _hud.get_objective_text(),
		"inventory": _hud.get_inventory_text(),
		"visible": _hud.is_hud_visible(),
	}

func _mean(image: Image) -> float:
	var small: Image = image.duplicate()
	small.convert(Image.FORMAT_RGB8)
	small.resize(160, 90)
	var total := 0.0
	for y in range(small.get_height()):
		for x in range(small.get_width()):
			var c: Color = small.get_pixel(x, y)
			total += (c.r + c.g + c.b) / 3.0
	return total / float(small.get_width() * small.get_height())

func _aim(pos: Vector3, look: Vector3) -> void:
	_player.velocity = Vector3.ZERO
	_player.global_position = pos
	var flat := Vector3(look.x, pos.y, look.z)
	if flat.distance_to(pos) > 0.01:
		_player.look_at(flat, Vector3.UP)
	await _settle(8)
	var cam := _player.get_camera()
	if cam:
		var dir := (look - cam.global_position).normalized()
		cam.get_parent().rotation.x = atan2(dir.y, Vector2(dir.x, dir.z).length())
	await _settle(6)

func _settle(frames: int) -> void:
	for i in range(frames):
		await get_tree().process_frame

func _out_dir() -> String:
	var dir := OS.get_environment("SHOTS_DIR")
	if dir == "":
		dir = "res://_shots"
	return dir

func _finish() -> void:
	if _done:
		return
	_done = true
	var failed: Array = []
	for key: String in _checks:
		if not bool(_checks[key]):
			failed.append(key)
	var ok := failed.is_empty() and _missing.is_empty()
	var report := {
		"checks": _checks,
		"failed": failed,
		"missing": _missing,
		"shots": _shots,
		"ok": ok,
	}
	var f := FileAccess.open("%s/hud_report.json" % _out_dir(), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(report, "\t"))
		f.close()
	print("HUD_DIAG finish ok=%s failed=%s missing=%s" % [ok, failed, _missing])
	get_tree().quit(0 if ok else 1)
