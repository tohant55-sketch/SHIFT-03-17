extends Node
## Headless-тест-раннер SHIFT 03:17 (T0.4 / W1.1).
## Запуск: godot --headless --path game res://tests/test_runner.tscn
## Возвращает код 0 при успехе, 1 при провале (для CI).

const GameScript := preload("res://autoload/game.gd")
const EventBusScript := preload("res://autoload/event_bus.gd")
const TestPlayer := preload("res://tests/test_player.gd")
const TestStation := preload("res://tests/test_station.gd")
const TestInteraction := preload("res://tests/test_interaction.gd")
const TestInteractionAudit := preload("res://tests/test_interaction_audit.gd")
const TestFlashlight := preload("res://tests/test_flashlight.gd")
const TestInventory := preload("res://tests/test_inventory.gd")
const TestHud := preload("res://tests/test_hud.gd")
const TestRadio := preload("res://tests/test_radio.gd")
const TestQuest := preload("res://tests/test_quest.gd")
const TestPower := preload("res://tests/test_power.gd")
const TestNarrative := preload("res://tests/test_narrative.gd")
const TestEvents := preload("res://tests/test_events.gd")
const TestEventsCritical := preload("res://tests/test_events_critical.gd")
const TestEnemy := preload("res://tests/test_enemy.gd")
const TestComfort := preload("res://tests/test_comfort.gd")
const TestEnemyScenes := preload("res://tests/test_enemy_scenes.gd")

var _passed: int = 0
var _failed: int = 0
var _failures: Array[String] = []

func _ready() -> void:
	print("=== SHIFT 03:17 · headless tests ===")
	_mark("test_event_bus")
	_test_event_bus()
	_mark("test_game_clock")
	_test_game_clock()
	_mark("test_game_endings")
	_test_game_endings()
	_mark("test_game_state")
	_test_game_state()
	_mark("module TestPlayer")
	var pt: Node = TestPlayer.new()
	add_child(pt)
	var before_p := _passed + _failed
	await pt.run(Callable(self, "_check"))
	_check(_passed + _failed > before_p, "runner: player module executed")
	pt.free()
	_mark("module TestStation")
	var st: Node = TestStation.new()
	add_child(st)
	var before_s := _passed + _failed
	await st.run(Callable(self, "_check"))
	# Молчаливый пропуск модуля недопустим: раньше сцена без скрипта
	# обрывала тесты станции, а раннер всё равно возвращал 0.
	_check(_passed + _failed > before_s, "runner: station module executed")
	st.free()
	_mark("module TestInteraction")
	var it: Node = TestInteraction.new()
	add_child(it)
	var before_i := _passed + _failed
	await it.run(Callable(self, "_check"))
	_check(_passed + _failed > before_i, "runner: interaction module executed")
	it.free()
	_mark("module TestInteractionAudit")
	var ia: Node = TestInteractionAudit.new()
	add_child(ia)
	var before_a := _passed + _failed
	await ia.run(Callable(self, "_check"))
	_check(_passed + _failed > before_a, "runner: interaction audit module executed")
	ia.free()
	_mark("module TestFlashlight")
	var fl: Node = TestFlashlight.new()
	add_child(fl)
	var before_f := _passed + _failed
	await fl.run(Callable(self, "_check"))
	_check(_passed + _failed > before_f, "runner: flashlight module executed")
	fl.free()
	_mark("module TestInventory")
	var iv: Node = TestInventory.new()
	add_child(iv)
	var before_v := _passed + _failed
	await iv.run(Callable(self, "_check"))
	_check(_passed + _failed > before_v, "runner: inventory module executed")
	iv.free()
	_mark("module TestHud")
	var hd: Node = TestHud.new()
	add_child(hd)
	var before_h := _passed + _failed
	await hd.run(Callable(self, "_check"))
	_check(_passed + _failed > before_h, "runner: hud module executed")
	hd.free()
	_mark("module TestRadio")
	var rd: Node = TestRadio.new()
	add_child(rd)
	var before_r := _passed + _failed
	await rd.run(Callable(self, "_check"))
	_check(_passed + _failed > before_r, "runner: radio module executed")
	rd.free()
	_mark("module TestQuest")
	var qs: Node = TestQuest.new()
	add_child(qs)
	var before_q := _passed + _failed
	await qs.run(Callable(self, "_check"))
	_check(_passed + _failed > before_q, "runner: quest module executed")
	qs.free()
	_mark("module TestPower")
	var pw: Node = TestPower.new()
	add_child(pw)
	var before_w := _passed + _failed
	await pw.run(Callable(self, "_check"))
	_check(_passed + _failed > before_w, "runner: power puzzle module executed")
	pw.free()
	_mark("module TestNarrative")
	var nr: Node = TestNarrative.new()
	add_child(nr)
	var before_n := _passed + _failed
	await nr.run(Callable(self, "_check"))
	_check(_passed + _failed > before_n, "runner: narrative data module executed")
	nr.free()

	# W3.1: модули событий идут последними — они создают собственные сцены
	# (world/station, player, main) и в конце возвращают Game в меню, чтобы не
	# влиять на остальные модули и на итоговый отчёт. Два модуля вместо одного —
	# ограничение gdlint max-file-lines (1000) при общей базе
	# tests/event_test_base.gd.
	_mark("module TestEvents")
	var ev: Node = TestEvents.new()
	add_child(ev)
	var before_e := _passed + _failed
	await ev.run(Callable(self, "_check"))
	_check(_passed + _failed > before_e, "runner: events module executed")
	ev.free()

	# W3.1, второй модуль событий: последовательность 03:17 и сквозное
	# прохождение на реальной main.tscn (docs/W3-1-PLAN.md §13, EV-I11..I21).
	_mark("module TestEventsCritical")
	var ec: Node = TestEventsCritical.new()
	add_child(ec)
	var before_c := _passed + _failed
	await ec.run(Callable(self, "_check"))
	_check(_passed + _failed > before_c, "runner: events critical module executed")
	ec.free()

	# W3.2: модули противника идут после событийных — они тоже создают сцены и
	# в конце возвращают Game в меню. Первый модуль работает на собственном стенде
	# (данные и автомат состояний, docs/W3-2-PLAN.md §13.2/§13.3), второй — на
	# реальной main.tscn (§13.4). Два файла вместо одного — ограничение gdlint
	# max-file-lines (1000) при общей базе tests/enemy_test_base.gd.
	# W3.2: у новых модулей перед await проверяется, что скрипт скомпилировался
	# (has_method("run")). Parse-ошибка в модуле иначе выглядит как зависание:
	# await не возвращается, раннер упирается в timeout CI (run 50527039867,
	# exit 124 при last_mark="=== module TestEnemy ===").
	_mark("module TestEnemy")
	var en: Node = TestEnemy.new()
	add_child(en)
	var before_n2 := _passed + _failed
	if en.has_method("run"):
		await en.run(Callable(self, "_check"))
		_check(_passed + _failed > before_n2, "runner: enemy module executed")
	else:
		_check(false, "runner: enemy module script compiled")
	en.free()

	_mark("module TestEnemyScenes")
	var es: Node = TestEnemyScenes.new()
	add_child(es)
	var before_s2 := _passed + _failed
	if es.has_method("run"):
		await es.run(Callable(self, "_check"))
		_check(_passed + _failed > before_s2, "runner: enemy scenes module executed")
	else:
		_check(false, "runner: enemy scenes module script compiled")
	es.free()

	_mark("module TestComfort")
	var comfort := TestComfort.new()
	add_child(comfort)
	await comfort.run(Callable(self, "_check"))
	comfort.free()

	_mark("report")
	_report()

func _mark(label: String) -> void:
	# Маркер прогресса в логе CI: при зависании (timeout 124) последняя строка
	# tests.log называет модуль, который не завершился.
	print("=== %s ===" % label)


func _check(cond: bool, test_name: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		_failures.append(test_name)
		printerr("FAIL: " + test_name)

func _test_event_bus() -> void:
	var bus: Node = EventBusScript.new()
	var got := {"v": false}
	bus.chapter_changed.connect(func(cid: String, clk: String) -> void:
		got["v"] = (cid == "part3" and clk == "03:17"))
	bus.chapter_changed.emit("part3", "03:17")
	_check(got["v"], "EventBus.chapter_changed emit/receive")
	bus.free()

func _test_game_clock() -> void:
	_check(GameScript.clock_for_chapter("intro") == "23:00", "clock intro=23:00")
	_check(GameScript.clock_for_chapter("part1") == "00:30", "clock part1=00:30")
	_check(GameScript.clock_for_chapter("part3") == "03:17", "clock part3=03:17")
	_check(GameScript.clock_for_chapter("finale") == "04:00", "clock finale=04:00")
	_check(GameScript.clock_for_chapter("nope") == "", "clock unknown=''")

func _test_game_endings() -> void:
	_check(GameScript.determine_ending("leave", false) == "leave", "ending leave")
	_check(GameScript.determine_ending("answer", false) == "answer", "ending answer")
	_check(GameScript.determine_ending("stay", true) == "0317", "ending secret with all docs")
	_check(GameScript.determine_ending("stay", false) == "", "secret blocked without all docs")
	_check(GameScript.determine_ending("bogus", true) == "", "invalid decision=''")

func _test_game_state() -> void:
	var g: Node = GameScript.new()
	add_child(g)
	g.key_documents_total = 3
	g.register_key_document("a")
	g.register_key_document("b")
	_check(not g.all_key_documents_found(), "not all docs yet")
	g.register_key_document("c")
	_check(g.all_key_documents_found(), "all docs found")
	g.enter_decision()
	var e: String = g.resolve_decision("stay")
	_check(e == "0317", "resolve stay->0317 when all docs")
	_check(g.last_ending == "0317", "last_ending set")
	_check(g.endings_seen.has("0317"), "endings_seen recorded")
	var snap: Dictionary = g.get_state()
	var g2: Node = GameScript.new()
	add_child(g2)
	g2.set_state(snap)
	_check(g2.last_ending == "0317" and g2.chapter == g.chapter, "state round-trip")
	g.free()
	g2.free()

func _report() -> void:
	print("PASSED: %d  FAILED: %d" % [_passed, _failed])
	# Сводка уходит в аннотации CI — читается через Check Runs API без логов.
	print("::warning::TEST_SUMMARY {\"passed\": %d, \"failed\": %d, \"total\": %d}"
		% [_passed, _failed, _passed + _failed])
	if _failed > 0:
		printerr("FAILURES: " + ", ".join(_failures))
	get_tree().quit(1 if _failed > 0 else 0)
