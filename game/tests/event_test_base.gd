extends Node
## Общая база двух модулей тестирования EventSystem (W3.1):
## test_events.gd (данные + прогрессия) и test_events_critical.gd
## (последовательность 03:17 + сквозное прохождение). Матрица —
## docs/W3-1-PLAN.md §13 (EV-D1..D14, EV-I1..I23).
##
## База держит то, что одинаково для обоих модулей: ссылки на autoload,
## сборщики сигналов EventBus, помощники наведения/взаимодействия (реальный луч
## InteractionController + клавиша E, реальные R/T приёмника), сборку мира и
## очистку. Разделение на два модуля — требование gdlint (max-file-lines 1000)
## и принятая в проекте малая длина файла.
##
## Граница честности (headless): сквозное прохождение не проверяет рендер, звук
## и визуальную читаемость субтитров — только факт текста в SubtitleLabel и
## слои CanvasLayer. Озвучки в проекте нет (audio:"" — W2.8), поэтому
## «видимость реплики» означает субтитр, а не голос.

const MainScene := preload("res://main.tscn")
const StationScene := preload("res://world/station.tscn")
const PlayerScene := preload("res://player/player_controller.tscn")
const EventScript := preload("res://systems/events/event_system.gd")
const InvScript := preload("res://systems/inventory/inventory_system.gd")
const SubtitleScript := preload("res://ui/subtitle_label.gd")
const InspectScript := preload("res://ui/inspect_panel.gd")
const HudScript := preload("res://ui/hud.gd")
const GameScript := preload("res://autoload/game.gd")
const RadioScript := preload("res://autoload/radio_system.gd")
const PuzzleScript := preload("res://puzzles/puzzle_power.gd")

## Дословная цитата GDD §2.3 — канон критической реплики 03:17.
const CANON_PART3 := "Максим, не выходи из комнаты. Я знаю, что ты уже видел меня."
const TARGET := [false, true, true, false]
const STORY_PATH := "res://data/story.json"
const CRITICAL_ID := "r_part3_maxim"
const BLACKOUT := PuzzleScript.BLACKOUT_FLAG
const BEATS := ["beat_part1", "beat_part2", "beat_part3"]
## Объекты, на которые ссылаются confirm.any_of в data/story.json.
const CONFIRM_TARGETS := ["genset_plate", "duty_board", "crew_photo",
		"locker_note", "logbook"]
## Точки стояния, доказанные существующими тестами и скриншот-скриптами
## (test_power.gd:249/255/258, test_radio.gd:316, capture_interaction.gd:71/81),
## plus расчётные точки для объектов из битов story.json и двери архива.
const AIM_SEEDS := {
	"radio_receiver": [Vector3(-8.90, 0.15, -5.60)],
	"logbook": [Vector3(-6.30, 0.15, -5.75)],
	"switchboard_panel": [Vector3(2.40, 0.15, -5.60)],
	"main_breaker": [Vector3(2.40, 0.15, -5.60)],
	"pickup_spare_fuse": [Vector3(7.60, 0.15, 5.40)],
	"workshop_panel": [Vector3(7.60, 0.15, 5.40)],
	"genset_plate": [Vector3(7.60, 0.15, -2.81)],
	"duty_board": [Vector3(2.60, 0.15, 0.13)],
	"crew_photo": [Vector3(-5.40, 0.15, 4.95), Vector3(-5.40, 0.15, 5.60)],
	"locker_note": [Vector3(-6.60, 0.15, 5.51), Vector3(-6.60, 0.15, 5.20)],
	"d_archive": [Vector3(-1.00, 0.15, 0.40)],
	"d_radio": [Vector3(-7.40, 0.15, 0.40)],
	"d_living": [Vector3(-7.00, 0.15, 0.40)],
	"d_generator": [Vector3(6.40, 0.15, 0.40)],
}

var _check: Callable
var _bus: Node
var _game: Node
var _quest: Node
var _radio: Node
var _events: Node
var _enemy: Node
var _station: Node
var _player: PlayerController
var _controller: InteractionController
var _inv: Node
var _subs: Node
var _inspect: Node
var _hud: Node
var _main: Node
var _freqs: Array = []
var _chapters: Array = []
var _started: Array = []
var _finished: Array = []
var _docs: Array = []
var _journal: Array = []
var _flags: Array = []
var _solved: Array = []
var _power: Array = []
var _aim_fallbacks: Array = []
var _aim_cache: Dictionary = {}
var _conns_base: int = -1


## Привязка к autoload и EventBus: общая для обоих модулей. Вызывается из
## run() каждого модуля до его секций.
func prepare(check: Callable) -> void:
	_check = check
	_bus = get_node_or_null("/root/EventBus")
	_game = get_node_or_null("/root/Game")
	_quest = get_node_or_null("/root/QuestSystem")
	_radio = get_node_or_null("/root/RadioSystem")
	if _bus:
		_bus.chapter_changed.connect(_on_chapter)
		_bus.radio_message_started.connect(_on_started)
		_bus.radio_message_finished.connect(_on_finished)
		_bus.document_found.connect(_on_doc)
		_bus.journal_entry_added.connect(_on_journal)
		_bus.radio_frequency_changed.connect(_on_freq)
		_bus.story_flag_set.connect(_on_flag)
		_bus.puzzle_solved.connect(_on_solved)
		_bus.power_state_changed.connect(_on_power)
	if _quest and _quest.has_method("load_data_for_test"):
		# Зонд и валидация совместимости требуют production-реестра заданий.
		_quest.load_data_for_test(null)


# --- Сборщики событий шины ---

func _on_chapter(chapter_id: String, _clock: String) -> void:
	_chapters.append(chapter_id)


func _on_started(msg_id: String, _speaker: String, _text: String,
		_audio: String) -> void:
	_started.append(msg_id)


func _on_freq(freq: float) -> void:
	_freqs.append(freq)


func _on_finished(msg_id: String) -> void:
	_finished.append(msg_id)


func _on_doc(doc_id: String) -> void:
	_docs.append(doc_id)


func _on_journal(entry: Dictionary) -> void:
	_journal.append(entry)


func _on_flag(flag: String, value: bool) -> void:
	_flags.append([flag, value])


func _on_solved(puzzle_id: String) -> void:
	_solved.append(puzzle_id)


func _on_power(is_on: bool) -> void:
	_power.append(is_on)

# --- Помощники ---

func _ck(cond: bool, test_name: String) -> void:
	_check.call(cond, test_name)


func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().process_frame


func _settle() -> void:
	for i in range(6):
		await get_tree().process_frame


## Реальное время: duration сообщений измеряется секундами, поэтому ожидание
## идёт таймером, а не кадрами (паттерн test_radio.gd).
func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _arr_eq(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for i in range(a.size()):
		if a[i] != b[i]:
			return false
	return true


func _count_id(msg_id: String) -> int:
	var n := 0
	for entry: Variant in _started:
		if String(entry) == msg_id:
			n += 1
	return n


func _journal_count(doc_id: String) -> int:
	var n := 0
	for entry: Variant in _journal:
		if String((entry as Dictionary).get("id", "")) == doc_id:
			n += 1
	return n


func _flag_count(flag: String) -> int:
	var n := 0
	for entry: Variant in _flags:
		var pair: Array = entry as Array
		if String(pair[0]) == flag and bool(pair[1]):
			n += 1
	return n


## Все лампы зоны включены (true) / хотя бы одна погашена (false).
func _lights_all_on(room: Node) -> bool:
	if room == null:
		return false
	var lights: Array = room.get("_lights") as Array
	if lights.is_empty():
		return false
	for entry: Variant in lights:
		if not bool((entry as Node).get("visible")):
			return false
	return true


## Production data/story.json как словарь (для проверок по сырым данным).
func _valid_story() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(STORY_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return parsed as Dictionary


## target_id из confirm.any_of production-данных, которых нет в сцене.
func _missing_story_targets() -> Array:
	var missing: Array = []
	var d := _valid_story()
	for entry: Variant in (d.get("beats", []) as Array):
		var conf: Dictionary = (entry as Dictionary).get("confirm", {}) as Dictionary
		for c: Variant in (conf.get("any_of", []) as Array):
			var cd: Dictionary = c as Dictionary
			if String(cd.get("type", "")) != "interact":
				continue
			var tid := String(cd.get("target_id", ""))
			if _find(tid) == null and not missing.has(tid):
				missing.append(tid)
	return missing


func _find(target_id: String) -> Node:
	for node: Node in get_tree().get_nodes_in_group("interactables"):
		if String(node.get("interactable_id")) == String(target_id):
			return node
	return null


func _make_events() -> Node:
	var ev := EventScript.new()
	ev.name = "EventSystem"
	add_child(ev)
	return ev


## Ожидание флага с ускорением времени; time_scale всегда возвращается к 1.0.
## Слепая задержка не источник истины: проверяется факт флага (план §6).
func _await_flag(flag: String, budget: float) -> bool:
	Engine.time_scale = 4.0
	var waited := 0.0
	while waited < budget and not _game.has_flag(flag):
		await _wait(0.5)
		waited += 0.5
	Engine.time_scale = 1.0
	return bool(_game.has_flag(flag))


func _await_true(pred: Callable, budget: float) -> bool:
	Engine.time_scale = 4.0
	var waited := 0.0
	while waited < budget and not pred.call():
		await _wait(0.5)
		waited += 0.5
	Engine.time_scale = 1.0
	return bool(pred.call())


func _canon_playing() -> bool:
	return bool(_radio.is_playing()) \
			and String(_radio.get_current_message().get("id", "")) == CRITICAL_ID


## Порядок точек наведения: кэш → доказанные точки → расчётные кандидаты.
func _tries_for(target_id: String, center: Vector3) -> Array:
	var cached: Array = _aim_cache.get(target_id, []) as Array
	if not cached.is_empty():
		return cached
	var out: Array = []
	for entry: Variant in (AIM_SEEDS.get(target_id, []) as Array):
		out.append(entry)
	for entry: Variant in _candidates(center):
		out.append(entry)
	return out


func _candidates(center: Vector3) -> Array:
	var out: Array = []
	var dirs: Array = [Vector3(0, 0, -1), Vector3(0, 0, 1), Vector3(-1, 0, 0),
			Vector3(1, 0, 0), Vector3(-0.7, 0, -0.7), Vector3(0.7, 0, -0.7),
			Vector3(-0.7, 0, 0.7), Vector3(0.7, 0, 0.7)]
	for dist: float in [1.35, 1.9]:
		for entry: Variant in dirs:
			var p: Vector3 = center + (entry as Vector3) * dist
			out.append(Vector3(p.x, 0.15, p.z))
	return out


## Наведение игрока: позиция + доводка pitch камеры (паттерн test_power.gd:185).
func _aim(pos: Vector3, look: Vector3) -> void:
	_player.velocity = Vector3.ZERO
	_player.global_position = pos
	var flat := Vector3(look.x, pos.y, look.z)
	if flat.distance_to(pos) > 0.01:
		_player.look_at(flat, Vector3.UP)
	await _frames(8)
	var cam: Camera3D = _player.get_camera()
	if cam:
		var dir: Vector3 = (look - cam.global_position).normalized()
		cam.get_parent().rotation.x = atan2(dir.y, Vector2(dir.x, dir.z).length())
	_controller.set_input_enabled(false)
	_controller.set_input_enabled(true)
	await _frames(4)


func _press(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	await _frames(1)


## Закрытие панели осмотра реальной клавишей E (InspectPanel layer 6).
func _close_inspection() -> void:
	if _inspect == null or not bool(_inspect.is_open()):
		return
	await _press("interact")
	await _frames(2)


## Реальное взаимодействие: наведение луча + try_interact() (E). Точки стояния
## подбираются из геометрии объекта и кэшируются; если ни одна не подошла,
## действие выполняется через контракт Interactable.interact() с эмиссией
## interaction_performed — ровно как это делает InteractionController
## (interaction_controller.gd:175-180), а факт отката фиксируется в
## _aim_fallbacks и отдельно проверяется (EV-I20b).
func _interact(target_id: String) -> bool:
	var node := _find(target_id)
	if node == null:
		_aim_fallbacks.append(target_id + ":not-found")
		return false
	var center: Vector3 = node.global_position
	if node.has_method("get_interaction_point"):
		center = node.call("get_interaction_point")
	for entry: Variant in _tries_for(target_id, center):
		await _aim(entry as Vector3, center)
		if _controller.try_interact():
			_aim_cache[target_id] = [entry]
			await _close_inspection()
			return true
	_aim_fallbacks.append(target_id)
	var ok := bool(node.interact(_player))
	if ok:
		_bus.interaction_performed.emit(String(node.get("interactable_id")),
				String(node.get("action_verb")))
		await _close_inspection()
	return ok

# --- Мир для частей 2 и 3 ---

func _build_world() -> void:
	_station = StationScene.instantiate()
	add_child(_station)
	_player = PlayerScene.instantiate() as PlayerController
	add_child(_player)
	_player.set_active(true)
	_inv = InvScript.new()
	add_child(_inv)
	_controller = InteractionController.new()
	add_child(_controller)
	_controller.setup(_player)
	_controller.set_item_provider(Callable(_inv, "has_item"))
	_controller.set_item_consumer(Callable(_inv, "consume_item"))
	_subs = SubtitleScript.new()
	add_child(_subs)
	_inspect = InspectScript.new()
	add_child(_inspect)
	_inspect.bind(_player, _controller)
	_hud = HudScript.new()
	add_child(_hud)
	await _settle()


func _free_world() -> void:
	for node: Node in [_controller, _inv, _subs, _inspect, _hud, _player,
			_station, _events]:
		if node != null and is_instance_valid(node):
			node.free()
	_controller = null
	_inv = null
	_subs = null
	_inspect = null
	_hud = null
	_player = null
	_station = null
	_events = null
	_aim_cache.clear()


## Привязка ссылок к узлам реальной main.tscn (EV-I19..I21).
func _bind_main() -> void:
	_station = _main.get_node_or_null("Station")
	_player = _main.get_node_or_null("Player") as PlayerController
	_controller = _main.get_node_or_null("InteractionController") as InteractionController
	_inv = _main.get_node_or_null("Inventory")
	_subs = _main.get_node_or_null("Subtitles")
	_inspect = _main.get_node_or_null("InspectPanel")
	_hud = _main.get_node_or_null("Hud")
	_events = _main.get_node_or_null("EventSystem")
	# W3.2 (§9.2, барьер 2): директор проявлений изолируется в существующих
	# сквозных тестах — ни одна из принятых проверок не меняется и не ослабляется.
	# Модули W3.2 (enemy_test_base.gd) включают его обратно сами.
	_enemy = _main.get_node_or_null("EnemyDirector")
	if _enemy != null and _enemy.has_method("set_enabled_for_test"):
		_enemy.call("set_enabled_for_test", false)


## Узлы принадлежат main.tscn: обнуляем ссылки без освобождения.
func _unbind_main() -> void:
	_station = null
	_player = null
	_controller = null
	_inv = null
	_subs = null
	_inspect = null
	_hud = null
	_events = null
	_enemy = null


## Пересоздание сцены (EV-I17): новый EventSystem, новая станция, тот же Game.
func _rebuild_world() -> void:
	_free_world()
	await _build_world()
	_events = _make_events()
	await _settle()

func _tune_at_receiver(power_on: bool) -> bool:
	var node := _find("radio_receiver")
	if node == null:
		return false
	var center: Vector3 = node.global_position
	var f0: int = _freqs.size()
	for entry: Variant in _tries_for("radio_receiver", center):
		await _aim(entry as Vector3, center)
		if power_on and not _radio.is_on():
			await _press("radio")
			await _frames(2)
		await _press("radio_tune")
		await _frames(2)
		if _freqs.size() > f0:
			_aim_cache["radio_receiver"] = [entry]
			return true
	return false

func _cleanup() -> void:
	Engine.time_scale = 1.0
	if _main != null and is_instance_valid(_main):
		_unbind_main()
		_main.free()
		_main = null
	_free_world()
	if _bus:
		if _bus.chapter_changed.is_connected(_on_chapter):
			_bus.chapter_changed.disconnect(_on_chapter)
		if _bus.radio_message_started.is_connected(_on_started):
			_bus.radio_message_started.disconnect(_on_started)
		if _bus.radio_message_finished.is_connected(_on_finished):
			_bus.radio_message_finished.disconnect(_on_finished)
		if _bus.radio_frequency_changed.is_connected(_on_freq):
			_bus.radio_frequency_changed.disconnect(_on_freq)
		if _bus.document_found.is_connected(_on_doc):
			_bus.document_found.disconnect(_on_doc)
		if _bus.journal_entry_added.is_connected(_on_journal):
			_bus.journal_entry_added.disconnect(_on_journal)
		if _bus.story_flag_set.is_connected(_on_flag):
			_bus.story_flag_set.disconnect(_on_flag)
		if _bus.puzzle_solved.is_connected(_on_solved):
			_bus.puzzle_solved.disconnect(_on_solved)
		if _bus.power_state_changed.is_connected(_on_power):
			_bus.power_state_changed.disconnect(_on_power)
	# Следующие модули раннера должны стартовать с чистым приёмником и игрой.
	if _radio != null and _radio.has_method("reset_for_new_playthrough"):
		_radio.reset_for_new_playthrough()
	if _quest != null:
		_quest.load_data_for_test(null)
		_quest.reset_for_new_playthrough()
	if _game != null:
		_game.return_to_menu()
