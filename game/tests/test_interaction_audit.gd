extends Node
## Дополнительная проверка W1.4 (аудит перед окончательной приёмкой).
## A — все 8 дверей: открытие/закрытие, коллизии, блокировка прохода и
##     взаимодействие с обеих сторон (реальная физика + луч из камеры).
## B — архив на временных точках 23:00 / 00:30 / 02:00 / 03:17 / 04:00.
## C — три ключевых документа: регистрация в Game, сериализация состояния,
##     доступность будущей системе концовок (секретная «0317»).
## D — повторные взаимодействия: без ошибок и дублирования событий.
## Архитектура не меняется: используются те же Interactable/Door/Controller.

const StationScene := preload("res://world/station.tscn")
const PlayerScene := preload("res://player/player_controller.tscn")
const GameScript := preload("res://autoload/game.gd")
const L := preload("res://world/station_layout.gd")

var _check: Callable
var _station: Station
var _player: PlayerController
var _controller: InteractionController
var _bus: Node
var _game: Node
var _door_events: Array = []
var _power_events: Array = []
var _doc_events: Array = []
var _journal_events: Array = []
var _insp_events: Array = []
var _perf_events: Array = []

func run(check: Callable) -> void:
	_check = check
	_bus = get_node_or_null("/root/EventBus")
	_game = get_node_or_null("/root/Game")
	if _game:
		_game.start_new_game()
		_game.key_documents_total = 3
	_connect_events()
	_station = StationScene.instantiate()
	add_child(_station)
	_player = PlayerScene.instantiate()
	add_child(_player)
	_player.set_physics_process(false)
	_controller = InteractionController.new()
	add_child(_controller)
	_controller.setup(_player)
	Engine.time_scale = 4.0
	await _doors_audit()
	await _archive_clock_audit()
	_documents_audit()
	await _repetition_audit()
	_cleanup()

func _connect_events() -> void:
	if _bus == null:
		return
	_bus.door_state_changed.connect(_on_door_state)
	_bus.power_state_changed.connect(_on_power)
	_bus.document_found.connect(_on_doc)
	_bus.journal_entry_added.connect(_on_journal)
	_bus.inspection_requested.connect(_on_insp)
	_bus.interaction_performed.connect(_on_perf)

func _on_door_state(id: String, state: String) -> void:
	_door_events.append([id, state])

func _on_power(on: bool) -> void:
	_power_events.append(on)

func _on_doc(id: String) -> void:
	_doc_events.append(id)

func _on_journal(entry: Dictionary) -> void:
	_journal_events.append(entry)

func _on_insp(title: String, body: String) -> void:
	_insp_events.append([title, body])

func _on_perf(id: String, _action: String) -> void:
	_perf_events.append([id, _action])

# --- A: все 8 дверей, обе стороны ---

func _doors_audit() -> void:
	for d: Dictionary in L.DOORWAYS:
		var door := _door(d["id"])
		_check.call(door != null, "door exists: " + d["id"])
		if door == null:
			continue
		var c := L.doorway_center(d)
		var n := Vector3(0, 0, 1) if d["axis"] == "x" else Vector3(1, 0, 0)
		var a := Vector3(c.x, 0.0, c.z) + n * 1.1
		var b := Vector3(c.x, 0.0, c.z) - n * 1.1
		var look := Vector3(c.x, 1.2, c.z)
		if d["locked"]:
			await _locked_door_audit(door, d["id"], a, b, look)
		else:
			await _free_door_audit(door, d["id"], a, b, look)

func _locked_door_audit(door: Door, id: String, a: Vector3, b: Vector3, look: Vector3) -> void:
	_check.call(door.get_state_name() == "locked", id + ": starts locked")
	await _aim(a, look)
	_check.call(_controller.get_current() == door, id + ": focused from side A")
	_check.call(not _controller.try_interact(), id + ": E refused from side A")
	await _aim(b, look)
	_check.call(_controller.get_current() == door, id + ": focused from side B")
	_check.call(not _controller.try_interact(), id + ": E refused from side B")
	var r1 := await _cross(a, b)
	_check.call(not r1["arrived"], id + ": locked blocks A to B")
	var r2 := await _cross(b, a)
	_check.call(not r2["arrived"], id + ": locked blocks B to A")

func _free_door_audit(door: Door, id: String, a: Vector3, b: Vector3, look: Vector3) -> void:
	# Закрытая дверь не пропускает ни с одной стороны.
	var r1 := await _cross(a, b)
	_check.call(not r1["arrived"], id + ": closed blocks A to B")
	var r2 := await _cross(b, a)
	_check.call(not r2["arrived"], id + ": closed blocks B to A")
	# Наведение и E со стороны A открывают дверь.
	await _aim(a, look)
	_check.call(_controller.get_current() == door, id + ": focused from side A")
	_check.call(_controller.try_interact(), id + ": E opens from side A")
	_check.call(door.get_state_name() == "open", id + ": state open")
	# Поворот полотна проверен в test_interaction; для детерминированного
	# прохода завершаем анимацию, чтобы створка не задевала капсулу на старте.
	door.set_open_immediate(true)
	var r3 := await _cross(a, b)
	_check.call(r3["arrived"], id + ": open passes A to B")
	# Со стороны B: закрыть, затем снова открыть и пройти обратно.
	await _aim(b, look)
	_check.call(_controller.get_current() == door, id + ": focused from side B")
	_check.call(_controller.try_interact(), id + ": E closes from side B")
	_check.call(door.get_state_name() == "closed", id + ": state closed")
	_check.call(_controller.try_interact(), id + ": E opens from side B")
	door.set_open_immediate(true)
	var r4 := await _cross(b, a)
	_check.call(r4["arrived"], id + ": open passes B to A")
	door.interact(null)
	door.set_open_immediate(false)

# --- B: архив на пяти временных точках ---

func _archive_clock_audit() -> void:
	var archive := _door("d_archive")
	if archive == null or _game == null:
		return
	var d := _doorway_data("d_archive")
	var c := L.doorway_center(d)
	var a := Vector3(c.x, 0.0, c.z + 1.1)
	var b := Vector3(c.x, 0.0, c.z - 1.1)
	for chapter: String in ["intro", "part1", "part2", "part3"]:
		_game.set_chapter(chapter)
		await _frames(1)
		var clock: String = GameScript.clock_for_chapter(chapter)
		_check.call(archive.get_state_name() == "locked", "archive locked at " + clock)
		_check.call(not archive.interact(null), "archive refuses interaction at " + clock)
	_game.set_chapter("finale")
	await _frames(1)
	_check.call(archive.get_state_name() == "closed", "archive unlocked at 04:00")
	_check.call(archive.interact(null), "archive opens at 04:00")
	_check.call(archive.get_state_name() == "open", "archive state open at 04:00")
	archive.set_open_immediate(true)
	var r := await _cross(a, b)
	_check.call(r["arrived"], "archive passable at 04:00")

# --- C: три ключевых документа и состояние концовок ---

func _documents_audit() -> void:
	if _game == null:
		return
	var keys := {"logbook": "doc_logbook", "crew_photo": "doc_photo",
		"locker_note": "doc_locker_note"}
	for iid: String in keys:
		var item := _examinable(iid)
		_check.call(item != null and item.key_document, iid + ": marked key document")
		if item == null:
			continue
		_check.call(item.interact(null), iid + ": examine performs")
		_check.call(_game.found_key_documents.has(keys[iid]), iid + ": registered in Game")
	_check.call(_game.all_key_documents_found(), "all three key documents found")
	var snap: Dictionary = _game.get_state()
	_check.call(snap["found_key_documents"].size() == 3, "saved state carries three documents")
	var g2: Node = GameScript.new()
	add_child(g2)
	g2.set_state(snap)
	_check.call(g2.all_key_documents_found(), "restored state: all documents found")
	g2.enter_decision()
	var ending: String = g2.resolve_decision("stay")
	_check.call(ending == "0317", "restored state: secret ending 0317 reachable")
	g2.free()

# --- D: повторные взаимодействия без дублей ---

func _repetition_audit() -> void:
	# Дверь: 6 чередований — ровно 6 событий состояния, без ошибок.
	var rd := _door("d_radio")
	if rd:
		rd.set_open_immediate(false)
		_door_events.clear()
		for i in range(6):
			rd.interact(null)
		_check.call(_door_events.size() == 6, "repeat door: six toggles, six events")
		_check.call(rd.get_state_name() == "closed", "repeat door: even toggles return closed")
		_door_events.clear()
		rd.open()
		rd.open()
		rd.close()
		rd.close()
		_check.call(_door_events.size() == 2, "repeat door: same-state calls do not duplicate")
		rd.set_open_immediate(false)
	# Рубильник: 4 переключения — 4 события, состояние и свет восстановлены.
	var sw := _switch("main_breaker")
	if sw:
		var initial: bool = sw.is_on
		_power_events.clear()
		for i in range(4):
			sw.interact(null)
		_check.call(_power_events.size() == 4, "repeat switch: four toggles, four events")
		_check.call(sw.is_on == initial, "repeat switch: state restored")
		var lit := 0
		for light in sw.get_targets():
			lit += 1 if light.visible else 0
		_check.call((lit > 0) == initial, "repeat switch: lights match state")
	# Осмотр: панель каждый раз, находка и журнал — однократно.
	var rr := _examinable("radio_receiver")
	if rr:
		_insp_events.clear()
		_doc_events.clear()
		_journal_events.clear()
		rr.interact(null)
		rr.interact(null)
		_check.call(_insp_events.size() == 2, "repeat examine: panel opens each time")
		_check.call(_doc_events.size() == 1, "repeat examine: document found once")
		_check.call(_journal_events.size() == 1, "repeat examine: journal entry once")
	# Одно E — ровно одно событие действия и одно событие состояния двери.
	if rd:
		var d := _doorway_data("d_radio")
		var c := L.doorway_center(d)
		await _aim(Vector3(c.x, 0.0, c.z + 1.1), Vector3(c.x, 1.2, c.z))
		_perf_events.clear()
		_door_events.clear()
		_controller.try_interact()
		_check.call(_perf_events.size() == 1, "single E: one performed event")
		_check.call(_door_events.size() == 1, "single E: one door state event")
		_controller.try_interact()

# --- helpers ---

func _doorway_data(id: String) -> Dictionary:
	for d: Dictionary in L.DOORWAYS:
		if d["id"] == id:
			return d
	return {}

func _door(id: String) -> Door:
	for node in get_tree().get_nodes_in_group("interactables"):
		if node is Door and node.interactable_id == id and _station.is_ancestor_of(node):
			return node
	return null

func _examinable(id: String) -> Examinable:
	for node in get_tree().get_nodes_in_group("interactables"):
		if node is Examinable and node.interactable_id == id:
			return node
	return null

func _switch(id: String) -> SwitchInteractable:
	for node in get_tree().get_nodes_in_group("interactables"):
		if node is SwitchInteractable and node.switch_id == id:
			return node
	return null

## Наведение из точки на дверь: yaw тела + тангаж головы, сброс фокуса.
func _aim(pos: Vector3, look: Vector3) -> void:
	_player.velocity = Vector3.ZERO
	_player.global_position = pos
	var flat := Vector3(look.x, pos.y, look.z)
	if flat.distance_to(pos) > 0.01:
		_player.look_at(flat, Vector3.UP)
	var cam := _player.get_camera()
	if cam:
		var dir := (look - cam.global_position).normalized()
		var horiz := Vector2(dir.x, dir.z).length()
		cam.get_parent().rotation.x = atan2(dir.y, horiz)
	_controller.set_input_enabled(false)
	_controller.set_input_enabled(true)
	await _frames(2)

## Реальная физика: ведём тело move_and_slide из from в to.
func _cross(from: Vector3, to: Vector3) -> Dictionary:
	_player.velocity = Vector3.ZERO
	_player.global_position = from
	var dt := 1.0 / float(Engine.physics_ticks_per_second)
	var arrived := false
	var min_y := 999.0
	var stayed_upright := true
	for i in range(120):
		var to_v := to - _player.global_position
		to_v.y = 0.0
		if to_v.length() < 0.25:
			arrived = true
			break
		var dir := to_v.normalized()
		var vy := _player.velocity.y
		if _player.is_on_floor():
			vy = -0.5
		else:
			vy -= 20.0 * dt
		_player.velocity = Vector3(dir.x * 2.6, vy, dir.z * 2.6)
		_player.move_and_slide()
		_player._update_crouch(dt,false)
		stayed_upright = stayed_upright and not _player.crouching and is_equal_approx(_player._head.position.y,1.65)
		min_y = minf(min_y, _player.global_position.y)
		await get_tree().physics_frame
	_check.call(stayed_upright,"door passage keeps standing eye height %s to %s" % [from,to])
	return {"arrived": arrived, "min_y": min_y, "pos": _player.global_position}

func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame

func _cleanup() -> void:
	Engine.time_scale = 1.0
	if _controller:
		_controller.free()
	if _player:
		_player.free()
	if _station:
		_station.free()
	if _bus:
		_bus.door_state_changed.disconnect(_on_door_state)
		_bus.power_state_changed.disconnect(_on_power)
		_bus.document_found.disconnect(_on_doc)
		_bus.journal_entry_added.disconnect(_on_journal)
		_bus.inspection_requested.disconnect(_on_insp)
		_bus.interaction_performed.disconnect(_on_perf)
	if _game:
		_game.key_documents_total = 0
		_game.start_new_game()
