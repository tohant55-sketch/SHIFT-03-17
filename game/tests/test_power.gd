extends Node
## Тесты PuzzlePower (W2.4). Исполняются Godot в headless-раннере.
## Часть 1 — unit: реестр puzzles.json, part3-гейт, комбинации, атомарный
##           расход предохранителя, эмиссии, once, round-trip/санитизация,
##           предусловие «предохранитель установлен» (инвентарь ИЛИ панель).
## Часть 2 — реальная сцена: щит до part3 (InspectPanel), UI щита в part3,
##           подбор неверной комбинации, решение через UI → переход finale
##           (QuestSystem), лампы зоны, контракт workshop_panel W1.6,
##           main_breaker W1.4, MAIN_MENU-гейт, save-эмуляция.
##
## W3.1 (docs/W3-1-PLAN.md §13) — изменение ожидаемого поведения:
## старое: вход в part3 сам гасил лампы зоны и открывал SwitchboardUI, поэтому
##   головоломку можно было решить до сюжетного отключения и попасть в finale
##   раньше критической сцены 03:17 (реплика Максима проходила «в фоне»).
## почему неверно: GDD §2.3 — «После этого отключается электричество», то есть
##   блекаут следствие реплики, а не смены главы; источник истины — флаг
##   blackout_part3, который ставит EventSystem по ЕСТЕСТВЕННОМУ завершению.
## новая проверка: [2b] прямой try_solve в part3 до блекаута отклоняется
##   (предохранитель цел, эмиссий нет), [13] part3 без блекаута — лампы
##   включены и UI не открывается, [13b] после флага blackout_part3 — лампы
##   гаснут и E открывает UI. Покрытие строже прежнего: проверяются оба уровня
##   двойной защиты и прежнее поведение после блекаута сохранено полностью.

const StationScene := preload("res://world/station.tscn")
const PlayerScene := preload("res://player/player_controller.tscn")
const InvScript := preload("res://systems/inventory/inventory_system.gd")
const PuzzleScript := preload("res://puzzles/puzzle_power.gd")
const PanelScript := preload("res://interaction/service_panel.gd")
const GameScript := preload("res://autoload/game.gd")

const TARGET := [false, true, true, false]

var _check: Callable
var _bus: Node
var _game: Node
var _solved_ids: Array = []
var _power: Array = []
var _saves: Array = []
var _insp: Array = []
var _radio_started: Array = []
var _inv: Node
var _puzzle: Node
var _station: Node
var _player: Node
var _controller: Node


func run(check: Callable) -> void:
	_check = check
	_bus = get_node_or_null("/root/EventBus")
	_game = get_node_or_null("/root/Game")
	if _bus:
		_bus.puzzle_solved.connect(_on_solved)
		_bus.power_state_changed.connect(_on_power)
		_bus.request_autosave.connect(_on_save)
		_bus.inspection_requested.connect(_on_insp)
		_bus.radio_message_started.connect(_on_radio)
	_inv = InvScript.new()
	add_child(_inv)
	_puzzle = PuzzleScript.new()
	add_child(_puzzle)
	if _game:
		_game.start_new_game()
	_unit_tests()
	await _scene_tests()
	_cleanup()


func _on_solved(puzzle_id: String) -> void:
	_solved_ids.append(puzzle_id)


func _on_power(is_on: bool) -> void:
	_power.append(is_on)


func _on_save(reason: String) -> void:
	_saves.append(reason)


func _on_insp(title: String, body: String) -> void:
	_insp.append([title, body])


func _on_radio(msg_id: String, _s: String, _t: String, _a: String) -> void:
	_radio_started.append(msg_id)


func _arr_eq(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for i in range(a.size()):
		if a[i] != b[i]:
			return false
	return true


func _unit_tests() -> void:
	# [1] Реестр puzzles.json: 4 тумблера, комбинация из данных, не решена.
	_check.call(_puzzle.get_lever_count() == 4 and not _puzzle.is_solved()
			and _arr_eq(_puzzle.get_switches(), [false,false,false,false]),
			"unit: puzzles.json registry, 4 levers, unsolved")
	# [2] До part3 решение отклоняется, эмиссий нет.
	var pb := _power.size()
	var sb := _solved_ids.size()
	_check.call(not _puzzle.try_solve({"switches": TARGET})
			and _power.size() == pb and _solved_ids.size() == sb,
			"unit: solve refused before part3, no emissions")
	# [2b] W3.1: part3 БЕЗ сюжетного отключения — вторая линия двойной защиты.
	# Прямой вызов try_solve (в обход SwitchboardUI) отклоняется: нет
	# power_state_changed/puzzle_solved, предохранитель не расходуется,
	# перехода в finale нет.
	_inv.add_item("spare_fuse")
	_game.set_chapter("part3")
	pb = _power.size()
	sb = _solved_ids.size()
	_check.call(not _puzzle.is_blackout_active()
			and not _puzzle.try_solve({"switches": TARGET})
			and _power.size() == pb and _solved_ids.size() == sb
			and _inv.has_item("spare_fuse") and _game.chapter == "part3",
			"unit: W3.1 solve refused in part3 before blackout, fuse kept")
	# [3] part3 + блекаут + неверная комбинация: false, без эмиссий,
	# предохранитель цел. Флаг blackout_part3 в живой игре ставит EventSystem
	# после реплики 03:17; здесь он выставляется явно — модуль проверяет
	# механику питания, а не событийный слой (его покрывает test_events.gd).
	_game.set_flag(PuzzleScript.BLACKOUT_FLAG, true)
	_check.call(_puzzle.is_blackout_active(),
			"unit: W3.1 blackout active from blackout_part3 flag")
	pb = _power.size()
	sb = _solved_ids.size()
	_check.call(not _puzzle.try_solve({"switches": [false, false, false, false]})
			and _power.size() == pb and _solved_ids.size() == sb
			and _inv.has_item("spare_fuse"),
			"unit: wrong combination refused, no emissions, fuse kept")
	# [4] Верная комбинация: три эмиссии, атомарный расход, item_used.
	pb = _power.size()
	sb = _solved_ids.size()
	var ok: bool = _puzzle.try_solve({"switches": TARGET})
	_check.call(ok and _solved_ids.size() == sb + 1 and _solved_ids[-1] == "power"
			and _power.size() == pb + 1 and _power[-1] == true
			and _saves.has("puzzle:power")
			and not _inv.has_item("spare_fuse"),
			"unit: correct combination solves, emissions, fuse consumed")
	# [5] Повторное решение отклоняется, эмиссии не дублируются.
	pb = _power.size()
	sb = _solved_ids.size()
	_check.call(not _puzzle.try_solve({"switches": TARGET})
			and _power.size() == pb and _solved_ids.size() == sb,
			"unit: once — repeat solve refused, no duplicate emissions")
	# [6] Перебор 15 неверных комбинаций после сброса.
	_puzzle.set_state({})
	_inv.add_item("spare_fuse")
	_game.set_chapter("part3")
	var all_bad := true
	for mask in range(16):
		var combo: Array = []
		for bit in range(4):
			combo.append(bool((mask >> bit) & 1))
		if _arr_eq(combo, TARGET):
			continue
		if _puzzle.try_solve({"switches": combo}):
			all_bad = false
		_puzzle.set_state({})
	var good: bool = _puzzle.try_solve({"switches": TARGET})
	_check.call(all_bad and good, "unit: brute force — only data combination solves")
	# [7] Round-trip и санитизация состояния.
	var st: Dictionary = _puzzle.get_state()
	var back_v: Variant = JSON.parse_string(JSON.stringify(st))
	var rt := typeof(back_v) == TYPE_DICTIONARY
	if rt:
		_puzzle.set_state(back_v as Dictionary)
		var st2: Dictionary = _puzzle.get_state()
		rt = st2.solved == true and _arr_eq(st2.switches, TARGET)
		_puzzle.set_state({"solved": "true", "switches": [1, 0, "true", null]})
		var st3: Dictionary = _puzzle.get_state()
		rt = rt and st3.solved == true and st3.switches.size() == 4
	_check.call(rt, "unit: get_state/set_state round-trip and sanitization")
	# [8] set_state solved: одна power_state_changed, без puzzle_solved.
	_puzzle.set_state({"solved": false})
	pb = _power.size()
	sb = _solved_ids.size()
	_puzzle.set_state({"solved": true})
	_check.call(_power.size() == pb + 1 and _power[-1] == true
			and _solved_ids.size() == sb,
			"unit: set_state solved syncs power once, no puzzle_solved")
	# [9] Позиции тумблеров в состоянии; вне диапазона — no-op.
	_puzzle.set_state({})
	_puzzle.set_switch(0, true)
	_puzzle.set_switch(9, true)
	var sw9: Array = _puzzle.get_switches()
	_check.call(sw9[0] == true and _arr_eq(sw9.slice(1, 4),
			[false, false, false]),
			"unit: lever positions persist in state, range guarded")
	# [10] Нет предохранителя и панель не открыта — решение отклоняется.
	_puzzle.set_state({})
	_game.set_chapter("part3")
	_check.call(not _puzzle.try_solve({"switches": TARGET}),
			"unit: no fuse and no open panel — solve refused")
	# [11] Предохранитель «установлен» открытой workshop_panel (без тупика).
	var panel := PanelScript.new()
	panel.name = "workshop_panel"
	panel.interactable_id = "workshop_panel"
	add_child(panel)
	panel._perform(null)
	var via_panel: bool = _puzzle.try_solve({"switches": TARGET})
	_check.call(panel.is_open() and via_panel and _puzzle.is_solved(),
			"unit: fuse installed via workshop_panel unlocks solve")


func _settle() -> void:
	for i in range(6):
		await get_tree().process_frame


func _aim(pos: Vector3, look: Vector3) -> void:
	_player.velocity = Vector3.ZERO
	_player.global_position = pos
	var flat := Vector3(look.x, pos.y, look.z)
	if flat.distance_to(pos) > 0.01:
		_player.look_at(flat, Vector3.UP)
	for i in range(8):
		await get_tree().process_frame
	var cam: Node = _player.get_camera()
	if cam:
		var dir: Vector3 = (look - cam.global_position).normalized()
		cam.get_parent().rotation.x = atan2(dir.y, Vector2(dir.x, dir.z).length())
	_controller.set_input_enabled(false)
	_controller.set_input_enabled(true)
	for i in range(4):
		await get_tree().process_frame


func _board() -> Node:
	return _station.get_node_or_null("GeneratorRoom/switchboard_panel")


func _scene_tests() -> void:
	_station = StationScene.instantiate()
	add_child(_station)
	_player = PlayerScene.instantiate()
	add_child(_player)
	_player.set_active(true)
	_controller = InteractionController.new()
	add_child(_controller)
	_controller.setup(_player)
	_controller.set_item_provider(Callable(_inv, "has_item"))
	_controller.set_item_consumer(Callable(_inv, "consume_item"))
	await _settle()
	_game.start_new_game()
	await _settle()
	# [12] intro: щит даёт статус в InspectPanel, UI не открыт.
	var ib := _insp.size()
	await _aim(Vector3(2.40, 0.0, -5.60), Vector3(2.40, 1.80, -7.00))
	_check.call(_controller.try_interact(), "scene: board interacts in intro")
	_check.call(_insp.size() == ib + 1 and _insp[-1][1] == "Питание штатное."
			and not _board().is_ui_open(),
			"scene: intro board status via InspectPanel, no UI")
	# [15] workshop_panel: подбор и расход предохранителя (контракт W1.6).
	await _aim(Vector3(7.60, 0.0, 5.40), Vector3(7.30, 0.99, 7.10))
	_check.call(_controller.try_interact() and _inv.has_item("spare_fuse"),
			"scene: fuse picked up before panel")
	await _aim(Vector3(7.60, 0.0, 5.40), Vector3(8.70, 1.16, 7.10))
	_check.call(_controller.try_interact() and not _inv.has_item("spare_fuse"),
			"scene: workshop_panel consumes fuse (W1.6 contract intact)")
	# [13] W3.1: вход в part3 сам по себе свет не гасит и UI щита не открывает
	# (первая линия двойной защиты — SwitchboardPanel._perform).
	_game.set_chapter("part3")
	await _settle()
	var gr := _station.get_node("GeneratorRoom")
	var lit := true
	for light: Variant in gr.get("_lights"):
		if not bool((light as Node).get("visible")):
			lit = false
	ib = _insp.size()
	await _aim(Vector3(2.40, 0.0, -5.60), Vector3(2.40, 1.80, -7.00))
	_check.call(lit and _controller.try_interact()
			and not _board().is_ui_open() and _insp.size() == ib + 1
			and _insp[-1][1] == "Питание штатное." and _player.active,
			"scene: W3.1 part3 without blackout — lamps on, status only, no UI")
	# [13b] После blackout_part3 (в живой игре его ставит EventSystem по
	# естественному завершению реплики 03:17): лампы зоны гаснут, E открывает
	# SwitchboardUI, ввод игрока перехватывает UI.
	_game.set_flag(PuzzleScript.BLACKOUT_FLAG, true)
	await _settle()
	var dark := true
	for light: Variant in gr.get("_lights"):
		if bool((light as Node).get("visible")):
			dark = false
	await _aim(Vector3(2.40, 0.0, -5.60), Vector3(2.40, 1.80, -7.00))
	_check.call(_controller.try_interact() and _board().is_ui_open()
			and not _player.active and dark,
			"scene: blackout lamps off, E opens SwitchboardUI")
	# [19] Вне PLAYING UI не открывается.
	var ui: Node = _board().get_node_or_null("SwitchboardUI")
	if ui != null:
		ui.close()
	_game.state = GameScript.State.MAIN_MENU
	await _settle()
	ib = _insp.size()
	await _aim(Vector3(2.40, 0.0, -5.60), Vector3(2.40, 1.80, -7.00))
	_check.call(_controller.try_interact() and not _board().is_ui_open()
			and _insp.size() == ib + 1,
			"scene: MAIN_MENU — status only, UI stays closed")
	_game.set_chapter("part3")
	await _settle()
	# [14] Неверная комбинация через UI: статус, UI открыт, глава part3.
	await _aim(Vector3(2.40, 0.0, -5.60), Vector3(2.40, 1.80, -7.00))
	_controller.try_interact()
	ui = _board().get_node_or_null("SwitchboardUI")
	if ui == null:
		_check.call(false, "scene: wrong combination feedback, UI stays open")
		_check.call(false, "scene: solve via UI — finale transition, lamps on, canon once")
		_check.call(false, "scene: solved board gives status, UI not reopened")
		return
	for i in range(4):
		ui.set_lever(i, false)
	var bad: bool = ui.confirm()
	_check.call(not bad and ui.get_status() == "Комбинация неверна."
			and ui.is_open() and _game.chapter == "part3",
			"scene: wrong combination feedback, UI stays open")
	# [16] Верная комбинация: решение, переход finale, лампы включены.
	var rb := _radio_started.size()
	for i in range(4):
		ui.set_lever(i, TARGET[i])
	var good: bool = ui.confirm()
	await _settle()
	var lit_after := true
	for light: Variant in gr.get("_lights"):
		if not bool((light as Node).get("visible")):
			lit_after = false
	_check.call(good and ui.get_status() == "Питание восстановлено."
			and not ui.is_open() and _game.chapter == "finale"
			and lit_after and _radio_started.size() == rb,
			"scene: solve via UI — finale transition, lamps on, canon once")
	# [17] После решения: статус восстановления, UI не переоткрывается.
	ib = _insp.size()
	await _aim(Vector3(2.40, 0.0, -5.60), Vector3(2.40, 1.80, -7.00))
	_check.call(_controller.try_interact() and not _board().is_ui_open()
			and _insp.size() == ib + 1
			and _insp[-1][1] == "Питание станции восстановлено.",
			"scene: solved board gives status, UI not reopened")
	# [18] main_breaker (W1.4) продолжает переключать свет зоны.
	var sw: Node = null
	for node: Node in get_tree().get_nodes_in_group("interactables"):
		if String(node.get("interactable_id")) == "main_breaker":
			sw = node
	var before_vis := bool((gr.get("_lights") as Array)[0].get("visible"))
	var toggled := sw != null and bool(sw.interact(_player))
	var after_vis := bool((gr.get("_lights") as Array)[0].get("visible"))
	_check.call(toggled and after_vis != before_vis,
			"scene: main_breaker W1.4 contract intact after solve")
	# [20] Save-эмуляция: solved пережит, синхронизация питания однократна.
	var pz: Node = _station.get_node("GeneratorRoom/PuzzlePower")
	var st: Dictionary = pz.get_state()
	var pv: Variant = JSON.parse_string(JSON.stringify(st))
	_game.start_new_game()
	await _settle()
	var pbw := _power.size()
	pz.set_state(pv as Dictionary)
	_check.call(pz.is_solved() and _power.size() == pbw + 1
			and not pz.try_solve({"switches": TARGET}),
			"scene: save emulation — solved survives, power synced once")



func _cleanup() -> void:
	Engine.time_scale = 1.0
	if _controller != null and is_instance_valid(_controller):
		_controller.free()
	if _player != null and is_instance_valid(_player):
		_player.free()
	if _station != null and is_instance_valid(_station):
		_station.free()
	if _game:
		_game.return_to_menu()
