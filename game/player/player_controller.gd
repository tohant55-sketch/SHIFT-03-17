class_name PlayerController
extends CharacterBody3D
## PlayerController — управление персонажем от первого лица (W1.2, GDD §4.1).
## Тело вращается только по yaw; узел Head — по pitch (с ограничением).
## Движение: move_and_slide + move_toward (кадронезависимое ускорение/замедление).
## Хуки для будущих систем: фонарь (FlashlightMount), взаимодействие (InteractionRay),
## инвентарь (сигналы stance/sprint + get_camera). См. docs/ARCHITECTURE.md.

signal stance_changed(is_crouching: bool)
signal sprint_changed(is_sprinting: bool)

enum MoveState { IDLE, WALKING, RUNNING, CROUCHING, AIRBORNE }

const EYE_FROM_TOP := 0.15          # отступ камеры от макушки капсулы, м
const MOUSE_SCALE := 0.001          # масштаб сырого движения мыши → радианы

@export_group("Movement")
@export var walk_speed: float = 3.2
@export var run_speed: float = 5.6
@export var crouch_speed: float = 1.6
@export var acceleration: float = 22.0
@export var deceleration: float = 26.0
@export var gravity: float = 20.0

@export_group("Crouch")
@export var stand_height: float = 1.8
@export var crouch_height: float = 1.0
@export var crouch_blend_speed: float = 8.0   # скорость смены высоты, м/с
@export var capsule_radius: float = 0.35

@export_group("Camera")
@export var mouse_sensitivity: float = 2.0    # множитель; правится SettingsSystem (W4.5)
@export var pitch_limit_degrees: float = 89.0
@export var invert_y: bool = false

var active: bool = false
var crouching: bool = false
var sprinting: bool = false

var _focused: bool = true
var _pitch: float = 0.0
var _current_height: float = 1.8
var _collision: CollisionShape3D
var _capsule: CapsuleShape3D
var _head: Node3D
var _camera: Camera3D
var _flashlight_mount: Node3D
var _interaction_ray: RayCast3D
var _ceiling_check: RayCast3D

func _ready() -> void:
	_current_height = stand_height
	_build_rig()
	_apply_height(_current_height)
	process_mode = Node.PROCESS_MODE_PAUSABLE

func _build_rig() -> void:
	if _collision != null:
		return
	_capsule = CapsuleShape3D.new()
	_capsule.radius = capsule_radius
	_capsule.height = stand_height
	_collision = CollisionShape3D.new()
	_collision.shape = _capsule
	add_child(_collision)

	_head = Node3D.new()
	_head.name = "Head"
	add_child(_head)

	_camera = Camera3D.new()
	_camera.name = "Camera3D"
	_camera.fov = 75.0
	_head.add_child(_camera)
	_camera.make_current()

	_flashlight_mount = Node3D.new()
	_flashlight_mount.name = "FlashlightMount"
	_camera.add_child(_flashlight_mount)

	_interaction_ray = RayCast3D.new()
	_interaction_ray.name = "InteractionRay"
	_interaction_ray.target_position = Vector3(0, 0, -2.5)
	_interaction_ray.enabled = false          # включит InteractionSystem (W1.4)
	_camera.add_child(_interaction_ray)

	_ceiling_check = RayCast3D.new()
	_ceiling_check.name = "CeilingCheck"
	_ceiling_check.target_position = Vector3(0, stand_height - crouch_height + 0.1, 0)
	_ceiling_check.enabled = true
	add_child(_ceiling_check)

func _physics_process(delta: float) -> void:
	var can_act := active and _focused
	var input_dir := Vector2.ZERO
	if can_act:
		input_dir = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var want_crouch := can_act and Input.is_action_pressed("crouch")
	_update_crouch(delta, want_crouch)
	var want_sprint := can_act and Input.is_action_pressed("run") \
		and not crouching and input_dir.length() > 0.1
	_set_sprinting(want_sprint)
	velocity = step_velocity(velocity, input_dir, sprinting, crouching, delta, is_on_floor())
	move_and_slide()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and active and _focused:
		apply_mouse_look(event.screen_relative)

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			_focused = false
		NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_WM_WINDOW_FOCUS_IN:
			_focused = true

# --- Чистые/тестируемые функции движения ---

## Выбирает целевую скорость по режиму (присед имеет приоритет над бегом).
func target_speed(is_sprinting: bool, is_crouching: bool) -> float:
	if is_crouching:
		return crouch_speed
	if is_sprinting:
		return run_speed
	return walk_speed

## Кадронезависимый шаг скорости: горизонталь через move_toward, вертикаль — гравитация.
func step_velocity(
	current: Vector3, input_dir: Vector2, is_sprinting: bool,
	is_crouching: bool, delta: float, on_floor: bool
) -> Vector3:
	var wish := basis * Vector3(input_dir.x, 0.0, input_dir.y)
	wish.y = 0.0
	if wish.length() > 1.0:
		wish = wish.normalized()
	var speed := target_speed(is_sprinting, is_crouching)
	var target_h := wish * speed
	var rate := acceleration if wish.length() > 0.001 else deceleration
	var current_h := Vector3(current.x, 0.0, current.z)
	var new_h := current_h.move_toward(target_h, rate * delta)
	var vy := current.y
	if on_floor:
		if vy < 0.0:
			vy = 0.0
	else:
		vy -= gravity * delta
	return Vector3(new_h.x, vy, new_h.z)

## Ограничивает тангаж (радианы) симметричным лимитом (градусы).
static func clamp_pitch(pitch_rad: float, limit_degrees: float) -> float:
	var limit := deg_to_rad(absf(limit_degrees))
	return clampf(pitch_rad, -limit, limit)

## Решение о приседе: встать можно только при наличии места над головой.
static func resolve_crouch(want_crouch: bool, has_headroom: bool) -> bool:
	if want_crouch:
		return true
	return not has_headroom

# --- Камера ---

func apply_mouse_look(relative: Vector2) -> void:
	if not active or not _focused:
		return
	var sens := mouse_sensitivity * MOUSE_SCALE
	rotate_y(-relative.x * sens)
	var dy := relative.y * sens
	if invert_y:
		dy = -dy
	_pitch = clamp_pitch(_pitch - dy, pitch_limit_degrees)
	if _head:
		_head.rotation.x = _pitch

func set_mouse_sensitivity(value: float) -> void:
	mouse_sensitivity = clampf(value, 0.1, 20.0)

# --- Присед / высота ---

func _update_crouch(delta: float, want_crouch: bool) -> void:
	var headroom := _current_height >= stand_height or _has_headroom()
	var next_crouch := resolve_crouch(want_crouch, headroom)
	_set_crouching(next_crouch)
	var target_h := crouch_height if crouching else stand_height
	_current_height = move_toward(_current_height, target_h, crouch_blend_speed * delta)
	_apply_height(_current_height)

func _has_headroom() -> bool:
	if _ceiling_check == null:
		return true
	_ceiling_check.position.y = _current_height - 0.01
	_ceiling_check.target_position.y = maxf(0.01, stand_height - _current_height + 0.015)
	_ceiling_check.force_raycast_update()
	return not _ceiling_check.is_colliding()

func _apply_height(height: float) -> void:
	if _capsule:
		_capsule.height = maxf(height, capsule_radius * 2.0)
	if _collision:
		_collision.position.y = height * 0.5
	if _head:
		_head.position.y = height - EYE_FROM_TOP

func _set_crouching(value: bool) -> void:
	if crouching == value:
		return
	crouching = value
	stance_changed.emit(crouching)

func _set_sprinting(value: bool) -> void:
	if sprinting == value:
		return
	sprinting = value
	sprint_changed.emit(sprinting)

# --- Активация / фокус / интеграция ---

func set_active(value: bool) -> void:
	active = value
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if value else Input.MOUSE_MODE_VISIBLE

func get_camera() -> Camera3D:
	return _camera

func get_flashlight_mount() -> Node3D:
	return _flashlight_mount

func get_interaction_ray() -> RayCast3D:
	return _interaction_ray

func get_move_state() -> MoveState:
	if not is_on_floor():
		return MoveState.AIRBORNE
	if crouching:
		return MoveState.CROUCHING
	var h := Vector2(velocity.x, velocity.z).length()
	if h < 0.1:
		return MoveState.IDLE
	return MoveState.RUNNING if sprinting else MoveState.WALKING

func get_eye_height() -> float:
	return _current_height - EYE_FROM_TOP
