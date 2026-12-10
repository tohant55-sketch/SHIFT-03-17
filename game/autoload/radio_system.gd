extends Node
## RadioSystem — радиоприёмник: частоты, очередь сообщений по главе/флагу,
## авто-включение в 03:17 и субтитры (W1.8, GDD §4.4, ROADMAP W2.1).
## Autoload после Game. Контракты EventBus W1.1 не меняются: используются
## существующие radio_message_started/finished, radio_frequency_changed,
## subtitle_requested; подписка на chapter_changed.
## Аудио вне W1.8 (W2.8/W3.3): audio:"" означает тишину, субтитры работают.
## Состояние — собственные get_state()/set_state() (паттерн W1.5/W1.6):
## владелец файла сохранений (SaveSystem W4.2) вызывает их напрямую;
## в Game.get_state() радио не включается (контракт W1.1 не меняется).

const GameScript := preload("res://autoload/game.gd")

const DATA_PATH := "res://data/radio.json"
const DEFAULT_FREQUENCIES: Array[float] = [148.5, 121.3, 87.9]
const DEFAULT_DURATION := 6.0

var _is_on: bool = false
var _frequencies: Array[float] = []
var _freq_index: int = 0
var _messages: Array[Dictionary] = []
var _played: Array[String] = []
var _auto_on_fired: bool = false
var _chapter: String = ""
var _current: Dictionary = {}
var _current_left: float = 0.0

func _ready() -> void:
	_load_data()
	var bus := get_node_or_null("/root/EventBus")
	if bus:
		bus.chapter_changed.connect(_on_chapter)

func _process(delta: float) -> void:
	if _current.size() > 0:
		_current_left -= delta
		if _current_left <= 0.0:
			_finish_current()
		return
	if not _is_on or not _active_play():
		return
	_try_start_next()

# --- Данные (data/radio.json, fallback при отсутствии/битом файле) ---

func _load_data() -> void:
	_frequencies = DEFAULT_FREQUENCIES.duplicate()
	_messages.clear()
	if not FileAccess.file_exists(DATA_PATH):
		return
	var f: FileAccess = FileAccess.open(DATA_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var data: Dictionary = parsed
	var freqs: Array[float] = []
	var raw_freqs: Variant = data.get("frequencies", [])
	if typeof(raw_freqs) == TYPE_ARRAY:
		for value: Variant in raw_freqs:
			if typeof(value) == TYPE_FLOAT or typeof(value) == TYPE_INT:
				freqs.append(float(value))
	if not freqs.is_empty():
		_frequencies = freqs
	var raw_msgs: Variant = data.get("messages", [])
	if typeof(raw_msgs) == TYPE_ARRAY:
		for entry: Variant in raw_msgs:
			if typeof(entry) != TYPE_DICTIONARY:
				continue
			var msg: Dictionary = entry
			if str(msg.get("id", "")) != "" and str(msg.get("text", "")) != "":
				_messages.append(msg)

# --- Управление приёмником ---

func get_frequencies() -> Array[float]:
	return _frequencies.duplicate()

func get_frequency() -> float:
	if _frequencies.is_empty():
		return 0.0
	return _frequencies[clampi(_freq_index, 0, _frequencies.size() - 1)]

func is_on() -> bool:
	return _is_on

func is_playing() -> bool:
	return _current.size() > 0

func get_current_message() -> Dictionary:
	return _current.duplicate(true)

## Идемпотентно: повторный вызов на включённом приёмнике не даёт событий.
func power_on() -> bool:
	if _is_on:
		return true
	_is_on = true
	return true

func power_off() -> bool:
	if not _is_on:
		return false
	_is_on = false
	if _current.size() > 0:
		_finish_current()
	return true

func toggle() -> bool:
	if _is_on:
		return power_off()
	return power_on()

## Следующая частота по кругу; в выключенном состоянии частота не меняется.
func tune_next() -> float:
	if not _is_on or _frequencies.is_empty():
		return get_frequency()
	_freq_index = (_freq_index + 1) % _frequencies.size()
	var freq := get_frequency()
	var bus := get_node_or_null("/root/EventBus")
	if bus:
		bus.radio_frequency_changed.emit(freq)
	return freq

# --- Очередь сообщений ---

## Вход для тестов и будущих передач W3.3: валидация id/text.
func queue_message(entry: Dictionary) -> bool:
	if str(entry.get("id", "")) == "" or str(entry.get("text", "")) == "":
		return false
	_messages.append(entry)
	return true

func _on_chapter(chapter_id: String, _clock: String) -> void:
	_chapter = chapter_id
	# GDD §2.3: в 03:17 приёмник включается самостоятельно; однократно
	# (повторные события главы не дублируют авто-включение).
	if chapter_id == "part3" and not _auto_on_fired:
		_auto_on_fired = true
		power_on()

func _trigger_done(msg: Dictionary) -> bool:
	var raw: Variant = msg.get("trigger", {})
	if typeof(raw) != TYPE_DICTIONARY:
		return true
	var t: Dictionary = raw
	var ttype := str(t.get("type", "chapter"))
	var value := str(t.get("value", ""))
	if ttype == "flag":
		var game := get_node_or_null("/root/Game")
		return game != null and game.has_flag(value)
	if value == "":
		return true
	# Глава достигнута: текущая не раньше триггерной в CHAPTER_ORDER.
	var order: Array = GameScript.CHAPTER_ORDER
	var need: int = order.find(value)
	if need < 0:
		return true
	return order.find(_chapter) >= need

func _freq_matches(msg: Dictionary) -> bool:
	if msg.get("any_frequency", false):
		return true
	# Сообщение без поля freq звучит на любой частоте.
	if not msg.has("freq"):
		return true
	var raw: Variant = msg.get("freq", 0.0)
	if typeof(raw) != TYPE_FLOAT and typeof(raw) != TYPE_INT:
		return true
	return is_equal_approx(float(raw), get_frequency())

func _try_start_next() -> void:
	for msg: Dictionary in _messages:
		var mid := str(msg.get("id", ""))
		if mid == "" or _played.has(mid):
			continue
		if not _trigger_done(msg) or not _freq_matches(msg):
			continue
		_start(msg)
		return

func _start(msg: Dictionary) -> void:
	var mid := str(msg.get("id", ""))
	# once (по умолчанию) — защита от повторного воспроизведения (уточнение 4);
	# проигранный id сохраняется в состоянии и переживает save/load.
	if msg.get("once", true):
		_played.append(mid)
	_current = msg.duplicate(true)
	var duration := float(msg.get("duration", DEFAULT_DURATION))
	if duration <= 0.0:
		duration = DEFAULT_DURATION
	_current_left = duration
	var speaker := str(msg.get("speaker", ""))
	var text := str(msg.get("text", ""))
	var audio := str(msg.get("audio", ""))
	var bus := get_node_or_null("/root/EventBus")
	if bus:
		bus.radio_message_started.emit(mid, speaker, text, audio)
		# Субтитры не зависят от аудио: audio:"" = тишина (уточнение 5).
		bus.subtitle_requested.emit(speaker, text, duration)

func _finish_current() -> void:
	var mid := str(_current.get("id", ""))
	_current = {}
	_current_left = 0.0
	var bus := get_node_or_null("/root/EventBus")
	if bus:
		bus.radio_message_finished.emit(mid)

## Безопасное приведение Variant→bool: конструктор bool() в GDScript 4.7
## принимает не всё (bool(String) — ошибка рантайма).
static func _to_bool(value: Variant) -> bool:
	match typeof(value):
		TYPE_BOOL:
			return value
		TYPE_INT, TYPE_FLOAT:
			return float(value) != 0.0
		TYPE_STRING:
			return str(value) != ""
		_:
			return value != null

func _active_play() -> bool:
	var game: Node = get_node_or_null("/root/Game")
	if game == null:
		return false
	return int(game.get("state")) == int(GameScript.State.PLAYING)

# --- Состояние для SaveSystem W4.2 (только JSON-примитивы) ---

func get_state() -> Dictionary:
	return {
		"is_on": _is_on,
		"freq_index": _freq_index,
		"played": _played.duplicate(),
		"auto_on_fired": _auto_on_fired,
	}

func set_state(data: Dictionary) -> void:
	_is_on = _to_bool(data.get("is_on", false))
	_freq_index = clampi(int(data.get("freq_index", 0)), 0,
		maxi(_frequencies.size() - 1, 0))
	_played.clear()
	var raw_played: Variant = data.get("played", [])
	if typeof(raw_played) == TYPE_ARRAY:
		for value: Variant in raw_played:
			var sid := str(value)
			if sid != "" and not _played.has(sid):
				_played.append(sid)
	_auto_on_fired = _to_bool(data.get("auto_on_fired", false))
	if not _is_on and _current.size() > 0:
		_finish_current()
