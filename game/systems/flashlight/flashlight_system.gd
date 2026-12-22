class_name FlashlightSystem
extends Node3D
## FlashlightSystem — фонарь с ограниченным зарядом (W1.5, GDD §4.3 / R-04).
## SpotLight3D на креплении FlashlightMount камеры игрока; заряд 0..100,
## расход пока включён и игра активна; батареи пополняют заряд.
##
## Контракты W1.1–W1.4 не меняются: используется готовый сигнал
## EventBus.flashlight_charge_changed и крепление PlayerController.
## Состояние сохраняется собственными get_state()/set_state() (не Game).
## Ядро Interaction и PlayerController не переписываются.

signal toggled(is_on: bool)

const GameScript := preload("res://autoload/game.gd")
const Config := preload("res://systems/flashlight/flashlight_config.gd")

@export var drain_per_second: float = Config.DRAIN_PER_SECOND

var charge: float = Config.INITIAL_CHARGE
var is_on: bool = false
var _light: SpotLight3D
var _player: PlayerController
var _last_emitted: float = -1.0

func _ready() -> void:
	add_to_group("flashlight_system")
	_build_light()
	_emit_charge()

func _build_light() -> void:
	_light = SpotLight3D.new()
	_light.name = "Spot"
	_light.spot_range = 16.0
	_light.shadow_blur = 1.65
	_light.shadow_opacity = 0.76
	_light.spot_angle = 38.0
	_light.spot_angle_attenuation = 1.65
	_light.light_energy = 1.85
	_light.light_color = Color(0.93, 0.93, 0.86)
	# RK-10 / V1: тени фонарика включаются только в Forward+ (реальный GPU);
	# в gl_compatibility (CI, llvmpipe) остаёмся без теней ради скорости софта.
	_light.shadow_enabled = RenderingServer.get_rendering_device() != null
	# Освещаем геометрию мира (визуальный слой 1): слои света и мешей совпадают.
	_light.layers = 1
	_light.visible = false
	add_child(_light)

## Подключение к игроку (крепление уже создано PlayerController).
func setup(player: PlayerController) -> void:
	_player = player

func get_light() -> SpotLight3D:
	return _light

func is_low() -> bool:
	return charge <= Config.LOW_CHARGE

# --- Управление ---

func toggle() -> bool:
	if is_on:
		turn_off()
		return true
	return try_turn_on()

func try_turn_on() -> bool:
	if is_on:
		return true
	if charge <= 0.0:
		return false
	is_on = true
	if _light:
		_light.visible = true
	toggled.emit(true)
	return true

func turn_off() -> void:
	if not is_on:
		return
	is_on = false
	if _light:
		_light.visible = false
	toggled.emit(false)

# --- Заряд ---

## Расход за delta секунд; при нуле фонарь гаснет. Чистая логика для тестов.
func apply_drain(delta: float) -> void:
	if not is_on:
		return
	_set_charge(charge - drain_per_second * delta)
	if charge <= 0.0:
		turn_off()

## Пополнение; возвращает фактически добавленный заряд (0 при полном).
func add_charge(amount: float) -> float:
	var before := charge
	_set_charge(charge + amount)
	return charge - before

func _set_charge(value: float) -> void:
	var clamped := clampf(value, 0.0, Config.MAX_CHARGE)
	if is_equal_approx(clamped, charge):
		return
	charge = clamped
	_emit_charge()

func _emit_charge() -> void:
	if is_equal_approx(charge, _last_emitted):
		return
	_last_emitted = charge
	var bus := get_node_or_null("/root/EventBus")
	if bus:
		bus.flashlight_charge_changed.emit(charge)

# --- Активность: расход и ввод только в активной игре ---

func _active_play() -> bool:
	if _player == null or not _player.active:
		return false
	var game := get_node_or_null("/root/Game")
	if game and game.state != GameScript.State.PLAYING:
		return false
	return not get_tree().paused

func _process(delta: float) -> void:
	if is_on and _active_play():
		apply_drain(delta)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("flashlight") and _active_play():
		toggle()
		get_viewport().set_input_as_handled()

# --- Собственное состояние для будущего SaveSystem (W4.2) ---

func get_state() -> Dictionary:
	return {"charge": charge, "is_on": is_on}

func set_state(data: Dictionary) -> void:
	is_on = false
	if _light:
		_light.visible = false
	_set_charge(float(data.get("charge", Config.INITIAL_CHARGE)))
	if bool(data.get("is_on", false)):
		try_turn_on()
