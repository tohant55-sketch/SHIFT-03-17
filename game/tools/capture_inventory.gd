extends Node
## CaptureInventory — съёмка проверок инвентаря W1.6 в реальной игре.
## Запускает main.tscn (инвентарь и мост provider/consumer создаёт main.gd)
## и снимает 4 кадра: предмет в мире с подсказкой, отказ панели без предмета,
## подбор (предмет в инвентаре), открытие панели с расходом предохранителя.
## Отчёт: inventory_report.json + INV_DIAG-строки; провал проверок → exit 1.
## Запуск: godot --path game --rendering-method gl_compatibility
##         res://tools/capture_inventory.tscn ; каталог вывода: SHOTS_DIR.

const MainScene := preload("res://main.tscn")
const SHOT_SIZE := Vector2i(1280, 720)
const SHOT_TAGS: Array[String] = [
	"item_in_world", "panel_refused", "item_taken", "panel_open_used",
]

var _main: Node
var _player: PlayerController
var _controller: InteractionController
var _inv: InventorySystem
var _shots: Array = []
var _checks: Dictionary = {}
var _missing: Array = []
var _done: bool = false
var _progress: FileAccess

## Прогресс пишется в файл с flush: при аварийном убийстве шага CI
## (timeout) буфер stdout теряется, а файл остаётся и попадает в аннотации.
var _progress_res: FileAccess

func _prog(stage: String) -> void:
	print("INV_PROG %s" % stage)
	if _progress == null:
			_progress = FileAccess.open("%s/progress.txt" % _out_dir(), FileAccess.WRITE)
	if _progress:
			_progress.store_line("%s t=%d" % [stage, Time.get_ticks_msec()])
			_progress.flush()
	# Дубликат в res://: переживает kill и не зависит от SHOTS_DIR.
	if _progress_res == null:
			_progress_res = FileAccess.open("res://_cap_progress.txt", FileAccess.WRITE)
	if _progress_res:
			_progress_res.store_line("%s t=%d" % [stage, Time.get_ticks_msec()])
			_progress_res.flush()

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
	_prog("window_set")
	_main = MainScene.instantiate()
	_prog("main_instantiated")
	add_child(_main)
	await _settle(8)
	_prog("settled")
	_player = _main.get_node_or_null("Player")
	_controller = get_tree().get_first_node_in_group("interaction_controller")
	_inv = get_tree().get_first_node_in_group("inventory_system")
	_diag("SETUP", {"player": _player != null,
		"controller": _controller != null, "inventory": _inv != null})
	_prog("nodes_ok")
	if _player == null or _controller == null or _inv == null:
		_finish()
		return
	await _capture_all()
	_prog("capture_all_done")
	_finish()

func _capture_all() -> void:
	# 1. Предохранитель на верстаке мастерской: подсказка «Взять».
	await _aim(Vector3(7.60, 0.0, 5.40), Vector3(7.30, 0.99, 7.10))
	_prog("aim1_done")
	var target := _controller.get_current()
	_prog("focus1_done")
	_check(target != null and target.interactable_id == "pickup_spare_fuse",
		"fuse pickup focused")
	_check(target != null and target.get_prompt(_player).contains("Взять"),
		"fuse prompt offers take")
	_prog("pre_shot1")
	await _shot("item_in_world", target)
	_prog("shot1_done")
	# 2. Сервисная панель без предохранителя: отказ с причиной, створка закрыта.
	await _aim(Vector3(7.60, 0.0, 5.40), Vector3(8.70, 1.16, 7.10))
	var panel := _controller.get_current()
	_check(panel != null and panel.interactable_id == "workshop_panel",
		"service panel focused")
	_check(panel != null
		and panel.get_prompt(_player) == "Нужен запасной предохранитель",
		"panel shows required-item reason")
	_check(not _controller.try_interact(), "panel interaction blocked without fuse")
	_check(not (panel as ServicePanel).is_open(), "panel closed after refused attempt")
	_prog("pre_shot2")
	await _shot("panel_refused", panel)
	_prog("shot2_done")
	# 3. Подбор предохранителя: предмет в инвентаре, объект скрыт, повтор отказан.
	await _aim(Vector3(7.60, 0.0, 5.40), Vector3(7.30, 0.99, 7.10))
	_check(_controller.try_interact(), "E picks fuse")
	_check(_inv.has_item("spare_fuse"), "fuse stored in inventory")
	await _aim(Vector3(7.60, 0.0, 5.40), Vector3(7.30, 0.99, 7.10))
	var repeat := _controller.get_current()
	_check(repeat == null or not _controller.try_interact(), "repeat take refused")
	_prog("pre_shot3")
	await _shot("item_taken", repeat)
	_prog("shot3_done")
	# 4. Панель с предохранителем: открытие и расход предмета.
	await _aim(Vector3(7.60, 0.0, 5.40), Vector3(8.70, 1.16, 7.10))
	panel = _controller.get_current()
	_check(panel != null
		and panel.get_prompt(_player) == "Открыть: Сервисная панель",
		"panel prompt with fuse")
	_check(panel != null and _controller.try_interact(), "panel opens with fuse")
	_check(panel != null and (panel as ServicePanel).is_open(), "panel state open")
	_check(not _inv.has_item("spare_fuse"), "fuse consumed after successful open")
	_prog("pre_shot4")
	await _shot("panel_open_used", panel)
	_prog("shot4_done")
	for tag: String in SHOT_TAGS:
		var found := false
		for entry: Dictionary in _shots:
			if entry.get("tag") == tag:
				found = true
		if not found:
			_missing.append(tag)

func _check(cond: bool, what: String) -> void:
	_checks[what] = cond
	print("INV_DIAG %s: %s" % ["OK" if cond else "FAIL", what])

func _diag(tag: String, data: Dictionary) -> void:
	print("INV_DIAG %s %s" % [tag, JSON.stringify(data)])

func _shot(tag: String, target: Interactable) -> void:
	await _settle(6)
	# Headless: текстуры окна нет — кадр пропускаем, логика проверяется.
	if DisplayServer.get_name() == "Dummy":
		_prog("shot_skipped_headless %s" % tag)
		_shots.append({"tag": tag, "mean": -1.0, "prompt": _prompt_of(target),
			"inventory": _inv_ids()})
		return
	_prog("get_image_begin %s" % tag)
	var image := get_viewport().get_texture().get_image()
	_prog("get_image_done %s" % tag)
	var path := "%s/%s.png" % [_out_dir(), tag]
	var err := image.save_png(path)
	if err != OK:
		print("INV_DIAG save error %s: %s" % [tag, err])
		return
	var prompt := _prompt_of(target)
	_shots.append({
		"tag": tag,
		"mean": roundf(_mean(image) * 1000.0) / 1000.0,
		"prompt": prompt,
		"inventory": _inv_ids(),
	})
	print("INV_DIAG shot %s mean=%.4f prompt=%s" % [tag, _mean(image), prompt])

func _prompt_of(target: Interactable) -> String:
	if target != null:
		return target.get_prompt(_player)
	return ""

## Ids предметов инвентаря для отчёта (без лямбд в выражениях).
func _inv_ids() -> Array[String]:
	var out: Array[String] = []
	for entry: Dictionary in _inv.get_items():
		out.append(str(entry.get("id")))
	return out

func _out_dir() -> String:
	var dir := OS.get_environment("SHOTS_DIR")
	if dir == "":
		dir = "res://_shots"
	return dir

func _mean(image: Image) -> float:
	# Явные типы: Resource.duplicate() не выводится неявно (parse error в 4.7).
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
	var f := FileAccess.open("%s/inventory_report.json" % _out_dir(), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(report, "\t"))
		f.close()
	print("INV_DIAG finish ok=%s failed=%s missing=%s" % [ok, failed, _missing])
	get_tree().quit(0 if ok else 1)
