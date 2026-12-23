extends Node
## CaptureInteraction — съёмка взаимодействия в реальной игре (W1.4).
## Запускает main.tscn (станция + игрок + UI), наводит камеру на объекты,
## выполняет действия тем же путём, что и клавиша E, и снимает кадры главного
## окна — вместе с подсказкой и панелью осмотра.
##
## Запуск: godot --path game --rendering-method gl_compatibility
##         res://tools/capture_interaction.tscn
## Каталог вывода: SHOTS_DIR (по умолчанию res://_shots).

const MainScene := preload("res://main.tscn")
const SHOT_SIZE := Vector2i(1280, 720)
const WATCHDOG_SEC := 240.0

var _main: Node
var _player: PlayerController
var _controller: InteractionController
var _prompt: CanvasLayer
var _inspect: CanvasLayer
var _report: Array = []
var _saved: Dictionary = {}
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
	_controller = _main.get_node_or_null("InteractionController")
	_prompt = _main.get_node_or_null("InteractionPrompt")
	_inspect = _main.get_node_or_null("InspectPanel")
	_diag("SETUP", {
		"player": _player != null, "controller": _controller != null,
		"prompt": _prompt != null, "inspect": _inspect != null,
	})
	if _player == null or _controller == null:
		_finish()
		return
	await _capture_all()
	_finish()

func _capture_all() -> void:
	var dir := _out_dir()
	# 1. Подсказка на закрытой двери радиорубки.
	await _aim(Vector3(-7.40, 0.15, 0.40), Vector3(-7.40, 1.25, -1.40))
	await _settle(10)
	await _shoot(dir, "door_prompt", true)
	# 2. Та же дверь после взаимодействия — открыта.
	_controller.try_interact()
	await _settle(24)
	await _shoot(dir, "door_open", true)
	_controller.try_interact()
	await _settle(24)
	# 3. Запертая дверь архива — сюжетное ограничение до 04:00.
	await _aim(Vector3(-1.00, 0.15, 0.40), Vector3(-1.00, 1.25, -1.40))
	await _settle(10)
	await _shoot(dir, "archive_locked", true)
	_controller.try_interact()
	await _settle(6)
	await _shoot(dir, "archive_refused", true)
	# 4. Осмотр журнала наблюдений: подсказка, затем панель с текстом.
	await _aim(Vector3(-6.30, 0.15, -5.75), Vector3(-6.30, 0.85, -6.80))
	await _settle(10)
	await _shoot(dir, "examine_prompt", true)
	_controller.try_interact()
	await _settle(10)
	await _shoot(dir, "inspect_panel", false, true)
	if _inspect and _inspect.has_method("close_inspection"):
		_inspect.close_inspection()
	await _settle(6)
	# 5. Рубильник генераторной: подсказка и реальное отключение света.
	await _aim(Vector3(2.40, 0.15, -5.60), Vector3(2.40, 1.30, -6.92))
	await _settle(10)
	await _shoot(dir, "switch_prompt", true)
	_controller.try_interact()
	await _settle(12)
	await _shoot(dir, "switch_off", false)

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
	_controller.set_input_enabled(false)
	_controller.set_input_enabled(true)

func _shoot(dir: String, tag: String, expect_prompt: bool, expect_panel: bool = false) -> void:
	await RenderingServer.frame_post_draw
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var prompt_text := ""
	var prompt_shown := false
	if _prompt and _prompt.has_method("get_prompt_text"):
		prompt_text = _prompt.get_prompt_text()
		prompt_shown = _prompt.is_shown()
	var target := _controller.get_current()
	var diag := {
		"tag": tag,
		"w": img.get_width() if img else 0,
		"h": img.get_height() if img else 0,
		"prompt": prompt_text,
		"prompt_shown": prompt_shown,
		"target": target.interactable_id if target else "",
		"panel_open": _inspect.is_open() if _inspect and _inspect.has_method("is_open") else false,
		"ms": Time.get_ticks_msec() - _started_ms,
	}
	var ok := img != null and not img.is_empty() and img.get_width() >= 640
	if expect_prompt:
		ok = ok and prompt_shown and prompt_text != ""
	if expect_panel:
		ok = ok and bool(diag["panel_open"])
	_report.append(diag)
	_diag("SHOT", diag)
	if not ok:
		printerr("CAPTURE FAIL: ", tag)
		return
	if img.save_png(dir.path_join(tag + ".png")) == OK:
		_saved[tag] = prompt_text
		print("SHOT ", tag, " -> ", dir.path_join(tag + ".png"))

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
	var required := ["door_prompt", "door_open", "archive_locked", "archive_refused",
		"examine_prompt", "inspect_panel", "switch_prompt", "switch_off"]
	var missing: Array = []
	for tag: String in required:
		if not _saved.has(tag):
			missing.append(tag)
	_diag("RESULT", {"saved": _saved, "missing": missing})
	var f := FileAccess.open(_out_dir().path_join("interaction_report.json"), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"saved": _saved, "missing": missing,
			"shots": _report}, "\t"))
		f.close()
	print("CAPTURE DONE, missing=", missing.size())
	get_tree().quit(1 if missing.size() > 0 else 0)
