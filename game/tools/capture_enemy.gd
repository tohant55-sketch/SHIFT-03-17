extends Node
## CaptureEnemy — съёмка проявлений противника (W3.2) в реальной игре (main.tscn).
## Кадры (§12.3): window_figure (§6.2.1, силуэт за западным окном спальной),
## corridor_steps (§6.2.2, фигура в дальнем конце коридора), computer_message
## (§6.2.4/B-7, «03:17» на существующем экране радиорубки), finale_intercept
## (§6.2.6/B-8/D-3, фигура на отрезке «игрок → дверь архива»).
## Съёмка — визуальное дополнение к функциональным тестам tests/test_enemy*.gd,
## а не замена: пиксели доказывают читаемость силуэта и экрана в software GL.
## Запуск: godot --path game --rendering-method gl_compatibility
##         res://tools/capture_enemy.tscn ; каталог вывода: SHOTS_DIR.

const MainScene := preload("res://main.tscn")
const LayoutScript := preload("res://world/station_layout.gd")
const SHOT_SIZE := Vector2i(1280, 720)
const SHOT_TAGS: Array[String] = ["window_figure", "corridor_steps",
		"computer_message", "finale_intercept"]
## Точки стояния и взгляда — те же, что в tests/enemy_test_base.gd (§13): кадр
## обязан показывать то же, что проверяют тесты, иначе съёмка ничего не доказывает.
const POS_LIVING := Vector3(-7.00, 0.15, 4.50)
const POS_CORRIDOR := Vector3(0.00, 0.15, 0.00)
const POS_CORRIDOR_E := Vector3(9.00, 0.15, 0.00)
const POS_RADIO := Vector3(-7.40, 0.15, -4.50)
const LOOK_WINDOW := Vector3(-13.00, 1.40, 4.50)
const LOOK_STEPS := Vector3(-10.60, 1.50, 0.00)
const LOOK_SCREEN := Vector3(-7.20, 1.04, -6.87)
const LOOK_ARCHIVE := Vector3(-1.00, 1.50, -1.40)
const FIG_STEPS := Vector3(-10.60, 0.00, 0.00)
const GOAL_ARCHIVE := Vector3(-1.00, 0.00, -1.40)

var _main: Node
var _player: PlayerController
var _enemy: Node
var _game: Node
var _bus: Node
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
	await _settle(10)
	_player = _main.get_node_or_null("Player")
	_enemy = _main.get_node_or_null("EnemyDirector")
	_game = get_node_or_null("/root/Game")
	_bus = get_node_or_null("/root/EventBus")
	_prog("nodes_ok")
	if _player == null or _enemy == null or _game == null or _bus == null:
		_check(false, "main.tscn nodes resolved")
		_finish()
		return
	_check(_enemy.get_event_ids().size() == 8, "director loaded 8 production events")
	var report: Dictionary = _enemy.get_probe_report()
	_check(bool(report.get("ok", false)), "enemy probe report ok")
	_check(int(report.get("events", 0)) == 8, "probe counts 8 events")
	_check(not bool(report.get("fallback_used", true)), "no fallback data used")
	await _capture_all()
	_prog("capture_all_done")
	_finish()

func _capture_all() -> void:
	# 1. §6.2.1: силуэт за западным окном спальной (окно west[1], offset 1.2).
	await _prepare("part2", POS_LIVING, LOOK_WINDOW, 0.45)
	var seen_window := await _await_active("ev_window_living", 260)
	var debug_window: Dictionary = _enemy.get_debug()
	_check(seen_window, "window_figure event started")
	_check(bool(debug_window.get("figure_visible", false)), "window_figure silhouette visible")
	_check(String(debug_window.get("active_stage", "")) == "hold", "window_figure in hold stage")
	_check(_figure_stance() == "window", "window_figure stance is window")
	await _shot("window_figure")
	# 2. §6.2.2: фигура в дальнем конце коридора (точка из данных, stance stand).
	await _prepare("part1", POS_CORRIDOR, LOOK_STEPS, 0.40)
	var seen_steps := await _await_active("ev_corridor_steps", 260)
	var debug_steps: Dictionary = _enemy.get_debug()
	_check(seen_steps, "corridor_steps event started")
	_check(bool(debug_steps.get("figure_visible", false)), "corridor_steps silhouette visible")
	_check(_figure_point().distance_to(FIG_STEPS) < 0.02, "corridor_steps stands at the data point")
	await _shot("corridor_steps")
	# 3. §6.2.4/B-7: «03:17» на существующем экране радиорубки (группа
	# computer_screen, D-4). Нового документа нет: Game.key_documents_total = 0.
	await _prepare("part2", POS_RADIO, LOOK_SCREEN, 0.60)
	var seen_screen := await _await_active("ev_computer_message", 260)
	var debug_screen: Dictionary = _enemy.get_debug()
	_check(seen_screen, "computer_message event started")
	_check(bool(debug_screen.get("screen_visible", false)), "computer_message text visible")
	_check(_screen_text() == "03:17", "computer_message shows exactly 03:17")
	_check(int(_game.get("key_documents_total")) == 0, "no key document added by the screen")
	await _shot("computer_message")
	# 4. §6.2.6/B-8/D-3: финальная фигура на отрезке «игрок → дверь архива»,
	# 3.2 м от цели (intercept, §7.5) — давление без погони.
	await _prepare("finale", POS_CORRIDOR_E, LOOK_ARCHIVE, 0.70)
	var seen_finale := await _await_active("ev_finale_figure", 260)
	var debug_finale: Dictionary = _enemy.get_debug()
	var plan: Dictionary = _enemy.get_intercept_plan("ev_finale_figure",
			_player.global_position)
	var point: Vector3 = _figure_point()
	_check(seen_finale, "finale_intercept event started")
	_check(bool(debug_finale.get("figure_visible", false)), "finale_intercept silhouette visible")
	_check(bool(plan.get("ok", false)), "finale_intercept plan ok at capture distance")
	_check(point.distance_to(plan.get("point", Vector3.INF) as Vector3) < 0.05,
			"finale_intercept stands at the planned point")
	_check(point.distance_to(GOAL_ARCHIVE) < 3.3, "finale_intercept is 3.2 m from d_archive")
	_check(String(LayoutScript.zone_at(point)) == LayoutScript.ZONE_CORRIDOR,
			"finale_intercept point is inside the corridor")
	await _shot("finale_intercept")
	for tag: String in SHOT_TAGS:
		var found := false
		for entry: Dictionary in _shots:
			if entry.get("tag") == tag:
				found = true
		if not found:
			_missing.append(tag)

## Новая партия и детерминированная подготовка кадра: глава, позиция/взгляд и
## присутствие задаются явно (§13). Фонарь включён: у всех figure-событий
## notice.needs_light = true, а в кадре силуэт обязан быть читаемым (§10.1).
func _prepare(chapter: String, pos: Vector3, look: Vector3, presence: float) -> void:
	_game.start_new_game()
	_enemy.reset_for_new_playthrough()
	_enemy.set_enabled_for_test(true)
	_game.set_chapter(chapter)
	await _settle(4)
	var fl := get_tree().get_first_node_in_group("flashlight_system")
	if fl != null:
		fl.call("try_turn_on")
	await _aim(pos, look)
	_enemy.set_presence_for_test(presence)
	await _settle(4)

## Покадровое ожидание старта без ускорения времени: кадр обязан сниматься в
## стадии hold, а при Engine.time_scale проявление успело бы завершиться.
func _await_active(event_id: String, max_frames: int) -> bool:
	for i in range(max_frames):
		await _settle(1)
		if String(_enemy.get_active_event()) == event_id \
				and String((_enemy.get_debug() as Dictionary).get("active_stage", "")) == "hold":
			return true
	return false

func _figure_point() -> Vector3:
	var figure: Node3D = _enemy.get_figure()
	return figure.global_position if figure != null else Vector3.INF

func _figure_stance() -> String:
	var figure: Node3D = _enemy.get_figure()
	return String(figure.call("get_stance")) if figure != null else ""

func _screen_text() -> String:
	var screen: Node3D = _enemy.get_screen()
	if screen == null or not screen.has_method("get_text"):
		return ""
	return String(screen.call("get_text"))

func _check(cond: bool, what: String) -> void:
	_checks[what] = cond
	print("ENEMY_DIAG %s: %s" % ["OK" if cond else "FAIL", what])

func _prog(stage: String) -> void:
	print("ENEMY_PROG %s" % stage)
	if _progress == null:
		_progress = FileAccess.open("%s/progress.txt" % _out_dir(), FileAccess.WRITE)
	if _progress:
		_progress.store_line("%s t=%d" % [stage, Time.get_ticks_msec()])
		_progress.flush()

func _shot(tag: String) -> void:
	await _settle(6)
	if DisplayServer.get_name() in ["headless", "Dummy"]:
		_shots.append(_report_entry(tag, -1.0))
		return
	var image := get_viewport().get_texture().get_image()
	var err := image.save_png("%s/%s.png" % [_out_dir(), tag])
	if err != OK:
		print("ENEMY_DIAG save error %s: %s" % [tag, err])
		return
	_shots.append(_report_entry(tag, _mean(image)))
	print("ENEMY_DIAG shot %s mean=%.4f" % [tag, _mean(image)])

func _report_entry(tag: String, mean: float) -> Dictionary:
	var debug: Dictionary = _enemy.get_debug()
	return {
		"tag": tag,
		"mean": roundf(mean * 1000.0) / 1000.0,
		"chapter": String(_game.get("chapter")),
		"phase": String(debug.get("phase", "")),
		"active_event": String(debug.get("active_event", "")),
		"active_stage": String(debug.get("active_stage", "")),
		"figure_visible": bool(debug.get("figure_visible", false)),
		"screen_visible": bool(debug.get("screen_visible", false)),
		"presence": float(debug.get("presence", 0.0)),
		"figure_point": str(_figure_point()),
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
		"probe": _enemy.get_probe_report() if _enemy != null else {},
		"ok": ok,
	}
	var f := FileAccess.open("%s/enemy_report.json" % _out_dir(), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(report, "\t"))
		f.close()
	print("ENEMY_DIAG finish ok=%s failed=%s missing=%s" % [ok, failed, _missing])
	get_tree().quit(0 if ok else 1)
