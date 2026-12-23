extends Node
## Тесты RadioSystem (W1.8). Исполняются Godot в headless-раннере.
## Часть 1 — unit: питание/частоты/очередь/триггеры/авто-включение/канон GDD/
##           субтитры без аудио/состояние и JSON-round-trip/санитизация.
## Часть 2 — реальная сцена: R/T в радиусе Examinable и блокировка вне радиуса,
##           шкала-обратная связь, контракт осмотра E (W1.4), part3 с субтитрами
##           и независимость HUD, защита от повтора канона.

const StationScene := preload("res://world/station.tscn")
const PlayerScene := preload("res://player/player_controller.tscn")
const SubtitleScript := preload("res://ui/subtitle_label.gd")
const HudScript := preload("res://ui/hud.gd")
const InvScript := preload("res://systems/inventory/inventory_system.gd")
const FlashlightScript := preload("res://systems/flashlight/flashlight_system.gd")

## Дословная цитата GDD §2.3 (план W1.8 §4.1): единственное голосовое сообщение.
const CANON_PART3 := "Максим, не выходи из комнаты. Я знаю, что ты уже видел меня."

var _check: Callable
var _bus: Node
var _game: Node
var _radio: Node
var _started: Array = []
var _finished: Array = []
var _freqs: Array = []
var _subs_req: Array = []
var _insp: Array = []
var _docs: Array = []
var _station: Station
var _player: PlayerController
var _controller: InteractionController
var _inv: InventorySystem
var _flashlight: FlashlightSystem
var _hud: Hud
var _subs: Node
var _receiver: Node

func run(check: Callable) -> void:
	_check = check
	_bus = get_node_or_null("/root/EventBus")
	_game = get_node_or_null("/root/Game")
	_radio = get_node_or_null("/root/RadioSystem")
	if _game:
		_game.start_new_game()
	if _radio:
		_radio.set_state({})
	if _bus:
		_bus.radio_message_started.connect(_on_started)
		_bus.radio_message_finished.connect(_on_finished)
		_bus.radio_frequency_changed.connect(_on_freq)
		_bus.subtitle_requested.connect(_on_subs_req)
		_bus.inspection_requested.connect(_on_insp)
		_bus.document_found.connect(_on_doc)
	await _unit_tests()
	await _scene_tests()
	_cleanup()

func _on_started(msg_id: String, speaker: String, text: String, audio: String) -> void:
	_started.append([msg_id, speaker, text, audio])

func _on_finished(msg_id: String) -> void:
	_finished.append(msg_id)

func _on_freq(freq: float) -> void:
	_freqs.append(freq)

func _on_subs_req(speaker: String, text: String, duration: float) -> void:
	_subs_req.append([speaker, text, duration])

func _on_insp(_title: String, _body: String) -> void:
	_insp.append(_title)

func _on_doc(doc_id: String) -> void:
	_docs.append(doc_id)

func _count_id(msg_id: String) -> int:
	var n := 0
	for entry: Array in _started:
		if String(entry[0]) == msg_id:
			n += 1
	return n

func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().process_frame

## Реальные секунды: в headless кадры идут быстрее 1 мс, duration сообщений
## измеряется секундами — ждать надо таймером, а не кадрами.
func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout

# --- Часть 1: unit ---

func _unit_tests() -> void:
	# [P1] Питание.
	_check.call(_radio != null and not _radio.is_on(), "unit: radio starts off")
	_check.call(is_equal_approx(_radio.get_frequency(), 148.5),
		"unit: default frequency 148.5 (canon W1.4)")
	_check.call(_radio.power_on() and _radio.is_on(), "unit: power_on")
	_check.call(_radio.power_off() and not _radio.is_on(), "unit: power_off")
	_check.call(_radio.toggle() and _radio.is_on()
		and _radio.toggle() and not _radio.is_on(), "unit: toggle both ways")
	# [P2] Частоты и сигнал.
	_check.call(is_equal_approx(_radio.tune_next(), 148.5) and _freqs.is_empty(),
		"unit: tune ignored while off")
	_radio.power_on()
	_check.call(is_equal_approx(_radio.tune_next(), 121.3), "unit: tune to 121.3")
	_check.call(_freqs.size() == 1 and is_equal_approx(_freqs[0], 121.3),
		"unit: radio_frequency_changed emitted with value")
	_radio.tune_next()
	_check.call(is_equal_approx(_radio.get_frequency(), 87.9), "unit: tune to 87.9")
	_radio.tune_next()
	_check.call(is_equal_approx(_radio.get_frequency(), 148.5), "unit: tune cycles back")
	_radio.power_off()
	# [Q1] Триггер-глава.
	_radio.set_state({})
	_radio.power_on()
	_radio.queue_message({"id": "t_part1", "text": "Тестовый шум.",
		"trigger": {"type": "chapter", "value": "part1"}, "duration": 0.2})
	await _frames(3)
	_check.call(not _radio.is_playing() and _started.is_empty(),
		"unit: message waits for its chapter")
	_bus.chapter_changed.emit("part1", "00:30")
	await _frames(3)
	_check.call(_started.size() == 1 and _started[0][0] == "t_part1",
		"unit: chapter trigger plays message")
	# [Q2] Триггер-флаг + once.
	await _wait(0.35)
	_radio.queue_message({"id": "t_flag", "text": "Флаг-подсказка.",
		"trigger": {"type": "flag", "value": "radio_test_flag"}, "duration": 0.2})
	await _frames(3)
	_check.call(_started.size() == 1, "unit: flag trigger waits")
	_game.set_flag("radio_test_flag")
	await _frames(3)
	_check.call(_started.size() == 2 and _started[1][0] == "t_flag",
		"unit: flag trigger plays")
	await _wait(0.35)
	var base := _started.size()
	_bus.chapter_changed.emit("part1", "00:30")
	_game.set_flag("radio_test_flag", true)
	await _frames(4)
	_check.call(_started.size() == base, "unit: once blocks replay")
	# [S2] Очередь: последовательно, не одновременно (синтетика без канона:
	# глава part1, канон part3 не достигнут; t_part1/t_flag уже в played).
	base = _started.size()
	_radio.queue_message({"id": "t_q1", "text": "Первое.", "duration": 0.2})
	_radio.queue_message({"id": "t_q2", "text": "Второе.", "duration": 0.2})
	await _frames(3)
	_check.call(_radio.is_playing() and _started.size() == base + 1
		and _started[base][0] == "t_q1", "unit: one message at a time")
	await _wait(0.7)
	_check.call(_started.size() == base + 2 and _started[base + 1][0] == "t_q2"
		and not _radio.is_playing(), "unit: queue plays in order then idle")
	# [Q3] Привязка к частоте (приёмник уже включён после Q2/S2).
	_radio.queue_message({"id": "t_freq", "text": "Только 121.3.",
		"freq": 121.3, "duration": 0.2})
	base = _started.size()
	await _frames(3)
	_check.call(_started.size() == base, "unit: freq-bound silent off-frequency")
	_radio.tune_next()
	await _frames(3)
	_check.call(_started.size() == base + 1 and _started[base][0] == "t_freq",
		"unit: freq-bound plays on its freq")
	# [Q4] any_frequency.
	await _wait(0.35)
	base = _started.size()
	_radio.queue_message({"id": "t_any", "text": "На любой частоте.",
		"any_frequency": true, "duration": 0.2})
	await _frames(3)
	_check.call(_started.size() == base + 1 and _started[base][0] == "t_any",
		"unit: any_frequency plays on any freq")
	# [A1][A2] Авто-включение part3 и канон GDD.
	await _wait(0.35)
	_radio.set_state({})
	_bus.chapter_changed.emit("intro", "23:00")
	base = _started.size()
	_bus.chapter_changed.emit("part3", "03:17")
	await _frames(3)
	_check.call(_radio.is_on(), "unit: part3 auto power-on")
	_check.call(_started.size() == base + 1
		and _started[base][0] == "r_part3_maxim", "unit: canon id from radio.json")
	_check.call(String(_started[base][2]) == CANON_PART3,
		"unit: canon text is exact GDD quote")
	_check.call(String(_started[base][1]) == "Неизвестный", "unit: canon speaker")
	_check.call(ResourceLoader.exists(String(_started[base][3])),
		"unit: canon ships Russian spoken audio")
	# [A3] Повторный part3 не воспроизводит канон и не дублирует авто-включение.
	base = _started.size()
	_bus.chapter_changed.emit("part3", "03:17")
	_bus.chapter_changed.emit("part3", "03:17")
	await _frames(4)
	_check.call(_started.size() == base and _radio.is_on(),
		"unit: repeated part3 does not replay canon")
	# [S1] Субтитры и завершение.
	_check.call(_subs_req.size() >= 1
		and String(_subs_req[-1][1]) == CANON_PART3,
		"unit: subtitle_requested carries canon text")
	_check.call(is_equal_approx(float(_subs_req[-1][2]), 6.0),
		"unit: subtitle duration from data")
	var fbase := _finished.size()
	_radio.power_off()
	_check.call(not _radio.is_playing() and _finished.size() == fbase + 1,
		"unit: power_off finishes current message")
	# [ST1][ST1b] Состояние и совместимость с сохранениями (JSON round-trip).
	_radio.set_state({})
	_radio.power_on()
	_radio.tune_next()
	_bus.chapter_changed.emit("part3", "03:17")
	await _frames(3)
	var snap: Dictionary = _radio.get_state()
	var parsed: Variant = JSON.parse_string(JSON.stringify(snap))
	_check.call(typeof(parsed) == TYPE_DICTIONARY,
		"unit: state survives JSON round-trip")
	_radio.set_state({})
	_check.call(not _radio.is_on(), "unit: empty set_state resets power")
	var back: Dictionary = {}
	if typeof(parsed) == TYPE_DICTIONARY:
		back = parsed
	_radio.set_state(back)
	_check.call(_radio.is_on() and is_equal_approx(_radio.get_frequency(), 121.3),
		"unit: state restored from JSON payload")
	var canon_before := _count_id("r_part3_maxim")
	_bus.chapter_changed.emit("part3", "03:17")
	await _frames(4)
	# Именно канон не воспроизводится: синтетика с валидными триггерами
	# после сброса played вправе доиграть очередь — это не нарушение once.
	_check.call(_count_id("r_part3_maxim") == canon_before,
		"unit: played survives save/load (no canon replay)")
	# [ST1] Санитизация мусора: без падений, клампы и приведения.
	_radio.set_state({"is_on": "yes", "freq_index": 99,
		"played": [1, "", "x"], "auto_on_fired": 1})
	_check.call(_radio.is_on() and is_equal_approx(_radio.get_frequency(), 87.9),
		"unit: set_state sanitizes junk (clamp freq index)")
	# [ST2] Выключенный приёмник молчит.
	_radio.set_state({})
	base = _started.size()
	var sbase := _subs_req.size()
	await _frames(4)
	_check.call(_started.size() == base and _subs_req.size() == sbase,
		"unit: off radio emits nothing")

# --- Часть 2: реальная сцена ---

func _scene_tests() -> void:
	_radio.set_state({})
	_station = StationScene.instantiate()
	add_child(_station)
	_player = PlayerScene.instantiate()
	add_child(_player)
	_player.set_active(true)
	_inv = InvScript.new()
	add_child(_inv)
	_controller = InteractionController.new()
	add_child(_controller)
	_controller.setup(_player)
	_controller.set_item_provider(Callable(_inv, "has_item"))
	_controller.set_item_consumer(Callable(_inv, "consume_item"))
	_flashlight = FlashlightScript.new()
	_player.get_flashlight_mount().add_child(_flashlight)
	_flashlight.setup(_player)
	_hud = HudScript.new()
	add_child(_hud)
	_subs = SubtitleScript.new()
	add_child(_subs)
	_receiver = _find_receiver(_station)
	await _frames(6)
	_check.call(_receiver != null, "scene: receiver node present in station")
	# [SC1] R в радиусе приёмника.
	await _aim(Vector3(-8.90, 0.0, -5.60), Vector3(-8.90, 0.95, -6.95))
	_press("radio")
	await _frames(2)
	_check.call(_radio.is_on(), "scene: R powers on in radius")
	_press("radio")
	await _frames(2)
	_check.call(not _radio.is_on(), "scene: R powers off in radius")
	# Подсказка E прежняя (контракт W1.4).
	var current: Node = _controller.get_current()
	_check.call(current != null
		and current.get_prompt(_player) == "Осмотреть: Радиоприёмник",
		"scene: E prompt unchanged for receiver")
	# [SC4] Осмотр: панель каждый раз, документ однократно.
	var ibase := _insp.size()
	var dbase := _docs.size()
	_check.call(_controller.try_interact(), "scene: examine receiver performs")
	_check.call(_insp.size() == ibase + 1, "scene: inspection panel opens")
	_check.call(_controller.try_interact() and _docs.size() == dbase + 1
		and _insp.size() == ibase + 2, "scene: document once, panel each time")
	# [SC3][SC3b] T в радиусе + шкала и блик.
	_press("radio")
	await _frames(2)
	_check.call(_receiver.get_dial_text() != "выкл", "scene: dial shows on state")
	var fbase2 := _freqs.size()
	_press("radio_tune")
	await _frames(1)
	_check.call(_receiver.is_blinking(), "scene: blink feedback on tune")
	await _frames(2)
	_check.call(_freqs.size() == fbase2 + 1
		and is_equal_approx(_radio.get_frequency(), 121.3), "scene: T tunes in radius")
	_check.call(_receiver.get_dial_text().contains("121.3"),
		"scene: dial shows new frequency")
	_press("radio")
	await _frames(2)
	_check.call(_receiver.get_dial_text() == "выкл", "scene: dial shows off state")
	_press("radio")
	await _frames(2)
	# [SC2][SC2b] Вне радиуса управление блокируется; возврат возвращает.
	await _aim(Vector3(7.60, 0.0, 5.40), Vector3(7.30, 0.99, 7.10))
	var on_before: bool = _radio.is_on()
	var freq_before: float = _radio.get_frequency()
	_press("radio")
	_press("radio_tune")
	await _frames(2)
	_check.call(_radio.is_on() == on_before
		and is_equal_approx(_radio.get_frequency(), freq_before),
		"scene: R/T blocked out of radius")
	await _aim(Vector3(-8.90, 0.0, -5.60), Vector3(-8.90, 0.95, -6.95))
	_press("radio_tune")
	await _frames(2)
	_check.call(not is_equal_approx(_radio.get_frequency(), freq_before),
		"scene: controls return inside radius")
	# [SC5] part3 в сцене: авто-включение, субтитр канона, HUD независим.
	_radio.set_state({})
	_game.set_chapter("part3")
	await _frames(4)
	_check.call(_radio.is_on(), "scene: part3 auto-on in scene")
	_check.call(_subs.is_subtitle_visible()
		and _subs.get_subtitle_text().contains(CANON_PART3),
		"scene: subtitle shows canon text")
	_check.call(_hud.get_clock_text() == "03:17"
		and _hud.get_objective_text().contains("восстановить питание"),
		"scene: hud follows chapter, radio independent")
	# [SC6] W3.1 (F16) — изменение ожидаемого поведения:
	# старое: после start_new_game() канон part3 НЕ воспроизводился повторно
	# («scene: canon not replayed after new game (once)»).
	# почему неверно: ожидание фиксировало дефект F16 — состояние приёмника
	# (_played, _auto_on_fired, питание, частота) переживало новую игру, поэтому
	# во втором прохождении не было ни авто-включения в 03:17, ни ключевой
	# реплики, ни блекаута: сюжетная последовательность GDD §2.3 становилась
	# недостижимой. Однократность once относится к ОДНОМУ прохождению.
	# новая проверка: новая игра сбрасывает приёмник, авто-включение и канон
	# работают повторно; однократность внутри прохождения сохранена ([SC7]).
	_game.start_new_game()
	await _frames(3)
	_check.call(not _radio.is_on() and _radio.get_finish_reason() == ""
			and is_equal_approx(_radio.get_frequency(), 148.5)
			and not _radio.is_played("r_part3_maxim"),
			"scene: W3.1 F16 — new game resets receiver, played registry, frequency")
	var cbase := _started.size()
	_game.set_chapter("part3")
	await _frames(4)
	_check.call(_started.size() == cbase + 1 and _radio.is_on()
			and _subs.is_subtitle_visible()
			and _subs.get_subtitle_text().contains(CANON_PART3),
			"scene: W3.1 F16 — canon replayed in second playthrough (auto-on restored)")
	# [SC7] once внутри одного прохождения: повторный вход в part3 канон не
	# дублирует (реестр played жив, пока игра не сброшена).
	# W3.1 — исправление самой проверки (run 50497991080, FAIL):
	# старое: `_count_id("r_part3_maxim") == cbase + 1`, где cbase — ОБЩЕЕ число
	# стартов передач в `_started` (включая t_part1/t_flag/t_q1/t_q2/t_freq/t_any
	# из unit-части), а `_count_id` — число стартов ОДНОГО канона. Величины
	# несопоставимы, проверка не могла пройти. Продукт не виноват: однократность
	# обеспечивает `_played` (once), что и проверяется ниже корректной базой.
	var obase := _started.size()
	var canon_base := _count_id("r_part3_maxim")
	_game.set_chapter("part2")
	await _frames(2)
	_game.set_chapter("part3")
	await _frames(4)
	_check.call(_started.size() == obase
			and _count_id("r_part3_maxim") == canon_base and _radio.is_on(),
			"scene: once intact within a playthrough — no canon duplicate on re-entry")

func _find_receiver(node: Node) -> Node:
	if node.name == "RadioControl":
		return node
	for child: Node in node.get_children():
		var found := _find_receiver(child)
		if found != null:
			return found
	return null

func _press(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	await _frames(1)

func _aim(pos: Vector3, look: Vector3) -> void:
	_player.velocity = Vector3.ZERO
	_player.global_position = pos
	var flat := Vector3(look.x, pos.y, look.z)
	if flat.distance_to(pos) > 0.01:
		_player.look_at(flat, Vector3.UP)
	await _frames(8)
	var cam: Camera3D = _player.get_camera()
	if cam:
		var dir := (look - cam.global_position).normalized()
		cam.get_parent().rotation.x = atan2(dir.y, Vector2(dir.x, dir.z).length())
	_controller.set_input_enabled(false)
	_controller.set_input_enabled(true)
	await _frames(4)

func _cleanup() -> void:
	Engine.time_scale = 1.0
	if _bus:
		if _bus.radio_message_started.is_connected(_on_started):
			_bus.radio_message_started.disconnect(_on_started)
		if _bus.radio_message_finished.is_connected(_on_finished):
			_bus.radio_message_finished.disconnect(_on_finished)
		if _bus.radio_frequency_changed.is_connected(_on_freq):
			_bus.radio_frequency_changed.disconnect(_on_freq)
		if _bus.subtitle_requested.is_connected(_on_subs_req):
			_bus.subtitle_requested.disconnect(_on_subs_req)
		if _bus.inspection_requested.is_connected(_on_insp):
			_bus.inspection_requested.disconnect(_on_insp)
		if _bus.document_found.is_connected(_on_doc):
			_bus.document_found.disconnect(_on_doc)
	if _radio:
		_radio.set_state({})
	if _controller:
		_controller.free()
	if _flashlight:
		_flashlight.free()
	if _inv:
		_inv.free()
	if _subs:
		_subs.free()
	if _hud:
		_hud.free()
	if _player:
		_player.free()
	if _station:
		_station.free()
	if _game:
		_game.start_new_game()
