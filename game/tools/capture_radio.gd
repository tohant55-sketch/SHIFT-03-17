extends Node
## CaptureRadio — съёмка радиоприёмника (W1.8) в реальной игре (main.tscn).
## Кадры: radio_off (приёмник выкл, подсказка E и шкала «выкл»), radio_on_canon
## (part3: авто-включение, канонический субтитр, шкала 148.5), radio_tuned
## (T: частота 121.3 на шкале). Съёмка — визуальное дополнение к функциональным
## тестам test_radio.gd, не замена (план W1.8 §6).
## Запуск: godot --path game --rendering-method gl_compatibility
##         res://tools/capture_radio.tscn ; каталог вывода: SHOTS_DIR.

const MainScene := preload("res://main.tscn")
const SHOT_SIZE := Vector2i(1280, 720)
const SHOT_TAGS: Array[String] = ["radio_off", "radio_on_canon", "radio_tuned"]
const CANON_PART3 := "Максим, не выходи из комнаты. Я знаю, что ты уже видел меня."

var _main: Node
var _player: PlayerController
var _controller: InteractionController
var _radio: Node
var _subs: Node
var _receiver: Node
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
	_radio = get_node_or_null("/root/RadioSystem")
	_subs = _main.get_node_or_null("Subtitles")
	_receiver = _find_receiver(_main)
	_prog("nodes_ok")
	if _player == null or _controller == null or _radio == null \
			or _subs == null or _receiver == null:
		_finish()
		return
	await _capture_all()
	_prog("capture_all_done")
	_finish()

func _capture_all() -> void:
	# 1. Приёмник выключен: подсказка E и шкала «выкл».
	await _aim(Vector3(-8.90, 0.0, -5.60), Vector3(-8.90, 0.95, -6.95))
	var current: Node = _controller.get_current()
	_check(current != null
		and current.get_prompt(_player) == "Осмотреть: Радиоприёмник",
		"receiver prompt is examine")
	_check(not _radio.is_on(), "radio off at start")
	_check(_receiver.get_dial_text() == "выкл", "dial shows off")
	await _shot("radio_off")
	# 2. part3: авто-включение + канонический субтитр + шкала 148.5.
	var game := get_node_or_null("/root/Game")
	if game:
		game.set_chapter("part3")
	await _settle(10)
	_check(_radio.is_on(), "part3 auto-on")
	_check(_subs.is_subtitle_visible()
		and _subs.get_subtitle_text().contains(CANON_PART3),
		"canon subtitle visible")
	_check(_receiver.get_dial_text().contains("148.5"), "dial shows 148.5")
	await _shot("radio_on_canon")
	# 3. T в радиусе: частота 121.3 на шкале.
	var ev := InputEventAction.new()
	ev.action = "radio_tune"
	ev.pressed = true
	Input.parse_input_event(ev)
	await _settle(8)
	_check(is_equal_approx(_radio.get_frequency(), 121.3), "tune changes freq")
	_check(_receiver.get_dial_text().contains("121.3"), "dial shows 121.3")
	await _shot("radio_tuned")
	for tag: String in SHOT_TAGS:
		var found := false
		for entry: Dictionary in _shots:
			if entry.get("tag") == tag:
				found = true
		if not found:
			_missing.append(tag)

func _find_receiver(node: Node) -> Node:
	if node.name == "RadioControl":
		return node
	for child: Node in node.get_children():
		var found := _find_receiver(child)
		if found != null:
			return found
	return null

func _check(cond: bool, what: String) -> void:
	_checks[what] = cond
	print("RADIO_DIAG %s: %s" % ["OK" if cond else "FAIL", what])

func _prog(stage: String) -> void:
	print("RADIO_PROG %s" % stage)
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
		print("RADIO_DIAG save error %s: %s" % [tag, err])
		return
	_shots.append(_report_entry(tag, _mean(image)))
	print("RADIO_DIAG shot %s mean=%.4f" % [tag, _mean(image)])

func _report_entry(tag: String, mean: float) -> Dictionary:
	return {
		"tag": tag,
		"mean": roundf(mean * 1000.0) / 1000.0,
		"is_on": _radio.is_on(),
		"freq": _radio.get_frequency(),
		"dial": _receiver.get_dial_text(),
		"subtitle": _subs.get_subtitle_text(),
		"subtitle_visible": _subs.is_subtitle_visible(),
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
	var f := FileAccess.open("%s/radio_report.json" % _out_dir(), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(report, "\t"))
		f.close()
	print("RADIO_DIAG finish ok=%s failed=%s missing=%s" % [ok, failed, _missing])
	get_tree().quit(0 if ok else 1)
