extends Node
## Тесты FlashlightSystem (W1.5). Исполняются Godot в headless-раннере.
## Часть 1 — логика заряда: старт, вкл/выкл, расход по delta, кламп, авто-гашение,
##           пополнение, сигнал без дублей, собственное get_state/set_state.
## Часть 2 — батарея: одноразовый подбор, полный заряд (не расходуется),
##           частичное пополнение, отсутствие повторного начисления.
## Часть 3 — реальная сцена: крепление на камере, ввод F, расход и его
##           остановка в неактивных состояниях/паузе, подбор батареи лучом,
##           перекрытие луча стеной, регрессия взаимодействия.

const StationScene := preload("res://world/station.tscn")
const PlayerScene := preload("res://player/player_controller.tscn")
const FlashlightScript := preload("res://systems/flashlight/flashlight_system.gd")
const BatteryScript := preload("res://systems/flashlight/battery_pickup.gd")
const Config := preload("res://systems/flashlight/flashlight_config.gd")
const GameScript := preload("res://autoload/game.gd")

var _check: Callable
var _bus: Node
var _game: Node
var _charge_events: Array = []
var _station: Station
var _player: PlayerController
var _controller: InteractionController
var _flashlight: FlashlightSystem

func run(check: Callable) -> void:
	_check = check
	_bus = get_node_or_null("/root/EventBus")
	_game = get_node_or_null("/root/Game")
	if _game:
		_game.start_new_game()
	if _bus:
		_bus.flashlight_charge_changed.connect(_on_charge)
	_unit_tests()
	_battery_tests()
	await _integration_tests()
	_cleanup()

func _on_charge(percent: float) -> void:
	_charge_events.append(percent)

# --- Часть 1: логика заряда ---

func _unit_tests() -> void:
	_check.call(Config.INITIAL_CHARGE > 0.0 and Config.DRAIN_PER_SECOND > 0.0,
		"config: initial charge and drain positive")
	_check.call(Config.BATTERY_CHARGE > 0.0 and Config.MAX_CHARGE >= Config.INITIAL_CHARGE,
		"config: battery positive, max covers initial")
	var fl: FlashlightSystem = FlashlightScript.new()
	add_child(fl)
	_check.call(is_equal_approx(fl.charge, Config.INITIAL_CHARGE), "unit: initial charge")
	_check.call(not fl.is_on and not fl.get_light().visible, "unit: starts off, light hidden")
	_check.call(fl.try_turn_on() and fl.is_on, "unit: turn on")
	_check.call(fl.get_light().visible, "unit: light visible when on")
	fl.toggle()
	_check.call(not fl.is_on and not fl.get_light().visible, "unit: toggle off hides light")
	# Расход по delta.
	fl.try_turn_on()
	var c0 := fl.charge
	fl.apply_drain(10.0)
	_check.call(absf(fl.charge - (c0 - Config.DRAIN_PER_SECOND * 10.0)) < 0.01,
		"unit: drain proportional to delta")
	# Кламп и авто-гашение при нуле.
	fl.set_state({"charge": 0.5, "is_on": true})
	fl.apply_drain(10.0)
	_check.call(fl.charge == 0.0 and not fl.is_on, "unit: clamps at zero and auto-off")
	_check.call(not fl.get_light().visible, "unit: light hidden at zero")
	_check.call(not fl.try_turn_on(), "unit: cannot turn on at zero")
	# Пополнение: частичное с клампом и полное (0 добавлено).
	fl.set_state({"charge": 80.0, "is_on": false})
	var added := fl.add_charge(Config.BATTERY_CHARGE)
	_check.call(is_equal_approx(fl.charge, Config.MAX_CHARGE), "unit: recharge clamps to max")
	_check.call(added < Config.BATTERY_CHARGE, "unit: partial recharge returns actual amount")
	_check.call(fl.add_charge(Config.BATTERY_CHARGE) == 0.0, "unit: full charge adds nothing")
	# Ноль → пополнение → включение.
	fl.set_state({"charge": 0.0, "is_on": false})
	fl.add_charge(Config.BATTERY_CHARGE)
	_check.call(fl.try_turn_on(), "unit: turns on after recharge from zero")
	# Сигнал: эмитится при изменении, без дубля на том же значении.
	_charge_events.clear()
	fl.set_state({"charge": 60.0, "is_on": false})
	_check.call(_charge_events.size() >= 1 and is_equal_approx(_charge_events[-1], 60.0),
		"unit: charge signal emitted with percent")
	var n := _charge_events.size()
	fl.set_state({"charge": 60.0, "is_on": false})
	_check.call(_charge_events.size() == n, "unit: no duplicate signal at same value")
	# Собственное состояние: round-trip на новом экземпляре.
	fl.set_state({"charge": 37.5, "is_on": true})
	var snap := fl.get_state()
	var fl2: FlashlightSystem = FlashlightScript.new()
	add_child(fl2)
	fl2.set_state(snap)
	_check.call(is_equal_approx(fl2.charge, 37.5) and fl2.is_on, "unit: state round-trip")
	_check.call(fl2.get_light().visible, "unit: restored on-state shows light")
	fl2.free()
	fl.set_state({"charge": 0.0, "is_on": true})
	_check.call(not fl.is_on, "unit: restore on at zero stays off")
	fl.set_state({"charge": 10.0, "is_on": false})
	_check.call(fl.is_low(), "unit: low charge flag")
	fl.free()

# --- Часть 2: батарея ---

func _battery_tests() -> void:
	var fl: FlashlightSystem = FlashlightScript.new()
	add_child(fl)
	fl.set_state({"charge": 40.0, "is_on": false})
	var b: BatteryPickup = BatteryScript.new()
	b.interactable_id = "bat_test"
	add_child(b)
	_check.call(b is Interactable and b.is_in_group("interactables"), "battery: is interactable")
	_check.call(b.get_prompt(null).contains("Взять"), "battery: pickup prompt")
	_check.call(b.block_reason(null) == "", "battery: usable below full charge")
	_check.call(b.interact(null), "battery: pickup performs")
	_check.call(is_equal_approx(fl.charge, 40.0 + Config.BATTERY_CHARGE),
		"battery: recharges flashlight")
	_check.call(b.is_taken() and not b.enabled and not b.visible, "battery: consumed once")
	var after := fl.charge
	_check.call(not b.interact(null), "battery: repeat pickup refused")
	_check.call(is_equal_approx(fl.charge, after), "battery: no double grant")
	# Полный заряд: батарея не расходуется.
	fl.set_state({"charge": Config.MAX_CHARGE, "is_on": false})
	var b2: BatteryPickup = BatteryScript.new()
	b2.interactable_id = "bat_full"
	add_child(b2)
	_check.call(b2.block_reason(null) == "Заряд полон", "battery: full charge blocks pickup")
	_check.call(not b2.interact(null) and not b2.is_taken(), "battery: not consumed at full")
	# Частичное пополнение до максимума.
	fl.set_state({"charge": 80.0, "is_on": false})
	var b3: BatteryPickup = BatteryScript.new()
	b3.interactable_id = "bat_partial"
	add_child(b3)
	_check.call(b3.interact(null) and is_equal_approx(fl.charge, Config.MAX_CHARGE),
		"battery: partial recharge to max")
	b.free()
	b2.free()
	b3.free()
	fl.free()

# --- Часть 3: реальная сцена ---

func _integration_tests() -> void:
	_station = StationScene.instantiate()
	add_child(_station)
	_player = PlayerScene.instantiate()
	add_child(_player)
	_player.set_active(true)
	_controller = InteractionController.new()
	add_child(_controller)
	_controller.setup(_player)
	_flashlight = FlashlightScript.new()
	_flashlight.name = "Flashlight"
	_player.get_flashlight_mount().add_child(_flashlight)
	_flashlight.setup(_player)
	_check.call(_player.get_flashlight_mount().get_node("Flashlight") == _flashlight,
		"scene: flashlight mounted on camera")
	_check.call(_flashlight.get_light() != null and (_flashlight.get_light().light_mask & 1) == 1,
		"scene: spotlight illuminates world layer")
	# Ввод F включает и выключает (реальная клавиша из InputDefaults).
	_check.call(not _flashlight.is_on, "scene: starts off")
	await _press_f()
	_check.call(_flashlight.is_on, "scene: F turns on")
	await _press_f()
	_check.call(not _flashlight.is_on, "scene: F turns off")
	# Расход в активной игре.
	Engine.time_scale = 4.0
	_flashlight.try_turn_on()
	var c0 := _flashlight.charge
	await _pframes(60)
	_check.call(_flashlight.charge < c0, "scene: charge drains while active")
	# Нет расхода, когда игрок неактивен (панель осмотра/курсор).
	_player.set_active(false)
	var c1 := _flashlight.charge
	await _pframes(30)
	_check.call(is_equal_approx(_flashlight.charge, c1), "scene: no drain when player inactive")
	_player.set_active(true)
	# Нет расхода в неигровом состоянии (DECISION).
	if _game:
		_game.enter_decision()
	var c2 := _flashlight.charge
	await _pframes(30)
	_check.call(is_equal_approx(_flashlight.charge, c2), "scene: no drain outside PLAYING")
	if _game:
		_game.start_new_game()
	# Нет расхода на паузе.
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	var c3 := _flashlight.charge
	await _pframes(20)
	_check.call(is_equal_approx(_flashlight.charge, c3), "scene: no drain while paused")
	get_tree().paused = false
	# Нет расхода при выключенном фонаре.
	_flashlight.turn_off()
	var c4 := _flashlight.charge
	await _pframes(20)
	_check.call(is_equal_approx(_flashlight.charge, c4), "scene: no drain when off")
	Engine.time_scale = 1.0
	# Подбор батареи лучом из камеры (реальный путь E).
	_flashlight.set_state({"charge": 40.0, "is_on": false})
	await _aim(Vector3(-1.60, 0.0, 5.50), Vector3(-1.60, 0.55, 6.60))
	var target := _controller.get_current()
	_check.call(target != null and target.interactable_id == "battery_vestibule",
		"scene: ray finds battery")
	_check.call(_controller.try_interact(), "scene: E picks battery")
	_check.call(is_equal_approx(_flashlight.charge, 40.0 + Config.BATTERY_CHARGE),
		"scene: battery recharges via interaction")
	# Луч по-прежнему перекрывается стеной при включённом фонаре.
	_flashlight.try_turn_on()
	await _aim(Vector3(4.50, 0.0, 0.30), Vector3(4.50, 1.20, -1.40))
	_check.call(_controller.get_current() == null, "scene: wall still blocks ray with light on")
	# Регрессия: дверь открывается при наличии фонаря.
	await _aim(Vector3(-7.40, 0.0, 0.30), Vector3(-7.40, 1.20, -1.40))
	_check.call(_controller.try_interact(), "scene: door still opens with flashlight present")

func _press_f() -> void:
	var down := InputEventKey.new()
	down.physical_keycode = KEY_F
	down.pressed = true
	Input.parse_input_event(down)
	Input.flush_buffered_events()
	await _pframes(2)
	var up := InputEventKey.new()
	up.physical_keycode = KEY_F
	up.pressed = false
	Input.parse_input_event(up)
	Input.flush_buffered_events()
	await _pframes(2)

func _aim(pos: Vector3, look: Vector3) -> void:
	_player.velocity = Vector3.ZERO
	_player.global_position = pos
	var flat := Vector3(look.x, pos.y, look.z)
	if flat.distance_to(pos) > 0.01:
		_player.look_at(flat, Vector3.UP)
	await _pframes(8)
	var cam := _player.get_camera()
	if cam:
		var dir := (look - cam.global_position).normalized()
		cam.get_parent().rotation.x = atan2(dir.y, Vector2(dir.x, dir.z).length())
	_controller.set_input_enabled(false)
	_controller.set_input_enabled(true)
	await _pframes(4)

func _pframes(n: int) -> void:
	for i in range(n):
		await get_tree().process_frame

func _cleanup() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	if _controller:
		_controller.free()
	if _player:
		_player.free()
	if _station:
		_station.free()
	if _bus:
		_bus.flashlight_charge_changed.disconnect(_on_charge)
	if _game:
		_game.start_new_game()
