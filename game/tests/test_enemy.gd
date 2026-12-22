extends "res://tests/enemy_test_base.gd"
## Модуль 1 тестов W3.2: данные enemy_events.json и валидация без fallback
## (EN-D1..D15), конечный автомат директора, присутствие, пауза, сброс и
## сериализация (EN-S1..S15). Матрица — docs/W3-2-PLAN.md §13.2–§13.3.
##
## Сквозные сцены на реальной main.tscn и два прохождения — в test_enemy_scenes.gd
## (общие помощники — в enemy_test_base.gd, мир и наведение — в event_test_base.gd).
##
## Граница честности: проверки состояний форсируют главу, присутствие и позицию
## игрока (§5.4 test-only хуки) — это единственный способ детерминированно пройти
## весь конечный автомат в headless-прогоне. Реальные действия игрока (E, R/T,
## ходьба) проверяются в EN-I и EN-P, а не здесь.

const CATALOG_KINDS := {"figure": 5, "door": 1, "computer": 1, "observe": 1}
const SIX_CANON := ["ev_window_living", "ev_corridor_steps", "ev_door_slam",
		"ev_computer_message", "ev_radio_self_on", "ev_finale_figure"]
const TWO_DERIVED := ["ev_corridor_whisper_wall", "ev_blackout_witness"]
const GDD_POINTS := ["6.2.1", "6.2.2", "6.2.3", "6.2.4", "6.2.5", "6.2.6"]
const PresenceScript := preload("res://enemy/enemy_presence.gd")

func run(check: Callable) -> void:
	_enemy_prepare(check)
	await _enemy_world()
	await _data_tests()
	await _state_tests()
	_enemy_free()
	_enemy_cleanup()

# --- Часть 1: данные и валидация (EN-D1..D15) ---

func _ids_of(data: RefCounted) -> Array:
	var out: Array = []
	for entry: Variant in data.events:
		out.append(String((entry as Dictionary).get("id", "")))
	return out


func _same_set(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for entry: Variant in a:
		if not b.has(entry):
			return false
	return true


func _all_present(ids: Array, wanted: Array) -> bool:
	for entry: Variant in wanted:
		if not ids.has(entry):
			return false
	return true


func _probe_required(rep: Dictionary) -> Array:
	var out: Array = []
	for entry: Variant in (rep.get("required_events", []) as Array):
		out.append(String(entry))
	return out


func _kind_counts(data: RefCounted) -> Dictionary:
	var out: Dictionary = {}
	for entry: Variant in data.events:
		var kind := String((entry as Dictionary).get("kind", ""))
		out[kind] = int(out.get(kind, 0)) + 1
	return out


func _data_tests() -> void:
	var data := _make_data(ENEMY_PATH)
	var ids := _ids_of(data)
	# [EN-D1] Данные читаются ИЗ ФАЙЛА: source == "file", схема 1, восемь
	# проявлений, ошибок валидации нет (production-fallback отсутствует, §4.4).
	_ck(not data.data_error and data.valid and data.source == "file"
			and data.schema_version == 1 and data.events.size() == 8
			and data.errors.is_empty(),
			"enemy: EN-D1 enemy_events.json read from file, schema 1, 8 valid events")
	# [EN-D2] Зонд директора воспроизводит факты данных: файл найден, fallback не
	# использован, все восемь событий валидны, состав совпадает с каталогом §6.
	var rep: Dictionary = _enemy.get_probe_report()
	_ck(bool(rep["enemy_json_found"]) and not bool(rep["fallback_used"])
			and not bool(rep["data_error"]) and int(rep["events"]) == 8
			and bool(rep["events_valid"]) and (rep["errors"] as Array).is_empty()
			and _same_set(ids, SIX_CANON + TWO_DERIVED),
			"enemy: EN-D2 probe: 8 events valid, no fallback, catalog matches")
	# [EN-D3] required_events — ровно шесть пунктов GDD §6.2, все присутствуют,
	# missing_required пуст (поле ведёт валидация, а не пересчёт, урок EV-D7).
	var required: Array = []
	for entry: Variant in (data.missing_required as Array):
		required.append(String(entry))
	var got_required: Array = _probe_required(rep)
	_ck(_same_set(got_required, SIX_CANON) and required.is_empty()
			and (rep["missing_required"] as Array).is_empty()
			and _all_present(ids, SIX_CANON),
			"enemy: EN-D3 six GDD 6.2 events required and present, missing_required empty")
	# [EN-D4] id уникален, с префиксом ev_; однократность — в Game.story_flags
	# (D-2): story_flag == "enemy:" + id у once и пуст у повторяемых.
	var unique := ids.size() == 8
	var flags_ok := true
	for entry: Variant in data.events:
		var ev := entry as Dictionary
		var eid := String(ev.get("id", ""))
		if not eid.begins_with("ev_"):
			unique = false
		var flag := String(ev.get("story_flag", ""))
		if bool(ev.get("once", false)) and flag != "enemy:" + eid:
			flags_ok = false
		if not bool(ev.get("once", false)) and flag != "":
			flags_ok = false
	_ck(unique and flags_ok, "enemy: EN-D4 ids unique with ev_ prefix, story_flag per D-2")
	# [EN-D5] kind из списка §4.2, состав — каталог §6 (5 фигур, дверь, экран,
	# наблюдение); покрытие пунктов GDD §6.2.1–§6.2.6 полное.
	var kinds := _kind_counts(data)
	var kinds_ok := kinds.size() == CATALOG_KINDS.size()
	for key: String in CATALOG_KINDS.keys():
		if int(kinds.get(key, 0)) != int(CATALOG_KINDS[key]):
			kinds_ok = false
	var coverage: Dictionary = rep["gdd_coverage"] as Dictionary
	var cover_ok := true
	for point: String in GDD_POINTS:
		# gdd_coverage сопоставляет пункту §6.2 идентификатор проявления ("" — нет);
		# bool(String) в GDScript недостоверен (урок W3.1), поэтому сравнение строк.
		if String(coverage.get(point, "")) == "":
			cover_ok = false
	_ck(kinds_ok and cover_ok,
			"enemy: EN-D5 kinds {figure 5, door 1, computer 1, observe 1}, GDD 6.2 covered")
	# [EN-D6] trigger.chapters — только главы Game.CHAPTER_ORDER и никогда intro
	# (§9.2, барьер 1); зоны триггера существуют в StationLayout.
	var chapters_ok := true
	var zones_ok := true
	for entry: Variant in data.events:
		var t := (entry as Dictionary).get("trigger", {}) as Dictionary
		var list := t.get("chapters", []) as Array
		if list.is_empty():
			chapters_ok = false
		for ch: Variant in list:
			if not (GameScript.CHAPTER_ORDER as Array).has(String(ch)):
				chapters_ok = false
			if String(ch) == "intro":
				chapters_ok = false
		for key: String in ["player_zone", "player_zone_not"]:
			if not t.has(key):
				continue
			var zone := String(t[key])
			# Зона существует, если у планировки есть её spawn-точка и zone_at()
			# возвращает её же обратно (§4.3: данные сверяются с StationLayout).
			if not (LayoutScript.SPAWNS as Dictionary).has(zone):
				zones_ok = false
			elif LayoutScript.zone_at(LayoutScript.SPAWNS[zone]) != zone:
				zones_ok = false
	_ck(chapters_ok and zones_ok,
			"enemy: EN-D6 chapters valid and never intro, trigger zones exist")
	# [EN-D7] Окна: wall допустим, index в диапазоне стены, точка window_anchor —
	# во дворе (фигура не стоит в стене), рост пересекает световой проём.
	var win_ok := true
	var win_checked := 0
	for entry: Variant in data.events_of_kind("figure"):
		var m := (entry as Dictionary).get("manifest", {}) as Dictionary
		if not m.has("window"):
			continue
		win_checked += 1
		var w := m["window"] as Dictionary
		var wall := String(w.get("wall", ""))
		var list := _windows_of(wall)
		var idx := int(w.get("index", -1))
		if list.is_empty() or idx < 0 or idx >= list.size():
			win_ok = false
			continue
		var point: Vector3 = data.window_anchor(wall, idx, float(w.get("offset", 0.0)))
		if LayoutScript.zone_at(point) != LayoutScript.ZONE_EXTERIOR:
			win_ok = false
		if absf(point.z - float(list[idx])) > 0.001 and wall == "west":
			win_ok = false
	_ck(win_ok and win_checked == 1,
			"enemy: EN-D7 window anchor outside the building, index within wall array")
	# [EN-D8] Фиксированные точки: в пределах двора, y в [0, 5], зона совпадает с
	# manifest.zone и со значениями §6 (западное окно, конец коридора, проём
	# d_living, глубина генераторной).
	var points_ok := true
	for entry: Variant in data.events_of_kind("figure"):
		var ev := entry as Dictionary
		var m := ev.get("manifest", {}) as Dictionary
		var resolved: Dictionary = data.resolve_static_point(m)
		if not bool(resolved.get("ok", false)):
			continue
		var point: Vector3 = resolved["point"] as Vector3
		if absf(point.x) > LayoutScript.YARD_HALF or absf(point.z) > LayoutScript.YARD_HALF:
			points_ok = false
		if point.y < 0.0 or point.y > 5.0:
			points_ok = false
	var steps: Dictionary = data.resolve_static_point(
			data.event_by_id("ev_corridor_steps").get("manifest", {}) as Dictionary)
	var witness: Dictionary = data.resolve_static_point(
			data.event_by_id("ev_blackout_witness").get("manifest", {}) as Dictionary)
	var whisper: Dictionary = data.resolve_static_point(
			data.event_by_id("ev_corridor_whisper_wall").get("manifest", {}) as Dictionary)
	var window: Dictionary = data.resolve_static_point(
			data.event_by_id("ev_window_living").get("manifest", {}) as Dictionary)
	_ck(points_ok
			and (window["point"] as Vector3).distance_to(FIG_WINDOW) < 0.001
			and (steps["point"] as Vector3).distance_to(FIG_STEPS) < 0.001
			and (witness["point"] as Vector3).distance_to(FIG_WITNESS) < 0.001
			and (whisper["point"] as Vector3).distance_to(FIG_WHISPER) < 0.001
			and LayoutScript.zone_at(steps["point"] as Vector3) == LayoutScript.ZONE_CORRIDOR
			and LayoutScript.zone_at(witness["point"] as Vector3) == LayoutScript.ZONE_GENERATOR,
			"enemy: EN-D8 fixed points inside the yard and match canon 6.2/9.2/2.3")
	# [EN-D9] Дверь: id существует в DOORWAYS, не заперта, действие close, delay
	# положителен; канон §6.2.3 — входная дверь (d_main_exit).
	var door_ev: Dictionary = data.event_by_id("ev_door_slam")
	var dm := door_ev.get("manifest", {}) as Dictionary
	var dw: Dictionary = data.doorway_dict(String(dm.get("door_id", "")))
	_ck(not dw.is_empty() and not bool(dw.get("locked", false))
			and String(dm.get("action", "")) == "close" and float(dm.get("delay", 0.0)) > 0.0
			and String(dm.get("door_id", "")) == "d_main_exit"
			and data.doorway_center_by_id("d_main_exit").distance_to(DOOR_EXIT) < 0.001,
			"enemy: EN-D9 door event targets unlocked d_main_exit with close and delay")
	# [EN-D10] observe: существующий id из data/radio.json и сигнал
	# radio_message_started; статический контроль исходников (§9.3, §9.4) —
	# запрещённых вызовов (радио, питание, глава, навигация, урон, ввод, свет,
	# звук) в коде проявлений нет.
	var obs: Dictionary = data.event_by_id("ev_radio_self_on")
	var om := obs.get("manifest", {}) as Dictionary
	var radio_ids := _radio_ids()
	_ck(String(om.get("observed_signal", "")) == "radio_message_started"
			and radio_ids.has(String(om.get("observed_id", "")))
			and String(om.get("observed_id", "")) == CRITICAL_ID
			and _scan_forbidden().is_empty(),
			"enemy: EN-D10 observe references real radio message, no forbidden calls")
	# [EN-D11] Тайминги и повторы (§4.2, §10.2): fade_in фигуры не короче 0.7 с,
	# hold и fade_out положительны, cooldown повторяемого не короче 20 с,
	# max_per_chapter >= 1, у однократного равен 1, notice заполнен тремя bool.
	var timings_ok := true
	for entry: Variant in data.events:
		var ev := entry as Dictionary
		var m := ev.get("manifest", {}) as Dictionary
		var kind := String(ev.get("kind", ""))
		if kind == "figure":
			if float(m.get("fade_in", 0.0)) < 0.7 or float(m.get("hold", 0.0)) <= 0.0 \
					or float(m.get("fade_out", 0.0)) <= 0.0:
				timings_ok = false
			var n := ev.get("notice", {}) as Dictionary
			for key: String in ["frustum", "raycast", "needs_light"]:
				if typeof(n.get(key, null)) != TYPE_BOOL:
					timings_ok = false
		if kind == "computer" and (float(m.get("hold", 0.0)) <= 0.0
				or float(m.get("fade_out", 0.0)) <= 0.0):
			timings_ok = false
		if kind == "door" and float(m.get("hold", 0.0)) <= 0.0:
			timings_ok = false
		var cd := float(ev.get("cooldown", -1.0))
		var mpc := int(ev.get("max_per_chapter", 0))
		if cd < 0.0 or mpc < 1:
			timings_ok = false
		if not bool(ev.get("once", false)) and cd < 20.0:
			timings_ok = false
		if bool(ev.get("once", false)) and mpc != 1:
			timings_ok = false
	_ck(timings_ok, "enemy: EN-D11 timings, cooldowns and per-chapter limits valid")
	# [EN-D12] Присутствие (§3.3): floor у всех пяти глав в [0, 1] и не убывает по
	# CHAPTER_ORDER, пороги упорядочены, коэффициенты неотрицательны, cap <= 1.
	# Порог climax достижим в каноническом finale (решение пользователя по B-9:
	# floor finale 0.50 + разовый прирост за блекаут 0.15 = 0.65 >= 0.62).
	var cfg: Dictionary = data.presence_cfg
	var floors: Dictionary = cfg.get("floor", {}) as Dictionary
	var presence_ok := floors.size() == 5
	var prev := 0.0
	for ch: Variant in (GameScript.CHAPTER_ORDER as Array):
		var key := String(ch)
		if not floors.has(key) or float(floors[key]) < 0.0 or float(floors[key]) > 1.0:
			presence_ok = false
			continue
		if float(floors[key]) < prev:
			presence_ok = false
		prev = float(floors[key])
	var a := float(cfg.get("threshold_ambient", -1.0))
	var c := float(cfg.get("threshold_close", -1.0))
	var x := float(cfg.get("threshold_climax", -1.0))
	var cap := float(cfg.get("cap", -1.0))
	if not (a > 0.0 and a < c and c < x and x <= cap and cap <= 1.0):
		presence_ok = false
	for key: String in ["gain_run", "decay_idle", "decay_walk", "decay_unseen",
			"gain_seen", "gain_blackout", "gain_exit_opened"]:
		if float(cfg.get(key, -1.0)) < 0.0:
			presence_ok = false
	if x > float(floors.get("finale", 0.0)) + float(cfg.get("gain_blackout", 0.0)):
		presence_ok = false
	_ck(presence_ok,
			"enemy: EN-D12 presence floors ordered, thresholds ascending, climax reachable")
	# [EN-D13] Политика (§4.1, §5.1, §6.4, §9.1): одно проявление, появление не
	# ближе 2.5 м, дальность видимости больше, guard проёма положительный,
	# подавление только в DECISION/ENDING.
	var p: Dictionary = data.policy
	var policy_ok := int(p.get("max_concurrent", 0)) == 1 \
			and float(p.get("min_spawn_distance", 0.0)) >= 2.5 \
			and float(p.get("max_view_distance", 0.0)) > float(p.get("min_spawn_distance", 0.0)) \
			and float(p.get("door_guard_distance", 0.0)) > 0.0 \
			and float(p.get("door_guard_timeout", 0.0)) > 0.0 \
			and float(p.get("retry_delay", -1.0)) >= 0.0 \
			and is_equal_approx(float(p.get("figure_height", 0.0)), 1.85)
	for key: String in ["suppress_during_guarded_radio", "suppress_during_inspection",
			"suppress_during_subtitle"]:
		if typeof(p.get(key, null)) != TYPE_BOOL or not bool(p[key]):
			policy_ok = false
	var states: Array = p.get("suppress_states", []) as Array
	if states.is_empty():
		policy_ok = false
	for st: Variant in states:
		if not ["DECISION", "ENDING"].has(String(st)):
			policy_ok = false
	_ck(policy_ok, "enemy: EN-D13 policy: one concurrent, distances, guard, suppression")
	# [EN-D15] audio_cue (D-9: звучание придёт в W2.8, в данных — только имя cue).
	# Решение RC-3, вариант 1 (одобрено): проверка kind-осознанная. Семь проявлений
	# издают собственный звук (figure x5, door, computer) — у них cue обязан быть
	# непустым. У kind observe собственного звука нет: его звук — наблюдаемое
	# радиосообщение (§6.5), поэтому проверяются тип cue и то, что observed_id
	# реально существует в radio.json, а observed_signal — контрактный сигнал шины.
	# Аудио самого сообщения сегодня пустое (radio.json: "audio": "" — каноническая
	# тишина до W2.8, уточнение 5): новых идентификаторов, файлов, звуков и событий
	# не появляется, radio.json не меняется. audio_pending остаётся 8 — зонд считает
	# события, пока аудиосистемы в дереве нет (enemy_probe.gd:48).
	var audio_ok := true
	var observe_ok := false
	for entry: Variant in data.events:
		var ev15 := entry as Dictionary
		if typeof(ev15.get("audio_cue", null)) != TYPE_STRING:
			audio_ok = false
		if String(ev15.get("kind", "")) == "observe":
			var om15 := ev15.get("manifest", {}) as Dictionary
			observe_ok = radio_ids.has(String(om15.get("observed_id", ""))) \
					and String(om15.get("observed_signal", "")) == "radio_message_started"
		elif String(ev15.get("audio_cue", "")) == "":
			audio_ok = false
	_ck(audio_ok and observe_ok \
			and not bool(rep["audio_system_present"]) and int(rep["audio_pending"]) == 8
			and int(rep["event_ids"].size()) == 8 and bool(rep["layout_ok"])
			and bool(rep["windows_valid"]) and bool(rep["doors_valid"])
			and bool(rep["zones_valid"]) and bool(rep["geometry_valid"])
			and bool(rep["policy_ok"]),
			"enemy: EN-D15 audio_cue per event, audio pending 8, layout checks ok")
	await _broken_data_tests(data, rep)


## Копия production-данных с укороченными таймингами одного проявления: фазы §5.1
## наблюдаются покадрово, ждать десятки секунд на штатных hold/cooldown не нужно.
## Остальные поля остаются настоящими, поэтому валидатор копию принимает.
func _fast_payload(event_id: String, fade_in: float, hold: float, fade_out: float,
		cooldown: float) -> Dictionary:
	var payload := _data_dict()
	var i := _index_of(payload, event_id)
	var ev: Dictionary = payload["events"][i] as Dictionary
	var m: Dictionary = ev["manifest"] as Dictionary
	m["fade_in"] = fade_in
	m["hold"] = hold
	m["fade_out"] = fade_out
	ev["manifest"] = m
	ev["cooldown"] = cooldown
	return payload


## Наблюдение цепочки фаз: опрос каждый кадр (ARMED и TRIGGERED живут доли кадра),
## время ускорено в 4 раза — так же, как в принятых помощниках W3.1 _await_true.
func _watch_phases(max_frames: int) -> Array:
	Engine.time_scale = 4.0
	var out: Array = []
	for i: int in range(max_frames):
		await get_tree().process_frame
		var phase := _phase()
		if out.is_empty() or String(out[out.size() - 1]) != phase:
			out.append(phase)
		if phase == "DORMANT" and out.size() > 2:
			break
	Engine.time_scale = 1.0
	return out


func _chain_has(chain: Array, expected: Array) -> bool:
	var at := 0
	for entry: Variant in chain:
		if at < expected.size() and String(entry) == String(expected[at]):
			at += 1
	return at == expected.size()


## [EN-D14] Ошибки данных не маскируются (§4.4, урок W3.1 EV-D7): битый JSON,
## отсутствующий файл, неизвестный kind, окно вне диапазона стены, запертая дверь
## и несуществующая глава дают data_error, пустой реестр, фазу INACTIVE и точный
## missing_required; проявления при этом не запускаются вообще — даже когда все
## остальные условия (глава, зона, присутствие, взгляд) выполнены.
func _broken_data_tests(data: RefCounted, _rep: Dictionary) -> void:
	_enemy.set_data_path_for_test("res://data/enemy_absent.json")
	var absent := _dbg()
	_ck(bool(absent["data_error"]) and int(absent["event_count"]) == 0
			and String(absent["phase"]) == "INACTIVE"
			and (absent["missing_required"] as Array).size() == 6
			and not bool(absent["figure_visible"]) and not bool(absent["screen_visible"])
			and not data.data_error,
			"enemy: EN-D14a absent file -> data_error, INACTIVE, all six required missing")
	_enemy.load_data_for_test("{ это не JSON")
	var broken := _dbg()
	_ck(bool(broken["data_error"]) and int(broken["event_count"]) == 0
			and String(broken["phase"]) == "INACTIVE"
			and not (broken["data_errors"] as Array).is_empty(),
			"enemy: EN-D14b unparsable payload -> data_error, no events, INACTIVE")
	# Схема: неизвестный kind, индекс окна вне стены, запертая дверь, чужая глава.
	var cases := [["ev_computer_message", "kind", "ghost"],
			["ev_window_living", "window_index", 9],
			["ev_door_slam", "door_id", "d_archive"],
			["ev_corridor_steps", "chapter", "nope"]]
	var schema_ok := true
	var details: Array = []
	for entry: Variant in cases:
		var c: Array = entry as Array
		var payload := _data_dict()
		var i := _index_of(payload, String(c[0]))
		var ev: Dictionary = payload["events"][i] as Dictionary
		match String(c[1]):
			"kind":
				ev["kind"] = c[2]
			"window_index":
				var m: Dictionary = ev["manifest"] as Dictionary
				var w: Dictionary = m["window"] as Dictionary
				w["index"] = c[2]
			"door_id":
				var md: Dictionary = ev["manifest"] as Dictionary
				md["door_id"] = c[2]
			"chapter":
				var t: Dictionary = ev["trigger"] as Dictionary
				t["chapters"] = [c[2]]
		_enemy.load_data_for_test(payload)
		var d := _dbg()
		var missing: Array = d["missing_required"] as Array
		if not bool(d["data_error"]) or int(d["event_count"]) != 0 \
				or String(d["phase"]) != "INACTIVE" \
				or missing.size() != 1 or not missing.has(String(c[0])):
			schema_ok = false
			details.append(String(c[0]) + ":" + str(missing))
	_ck(schema_ok,
			"enemy: EN-D14c schema errors -> INACTIVE and missing_required names the event "
			+ str(details))
	# Живой мир: битые данные — проявлений нет даже при выполненных условиях.
	var payload := _data_dict()
	var i := _index_of(payload, "ev_window_living")
	var ev: Dictionary = payload["events"][i] as Dictionary
	ev["kind"] = "ghost"
	_enemy.load_data_for_test(payload)
	await _reset_play()
	_game.set_chapter("part2")
	await _place(POS_LIVING, FIG_WINDOW + Vector3(0.0, EYE_WINDOW, 0.0))
	_set_presence(1.0)
	await _frames(30)
	_ck(_enemy_ids.is_empty() and _en_started.is_empty() and not _figure_visible()
			and String(_phase()) == "INACTIVE" and _enemy.get_active_event() == "",
			"enemy: EN-D14d broken data in a live world starts no manifestation")
	# Production-путь возвращается тем же тест-хуком (§5.4): данные снова из файла.
	# Изоляция сетапа: EN-D14d оставляет мир в триггерном состоянии (part2, жилая
	# зона, присутствие 1.0, взгляд на точку окна), поэтому после возврата
	# валидных данных директор за те же 4 кадра честно вооружает и стартует
	# ev_window_living (§5.3 — оценка каждый кадр) и фаза DORMANT не наблюдалась.
	# Присутствие снимается до floor[part2] = 0.22: это ниже порога пула ambient
	# 0.30 (§7.2), то есть кандидатов нет ни у одного из восьми проявлений.
	# Ожидание DORMANT (§5.1: валидные данные -> DORMANT) не ослабляется.
	_set_presence(0.0)
	_enemy.set_data_path_for_test(ENEMY_PATH)
	await _frames(4)
	var back := _dbg()
	_ck(not bool(back["data_error"]) and int(back["event_count"]) == 8
			and String(back["data_source"]) == "file" and String(back["phase"]) == "DORMANT",
			"enemy: EN-D14e production path restored from file, phase DORMANT again")

# --- Часть 3: конечный автомат, присутствие, пауза, сброс, сериализация (EN-S) ---

func _state_tests() -> void:
	await _reset_play()
	# [EN-S1] Старт партии: DORMANT, присутствие равно floor[intro] = 0.0,
	# проявлений нет, узлы-исполнители созданы и скрыты (§5.1, §3.3).
	var boot := _dbg()
	_ck(String(boot["phase"]) == "DORMANT" and String(boot["state_name"]) == "DORMANT"
			and is_equal_approx(float(_enemy.get_presence()), 0.0)
			and is_equal_approx(float(boot["floor"]), 0.0)
			and String(boot["active_event"]) == "" and String(boot["armed_event"]) == ""
			and not bool(boot["figure_visible"]) and not bool(boot["screen_visible"])
			and bool(boot["enabled"]) and _enemy.get_figure() != null
			and _enemy.get_screen() != null and _enemy.get_event_ids().size() == 8,
			"enemy: EN-S1 boots DORMANT, presence floor[intro]=0, nodes built and hidden")
	# [EN-S2] Цепочка фаз §5.1: TRIGGERED -> ACTIVE -> FADE -> COOLDOWN -> DORMANT
	# (на укороченных таймингах копии production-данных). ARMED живёт доли кадра у
	# фигуры, поэтому наблюдается отдельно — на guard проёма двери (§6.4).
	_enemy.load_data_for_test(_fast_payload("ev_corridor_steps", 0.7, 0.4, 0.3, 20.0))
	await _reset_play()
	await _arm("ev_corridor_steps", "part1", POS_CORRIDOR,
			{"presence": 0.40, "look": LOOK_AWAY_CORRIDOR})
	var chain := await _watch_phases(900)
	_ck(_chain_has(chain, ["TRIGGERED", "ACTIVE", "FADE", "COOLDOWN", "DORMANT"])
			and _outcome_of("ev_corridor_steps") == "unseen"
			and _emit_count("ev_corridor_steps") == 1,
			"enemy: EN-S2 phase chain TRIGGERED-ACTIVE-FADE-COOLDOWN-DORMANT, got " + str(chain))
	# ARMED: дверь открыта (сигнал шины — контракт W1.4), игрок стоит в проёме,
	# поэтому закрытие отложено, а кандидат вооружён; после guard-таймаута исход
	# blocked_door_guard (§6.4: защемление игрока недопустимо).
	_enemy.set_data_path_for_test(ENEMY_PATH)
	await _reset_play()
	_game.set_chapter("part1")
	await _place(Vector3(0.50, 0.15, 7.30), Vector3.ZERO)
	_bus.door_state_changed.emit("d_main_exit", "open")
	# Вариант А (семантика §7.3 сохранена): запас присутствия на ВСЁ окно guard'а.
	# door_guard_timeout 3.0 с (§6.4), спад в покое 0.045/с (§3.3), порог пула
	# ambient 0.30: при 0.30 (плюс разовый +0.10 за открытую входную дверь)
	# кандидат не доживал до таймаута и снимался ТИХО (§7.3), поэтому исход
	# blocked_door_guard не фиксировался. Правила guard'а и фиксации исхода не
	# меняются, присутствие в production-коде не продлевается. Уровень задан после
	# сигнала шины (чтобы разовый прирост не смещал расчёт) и ниже порога close
	# 0.55, чтобы не открывать пул «он рядом» (§7.2).
	_set_presence(0.52)
	var armed_seen := await _await_phase("ARMED", 10.0)
	var blocked := await _await_finished("ev_door_slam", 12.0)
	_ck(armed_seen and blocked and _outcome_of("ev_door_slam") == "blocked_door_guard"
			and _started_count("ev_door_slam") == 0
			and not _figure_visible(),
			"enemy: EN-S2b ARMED observed on door guard, outcome blocked_door_guard")
	# [EN-S3] enemy_event(id) — ровно один раз за проявление; локальные
	# event_started/event_finished — по одному разу; исход seen, когда игрок смотрел
	# на фигуру (§7.1); однократность и факт «он знает, что ты его видел» — в Game.
	await _reset_play()
	var armed := await _arm("ev_window_living", "part2", POS_LIVING,
			{"presence": 0.45, "look": LOOK_WINDOW})
	var done := await _await_finished("ev_window_living", 15.0)
	# finished эмитируется В НАЧАЛЕ fade_out (§5.2), а фигура гаснет по его
	# окончании (§7.4): «скрыта» наблюдается после снятия, а не в тот же кадр.
	var settled3 := await _await_phase("DORMANT", 6.0)
	var after := _dbg()
	_ck(armed and done and settled3 and _emit_count("ev_window_living") == 1
			and _started_count("ev_window_living") == 1
			and _finished_count("ev_window_living") == 1
			and _outcome_of("ev_window_living") == "seen"
			and _game.has_flag("enemy:ev_window_living")
			and _game.has_flag("enemy:seen:ev_window_living")
			and not bool(after["figure_visible"]),
			"enemy: EN-S3 single emission, outcome seen, once+seen flags, figure hidden")
	# [EN-S4] max_concurrent == 1: из двух готовых кандидатов стартует один —
	# по priority, затем по порядку в данных (§5.3 п.5, детерминированно).
	await _reset_play()
	_game.set_flag(BLACKOUT, true)
	_bus.power_state_changed.emit(false)
	var both := await _arm("ev_window_living", "part2", POS_LIVING,
			{"presence": 0.60, "look": LOOK_AWAY_LIVING})
	# enemy_event/event_started — это вход в ACTIVE (§5.2), то есть конец fade_in
	# 0.9 с: считать эмиссии можно дождавшись её, а не через 4 кадра ARMED.
	var started4 := await _await_event("ev_window_living", 10.0)
	var picked := String(_enemy.get_active_event())
	var solo := _en_started.size() == 1 and _started_count("ev_corridor_whisper_wall") == 0
	_ck(both and started4 and picked == "ev_window_living" and solo,
			"enemy: EN-S4a one concurrent manifestation, priority 2 beats priority 5")
	# Ничья по priority решается порядком в данных (§5.3 п.5). В копии данных
	# ev_corridor_whisper_wall получает тот же priority 2, что и ev_window_living:
	# стартует событие, которое стоит в файле раньше. В production-данных такая
	# ничья есть у ev_door_slam и ev_finale_figure (оба priority 1) — их порядок
	# проверяется по файлу, потому что в живой партии finale стартует раньше, чем
	# дверь успевает быть наблюдаемой, и гонку не воспроизвести детерминированно.
	var tie_payload := _data_dict()
	var tie_i := _index_of(tie_payload, "ev_corridor_whisper_wall")
	var tie_ev: Dictionary = tie_payload["events"][tie_i] as Dictionary
	tie_ev["priority"] = 2
	_enemy.load_data_for_test(tie_payload)
	await _reset_play()
	_game.set_chapter("part2")
	_game.set_flag(BLACKOUT, true)
	_bus.power_state_changed.emit(false)
	await _place(POS_LIVING_CLOSE, LOOK_AWAY_LIVING)
	_set_presence(0.60)
	var tie := await _await_true(Callable(self, "_active_is").bind("ev_window_living"), 10.0)
	var tie_solo := _started_count("ev_corridor_whisper_wall") == 0
	_enemy.set_data_path_for_test(ENEMY_PATH)
	var prod := _data_dict()
	var door_i := _index_of(prod, "ev_door_slam")
	var finale_i := _index_of(prod, "ev_finale_figure")
	var door_p := int((prod["events"][door_i] as Dictionary)["priority"])
	var finale_p := int((prod["events"][finale_i] as Dictionary)["priority"])
	_ck(tie and tie_solo and door_p == finale_p and door_i < finale_i,
			"enemy: EN-S4b priority tie broken by data order (earlier event wins)")
	# [EN-S5] Присутствие (§3.3): бег реальными действиями ввода растит напряжение,
	# покой и присед снижают, значение не выходит за [floor[глава], cap].
	await _reset_play()
	_game.set_chapter("part1")
	await _place(POS_CORRIDOR, LOOK_AWAY_CORRIDOR)
	var floor_p := float(_enemy.get_presence())
	Input.action_press("move_forward")
	Input.action_press("run")
	await _frames(90)
	var run_state := int(_player.get_move_state())
	var run_p := float(_enemy.get_presence())
	Input.action_release("run")
	Input.action_release("move_forward")
	await _frames(90)
	var idle_p := float(_enemy.get_presence())
	Input.action_press("crouch")
	await _frames(60)
	var crouch_state := int(_player.get_move_state())
	var crouch_p := float(_enemy.get_presence())
	Input.action_release("crouch")
	await _frames(180)
	var settled := float(_enemy.get_presence())
	_ck(run_state == int(PlayerController.MoveState.RUNNING) and run_p > floor_p
			and idle_p < run_p
			and crouch_state == int(PlayerController.MoveState.CROUCHING)
			and crouch_p <= idle_p and settled >= floor_p - 0.001
			and settled <= 1.0 and crouch_p <= 1.0 and run_p <= 1.0,
			"enemy: EN-S5 presence grows when running, decays idle/crouch, floor and cap hold")
	# [EN-S5b] Разовые приросты модели (§3.3) на самом классе EnemyPresence:
	# замеченное проявление, блекаут и открытая входная дверь прибавляют один раз
	# каждое, cap не превышается, floor и пороги пулов берутся из данных.
	var pres: RefCounted = PresenceScript.new()
	pres.configure(_make_data(ENEMY_PATH).presence_cfg)
	pres.set_for_test(0.50)
	pres.add_seen_gain("ev_window_living")
	var after_seen := float(pres.value)
	pres.add_seen_gain("ev_window_living")
	var seen_once := is_equal_approx(float(pres.value), after_seen)
	pres.add_blackout_gain()
	var after_blackout := float(pres.value)
	pres.add_blackout_gain()
	pres.add_exit_gain()
	var after_exit := float(pres.value)
	pres.add_exit_gain()
	var exit_once := is_equal_approx(float(pres.value), after_exit)
	pres.set_for_test(0.95)
	pres.add_seen_gain("ev_finale_figure")
	var capped := float(pres.value) <= 1.0
	pres.reset()
	_ck(is_equal_approx(after_seen, 0.62) and seen_once
			and is_equal_approx(after_blackout, 0.77) and after_exit > after_blackout
			and exit_once and capped and is_equal_approx(float(pres.value), 0.0)
			and not bool(pres.exit_gain_used) and not bool(pres.blackout_gain_used)
			and is_equal_approx(float(pres.floor_for("part3")), 0.38)
			and is_equal_approx(float(pres.floor_for("nope")), 0.0)
			and is_equal_approx(float(pres.pool_threshold("ambient")), 0.30)
			and is_equal_approx(float(pres.pool_threshold("close")), 0.55)
			and is_equal_approx(float(pres.pool_threshold("climax")), 0.62),
			"enemy: EN-S5b one-shot gains applied once, cap/floors/pool thresholds from data")
	# [EN-S6] Пулы (§7.2): ниже threshold_ambient проявлений нет; ambient открывается
	# при 0.30, close — при threshold_close (0.55), climax — при threshold_climax
	# (0.62, решение пользователя по B-9).
	await _reset_play()
	_game.set_chapter("part2")
	await _place(POS_LIVING, LOOK_AWAY_LIVING)
	_set_presence(0.25)
	await _frames(24)
	var quiet := _en_started.is_empty() and String(_dbg()["armed_event"]) == ""
	_set_presence(0.35)
	var ambient := await _await_event("ev_window_living", 8.0)
	await _reset_play()
	_game.set_chapter("part2")
	# Фоновое проявление уже состоялось (once): иначе оно перебьёт close по priority.
	_game.set_flag("enemy:ev_window_living", true)
	_game.set_flag(BLACKOUT, true)
	_bus.power_state_changed.emit(false)
	await _place(POS_LIVING_CLOSE, LOOK_AWAY_LIVING)
	_set_presence(0.50)
	await _frames(24)
	var close_shut := _en_started.is_empty()
	_set_presence(0.60)
	var close_open := await _await_event("ev_corridor_whisper_wall", 8.0)
	await _reset_play()
	_game.set_chapter("finale")
	await _place(POS_VESTIBULE, Vector3.ZERO)
	_set_presence(0.58)
	await _frames(24)
	var climax_shut := not _is_armed("ev_finale_figure")
	await _reset_play()
	_game.set_chapter("finale")
	await _place(POS_VESTIBULE, Vector3.ZERO)
	_set_presence(0.66)
	var climax_open := await _await_true(Callable(self, "_active_is")
			.bind("ev_finale_figure"), 10.0)
	_ck(quiet and ambient and close_shut and close_open and climax_shut and climax_open,
			"enemy: EN-S6 pools open at ambient 0.30, close 0.55, climax 0.62 thresholds")
	# [EN-S7] Однократность (D-2) и max_per_chapter: once не повторяется в той же
	# партии даже при высоком присутствии; повторяемое уважает лимит на главу;
	# счётчик сбрасывается на chapter_changed (§7.4).
	await _reset_play()
	_game.set_chapter("part2")
	await _place(POS_LIVING, LOOK_AWAY_LIVING)
	_set_presence(0.45)
	var once_fired := await _await_finished("ev_window_living", 15.0)
	var once_flag: bool = _game.has_flag("enemy:ev_window_living")
	_set_presence(0.95)
	await _frames(40)
	var no_again: bool = _emit_count("ev_window_living") == 1 \
			and _enemy.is_event_fired("ev_window_living")
	_ck(once_fired and once_flag and no_again,
			"enemy: EN-S7a once event fires exactly one time per playthrough")
	_enemy.load_data_for_test(_fast_payload("ev_corridor_steps", 0.7, 0.4, 0.3, 20.0))
	await _reset_play()
	_game.set_chapter("part1")
	await _place(POS_CORRIDOR, LOOK_AWAY_CORRIDOR)
	_set_presence(0.40)
	var first := await _await_finished_holding("ev_corridor_steps", 1, 15.0, 0.40)
	var per_first := int((_dbg()["per_chapter"] as Dictionary).get("ev_corridor_steps", 0))
	var second := await _await_finished_holding("ev_corridor_steps", 2, 40.0, 0.40)
	var per_second := int((_dbg()["per_chapter"] as Dictionary).get("ev_corridor_steps", 0))
	await _await_finished_holding("ev_corridor_steps", 3, 25.0, 0.40)
	var third := _finished_count("ev_corridor_steps")
	_game.set_chapter("part2")
	await _frames(4)
	var per_after := int((_dbg()["per_chapter"] as Dictionary).get("ev_corridor_steps", -1))
	_enemy.set_data_path_for_test(ENEMY_PATH)
	_ck(first and per_first == 1 and second and per_second == 2 and third == 2
			and per_after == 0,
			"enemy: EN-S7b max_per_chapter 2 held, third blocked, chapter change resets")
	# [EN-S8] SUPPRESSED (§8.1, §9.1): на паузе таймеры и присутствие не идут, после
	# снятия проявление продолжается с прежней фазы и штатно завершается.
	await _reset_play()
	await _arm("ev_window_living", "part2", POS_LIVING,
			{"presence": 0.45, "look": LOOK_AWAY_LIVING})
	var reached := await _await_phase("ACTIVE", 8.0)
	var manifest: Node = _enemy.get_node_or_null("Manifestation")
	var clock0 := float(_dbg()["clock"])
	var stage0 := float(manifest.call("get_stage_time"))
	var pres0 := float(_enemy.get_presence())
	get_tree().paused = true
	await _wait(1.0)
	var frozen: bool = is_equal_approx(float(_dbg()["clock"]), clock0) \
			and is_equal_approx(float(manifest.call("get_stage_time")), stage0) \
			and is_equal_approx(float(_enemy.get_presence()), pres0) \
			and _enemy.is_suppressed() \
			and (_dbg()["suppress_reasons"] as Array).has("tree_paused")
	get_tree().paused = false
	var resumed := await _await_finished("ev_window_living", 15.0)
	# DORMANT наступает по completed (после fade_out 0.35 с), а не вместе с finished.
	var settled8 := await _await_phase("DORMANT", 6.0)
	_ck(reached and frozen and resumed and settled8 \
			and _outcome_of("ev_window_living") == "unseen"
			and _phase() == "DORMANT",
			"enemy: EN-S8a tree pause freezes clock/hold/presence, resumes after unpause")
	# Открытая панель осмотра: та же поперечная пауза (стадия не движется), причина
	# inspection_open; после закрытия проявление доигрывается (§9.1).
	await _reset_play()
	await _arm("ev_window_living", "part2", POS_LIVING,
			{"presence": 0.45, "look": LOOK_AWAY_LIVING})
	await _await_phase("ACTIVE", 8.0)
	var stage_i0 := float(manifest.call("get_stage_time"))
	_inspect.show_inspection("Журнал", "Проверка подавления")
	await _frames(6)
	var inspect_hold: bool = _enemy.is_suppressed() \
			and (_dbg()["suppress_reasons"] as Array).has("inspection_open") \
			and is_equal_approx(float(manifest.call("get_stage_time")), stage_i0)
	_inspect.close_inspection()
	var inspect_done := await _await_finished("ev_window_living", 15.0)
	# Субтитр и окно защищённой реплики: вооружённый, но не начатый кандидат
	# снимается с исходом suppressed (§7.3), проявление не стартует.
	await _reset_play()
	_game.set_chapter("part2")
	await _place(Vector3(0.50, 0.15, 7.30), Vector3.ZERO)
	_set_presence(0.30)
	_bus.door_state_changed.emit("d_main_exit", "open")
	var armed_door := await _await_phase("ARMED", 10.0)
	_bus.subtitle_requested.emit("Максим", "Проверка подавления", 4.0)
	await _frames(4)
	var sub_reason := (_dbg()["suppress_reasons"] as Array).has("subtitle_visible")
	var sub_outcome := _outcome_of("ev_door_slam")
	await _reset_play()
	_game.set_chapter("part2")
	_bus.radio_message_started.emit(CRITICAL_ID, "", "", "")
	await _frames(4)
	var guard_reason := (_dbg()["suppress_reasons"] as Array).has("guarded_radio")
	var no_observe := _emit_count("ev_radio_self_on") == 0
	_bus.radio_message_finished.emit(CRITICAL_ID)
	_ck(inspect_hold and inspect_done and armed_door and sub_reason
			and sub_outcome == "suppressed" and guard_reason and no_observe,
			"enemy: EN-S8b inspection/subtitle/guarded radio suppress, armed released")
	# [EN-S9] Запрещённые состояния (§9.1): DECISION и ENDING — из
	# policy.suppress_states, MAIN_MENU — потому что state != PLAYING; проявлений
	# нет ни в одном из них, даже когда все остальные условия выполнены.
	await _reset_play()
	_game.set_chapter("part2")
	await _place(POS_LIVING, LOOK_WINDOW)
	_set_presence(0.95)
	_game.enter_decision()
	await _frames(12)
	var dec: bool = _enemy.is_suppressed() and _en_started.is_empty() \
			and (_dbg()["suppress_reasons"] as Array).has("suppress_state_DECISION")
	_game.resolve_decision("leave")
	await _frames(8)
	var ending: bool = _enemy.is_suppressed() and _en_started.is_empty() \
			and (_dbg()["suppress_reasons"] as Array).has("suppress_state_ENDING")
	_game.return_to_menu()
	await _frames(8)
	var menu: bool = _enemy.is_suppressed() and _en_started.is_empty() \
			and not bool(_dbg()["figure_visible"]) \
			and (_dbg()["suppress_reasons"] as Array).has("state_MAIN_MENU")
	_ck(dec and ending and menu,
			"enemy: EN-S9 DECISION, ENDING and MAIN_MENU suppress all manifestations")
	# [EN-S10] reset_for_new_playthrough (§8.2): присутствие 0, счётчики, исходы и
	# cooldown пусты, силуэт скрыт, экран погашен, фаза DORMANT; после
	# Game.start_new_game() однократное проявление снова доступно (симптом F16).
	await _reset_play()
	_game.set_chapter("part2")
	await _place(POS_LIVING, LOOK_WINDOW)
	_set_presence(0.45)
	var fired := await _await_finished("ev_window_living", 15.0)
	var had_flag: bool = _game.has_flag("enemy:ev_window_living")
	_game.start_new_game()
	_enemy.reset_for_new_playthrough()
	# Снимок сразу после сброса (§8.2): _clock обнулён, а последующие кадры снова
	# его двигают — часы директора идут всегда, пока он в дереве (§5.1).
	var d := _dbg()
	var presence0 := float(_enemy.get_presence())
	await _frames(6)
	var hidden10: bool = not bool(_dbg()["figure_visible"]) \
			and not bool(_dbg()["screen_visible"])
	var clean: bool = is_equal_approx(presence0, 0.0) \
			and is_equal_approx(float(d["clock"]), 0.0) \
			and not _game.has_flag("enemy:ev_window_living") \
			and not _enemy.is_event_fired("ev_window_living") \
			and int((d["per_chapter"] as Dictionary).get("ev_window_living", -1)) == 0 \
			and (d["outcome_history"] as Dictionary).is_empty() \
			and (d["outcome_log"] as Array).is_empty() \
			and hidden10 \
			and String(d["phase"]) == "DORMANT" and String(d["armed_event"]) == ""
	await _reset_play()
	var again := await _arm("ev_window_living", "part2", POS_LIVING,
			{"presence": 0.45, "look": LOOK_WINDOW})
	var again_done := await _await_finished("ev_window_living", 15.0)
	_ck(fired and had_flag and clean and again and again_done
			and _emit_count("ev_window_living") == 1,
			"enemy: EN-S10 reset_for_new_playthrough clears state, once event fires again")
	# [EN-S11] get_state()/set_state() (§8.3): presence и per_chapter переносятся,
	# сцена после загрузки стартует в DORMANT без активного проявления, enemy_event
	# не эмитируется и проявление не запускается.
	_enemy.load_data_for_test(_fast_payload("ev_corridor_steps", 0.7, 0.4, 0.3, 20.0))
	await _reset_play()
	_game.set_chapter("part1")
	await _place(POS_CORRIDOR, LOOK_AWAY_CORRIDOR)
	_set_presence(0.40)
	var done11 := await _await_finished("ev_corridor_steps", 15.0)
	_set_presence(0.44)
	var snap: Dictionary = _enemy.get_state()
	var other: Node = EnemyScript.new()
	other.name = "EnemyDirectorRestored"
	add_child(other)
	other.setup(_player)
	# Изоляция: проверяется сериализация, а не планировщик — иначе восстановленный
	# директор тут же начал бы новое проявление того же повторяемого события.
	other.set_enabled_for_test(false)
	var ids_before := _enemy_ids.size()
	other.set_state(snap)
	await _frames(6)
	var od: Dictionary = other.get_debug()
	var restored := is_equal_approx(float(other.get_presence()), float(snap["presence"])) \
			and int((od["per_chapter"] as Dictionary).get("ev_corridor_steps", 0)) \
				== int((snap["per_chapter"] as Dictionary).get("ev_corridor_steps", 0)) \
			and String(od["phase"]) == "DORMANT" and String(od["active_event"]) == "" \
			and not bool(od["figure_visible"]) and not bool(od["screen_visible"]) \
			and _enemy_ids.size() == ids_before
	other.free()
	_enemy.set_data_path_for_test(ENEMY_PATH)
	_ck(done11 and restored,
			"enemy: EN-S11 state round-trip restores presence/per_chapter without emission")
	# [EN-S12] resync_after_restore() (§8.3): после применения состояния игры (part3,
	# блекаут, одно once-проявление состоялось) директор в DORMANT, присутствие не
	# ниже floor[part3], счётчик на главу пересчитан по флагам, состоявшееся once не
	# повторяется, а производное проявление (§9.2) становится доступным.
	await _reset_play()
	_game.set_chapter("part3")
	_game.set_flag("enemy:ev_window_living", true)
	_game.set_flag(BLACKOUT, true)
	_bus.power_state_changed.emit(false)
	_set_presence(0.05)
	_enemy.resync_after_restore()
	await _place(POS_LIVING_CLOSE, LOOK_AWAY_LIVING)
	await _frames(2)
	var r := _dbg()
	var resync_ok: bool = String(r["phase"]) == "DORMANT" \
			and float(_enemy.get_presence()) >= 0.38 - 0.001 \
			and int((r["per_chapter"] as Dictionary).get("ev_window_living", 0)) == 1 \
			and _enemy.is_event_fired("ev_window_living") \
			and not bool(r["figure_visible"])
	_set_presence(0.60)
	# part3: смена главы сама включает приёмник и играет каноническую реплику
	# r_part3_maxim (radio.json: trigger.chapter = part3, once, 6 с), во время
	# которой директор подавлен (subtitle_visible / guarded_radio, §9.1), а спад в
	# покое 0.045/с (§3.3) уводит 0.60 ниже порога close 0.55 — к моменту снятия
	# подавления производное проявление уже не кандидат. Уровень удерживается
	# тест-хуком (§5.4) на время ожидания; модель спада проверяют EN-S5/EN-S6.
	var whisper := await _await_event_holding("ev_corridor_whisper_wall", 12.0, 0.60)
	_ck(resync_ok and whisper and _emit_count("ev_window_living") == 0,
			"enemy: EN-S12 resync_after_restore: floor applied, counters from flags, no repeat")
	# [EN-S13] Никакого урона, смерти и принудительного перемещения (§1.3, §9.3):
	# у игрока нет здоровья, позиция меняется только собственным движением, игрок
	# активен и может идти, заряд фонаря не тронут, состояние игры прежнее.
	await _reset_play()
	var fl := _flash()
	var charge0 := float(fl.get("charge"))
	await _arm("ev_window_living", "part2", POS_LIVING,
			{"presence": 0.50, "look": LOOK_WINDOW})
	var pos0: Vector3 = _player.global_position
	var seen := await _await_finished("ev_window_living", 15.0)
	var pos1: Vector3 = _player.global_position
	var idle_state := int(_player.get_move_state())
	var drift := Vector2(pos1.x - pos0.x, pos1.z - pos0.z).length()
	var no_health := _player.get("health") == null \
			and not _player.has_method("apply_damage") \
			and not _player.has_method("take_damage") and not _player.has_method("die")
	Input.action_press("move_forward")
	await _frames(45)
	Input.action_release("move_forward")
	var walked := _player.global_position.distance_to(pos1) > 0.3
	_ck(seen and drift < 0.25 and absf(pos1.y - pos0.y) < 0.5
			and idle_state == int(PlayerController.MoveState.IDLE) and no_health and walked
			and bool(_player.active) and is_equal_approx(float(fl.get("charge")), charge0)
			and int(_game.state) == int(GameScript.State.PLAYING)
			and _scan_forbidden().is_empty(),
			"enemy: EN-S13 no damage/death/forced movement, player active and mobile")
	# [EN-S14] get_probe_report() (§12.2) воспроизводит факты данных: те же выводы,
	# что EN-D2/EN-D3/EN-D5, плюс фаза и присутствие; fallback не использован.
	await _reset_play()
	var rep: Dictionary = _enemy.get_probe_report()
	var kinds: Dictionary = rep["kinds"] as Dictionary
	var presence_rep: Dictionary = rep["presence"] as Dictionary
	_ck(bool(rep["ok"]) and String(rep["probe"]) == "enemy"
			and not bool(rep["fallback_used"]) and bool(rep["enemy_json_found"])
			and int(rep["schema"]) == 1 and int(rep["events"]) == 8
			and bool(rep["events_valid"]) and (rep["errors"] as Array).is_empty()
			and (rep["missing_required"] as Array).is_empty()
			and _same_set(_probe_required(rep), SIX_CANON)
			and (rep["extra_events"] as Array).size() == 2
			and int(kinds.get("figure", 0)) == 5 and int(kinds.get("door", 0)) == 1
			and int(kinds.get("computer", 0)) == 1 and int(kinds.get("observe", 0)) == 1
			and bool(presence_rep["thresholds_ok"])
			and int(presence_rep["floor_chapters"]) == 5
			and String(rep["phase"]) == "DORMANT"
			and is_equal_approx(float(rep["presence_value"]), 0.0)
			and is_equal_approx(float(rep["figure_height"]), 1.85)
			and not bool(rep["audio_system_present"]) and int(rep["audio_pending"]) == 8,
			"enemy: EN-S14 probe report reproduces data facts, fallback not used")
	# [EN-S15] intercept (§7.5) — чистая функция: точка на отрезке «игрок -> архив»
	# в standoff 3.2 м от цели, в зоне коридора, не ближе min_spawn_distance к
	# игроку, детерминирована; при дистанции < 7.2 м план не строится, а проявление
	# откладывается. Фигура при планировании не показывается и не двигается.
	var plan: Dictionary = _enemy.get_intercept_plan("ev_finale_figure", POS_VESTIBULE)
	var point: Vector3 = plan["point"]
	var goal: Vector3 = plan["goal"]
	# Коллинеарность — в горизонтальной плоскости XZ: intercept_plan() строит точку
	# из flat-вектора с y = 0 (§7.5, фигура стоит на полу), поэтому трёхмерный cross
	# с y = 0.15 у игрока давал 0.48 вместо 0 при корректной формуле. Формула,
	# standoff 3.2 м и min_player_goal_distance 7.2 м не меняются.
	var flat_player := Vector3(POS_VESTIBULE.x, 0.0, POS_VESTIBULE.z)
	var cross := (flat_player - goal).cross(point - goal)
	var plan2: Dictionary = _enemy.get_intercept_plan("ev_finale_figure", POS_VESTIBULE)
	var near: Dictionary = _enemy.get_intercept_plan("ev_finale_figure",
			goal + Vector3(2.0, 0.0, 0.0))
	var unknown: Dictionary = _enemy.get_intercept_plan("ev_no_such", POS_VESTIBULE)
	_ck(bool(plan["ok"]) and goal.distance_to(GOAL_ARCHIVE) < 0.001
			and is_equal_approx(float(point.distance_to(goal)), 3.2)
			and cross.length() < 0.001
			and LayoutScript.zone_at(point) == LayoutScript.ZONE_CORRIDOR
			and float(point.distance_to(POS_VESTIBULE)) >= 4.0
			and (plan2["point"] as Vector3).distance_to(point) < 0.0001
			and not bool(near["ok"]) and String(near["reason"]) == "player_too_close"
			and not bool(unknown["ok"]) and not _figure_visible(),
			"enemy: EN-S15a intercept is a pure deterministic function, no figure shown")
	await _reset_play()
	_game.set_chapter("finale")
	# Задаём порог до первого тика finale, пока слот не заняли шаги.
	_set_presence(0.90)
	await _place(Vector3(-1.00, 0.15, 2.00), Vector3.ZERO)
	await _frames(24)
	# Фигура здесь может быть видна: в finale при присутствии 0.90 стартует
	# ev_corridor_steps (priority 4). Проверяется именно отсрочка финала.
	var deferred := not _is_armed("ev_finale_figure") \
			and _outcome_of("ev_finale_figure") == "expired" \
			and not _active_is("ev_finale_figure")
	_ck(deferred,
			"enemy: EN-S15b finale deferred while player is closer than 7.2 m to the goal")


func _finished_at_least(event_id: String, count: int) -> bool:
	return _finished_count(event_id) >= count
