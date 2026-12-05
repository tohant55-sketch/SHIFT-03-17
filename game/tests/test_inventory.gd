extends Node
## Тесты InventorySystem (W1.6). Исполняются Godot в headless-раннере.
## Часть 1 — логика: добавление/удаление/наличие/количество/уникальность,
##           использование (успех/неудача/нерасходуемые), get_items.
## Часть 2 — состояние: round-trip get_state/set_state, санитизация мусора.
## Часть 3 — мост W1.4: provider/consumer, флаг-fallback без инвентаря.
## Часть 4 — реальная сцена: подбор предохранителя лучом, отказ панели без
##           предмета, открытие с расходом, повторные взаимодействия,
##           совместимость с батареями W1.5 и документами W1.4.

const StationScene := preload("res://world/station.tscn")
const PlayerScene := preload("res://player/player_controller.tscn")
const InvScript := preload("res://systems/inventory/inventory_system.gd")
const FlashlightScript := preload("res://systems/flashlight/flashlight_system.gd")
const FlashConfig := preload("res://systems/flashlight/flashlight_config.gd")
const GameScript := preload("res://autoload/game.gd")

var _check: Callable
var _bus: Node
var _game: Node
var _added: Array = []
var _used: Array = []
var _docs: Array = []
var _station: Station
var _player: PlayerController
var _controller: InteractionController
var _inv: InventorySystem
var _flashlight: FlashlightSystem

func run(check: Callable) -> void:
	_check = check
	_bus = get_node_or_null("/root/EventBus")
	_game = get_node_or_null("/root/Game")
	if _game:
		_game.start_new_game()
	if _bus:
		_bus.item_added.connect(_on_added)
		_bus.item_used.connect(_on_used)
		_bus.document_found.connect(_on_doc)
	_unit_tests()
	_state_tests()
	_bridge_tests()
	await _scene_tests()
	_cleanup()

func _on_added(item_id: String, count: int) -> void:
	_added.append([item_id, count])

func _on_used(item_id: String) -> void:
	_used.append(item_id)

func _on_doc(doc_id: String) -> void:
	_docs.append(doc_id)

func _ok_action(_item_id: String) -> bool:
	return true

func _fail_action(_item_id: String) -> bool:
	return false

# --- Часть 1: логика инвентаря ---

func _unit_tests() -> void:
	_check.call(InventoryConfig.DEFINITIONS.has("spare_fuse")
		and InventoryConfig.MAX_DISTINCT_ITEMS >= 1,
		"config: fuse defined, distinct limit sane")
	var inv := InvScript.new()
	add_child(inv)
	_check.call(inv.register_definition({
		"id": "test_cell", "display_name": "Ячейка",
		"unique": false, "consumable": true, "max_stack": 3}),
		"unit: custom definition registered")
	_check.call(not inv.register_definition({"id": "test_cell"}),
		"unit: duplicate definition refused")
	_check.call(not inv.register_definition({"display_name": "Без id"}),
		"unit: definition without id refused")
	# Добавление / наличие / количество.
	_check.call(inv.add_item("spare_fuse"), "unit: add fuse")
	_check.call(inv.has_item("spare_fuse"), "unit: has item by id")
	_check.call(inv.get_count("spare_fuse") == 1, "unit: count is one")
	# Уникальный предмет повторно не даётся.
	_check.call(not inv.can_add("spare_fuse"), "unit: unique repeat refused by can_add")
	_check.call(not inv.add_item("spare_fuse"), "unit: unique repeat add refused")
	_check.call(inv.get_count("spare_fuse") == 1, "unit: count unchanged after repeat")
	# Неизвестный предмет не добавляется.
	_check.call(not inv.has_item("ghost_item"), "unit: absent item not has")
	_check.call(inv.get_count("ghost_item") == 0, "unit: absent count zero")
	_check.call(not inv.add_item("ghost_item"), "unit: unknown id add refused")
	# Количество и стек.
	_check.call(inv.add_item("test_cell", 3), "unit: stack add of three")
	_check.call(inv.get_count("test_cell") == 3, "unit: stack count three")
	_check.call(not inv.can_add("test_cell"), "unit: stack full refused")
	_check.call(not inv.add_item("test_cell") and inv.get_count("test_cell") == 3,
		"unit: over-stack add atomic, count kept")
	# Удаление.
	_check.call(inv.remove_item("test_cell"), "unit: remove one")
	_check.call(inv.get_count("test_cell") == 2, "unit: count after remove")
	_check.call(not inv.remove_item("test_cell", 5), "unit: remove more than held refused")
	_check.call(inv.remove_item("test_cell", 2), "unit: remove rest")
	_check.call(not inv.has_item("test_cell"), "unit: empty after full remove")
	_check.call(not inv.remove_item("test_cell"), "unit: remove from empty refused")
	# Использование: успех расходует, неудача действия сохраняет предмет.
	_check.call(inv.add_item("test_cell"), "unit: cell for use")
	_check.call(inv.can_use("test_cell"), "unit: can_use with item")
	_check.call(inv.use_item("test_cell", Callable(self, "_ok_action")),
		"unit: use with successful action")
	_check.call(not inv.has_item("test_cell"), "unit: consumable spent after use")
	_check.call(_used.size() == 1 and _used[0] == "test_cell", "unit: item_used emitted once")
	_check.call(inv.add_item("test_cell"), "unit: cell for failed action")
	_check.call(not inv.use_item("test_cell", Callable(self, "_fail_action")),
		"unit: failed action refuses use")
	_check.call(inv.has_item("test_cell") and _used.size() == 1,
		"unit: item kept and no event on failed action")
	_check.call(not inv.use_item("ghost_item", Callable(self, "_ok_action")),
		"unit: use without item refused")
	_check.call(not inv.can_use("ghost_item"), "unit: can_use false without item")
	# Нерасходуемый предмет остаётся после использования.
	_check.call(inv.register_definition({
		"id": "test_badge", "unique": true, "consumable": false}),
		"unit: non-consumable definition")
	_check.call(inv.add_item("test_badge"), "unit: add badge")
	_check.call(inv.use_item("test_badge", Callable(self, "_ok_action")),
		"unit: non-consumable use succeeds")
	_check.call(inv.has_item("test_badge"), "unit: non-consumable kept after use")
	_check.call(_used.size() == 2, "unit: item_used emitted for kept item")
	# Список предметов для будущего HUD.
	var items := inv.get_items()
	var found := false
	for entry: Dictionary in items:
		if entry.get("id") == "spare_fuse":
			found = entry.get("display_name") == "Запасной предохранитель" \
				and int(entry.get("count", 0)) == 1
	_check.call(found, "unit: get_items lists fuse with name and count")
	inv.free()

# --- Часть 2: состояние ---

func _state_tests() -> void:
	var inv := InvScript.new()
	add_child(inv)
	_check.call(inv.register_definition({
		"id": "test_cell", "unique": false, "consumable": true, "max_stack": 3}),
		"state: cell definition")
	inv.add_item("spare_fuse")
	inv.add_item("test_cell", 2)
	var state := inv.get_state()
	var inv2 := InvScript.new()
	add_child(inv2)
	_check.call(inv2.register_definition({
		"id": "test_cell", "unique": false, "consumable": true, "max_stack": 3}),
		"state: cell definition for restore")
	inv2.set_state(state)
	_check.call(inv2.has_item("spare_fuse") and inv2.get_count("test_cell") == 2,
		"state: round-trip restores list and counts")
	_check.call(not inv2.can_add("spare_fuse"), "state: uniqueness kept after restore")
	# Мусорные данные не роняют и не загрязняют состояние.
	var inv3 := InvScript.new()
	add_child(inv3)
	_check.call(inv3.register_definition({
		"id": "test_cell", "unique": false, "consumable": true, "max_stack": 3}),
		"state: cell definition for garbage")
	inv3.set_state(null)
	inv3.set_state(5)
	inv3.set_state({"items": 7})
	inv3.set_state({"items": {"spare_fuse": "x", "test_cell": -2, "ghost": 3, 7: 1}})
	_check.call(not inv3.has_item("spare_fuse") and not inv3.has_item("test_cell")
		and not inv3.has_item("ghost"),
		"state: garbage ignored without crash")
	inv3.set_state({"items": {"test_cell": 99}})
	_check.call(inv3.get_count("test_cell") == 3, "state: over-stack clamped to max")
	inv.free()
	inv2.free()
	inv3.free()

# --- Часть 3: мост W1.4 (provider/consumer и флаг-fallback) ---

func _bridge_tests() -> void:
	var inv := InvScript.new()
	add_child(inv)
	_check.call(inv.register_definition({
		"id": "test_cell", "unique": false, "consumable": true, "max_stack": 3}),
		"bridge: cell definition")
	var controller := InteractionController.new()
	add_child(controller)
	controller.set_item_provider(Callable(inv, "has_item"))
	controller.set_item_consumer(Callable(inv, "consume_item"))
	var probe := Examinable.new()
	probe.name = "BridgeProbe"
	probe.inspect_text = "Текст."
	probe.required_item_id = "test_cell"
	probe.required_item_hint = "Нужна ячейка"
	add_child(probe)
	_check.call(not probe.can_interact(null), "bridge: refused without inventory item")
	_check.call(probe.get_prompt(null) == "Нужна ячейка", "bridge: hint shown")
	inv.add_item("test_cell")
	_check.call(probe.can_interact(null), "bridge: allowed with inventory item")
	_check.call(probe.interact(null), "bridge: interaction performs with item")
	_check.call(not inv.has_item("test_cell"), "bridge: item consumed from inventory")
	_check.call(_used.count("test_cell") >= 1, "bridge: item_used emitted on consume")
	if _game:
		_check.call(not _game.has_flag("item:test_cell"),
			"bridge: story flag untouched by inventory path")
	probe.free()
	controller.free()
	# Флаг-fallback W1.4 без consumer инвентаря сохраняется.
	var controller2 := InteractionController.new()
	add_child(controller2)
	var probe2 := Examinable.new()
	probe2.name = "FlagProbe"
	probe2.inspect_text = "Текст."
	probe2.required_item_id = "key_old"
	add_child(probe2)
	if _game:
		_game.set_flag("item:key_old", true)
	_check.call(probe2.can_interact(null), "bridge: flag fallback allows")
	_check.call(probe2.interact(null), "bridge: flag fallback performs")
	if _game:
		_check.call(not _game.has_flag("item:key_old"), "bridge: flag fallback consumes")
	probe2.free()
	controller2.free()
	inv.free()

# --- Часть 4: реальная сцена ---

func _scene_tests() -> void:
	_station = StationScene.instantiate()
	add_child(_station)
	_player = PlayerScene.instantiate()
	add_child(_player)
	_player.set_active(true)
	_inv = InvScript.new()
	_inv.name = "Inventory"
	add_child(_inv)
	_controller = InteractionController.new()
	add_child(_controller)
	_controller.setup(_player)
	_controller.set_item_provider(Callable(_inv, "has_item"))
	_controller.set_item_consumer(Callable(_inv, "consume_item"))
	_flashlight = FlashlightScript.new()
	_flashlight.name = "Flashlight"
	_player.get_flashlight_mount().add_child(_flashlight)
	_flashlight.setup(_player)
	await _settle()
	# Предохранитель в мире находится лучом и подсвечивается подсказкой.
	await _aim(Vector3(7.60, 0.0, 5.40), Vector3(7.30, 0.99, 7.10))
	var target := _controller.get_current()
	_check.call(target != null and target.interactable_id == "pickup_spare_fuse",
		"scene: ray finds fuse pickup")
	_check.call(target != null and target.get_prompt(_player).contains("Взять"),
		"scene: fuse prompt offers take")
	# Панель без предохранителя отказывает и не открывается.
	await _aim(Vector3(7.60, 0.0, 5.40), Vector3(8.70, 1.16, 7.10))
	var panel := _controller.get_current()
	_check.call(panel != null and panel.interactable_id == "workshop_panel",
		"scene: ray finds service panel")
	_check.call(panel != null
		and panel.get_prompt(_player) == "Нужен запасной предохранитель",
		"scene: panel refused without fuse, reason shown")
	_check.call(not _controller.try_interact(), "scene: panel interaction blocked")
	_check.call(not (panel as ServicePanel).is_open() and not _inv.has_item("spare_fuse"),
		"scene: panel stays closed, inventory empty")
	# Подбор предохранителя: предмет в инвентаре, объект скрыт, событие одно.
	var added_before := _added.size()
	await _aim(Vector3(7.60, 0.0, 5.40), Vector3(7.30, 0.99, 7.10))
	_check.call(_controller.try_interact(), "scene: E picks fuse")
	_check.call(_inv.has_item("spare_fuse"), "scene: fuse stored in inventory")
	_check.call(_added.size() == added_before + 1 and _added[-1][0] == "spare_fuse",
		"scene: item_added emitted once")
	var pickup := _station.get_node_or_null("GeneratorRoom/pickup_spare_fuse")
	_check.call(pickup != null and pickup.is_taken() and not pickup.visible,
		"scene: pickup hidden after take")
	# Повторное взаимодействие не дублирует подбор.
	await _aim(Vector3(7.60, 0.0, 5.40), Vector3(7.30, 0.99, 7.10))
	var again := _controller.get_current()
	_check.call(again == null or again.get_prompt(_player) == "Не отзывается",
		"scene: taken pickup does not respond")
	_check.call(not _controller.try_interact() and _added.size() == added_before + 1,
		"scene: repeat take refused, no duplicate event")
	# Панель с предохранителем открывается и расходует предмет.
	await _aim(Vector3(7.60, 0.0, 5.40), Vector3(8.70, 1.16, 7.10))
	panel = _controller.get_current()
	_check.call(panel != null
		and panel.get_prompt(_player) == "Открыть: Сервисная панель",
		"scene: panel prompt with fuse")
	var used_before := _used.size()
	_check.call(_controller.try_interact(), "scene: panel opens with fuse")
	_check.call((panel as ServicePanel).is_open(), "scene: panel state open")
	_check.call(not _inv.has_item("spare_fuse"), "scene: fuse consumed by panel")
	_check.call(_used.size() == used_before + 1, "scene: item_used emitted once")
	# Повтор панели: отказ без дублирования расхода.
	await _aim(Vector3(7.60, 0.0, 5.40), Vector3(8.70, 1.16, 7.10))
	panel = _controller.get_current()
	_check.call(panel != null and panel.get_prompt(_player) == "Панель уже открыта",
		"scene: open panel explains refusal")
	_check.call(not _controller.try_interact() and _used.size() == used_before + 1,
		"scene: repeat panel refused, no extra consume")
	# Батареи W1.5: подбор пополняет фонарь и не попадает в инвентарь.
	_flashlight.set_state({"charge": 40.0, "is_on": false})
	await _aim(Vector3(-1.60, 0.0, 5.50), Vector3(-1.60, 0.55, 6.60))
	var battery := _controller.get_current()
	_check.call(battery != null and battery.interactable_id == "battery_vestibule",
		"scene: ray finds battery")
	_check.call(_controller.try_interact(), "scene: battery pickup works with inventory")
	_check.call(is_equal_approx(_flashlight.charge, 40.0 + FlashConfig.BATTERY_CHARGE),
		"scene: battery recharges flashlight as before")
	_check.call(_inv.get_items().is_empty() and _added.size() == added_before + 1,
		"scene: battery not stored in inventory")
	# Документы W1.4: повторный осмотр не дублирует регистрацию.
	var docs_before := _docs.size()
	var key_before := 0
	if _game:
		key_before = _game.found_key_documents.size()
	await _aim(Vector3(-6.30, 0.0, -5.60), Vector3(-6.30, 0.80, -6.80))
	_check.call(_controller.try_interact(), "scene: logbook examined")
	_check.call(_controller.try_interact(), "scene: logbook examined again")
	_check.call(_docs.size() == docs_before + 1, "scene: document registered once")
	if _game:
		_check.call(_game.found_key_documents.size() == key_before + 1,
			"scene: key document registered once")
	# Глобальное состояние Game не расширялось инвентарём.
	if _game:
		_check.call(not _game.get_state().has("inventory"),
			"scene: Game.get_state contract unchanged")

func _settle() -> void:
	for i in range(12):
		await get_tree().process_frame

func _aim(pos: Vector3, look: Vector3) -> void:
	_player.velocity = Vector3.ZERO
	_player.global_position = pos
	var flat := Vector3(look.x, pos.y, look.z)
	if flat.distance_to(pos) > 0.01:
		_player.look_at(flat, Vector3.UP)
	for i in range(8):
		await get_tree().process_frame
	# Доводка pitch камеры до цели (как в тестах W1.4/W1.5): луч из камеры
	# смотрит в точку цели, а не горизонтально.
	var cam := _player.get_camera()
	if cam:
		var dir := (look - cam.global_position).normalized()
		cam.get_parent().rotation.x = atan2(dir.y, Vector2(dir.x, dir.z).length())
	_controller.set_input_enabled(false)
	_controller.set_input_enabled(true)
	for i in range(4):
		await get_tree().process_frame

func _cleanup() -> void:
	# Гигиена: узлы модуля не должны оставаться в дереве и в группах
	# (flashlight_system / inventory_system) для последующих модулей раннера.
	Engine.time_scale = 1.0
	if _controller:
		_controller.free()
	if _flashlight:
		_flashlight.free()
	if _inv:
		_inv.free()
	if _player:
		_player.free()
	if _station:
		_station.free()
	if _bus:
		if _bus.item_added.is_connected(_on_added):
			_bus.item_added.disconnect(_on_added)
		if _bus.item_used.is_connected(_on_used):
			_bus.item_used.disconnect(_on_used)
		if _bus.document_found.is_connected(_on_doc):
			_bus.document_found.disconnect(_on_doc)
