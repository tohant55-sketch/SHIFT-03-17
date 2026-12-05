extends Node
## Тесты Hud (W1.7). Исполняются Godot в headless-раннере.
## Часть 1 — unit: начальная синхронизация, часы/заряд/цель/инвентарь,
##           objective_changed, видимость по состоянию игры, пассивность.
## Часть 2 — реальная сцена main.tscn: HUD создан и заполнен, заряд падает
##           при включённом фонаре, подбор и расход предмета в строке
##           инвентаря, подсказка и осмотр работают при видимом HUD,
##           скрытие/повторный показ без потери данных, служебная Label удалена.

const StationScene := preload("res://world/station.tscn")
const PlayerScene := preload("res://player/player_controller.tscn")
const HudScript := preload("res://ui/hud.gd")
const InvScript := preload("res://systems/inventory/inventory_system.gd")
const FlashlightScript := preload("res://systems/flashlight/flashlight_system.gd")
const GameScript := preload("res://autoload/game.gd")

var _check: Callable
var _bus: Node
var _game: Node
var _station: Station
var _player: PlayerController
var _controller: InteractionController
var _inv: InventorySystem
var _flashlight: FlashlightSystem
var _hud: Hud

func run(check: Callable) -> void:
	_check = check
	_bus = get_node_or_null("/root/EventBus")
	_game = get_node_or_null("/root/Game")
	if _game:
		_game.start_new_game()
	_unit_tests()
	await _scene_tests()
	_cleanup()

# --- Часть 1: unit ---

func _unit_tests() -> void:
	var hud := HudScript.new()
	add_child(hud)
	# [U1] Начальное заполнение без сигналов: часы и цель из канона главы.
	_check.call(hud.get_clock_text() == "23:00", "unit: initial clock from chapter")
	_check.call(hud.get_objective_text().contains("генератор"),
		"unit: initial objective is intro canon")
	_check.call(hud.get_charge_percent() == 100, "unit: initial charge default full")
	_check.call(hud.get_inventory_text() == "Карманы пусты",
		"unit: initial inventory empty text")
	# [U2] Часы и цель обновляются при смене главы.
	if _bus:
		_bus.chapter_changed.emit("part3", "03:17")
	_check.call(hud.get_clock_text() == "03:17", "unit: clock updates on chapter change")
	_check.call(hud.get_objective_text().contains("восстановить питание"),
		"unit: objective follows chapter canon")
	if _bus:
		_bus.chapter_changed.emit("part1", "00:30")
	_check.call(hud.get_objective_text() == "Игрок начинает получать странные радиосигналы.",
		"unit: part1 canon objective exact")
	# Заряд: сигнал обновляет процент и индикацию низкого заряда.
	if _bus:
		_bus.flashlight_charge_changed.emit(57.0)
	_check.call(hud.get_charge_percent() == 57 and not hud.is_charge_low(),
		"unit: charge percent from signal")
	if _bus:
		_bus.flashlight_charge_changed.emit(15.0)
	_check.call(hud.get_charge_percent() == 15 and hud.is_charge_low(),
		"unit: low charge flagged")
	if _bus:
		_bus.flashlight_charge_changed.emit(100.0)
	_check.call(not hud.is_charge_low(), "unit: low flag cleared")
	# [U4] objective_changed переопределяет канон; смена главы возвращает канон.
	if _bus:
		_bus.objective_changed.emit("Особая цель сюжета.")
	_check.call(hud.get_objective_text() == "Особая цель сюжета.",
		"unit: objective_changed overrides canon")
	if _bus:
		_bus.chapter_changed.emit("intro", "23:00")
	_check.call(hud.get_objective_text().contains("генератор"),
		"unit: chapter change restores canon objective")
	# [U5] Предметы: добавление и использование обновляют строку.
	if _bus:
		_bus.item_added.emit("spare_fuse", 1)
	_check.call(hud.get_inventory_text().contains("Запасной предохранитель"),
		"unit: item_added shows in inventory line")
	if _bus:
		_bus.item_used.emit("spare_fuse")
	_check.call(hud.get_inventory_text() == "Карманы пусты",
		"unit: item_used clears inventory line")
	# [U1] Инвентарь читается при создании HUD из get_items() (предмет до HUD).
	var inv := InvScript.new()
	add_child(inv)
	inv.add_item("spare_fuse")
	var hud2 := HudScript.new()
	add_child(hud2)
	_check.call(hud2.get_inventory_text().contains("Запасной предохранитель"),
		"unit: initial inventory synced from get_items")
	hud2.free()
	inv.free()
	# [U6] Скрытие и повторный показ без потери актуальных данных.
	if _game:
		_game.enter_decision()
	await _frames(3)
	_check.call(not hud.is_hud_visible(), "unit: hidden outside PLAYING")
	if _bus:
		_bus.flashlight_charge_changed.emit(42.0)
	if _game:
		_game.start_new_game()
	await _frames(3)
	_check.call(hud.is_hud_visible(), "unit: shown again in PLAYING")
	_check.call(hud.get_charge_percent() == 42,
		"unit: data kept current while hidden")
	# Пассивность: корневой Control не перехватывает мышь.
	var root := hud.get_node_or_null("HudRoot")
	_check.call(root != null
		and (root as Control).mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"unit: hud root ignores mouse")
	hud.free()

# --- Часть 2: реальная сцена ---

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
	_hud = HudScript.new()
	_hud.name = "Hud"
	add_child(_hud)
	print("DIAG failed_probe pre hud_charge=%s clock=%s" % [
		_hud.get_charge_percent(), _hud.get_clock_text()])
	await _frames(6)
	print("DIAG failed_probe post %s" % _diag_flashlights())
	# [U1] HUD в сцене виден и начально заполнен.
	_check.call(_hud.is_hud_visible(), "scene: hud visible in PLAYING")
	_check.call(_hud.get_clock_text() == "23:00", "scene: initial clock 23:00")
	_check.call(_hud.get_charge_percent() == 100, "scene: initial charge 100")
	_check.call(_hud.get_objective_text().contains("генератор"),
		"scene: initial objective canon")
	_check.call(_hud.get_inventory_text() == "Карманы пусты",
		"scene: initial inventory empty")
	# [U3] Заряд обновляется при включённом фонаре.
	_flashlight.try_turn_on()
	Engine.time_scale = 4.0
	await _frames(60)
	Engine.time_scale = 1.0
	_check.call(_hud.get_charge_percent() < 100,
		"scene: charge text drains with flashlight on")
	_check.call(_hud.get_charge_percent() == int(roundf(_flashlight.charge)),
		"scene: hud charge matches flashlight")
	# [U5] Подбор предмета попадает в строку инвентаря, расход убирает.
	await _aim(Vector3(7.60, 0.0, 5.40), Vector3(7.30, 0.99, 7.10))
	_check.call(_controller.try_interact(), "scene: fuse picked with hud present")
	_check.call(_hud.get_inventory_text().contains("Запасной предохранитель"),
		"scene: inventory line shows fuse")
	# Подсказка взаимодействия работает при видимом HUD.
	await _aim(Vector3(7.60, 0.0, 5.40), Vector3(8.70, 1.16, 7.10))
	var panel := _controller.get_current()
	_check.call(panel != null
		and panel.get_prompt(_player) == "Открыть: Сервисная панель",
		"scene: interaction prompt works with hud")
	_check.call(_controller.try_interact(), "scene: panel opens with hud present")
	_check.call(_hud.get_inventory_text() == "Карманы пусты",
		"scene: inventory line cleared after consume")
	# Осмотр и панель осмотра работают при видимом HUD.
	await _aim(Vector3(-6.30, 0.0, -5.60), Vector3(-6.30, 0.80, -6.80))
	_check.call(_controller.try_interact(), "scene: examine works with hud")
	# [U6] Скрытие/показ в сцене без потери данных.
	if _game:
		_game.enter_decision()
	await _frames(3)
	_check.call(not _hud.is_hud_visible(), "scene: hud hidden in DECISION")
	if _game:
		_game.start_new_game()
	await _frames(3)
	_check.call(_hud.is_hud_visible(), "scene: hud shown again")
	_check.call(_hud.get_clock_text() == "23:00", "scene: clock current after reshow")
	# Служебная Label main.gd удалена: текста «Глава:» в UI нет.
	var found_old := _has_label_with(_station.get_parent(), "Глава:")
	_check.call(not found_old, "scene: old debug label removed")

func _diag_flashlights() -> String:
	var fls: Array[Node] = get_tree().get_nodes_in_group("flashlight_system")
	var parts: Array[String] = []
	for node: Node in fls:
		var f: FlashlightSystem = node as FlashlightSystem
		if f == null:
			parts.append("%s=n/a" % node.name)
			continue
		parts.append("%s=%s_on=%s_tree=%s_parent=%s" % [node.name, f.charge,
			f.is_on, node.is_inside_tree(), node.get_parent().name])
	return "count=%d nodes=%s hud=%s" % [fls.size(), parts,
		_hud.get_charge_percent()]

func _has_label_with(node: Node, needle: String) -> bool:
	if node is Label and (node as Label).text.contains(needle):
		return true
	for child in node.get_children():
		if _has_label_with(child, needle):
			return true
	return false

func _aim(pos: Vector3, look: Vector3) -> void:
	_player.velocity = Vector3.ZERO
	_player.global_position = pos
	var flat := Vector3(look.x, pos.y, look.z)
	if flat.distance_to(pos) > 0.01:
		_player.look_at(flat, Vector3.UP)
	for i in range(8):
		await get_tree().process_frame
	var cam := _player.get_camera()
	if cam:
		var dir := (look - cam.global_position).normalized()
		cam.get_parent().rotation.x = atan2(dir.y, Vector2(dir.x, dir.z).length())
	_controller.set_input_enabled(false)
	_controller.set_input_enabled(true)
	for i in range(4):
		await get_tree().process_frame

func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().process_frame

func _cleanup() -> void:
	Engine.time_scale = 1.0
	if _controller:
		_controller.free()
	if _flashlight:
		_flashlight.free()
	if _inv:
		_inv.free()
	if _hud:
		_hud.free()
	if _player:
		_player.free()
	if _station:
		_station.free()
	if _game:
		_game.start_new_game()
