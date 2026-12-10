extends Node
## Тесты системы взаимодействия (W1.4).
## Часть 1 — контракт Interactable: подсказки, дистанция, блокировки, предметы.
## Часть 2 — двери: состояния, открытие/закрытие, сюжетный замок архива до 04:00.
## Часть 3 — реальная сцена: луч из камеры находит объект, стена перекрывает,
##           E выполняет действие, некорректные объекты не ломают систему.

const StationScene := preload("res://world/station.tscn")
const PlayerScene := preload("res://player/player_controller.tscn")
const L := preload("res://world/station_layout.gd")

var _check: Callable
var _station: Station
var _player: PlayerController
var _controller: InteractionController
var _bus: Node
var _game: Node
var _prompts: Array = []
var _blocked: Array = []
var _performed: Array = []
var _inspections: Array = []

func run(check: Callable) -> void:
	_check = check
	_bus = get_node_or_null("/root/EventBus")
	_game = get_node_or_null("/root/Game")
	if _game:
		_game.set_chapter("intro")
	if _bus:
		_bus.interactable_focused.connect(_on_prompt)
		_bus.interaction_blocked.connect(_on_blocked)
		_bus.interaction_performed.connect(_on_performed)
		_bus.inspection_requested.connect(_on_inspection)
	_contract_tests()
	_door_tests()
	await _scene_tests()
	_cleanup()

func _on_prompt(prompt: String) -> void:
	_prompts.append(prompt)

func _on_blocked(target_id: String, reason: String) -> void:
	_blocked.append([target_id, reason])

func _on_performed(target_id: String, _action: String) -> void:
	_performed.append(target_id)

func _on_inspection(title: String, body: String) -> void:
	_inspections.append([title, body])

# --- Часть 1: контракт объекта ---

func _contract_tests() -> void:
	var probe := Examinable.new()
	probe.name = "Probe"
	probe.display_name = "Пробный предмет"
	probe.inspect_text = "Тестовый текст осмотра."
	add_child(probe)
	_check.call(probe.is_in_group("interactables"), "interactable: registered in group")
	_check.call(probe.collision_layer == 2, "interactable: detection layer set")
	_check.call(probe.get_prompt(null).contains("Осмотреть"), "prompt: shows action verb")
	_check.call(probe.can_interact(null), "interactable: unlocked is usable")
	_check.call(probe.interact(null), "interactable: performs action")
	_check.call(_inspections.size() == 1, "examine: inspection event emitted")
	_check.call(_inspections[0][1] == "Тестовый текст осмотра.", "examine: real text delivered")
	# Заблокированный объект: действие не выполняется, причина видна.
	probe.locked = true
	probe.lock_reason = "Заперто на ключ"
	_check.call(not probe.can_interact(null), "locked: interaction refused")
	_check.call(not probe.interact(null), "locked: action not performed")
	_check.call(probe.get_prompt(null) == "Заперто на ключ", "locked: prompt shows reason")
	probe.locked = false
	# Требуется предмет из будущего инвентаря.
	probe.required_item_id = "key_test"
	probe.required_item_hint = "Нужен ключ от архива"
	_check.call(not probe.can_interact(null), "item gate: refused without item")
	_check.call(probe.get_prompt(null) == "Нужен ключ от архива", "item gate: hint shown")
	if _game:
		_game.set_flag("item:key_test", true)
	_check.call(probe.can_interact(null), "item gate: allowed with item")
	_check.call(probe.interact(null), "item gate: action performed with item")
	if _game:
		_check.call(not _game.has_flag("item:key_test"), "item gate: item consumed")
	probe.required_item_id = ""
	# Выключенный объект не подсвечивается и не действует.
	probe.enabled = false
	_check.call(not probe.can_interact(null), "disabled: interaction refused")
	_check.call(probe.get_prompt(null) == "Не отзывается", "disabled: prompt explains")
	probe.enabled = true
	_check.call(probe.get_interaction_distance() >= 0.2, "distance: sane default")
	probe.free()
	# Некорректный объект: луч мог попасть в тело без Interactable.
	var plain := StaticBody3D.new()
	add_child(plain)
	_check.call(InteractionController.resolve_interactable(plain) == null,
		"invalid: plain body is not interactable")
	_check.call(InteractionController.resolve_interactable(null) == null,
		"invalid: null collider handled")
	var nested := Node3D.new()
	plain.add_child(nested)
	var owner_item := Examinable.new()
	owner_item.inspect_text = "x"
	nested.add_child(owner_item)
	var deep := Node3D.new()
	owner_item.add_child(deep)
	_check.call(InteractionController.resolve_interactable(deep) == owner_item,
		"invalid: nested body resolves to owner interactable")
	plain.free()

# --- Часть 2: двери ---

func _door_tests() -> void:
	var door := Door.new()
	door.name = "TestDoor"
	door.interactable_id = "test_door"
	door.width = 1.2
	door.height = 2.15
	add_child(door)
	_check.call(door.get_state_name() == "closed", "door: starts closed")
	_check.call(door.get_prompt(null) == "Открыть дверь", "door: closed prompt")
	_check.call(door.interact(null), "door: interaction opens")
	_check.call(door.get_state_name() == "open", "door: state open after interact")
	_check.call(door.get_prompt(null) == "Закрыть дверь", "door: open prompt")
	door.set_open_immediate(true)
	_check.call(absf(door.get_node("Hinge").rotation.y) > 1.0, "door: leaf actually swings")
	_check.call(door.interact(null), "door: interaction closes")
	_check.call(door.get_state_name() == "closed", "door: state closed again")
	door.set_open_immediate(false)
	_check.call(is_zero_approx(door.get_node("Hinge").rotation.y), "door: leaf back in frame")
	# Заблокированная дверь не открывается ни действием, ни прямым вызовом.
	door.lock("Заперто")
	_check.call(door.get_state_name() == "locked", "door: locked state")
	_check.call(not door.interact(null), "door: locked refuses interaction")
	door.open()
	_check.call(door.get_state_name() == "locked", "door: locked ignores open()")
	door.unlock()
	_check.call(door.get_state_name() == "closed", "door: unlock returns to closed")
	_check.call(door.interact(null), "door: usable after unlock")
	door.free()
	# Сюжетный замок: отпирается только в 04:00.
	var story := Door.new()
	story.name = "StoryDoor"
	story.interactable_id = "story_door"
	story.unlock_at_clock = "04:00"
	story.lock_reason = "Заперто. Не раньше 04:00."
	add_child(story)
	_check.call(story.get_state_name() == "locked", "story lock: starts locked")
	_check.call(story.get_prompt(null) == "Заперто. Не раньше 04:00.",
		"story lock: prompt explains restriction")
	if _bus:
		_bus.chapter_changed.emit("part3", "03:17")
	_check.call(story.get_state_name() == "locked", "story lock: still locked at 03:17")
	_check.call(not story.interact(null), "story lock: cannot open at 03:17")
	# Регрессия: ночь переходит через полночь — 23:00 раньше 04:00, а не позже.
	if _bus:
		_bus.chapter_changed.emit("intro", "23:00")
	_check.call(story.get_state_name() == "locked", "story lock: 23:00 precedes 04:00 (wrap)")
	if _bus:
		_bus.chapter_changed.emit("finale", "04:00")
	_check.call(story.get_state_name() == "closed", "story lock: unlocked at 04:00")
	_check.call(story.interact(null), "story lock: opens after 04:00")
	story.free()

# --- Часть 3: реальная сцена и луч игрока ---

func _scene_tests() -> void:
	if _game:
		_game.set_chapter("intro")
	_station = StationScene.instantiate()
	add_child(_station)
	_player = PlayerScene.instantiate()
	add_child(_player)
	_controller = InteractionController.new()
	add_child(_controller)
	_controller.setup(_player)
	_check.call(_player.get_interaction_ray().enabled, "ray: enabled by controller")
	_check.call(_player.get_interaction_ray().collide_with_areas, "ray: detects areas")
	_check.call(_player.get_interaction_ray().collision_mask == 3, "ray: world+object layers")
	var doors := _doors()
	_check.call(doors.size() == L.DOORWAYS.size(), "station: door in every doorway")
	var archive := _door_by_id("d_archive")
	_check.call(archive != null and archive.get_state_name() == "locked",
		"station: archive door locked")
	_check.call(_door_by_id("d_radio") != null, "station: radio door present")
	# Наведение на дверь радиорубки из коридора.
	await _place(Vector3(-7.40, 0.15, 0.30), Vector3(-7.40, 1.20, -1.40))
	await _settle(6)
	var target := _controller.get_current()
	_check.call(target != null, "ray: finds door ahead")
	_check.call(target != null and target.interactable_id == "d_radio",
		"ray: resolves correct doorway")
	_check.call(_prompts.size() > 0, "prompt: emitted through EventBus")
	# Дистанция: при коротком лимите та же дверь не подсвечивается,
	# при обычном — снова доступна (проверка самого порога, а не геометрии).
	_controller.set_max_distance(0.8)
	await _settle(6)
	_check.call(_controller.get_current() == null, "distance: beyond limit not focused")
	_controller.set_max_distance(2.5)
	await _settle(6)
	_check.call(_controller.get_current() != null, "distance: within limit focused again")
	# Стена перекрывает объект: глухая перегородка (x=4.5 — вне проёмов и стенда).
	await _place(Vector3(4.50, 0.15, 0.30), Vector3(4.50, 1.20, -1.40))
	await _settle(6)
	_check.call(_controller.get_current() == null, "occlusion: wall blocks focus")
	# Реальное открытие двери клавишей E (тот же путь, что у ввода).
	await _place(Vector3(-7.40, 0.15, 0.30), Vector3(-7.40, 1.20, -1.40))
	await _settle(6)
	var radio_door := _door_by_id("d_radio")
	_check.call(_controller.try_interact(), "E: interaction succeeds")
	_check.call(radio_door.get_state_name() == "open", "E: door opened")
	_check.call(_performed.has("d_radio"), "E: performed event emitted")
	_check.call(_controller.try_interact(), "E: second interaction succeeds")
	_check.call(radio_door.get_state_name() == "closed", "E: door closed back")
	radio_door.set_open_immediate(true)
	# Запертый архив: отказ с причиной, действие не выполняется.
	await _place(Vector3(-1.00, 0.15, 0.30), Vector3(-1.00, 1.20, -1.40))
	await _settle(6)
	var arch_target := _controller.get_current()
	_check.call(arch_target != null and arch_target.interactable_id == "d_archive",
		"ray: archive door focused")
	_blocked.clear()
	_check.call(not _controller.try_interact(), "locked: E refused")
	_check.call(_blocked.size() == 1, "locked: blocked event emitted")
	_check.call(archive.get_state_name() == "locked", "locked: archive stays locked")
	# Осмотр предмета в радиорубке.
	await _place(Vector3(-6.30, 0.15, -5.90), Vector3(-6.30, 0.85, -6.80))
	await _settle(6)
	var item := _controller.get_current()
	_check.call(item != null and item.interactable_id == "logbook", "ray: finds logbook")
	_inspections.clear()
	_check.call(_controller.try_interact(), "examine: logbook interaction works")
	_check.call(_inspections.size() == 1, "examine: panel event emitted")
	if _game:
		_check.call(_game.has_flag("examined:doc_logbook"), "examine: story flag set")
	# Переключатель реально гасит свет.
	var sw := _find_switch("main_breaker")
	_check.call(sw != null, "switch: main breaker exists")
	if sw:
		var lit_before := 0
		for light in sw.get_targets():
			lit_before += 1 if light.visible else 0
		_check.call(lit_before > 0, "switch: controls real lights")
		_check.call(sw.interact(_player), "switch: interaction works")
		var lit_after := 0
		for light in sw.get_targets():
			lit_after += 1 if light.visible else 0
		_check.call(lit_after == 0, "switch: lights actually turned off")
		sw.interact(_player)
	# Отключённый ввод (открыт осмотр) не выполняет действий.
	_controller.set_input_enabled(false)
	_check.call(not _controller.try_interact(), "input gate: disabled controller refuses")
	_controller.set_input_enabled(true)

func _doors() -> Array:
	var out: Array = []
	for node in get_tree().get_nodes_in_group("interactables"):
		if node is Door and _station.is_ancestor_of(node):
			out.append(node)
	return out

func _door_by_id(id: String) -> Door:
	for door: Door in _doors():
		if door.interactable_id == id:
			return door
	return null

func _find_switch(id: String) -> SwitchInteractable:
	for node in get_tree().get_nodes_in_group("interactables"):
		if node is SwitchInteractable and node.switch_id == id:
			return node
	return null

## Ставит игрока и разворачивает камеру на цель (без ввода мышью).
## Тангаж считается после оседания на пол — иначе луч уходит выше цели.
func _place(pos: Vector3, look: Vector3) -> void:
	_player.velocity = Vector3.ZERO
	_player.global_position = pos
	var flat := Vector3(look.x, pos.y, look.z)
	if flat.distance_to(pos) > 0.01:
		_player.look_at(flat, Vector3.UP)
	await _settle(10)
	var cam := _player.get_camera()
	if cam:
		var dir := (look - cam.global_position).normalized()
		var horiz := Vector2(dir.x, dir.z).length()
		cam.get_parent().rotation.x = atan2(dir.y, horiz)
	_controller.set_input_enabled(false)
	_controller.set_input_enabled(true)

func _settle(frames: int) -> void:
	for i in range(frames):
		await get_tree().physics_frame

func _cleanup() -> void:
	if _controller:
		_controller.free()
	if _player:
		_player.free()
	if _station:
		_station.free()
	if _bus:
		_bus.interactable_focused.disconnect(_on_prompt)
		_bus.interaction_blocked.disconnect(_on_blocked)
		_bus.interaction_performed.disconnect(_on_performed)
		_bus.inspection_requested.disconnect(_on_inspection)
	if _game:
		_game.set_flag("examined:doc_logbook", false)
		_game.set_flag("item:key_test", false)
