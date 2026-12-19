class_name EnemyData
extends RefCounted
## EnemyData — загрузка, валидация и геометрия данных проявлений (W3.2).
## Вынесено из EnemyDirector: лимит §9.3 (enemy_director.gd ≤ 900 строк,
## gdlint max-file-lines 1000) плюс разделение ответственности — директор ведёт
## состояние и фазы, данные и их сверка с планировкой живут здесь.
##
## Политика ошибок (§4.4, урок W3.1 EV-D7 / fc53bb1): любая ошибка данных →
## data_error = true, events = [], valid = false; production-fallback НЕ
## существует: «дефолтных» проявлений в коде нет, иначе рассинхрон данных и кода
## (RK-17) маскировался бы, а CI не отличил бы данные в PCK от придуманных
## рантаймом. Список отсутствующих обязательных проявлений ведёт отдельное поле
## missing_required, а не пересчитывается из events, которое политика очищает.

const GameScript := preload("res://autoload/game.gd")
const LayoutScript := preload("res://world/station_layout.gd")
const FigureScript := preload("res://enemy/presence_figure.gd")

const SCHEMA_VERSION := 1
## Шесть обязательных проявлений GDD §6.2 (пункты 1–6).
const REQUIRED_EVENTS := [
	"ev_window_living", "ev_corridor_steps", "ev_door_slam",
	"ev_computer_message", "ev_radio_self_on", "ev_finale_figure",
]
const KINDS := ["figure", "door", "computer", "observe"]
const POOLS := ["ambient", "close", "climax"]
const STANCES := ["stand", "doorway", "window"]
const WINDOW_WALLS := ["north", "south", "west", "east"]
const OBSERVED_SIGNALS := ["radio_message_started"]
const FLAG_PREFIX := "enemy:"
const RADIO_PATH := "res://data/radio.json"
## Допустимые зоны триггера: пять зон W1.3 + закрытый архив (§4.2).
const TRIGGER_ZONES := [
	LayoutScript.ZONE_EXTERIOR, LayoutScript.ZONE_CORRIDOR, LayoutScript.ZONE_RADIO,
	LayoutScript.ZONE_GENERATOR, LayoutScript.ZONE_LIVING, LayoutScript.ZONE_ARCHIVE,
]

var path: String = ""
var source: String = "none"
var schema_version: int = 0
var events: Array = []
var presence_cfg: Dictionary = {}
var policy: Dictionary = {}
var data_error: bool = false
var errors: Array[String] = []
var missing_required: Array[String] = []
## Данные разобраны и валидны: директор может перейти из INACTIVE в DORMANT.
var valid: bool = false


func reset() -> void:
	events = []
	presence_cfg = {}
	policy = {}
	schema_version = 0
	data_error = false
	valid = false
	errors.clear()
	source = "none"
	missing_required.clear()
	for required: String in REQUIRED_EVENTS:
		missing_required.append(required)


func load_file(file_path: String) -> void:
	reset()
	path = file_path
	if not FileAccess.file_exists(file_path):
		_err("файл данных не найден: '%s'" % file_path)
		return
	var text := FileAccess.get_file_as_string(file_path)
	if text == "":
		_err("файл данных пуст: '%s'" % file_path)
		return
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		_err("данные '%s' не являются словарём JSON" % file_path)
		return
	source = "file"
	validate(parsed as Dictionary)


## Test-only (§5.4, образец EventSystem.load_data_for_test): null — перечитать
## файл; String — разобрать как содержимое JSON; Dictionary — валидировать как
## разобранные данные. Production-путь не меняется и fallback не появляется.
func load_variant(data: Variant) -> void:
	reset()
	if data == null:
		load_file(path)
		return
	if typeof(data) == TYPE_STRING:
		var parsed: Variant = JSON.parse_string(String(data))
		if typeof(parsed) != TYPE_DICTIONARY:
			_err("тестовые данные не являются словарём JSON")
			return
		source = "test"
		validate(parsed as Dictionary)
		return
	if typeof(data) == TYPE_DICTIONARY:
		source = "test"
		validate(data as Dictionary)
		return
	_err("неподдерживаемый тип тестовых данных: %s" % type_string(typeof(data)))


func _err(reason: String) -> void:
	push_error("EnemyData: %s" % reason)
	data_error = true
	if not errors.has(reason):
		errors.append(reason)


func has_event(event_id: String) -> bool:
	return not event_by_id(event_id).is_empty()


func event_by_id(event_id: String) -> Dictionary:
	for entry: Variant in events:
		var d := entry as Dictionary
		if String(d.get("id", "")) == event_id:
			return d
	return {}


func events_of_kind(kind: String) -> Array:
	var out: Array = []
	for entry: Variant in events:
		if String((entry as Dictionary).get("kind", "")) == kind:
			out.append(entry)
	return out


func validate(data: Dictionary) -> void:
	var sv: Variant = data.get("schema_version", null)
	if typeof(sv) != TYPE_INT and typeof(sv) != TYPE_FLOAT:
		_err("schema_version отсутствует или не число")
		return
	schema_version = int(sv)
	if schema_version != SCHEMA_VERSION:
		_err("schema_version %d не поддерживается (ожидается %d)"
				% [schema_version, SCHEMA_VERSION])
		return
	_validate_presence(data.get("presence", null))
	_validate_policy(data.get("policy", null))
	var ev: Variant = data.get("events", null)
	if typeof(ev) != TYPE_ARRAY:
		_err("events отсутствует или не массив")
		_check_required({})
		return
	var seen: Dictionary = {}
	var parsed: Array = []
	for entry: Variant in (ev as Array):
		if typeof(entry) != TYPE_DICTIONARY:
			_err("событие не является словарём")
			continue
		var item := _validate_event(entry as Dictionary)
		if item.is_empty():
			continue
		var eid := String(item.get("id", ""))
		if seen.has(eid):
			_err("дублирующийся id события '%s'" % eid)
			continue
		seen[eid] = true
		parsed.append(item)
	_check_required(seen)
	_validate_required_list(data.get("required_events", null))
	if not data_error:
		events = parsed
		valid = true


func _validate_presence(raw: Variant) -> void:
	if typeof(raw) != TYPE_DICTIONARY:
		_err("presence отсутствует или не словарь")
		return
	var cfg := raw as Dictionary
	var fl: Variant = cfg.get("floor", null)
	if typeof(fl) != TYPE_DICTIONARY:
		_err("presence.floor отсутствует или не словарь")
		return
	var order: Array = GameScript.CHAPTER_ORDER
	for chapter: Variant in order:
		var key := String(chapter)
		if not (fl as Dictionary).has(key):
			_err("presence.floor: нет порога главы '%s'" % key)
		elif not _is_num((fl as Dictionary)[key]):
			_err("presence.floor.'%s' не число" % key)
		elif not _in_range(float((fl as Dictionary)[key]), 0.0, 1.0):
			_err("presence.floor.'%s' вне [0, 1]" % key)
	for key: String in ["gain_run", "decay_idle", "decay_walk", "decay_unseen",
			"gain_seen", "gain_blackout", "gain_exit_opened"]:
		if not cfg.has(key) or not _is_num(cfg[key]):
			_err("presence.%s отсутствует или не число" % key)
		elif float(cfg[key]) < 0.0:
			_err("presence.%s отрицателен" % key)
	var a := num_or(cfg, "threshold_ambient", -1.0)
	var c := num_or(cfg, "threshold_close", -1.0)
	var x := num_or(cfg, "threshold_climax", -1.0)
	var cap := num_or(cfg, "cap", -1.0)
	if not (a > 0.0 and a < c and c < x and x <= cap and cap <= 1.0):
		_err("пороги presence неупорядочены: ambient %f < close %f < climax %f <= cap %f"
				% [a, c, x, cap])
	presence_cfg = cfg


func _validate_policy(raw: Variant) -> void:
	if typeof(raw) != TYPE_DICTIONARY:
		_err("policy отсутствует или не словарь")
		return
	var p := raw as Dictionary
	if int(p.get("max_concurrent", 0)) != 1:
		_err("policy.max_concurrent должен быть 1 (§5.1: не более одного проявления)")
	if num_or(p, "min_spawn_distance", 0.0) < 2.5:
		_err("policy.min_spawn_distance < 2.5 м (§7.2: появление не вплотную)")
	if num_or(p, "max_view_distance", 0.0) < 4.0:
		_err("policy.max_view_distance < 4.0 м")
	for key: String in ["suppress_during_guarded_radio", "suppress_during_inspection",
			"suppress_during_subtitle"]:
		if typeof(p.get(key, null)) != TYPE_BOOL:
			_err("policy.%s не bool" % key)
	var states: Variant = p.get("suppress_states", null)
	if typeof(states) != TYPE_ARRAY:
		_err("policy.suppress_states не массив")
	else:
		for st: Variant in (states as Array):
			if not ["MAIN_MENU", "PLAYING", "DECISION", "ENDING"].has(String(st)):
				_err("policy.suppress_states: неизвестное состояние '%s'" % String(st))
	if num_or(p, "door_guard_distance", 0.0) <= 0.0:
		_err("policy.door_guard_distance должен быть > 0 (§6.4: guard проёма)")
	if num_or(p, "door_guard_timeout", 0.0) <= 0.0:
		_err("policy.door_guard_timeout должен быть > 0")
	if num_or(p, "retry_delay", 0.0) < 0.0:
		_err("policy.retry_delay отрицателен")
	var fh := num_or(p, "figure_height", 0.0)
	if fh <= 0.0:
		_err("policy.figure_height должен быть > 0")
	elif not is_equal_approx(fh, float(FigureScript.FIGURE_HEIGHT)):
		_err("policy.figure_height %f не совпадает с PresenceFigure %f"
				% [fh, float(FigureScript.FIGURE_HEIGHT)])
	policy = p


func _check_required(seen: Dictionary) -> void:
	missing_required.clear()
	for required: String in REQUIRED_EVENTS:
		if not seen.has(required):
			missing_required.append(required)
			_err("обязательное проявление GDD §6.2 '%s' отсутствует" % required)


func _validate_required_list(raw: Variant) -> void:
	if typeof(raw) != TYPE_ARRAY:
		_err("required_events отсутствует или не массив")
		return
	var got: Array = []
	for entry: Variant in (raw as Array):
		got.append(String(entry))
	for required: String in REQUIRED_EVENTS:
		if not got.has(required):
			_err("required_events: нет '%s'" % required)
	for entry: String in got:
		if not REQUIRED_EVENTS.has(entry):
			_err("required_events: лишний '%s' (список равен шести пунктам §6.2)" % entry)


func _validate_event(d: Dictionary) -> Dictionary:
	var before := errors.size()
	var eid := str(d.get("id", ""))
	if eid == "" or not eid.begins_with("ev_"):
		_err("событие без корректного id (ожидается префикс 'ev_')")
		return {}
	if str(d.get("canon", "")) == "":
		_err("'%s': пустое поле canon (§4.2: данные без канона не принимаются)" % eid)
		return {}
	var kind := str(d.get("kind", ""))
	if not KINDS.has(kind):
		_err("'%s': неизвестный kind '%s'" % [eid, kind])
		return {}
	var once := _to_bool(d.get("once", null))
	if typeof(d.get("once", null)) != TYPE_BOOL:
		_err("'%s': once не bool" % eid)
		return {}
	if not POOLS.has(str(d.get("pool", ""))):
		_err("'%s': неизвестный pool '%s'" % [eid, str(d.get("pool", ""))])
		return {}
	if not _is_int(d.get("priority", null)) or int(d["priority"]) < 0:
		_err("'%s': priority должен быть целым >= 0" % eid)
		return {}
	var trigger := _validate_trigger(d.get("trigger", null), eid)
	var manifest := _validate_manifest(d.get("manifest", null), eid, kind, trigger)
	_validate_common(d, eid, once)
	if errors.size() != before or trigger.is_empty() or manifest.is_empty():
		return {}
	return {
		"id": eid,
		"canon": str(d.get("canon", "")),
		"gdd": str(d.get("gdd", "")),
		"kind": kind,
		"once": once,
		"pool": str(d.get("pool", "")),
		"priority": int(d["priority"]),
		# cooldown и max_per_chapter проверяет _validate_common(); в нормализованном
		# событии они ОБЯЗАНЫ оставаться: рантайм читает их из event_by_id() —
		# длительность COOLDOWN (§5.1) и лимит повторов на главу (§7.4). Без них
		# фаза COOLDOWN не наступала, а повторяемые проявления шли без задержки.
		"cooldown": num_or(d, "cooldown", 0.0),
		"max_per_chapter": int(d.get("max_per_chapter", 1)),
		"trigger": trigger,
		"manifest": manifest,
		"notice": _validate_notice(d.get("notice", null), eid, kind),
		"audio_cue": str(d.get("audio_cue", "")),
		"story_flag": str(d.get("story_flag", "")),
	}


## Общие поля: cooldown / max_per_chapter / story_flag (§4.2).
func _validate_common(d: Dictionary, eid: String, once: bool) -> void:
	var cd := num_or(d, "cooldown", -1.0)
	if cd < 0.0:
		_err("'%s': cooldown отсутствует или отрицателен" % eid)
	if not once and cd < 20.0:
		_err("'%s': cooldown %f < 20.0 для повторяемого проявления" % [eid, cd])
	var mpc: Variant = d.get("max_per_chapter", null)
	if not _is_int(mpc) or int(mpc) < 1:
		_err("'%s': max_per_chapter должен быть целым >= 1" % eid)
	elif once and int(mpc) != 1:
		_err("'%s': у однократного проявления max_per_chapter обязан быть 1" % eid)
	var flag := str(d.get("story_flag", ""))
	if once and flag != FLAG_PREFIX + eid:
		_err("'%s': story_flag '%s' != '%s' (D-2: однократность в Game.story_flags)"
				% [eid, flag, FLAG_PREFIX + eid])
	if not once and flag != "":
		_err("'%s': у повторяемого проявления story_flag обязан быть пустым" % eid)
	if typeof(d.get("audio_cue", null)) != TYPE_STRING:
		_err("'%s': audio_cue не строка" % eid)


func _validate_trigger(raw: Variant, eid: String) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		_err("'%s': trigger отсутствует или не словарь" % eid)
		return {}
	var t := raw as Dictionary
	var chapters: Array = []
	var cv: Variant = t.get("chapters", null)
	if typeof(cv) != TYPE_ARRAY or (cv as Array).is_empty():
		_err("'%s': trigger.chapters не заполнен" % eid)
		return {}
	var order: Array = GameScript.CHAPTER_ORDER
	for entry: Variant in (cv as Array):
		var ch := String(entry)
		if not order.has(ch):
			_err("'%s': неизвестная глава '%s'" % [eid, ch])
			return {}
		chapters.append(ch)
	for key: String in ["flags_all", "flags_any"]:
		if t.has(key):
			if typeof(t[key]) != TYPE_ARRAY:
				_err("'%s': trigger.%s не массив" % [eid, key])
				return {}
			for entry: Variant in (t[key] as Array):
				if typeof(entry) != TYPE_STRING or String(entry) == "":
					_err("'%s': trigger.%s содержит некорректное имя флага" % [eid, key])
					return {}
	for key: String in ["player_zone", "player_zone_not"]:
		if t.has(key) and not TRIGGER_ZONES.has(String(t[key])):
			_err("'%s': trigger.%s '%s' вне списка зон" % [eid, key, String(t[key])])
			return {}
	if t.has("min_presence"):
		if not _is_num(t["min_presence"]) or not _in_range(float(t["min_presence"]), 0.0, 1.0):
			_err("'%s': trigger.min_presence вне [0, 1]" % eid)
			return {}
	if t.has("not_during_flag") and typeof(t["not_during_flag"]) != TYPE_STRING:
		_err("'%s': trigger.not_during_flag не строка" % eid)
		return {}
	if not _validate_requires(t.get("requires", null), eid):
		return {}
	return t


func _validate_requires(raw: Variant, eid: String) -> bool:
	if raw == null:
		return true
	if typeof(raw) != TYPE_DICTIONARY:
		_err("'%s': trigger.requires не словарь" % eid)
		return false
	var r := raw as Dictionary
	if r.has("flashlight") and not ["on", "off"].has(String(r["flashlight"])):
		_err("'%s': requires.flashlight должен быть 'on' или 'off'" % eid)
		return false
	if r.has("blackout") and typeof(r["blackout"]) != TYPE_BOOL:
		_err("'%s': requires.blackout не bool" % eid)
		return false
	if r.has("lights_off_in_zone") and typeof(r["lights_off_in_zone"]) != TYPE_BOOL:
		_err("'%s': requires.lights_off_in_zone не bool" % eid)
		return false
	return true


func _validate_notice(raw: Variant, eid: String, kind: String) -> Dictionary:
	if raw == null:
		return {}
	if typeof(raw) != TYPE_DICTIONARY:
		_err("'%s': notice не словарь" % eid)
		return {}
	if kind != "figure":
		_err("'%s': notice допускается только для kind 'figure' (§4.2)" % eid)
		return {}
	var n := raw as Dictionary
	for key: String in ["frustum", "raycast", "needs_light"]:
		if not n.has(key):
			_err("'%s': notice.%s отсутствует (§7.1 требует всех трёх)" % [eid, key])
			return {}
		if typeof(n[key]) != TYPE_BOOL:
			_err("'%s': notice.%s не bool" % [eid, key])
			return {}
	return n


func _validate_manifest(raw: Variant, eid: String, kind: String,
		trigger: Dictionary) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		_err("'%s': manifest отсутствует или не словарь" % eid)
		return {}
	var m := raw as Dictionary
	match kind:
		"figure":
			if not _validate_manifest_figure(m, eid):
				return {}
		"door":
			if not _validate_manifest_door(m, eid):
				return {}
		"computer":
			if not _validate_manifest_computer(m, eid):
				return {}
		"observe":
			if not _validate_manifest_observe(m, eid):
				return {}
	# Единое требование §4.2: все тайминги положительны (fade_in для door не нужен).
	for key: String in ["fade_in", "hold", "fade_out"]:
		if not m.has(key):
			continue
		if not _is_num(m[key]) or float(m[key]) <= 0.0:
			_err("'%s': manifest.%s должен быть > 0" % [eid, key])
			return {}
	if kind == "figure" and num_or(m, "fade_in", 0.0) < 0.7:
		_err("'%s': manifest.fade_in %f < 0.7 с (§10.2: появление не мгновенное)"
				% [eid, num_or(m, "fade_in", 0.0)])
	if m.has("view_distance") and num_or(m, "view_distance", 0.0) < 4.0:
		_err("'%s': manifest.view_distance < 4.0 м" % eid)
		return {}
	if m.has("hold_while_seen") and typeof(m["hold_while_seen"]) != TYPE_BOOL:
		_err("'%s': manifest.hold_while_seen не bool" % eid)
		return {}
	if trigger.is_empty():
		return {}
	return m


func _validate_manifest_figure(m: Dictionary, eid: String) -> bool:
	if not m.has("stance") or not STANCES.has(String(m["stance"])):
		_err("'%s': manifest.stance вне %s" % [eid, str(STANCES)])
		return false
	for key: String in ["fade_in", "hold", "fade_out"]:
		if not m.has(key):
			_err("'%s': manifest.%s обязателен для фигуры" % [eid, key])
			return false
	var placement := str(m.get("placement", "fixed"))
	if not ["fixed", "intercept"].has(placement):
		_err("'%s': manifest.placement '%s' вне {fixed, intercept}" % [eid, placement])
		return false
	if placement == "intercept":
		return _validate_intercept(m, eid)
	var sources := 0
	for key: String in ["window", "point", "doorway", "zone_anchor"]:
		if m.has(key):
			sources += 1
	if sources != 1:
		_err("'%s': manifest должен содержать ровно один источник точки (есть %d)"
				% [eid, sources])
		return false
	var resolved := _resolve_point(m, eid)
	if not bool(resolved.get("ok", false)):
		return false
	return true


## §7.5: intercept — чистая функция от позиции игрока и цели; данные обязаны
## гарантировать, что фигура не может возникнуть вплотную.
func _validate_intercept(m: Dictionary, eid: String) -> bool:
	var raw: Variant = m.get("intercept", null)
	if typeof(raw) != TYPE_DICTIONARY:
		_err("'%s': manifest.intercept отсутствует" % eid)
		return false
	var ic := raw as Dictionary
	var goal := str(ic.get("goal_door", ""))
	if doorway_dict(goal).is_empty():
		_err("'%s': intercept.goal_door '%s' нет в StationLayout.DOORWAYS" % [eid, goal])
		return false
	var standoff := num_or(ic, "standoff", 0.0)
	if standoff < 2.0:
		_err("'%s': intercept.standoff %f < 2.0 м" % [eid, standoff])
		return false
	var mind := num_or(ic, "min_player_goal_distance", 0.0)
	var need := standoff + num_or(policy, "min_spawn_distance", 4.0)
	if mind < need:
		_err("'%s': intercept.min_player_goal_distance %f < standoff + min_spawn_distance %f"
				% [eid, mind, need])
		return false
	if m.has("fallback_point"):
		var fb := _point_from_array(m["fallback_point"], eid, "fallback_point", "corridor")
		if fb.is_empty():
			return false
	return true


func _validate_manifest_door(m: Dictionary, eid: String) -> bool:
	var did := str(m.get("door_id", ""))
	var dw := doorway_dict(did)
	if dw.is_empty():
		_err("'%s': manifest.door_id '%s' нет в StationLayout.DOORWAYS" % [eid, did])
		return false
	if bool(dw.get("locked", false)):
		_err("'%s': дверь '%s' заперта — самозакрытие недостоверно (§4.3)" % [eid, did])
		return false
	if not ["close", "open"].has(str(m.get("action", ""))):
		_err("'%s': manifest.action вне {close, open}" % eid)
		return false
	if not _is_num(m.get("delay", null)) or num_or(m, "delay", 0.0) <= 0.0:
		_err("'%s': manifest.delay должен быть > 0" % eid)
		return false
	return true


func _validate_manifest_computer(m: Dictionary, eid: String) -> bool:
	if m.has("screen_group") and str(m["screen_group"]) == "":
		_err("'%s': manifest.screen_group пуст" % eid)
		return false
	var lines: Variant = m.get("lines", null)
	if typeof(lines) != TYPE_ARRAY or (lines as Array).is_empty():
		_err("'%s': manifest.lines должен содержать хотя бы одну строку" % eid)
		return false
	for entry: Variant in (lines as Array):
		if typeof(entry) != TYPE_STRING or String(entry) == "":
			_err("'%s': manifest.lines содержит пустую или нестроковую запись" % eid)
			return false
	# B-7 (принято пользователем): текст — только каноническое время смены 03:17.
	for entry: Variant in (lines as Array):
		if String(entry) != "03:17":
			_err("'%s': строка экрана '%s' не равна принятой B-7 '03:17'"
					% [eid, String(entry)])
			return false
	for key: String in ["hold", "fade_out"]:
		if not m.has(key):
			_err("'%s': manifest.%s обязателен для экрана" % [eid, key])
			return false
	return true


func _validate_manifest_observe(m: Dictionary, eid: String) -> bool:
	if not OBSERVED_SIGNALS.has(str(m.get("observed_signal", ""))):
		_err("'%s': manifest.observed_signal вне %s" % [eid, str(OBSERVED_SIGNALS)])
		return false
	var observed := str(m.get("observed_id", ""))
	if observed == "":
		_err("'%s': manifest.observed_id пуст" % eid)
		return false
	if not _radio_message_ids().has(observed):
		_err("'%s': observed_id '%s' отсутствует в data/radio.json" % [eid, observed])
		return false
	return true


# --- Геометрия мира (§4.3: реальность точки проверяется валидацией) ---

func doorway_dict(door_id: String) -> Dictionary:
	var doors: Array = LayoutScript.DOORWAYS
	for entry: Variant in doors:
		var d := entry as Dictionary
		if String(d.get("id", "")) == door_id:
			return d
	return {}


func doorway_center_by_id(door_id: String) -> Vector3:
	var d := doorway_dict(door_id)
	if d.is_empty():
		return Vector3.ZERO
	return LayoutScript.doorway_center(d)


## Мировая точка за окном (§4.3). Окно — световой проём в наружной стене, поэтому
## фигура ставится снаружи на `offset` м от внешней грани стены (WALL_EXT/2).
func window_anchor(wall: String, index: int, offset: float) -> Vector3:
	match wall:
		"north":
			return Vector3(float(LayoutScript.WINDOWS_NORTH[index]), 0.0,
					LayoutScript.IN_Z0 - LayoutScript.WALL_EXT * 0.5 - offset)
		"south":
			return Vector3(float(LayoutScript.WINDOWS_SOUTH[index]), 0.0,
					LayoutScript.IN_Z1 + LayoutScript.WALL_EXT * 0.5 + offset)
		"west":
			return Vector3(LayoutScript.IN_X0 - LayoutScript.WALL_EXT * 0.5 - offset, 0.0,
					float(LayoutScript.WINDOWS_WEST[index]))
		"east":
			return Vector3(LayoutScript.IN_X1 + LayoutScript.WALL_EXT * 0.5 + offset, 0.0,
					float(LayoutScript.WINDOWS_EAST[index]))
	return Vector3.ZERO


func _window_count(wall: String) -> int:
	match wall:
		"north":
			return LayoutScript.WINDOWS_NORTH.size()
		"south":
			return LayoutScript.WINDOWS_SOUTH.size()
		"west":
			return LayoutScript.WINDOWS_WEST.size()
		"east":
			return LayoutScript.WINDOWS_EAST.size()
	return 0


## Расчёт точки проявления figure-события. Возвращает {ok, point, zone, source};
## при ошибке — ok = false и причина уже зафиксирована в errors.
func _resolve_point(m: Dictionary, eid: String) -> Dictionary:
	if m.has("window"):
		return _resolve_window(m["window"], m, eid)
	if m.has("point"):
		return _point_from_array(m["point"], eid, "point", str(m.get("zone", "exterior")))
	if m.has("doorway"):
		var did := str(m["doorway"])
		var dw := doorway_dict(did)
		if dw.is_empty():
			_err("'%s': manifest.doorway '%s' нет в StationLayout.DOORWAYS" % [eid, did])
			return {"ok": false}
		var center := LayoutScript.doorway_center(dw)
		# Точка в проёме: zone_at между помещениями даёт "" — это норма (§6.3).
		return {"ok": true, "point": center, "zone": LayoutScript.zone_at(center),
				"source": "doorway"}
	if m.has("zone_anchor"):
		return _resolve_zone_anchor(m["zone_anchor"], m, eid)
	_err("'%s': manifest не содержит источник точки" % eid)
	return {"ok": false}


func _resolve_window(raw: Variant, m: Dictionary, eid: String) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		_err("'%s': manifest.window не словарь" % eid)
		return {"ok": false}
	var w := raw as Dictionary
	var wall := str(w.get("wall", ""))
	if not WINDOW_WALLS.has(wall):
		_err("'%s': manifest.window.wall '%s' вне %s" % [eid, wall, str(WINDOW_WALLS)])
		return {"ok": false}
	var idx: Variant = w.get("index", null)
	if not _is_int(idx) or int(idx) < 0 or int(idx) >= _window_count(wall):
		_err("'%s': manifest.window.index вне диапазона стены '%s' (0..%d)"
				% [eid, wall, _window_count(wall) - 1])
		return {"ok": false}
	var offset := num_or(w, "offset", 0.0)
	if offset < 0.0 or offset > 6.0:
		_err("'%s': manifest.window.offset %f вне [0, 6] м" % [eid, offset])
		return {"ok": false}
	var point := window_anchor(wall, int(idx), offset)
	if LayoutScript.zone_at(point) != LayoutScript.ZONE_EXTERIOR:
		_err("'%s': точка за окном %s не во дворе" % [eid, str(point)])
		return {"ok": false}
	# Силуэт обязан пересекать световой проём (§4.3): WIN_SILL 1.05 … WIN_TOP 2.25.
	if float(FigureScript.FIGURE_HEIGHT) <= LayoutScript.WIN_SILL:
		_err("'%s': рост фигуры не достигает подоконника" % eid)
		return {"ok": false}
	if not m.has("stance"):
		return {"ok": false}
	return {"ok": true, "point": point, "zone": LayoutScript.ZONE_EXTERIOR,
			"source": "window"}


func _resolve_zone_anchor(raw: Variant, m: Dictionary, eid: String) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		_err("'%s': manifest.zone_anchor не словарь" % eid)
		return {"ok": false}
	var za := raw as Dictionary
	var zone := str(za.get("zone", ""))
	if not LayoutScript.SPAWNS.has(zone):
		_err("'%s': zone_anchor.zone '%s' неизвестна" % [eid, zone])
		return {"ok": false}
	var base: Vector3 = LayoutScript.SPAWNS[zone]
	var off: Variant = za.get("offset_from_spawn", [0.0, 0.0, 0.0])
	if typeof(off) != TYPE_ARRAY or (off as Array).size() != 3:
		_err("'%s': zone_anchor.offset_from_spawn не массив из 3 чисел" % eid)
		return {"ok": false}
	var point := base + _vec3_from_array(off as Array)
	var expected := str(m.get("zone", zone))
	if LayoutScript.zone_at(point) != expected:
		_err("'%s': zone_anchor даёт точку в зоне '%s', ожидается '%s'"
				% [eid, LayoutScript.zone_at(point), expected])
		return {"ok": false}
	return {"ok": true, "point": point, "zone": expected, "source": "zone_anchor"}


func _point_from_array(raw: Variant, eid: String, field: String,
		expected_zone: String) -> Dictionary:
	if typeof(raw) != TYPE_ARRAY or (raw as Array).size() != 3:
		_err("'%s': manifest.%s не массив из 3 чисел" % [eid, field])
		return {"ok": false}
	var point := _vec3_from_array(raw as Array)
	if absf(point.x) > LayoutScript.YARD_HALF or absf(point.z) > LayoutScript.YARD_HALF:
		_err("'%s': manifest.%s вне двора (|x|,|z| > %f)"
				% [eid, field, LayoutScript.YARD_HALF])
		return {"ok": false}
	if point.y < 0.0 or point.y > 5.0:
		_err("'%s': manifest.%s: y %f вне [0, 5] м" % [eid, field, point.y])
		return {"ok": false}
	# zone_at сначала проверяет помещения, поэтому «exterior» означает
	# «не внутри ROOMS» — фигура не стоит в стене (§4.3).
	var zone := LayoutScript.zone_at(point)
	if zone != expected_zone:
		_err("'%s': manifest.%s %s в зоне '%s', ожидается '%s'"
				% [eid, field, str(point), zone, expected_zone])
		return {"ok": false}
	return {"ok": true, "point": point, "zone": zone, "source": field}


# --- Вспомогательные проверки типов ---

func _is_num(value: Variant) -> bool:
	return typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT


## Целое значение схемы. JSON.parse_string в Godot 4 приводит ЛЮБОЕ число к float,
## поэтому требование typeof == TYPE_INT делало production-данные невалидными сразу
## после чтения из файла (run 50531594637: events = [], 47 провалов в тестах и
## неработающий директор в EXE). Целость проверяется по значению, а не по типу.
func _is_int(value: Variant) -> bool:
	if typeof(value) == TYPE_INT:
		return true
	if typeof(value) != TYPE_FLOAT:
		return false
	var f := float(value)
	return is_finite(f) and fmod(f, 1.0) == 0.0


func _in_range(value: float, lo: float, hi: float) -> bool:
	return value >= lo and value <= hi


func num_or(d: Dictionary, key: String, fallback: float) -> float:
	if not d.has(key) or not _is_num(d[key]):
		return fallback
	return float(d[key])


## bool(String) в GDScript всегда true — собственный разбор (урок W3.1).
func _to_bool(value: Variant) -> bool:
	return typeof(value) == TYPE_BOOL and bool(value)


func _vec3_from_array(arr: Array) -> Vector3:
	var out := Vector3.ZERO
	for i: int in range(3):
		out[i] = float(arr[i]) if _is_num(arr[i]) else 0.0
	return out


func _radio_message_ids() -> Dictionary:
	var out: Dictionary = {}
	if not FileAccess.file_exists(RADIO_PATH):
		return out
	var text := FileAccess.get_file_as_string(RADIO_PATH)
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return out
	var msgs: Variant = (parsed as Dictionary).get("messages", [])
	if typeof(msgs) != TYPE_ARRAY:
		return out
	for entry: Variant in (msgs as Array):
		if typeof(entry) == TYPE_DICTIONARY:
			out[String((entry as Dictionary).get("id", ""))] = true
	return out


# --- Геометрия в рантайме (§7.5): данные уже валидны, ошибок здесь не бывает ---

## Чистая функция intercept: точка на отрезке «игрок → цель» в standoff метрах
## от цели. Не использует навигацию и не двигает фигуру к игроку (§7.5).
func intercept_plan(goal_door: String, standoff: float, min_player_goal_distance: float,
		player_pos: Vector3) -> Dictionary:
	var goal := doorway_center_by_id(goal_door)
	if goal == Vector3.ZERO and doorway_dict(goal_door).is_empty():
		return {"ok": false, "reason": "unknown_goal_door"}
	var flat := Vector3(player_pos.x - goal.x, 0.0, player_pos.z - goal.z)
	var dist := flat.length()
	if dist < min_player_goal_distance:
		return {"ok": false, "reason": "player_too_close", "dist": dist, "goal": goal}
	var point := goal + flat.normalized() * standoff
	if LayoutScript.zone_at(point) != LayoutScript.ZONE_CORRIDOR:
		return {"ok": false, "reason": "point_outside_corridor", "point": point,
				"dist": dist, "goal": goal}
	return {"ok": true, "point": point, "dist": dist, "goal": goal, "reason": ""}


## Точка фиксированного проявления (window / point / doorway / zone_anchor).
func resolve_static_point(m: Dictionary) -> Dictionary:
	if m.has("window"):
		var w := m["window"] as Dictionary
		var point := window_anchor(String(w.get("wall", "")), int(w.get("index", 0)),
				float(w.get("offset", 0.0)))
		return {"ok": true, "point": point, "zone": LayoutScript.ZONE_EXTERIOR,
				"source": "window"}
	if m.has("point"):
		return {"ok": true, "point": _vec3_from_array(m["point"] as Array),
				"zone": String(m.get("zone", "exterior")), "source": "point"}
	if m.has("doorway"):
		var center := doorway_center_by_id(String(m["doorway"]))
		return {"ok": true, "point": center, "zone": LayoutScript.zone_at(center),
				"source": "doorway"}
	if m.has("zone_anchor"):
		var za := m["zone_anchor"] as Dictionary
		var base: Vector3 = LayoutScript.SPAWNS.get(String(za.get("zone", "")), Vector3.ZERO)
		var off: Array = za.get("offset_from_spawn", [0.0, 0.0, 0.0]) as Array
		return {"ok": true, "point": base + _vec3_from_array(off),
				"zone": String(za.get("zone", "")), "source": "zone_anchor"}
	return {"ok": false, "point": Vector3.ZERO, "zone": "", "source": "none"}

# --- Соответствие триггера миру (§5.3 п.4) ---

## Соответствие триггера текущему миру (§5.3 п.4). Данные и их сверка — здесь,
## рантайм-факты приходят словарём rt: clock, per_chapter, cooldown_until,
## door_observed; pres — модель присутствия (§3.3), ctx — чтение мира.
func trigger_ok(ev: Dictionary, ctx: RefCounted, rt: Dictionary, pres: RefCounted) -> bool:
	var eid := String(ev.get("id", ""))
	var t := ev.get("trigger", {}) as Dictionary
	if not (t.get("chapters", []) as Array).has(ctx.chapter()):
		return false
	if ctx.autoload("Game") == null:
		return false
	for entry: Variant in (t.get("flags_all", []) as Array):
		if not ctx.has_flag(String(entry)):
			return false
	if not _any_flag_ok(t.get("flags_any", []) as Array, ctx):
		return false
	var blocked := String(t.get("not_during_flag", ""))
	if blocked != "" and ctx.has_flag(blocked):
		return false
	var zone: String = ctx.player_zone()
	if t.has("player_zone") and zone != String(t["player_zone"]):
		return false
	# §6.4: проявление не должно происходить во дворе — там игрок и так видит дверь.
	if t.has("player_zone_not") and zone == String(t["player_zone_not"]):
		return false
	var need := maxf(float(t.get("min_presence", 0.0)),
			pres.pool_threshold(String(ev.get("pool", ""))))
	if pres.value < need:
		return false
	# D-2: однократность — в Game.story_flags, собственного реестра нет (§3.4).
	if bool(ev.get("once", false)) and ctx.has_flag(FLAG_PREFIX + eid):
		return false
	var per_chapter: Dictionary = rt.get("per_chapter", {}) as Dictionary
	if int(per_chapter.get(eid, 0)) >= int(ev.get("max_per_chapter", 1)):
		return false
	var clock := float(rt.get("clock", 0.0))
	var cooldowns: Dictionary = rt.get("cooldown_until", {}) as Dictionary
	if clock < float(cooldowns.get(eid, 0.0)):
		return false
	if not requires_ok(t, ctx):
		return false
	if String(ev.get("kind", "")) == "door":
		return door_ready(ev, rt)
	return true


func _any_flag_ok(flags: Array, ctx: RefCounted) -> bool:
	if flags.is_empty():
		return true
	for entry: Variant in flags:
		if ctx.has_flag(String(entry)):
			return true
	return false


func requires_ok(t: Dictionary, ctx: RefCounted) -> bool:
	if not t.has("requires"):
		return true
	var r := t["requires"] as Dictionary
	if r.has("flashlight"):
		var want_on := String(r["flashlight"]) == "on"
		if ctx.flashlight_on() != want_on:
			return false
	if r.has("blackout") and ctx.blackout_active() != bool(r["blackout"]):
		return false
	if r.has("lights_off_in_zone") and bool(r["lights_off_in_zone"]) == ctx.lights_on():
		return false
	return true


## §6.4: kind door вооружается фактом наблюдаемого открытия и ждёт manifest.delay.
func door_ready(ev: Dictionary, rt: Dictionary) -> bool:
	var eid := String(ev.get("id", ""))
	var observed: Dictionary = rt.get("door_observed", {}) as Dictionary
	if not observed.has(eid):
		return false
	var delay := float((ev.get("manifest", {}) as Dictionary).get("delay", 1.6))
	return float(rt.get("clock", 0.0)) - float(observed[eid]) >= delay
