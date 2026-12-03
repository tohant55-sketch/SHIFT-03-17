class_name Door
extends Interactable
## Door — дверь с тремя состояниями: закрыта, открыта, заблокирована (W1.4).
## Полотно реально поворачивается вокруг петли и несёт коллизию: закрытая
## дверь не пропускает игрока, открытая — освобождает проём.
##
## Сюжетное ограничение архива: `unlock_at_clock = "04:00"` — до этой главы
## дверь заперта, в 04:00 отпирается по сигналу EventBus.chapter_changed (GDD §3.2).

enum DoorState { CLOSED, OPEN, LOCKED }

## Смена начинается в 23:00 и переходит через полночь (GDD §3.1):
## 04:00 — это конец смены, а не «раньше 23:00».
const SHIFT_START_MIN := 23 * 60

const STATE_NAMES := {
	DoorState.CLOSED: "closed",
	DoorState.OPEN: "open",
	DoorState.LOCKED: "locked",
}

@export var width: float = 1.2
@export var height: float = 2.15
@export var along_x: bool = true
@export var hinge_left: bool = true
## Открытие внутрь помещения (знак нормали прохода).
@export var swing_sign: float = 1.0
@export var open_angle_deg: float = 95.0
@export var swing_speed_deg: float = 190.0
## Сюжетный замок: отпирается, когда часы главы достигнут этого времени.
@export var unlock_at_clock: String = ""
@export var start_open: bool = false

var state: DoorState = DoorState.CLOSED
var doorway: Doorway
var _hinge: Node3D
var _leaf_body: StaticBody3D
var _leaf_mesh: MeshInstance3D
var _angle: float = 0.0
var _target_angle: float = 0.0
var _built: bool = false

func _ready() -> void:
	super()
	build()

## Сборка полотна. Вызывается и из _ready, и явно при генерации станции.
func build() -> void:
	if _built:
		return
	_built = true
	display_name = display_name if display_name != "Объект" else "Дверь"
	action_verb = "Открыть"
	_hinge = Node3D.new()
	_hinge.name = "Hinge"
	# Петля стоит у края проёма, полотно перекрывает проём от петли.
	var hinge_off := width * 0.5 * (-1.0 if hinge_left else 1.0)
	_hinge.position = Vector3(hinge_off, 0, 0) if along_x else Vector3(0, 0, hinge_off)
	add_child(_hinge)
	_leaf_body = StaticBody3D.new()
	_leaf_body.name = "Leaf"
	_leaf_body.collision_layer = 1
	_leaf_body.collision_mask = 0
	_hinge.add_child(_leaf_body)
	var size := Vector3(width, height, 0.07) if along_x else Vector3(0.07, height, width)
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = _leaf_offset()
	_leaf_body.add_child(cs)
	_leaf_mesh = MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	_leaf_mesh.mesh = mesh
	_leaf_mesh.position = _leaf_offset()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.28, 0.29, 0.31)
	mat.roughness = 0.85
	mat.metallic = 0.25
	_leaf_mesh.material_override = mat
	_leaf_body.add_child(_leaf_mesh)
	# Ручка — читаемая деталь и ориентир стороны петли.
	var handle := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(0.10, 0.05, 0.05) if along_x else Vector3(0.05, 0.05, 0.10)
	handle.mesh = hm
	handle.material_override = mat
	var hp := _leaf_offset()
	hp.y = 1.05
	if along_x:
		hp.x += width * 0.36 * (1.0 if hinge_left else -1.0)
		hp.z += 0.06
	else:
		hp.z += width * 0.36 * (1.0 if hinge_left else -1.0)
		hp.x += 0.06
	handle.position = hp
	_leaf_body.add_child(handle)
	# Область наведения перекрывает проём целиком.
	var area := CollisionShape3D.new()
	var ash := BoxShape3D.new()
	ash.size = Vector3(width, height, 0.34) if along_x else Vector3(0.34, height, width)
	area.shape = ash
	area.position = Vector3(0, height * 0.5, 0)
	add_child(area)
	if doorway:
		doorway.leaf = _leaf_body
	if locked or unlock_at_clock != "":
		state = DoorState.LOCKED
		locked = true
	elif start_open:
		state = DoorState.OPEN
		_angle = _open_angle()
		_target_angle = _angle
	else:
		state = DoorState.CLOSED
	_hinge.rotation.y = _angle
	_subscribe_clock()
	_emit_state()

func _leaf_offset() -> Vector3:
	var off := width * 0.5 * (1.0 if hinge_left else -1.0)
	return Vector3(off, height * 0.5, 0) if along_x else Vector3(0, height * 0.5, off)

func _open_angle() -> float:
	var side := 1.0 if hinge_left else -1.0
	return deg_to_rad(open_angle_deg) * side * swing_sign

func get_interaction_point() -> Vector3:
	return global_position + Vector3(0, height * 0.5, 0)

func get_state_name() -> String:
	return STATE_NAMES[state]

func is_open() -> bool:
	return state == DoorState.OPEN

func get_prompt(actor: Node3D) -> String:
	var reason := block_reason(actor)
	if reason != "":
		return reason
	return "Закрыть дверь" if is_open() else "Открыть дверь"

func _perform(_actor: Node3D) -> bool:
	if is_open():
		close()
	else:
		open()
	return true

## Идемпотентность: повторный вызов в том же состоянии не дублирует событие.
func open() -> void:
	if state != DoorState.CLOSED:
		return
	state = DoorState.OPEN
	_target_angle = _open_angle()
	_emit_state()

func close() -> void:
	if state != DoorState.OPEN:
		return
	state = DoorState.CLOSED
	_target_angle = 0.0
	_emit_state()

func lock(reason: String = "Заперто") -> void:
	locked = true
	lock_reason = reason
	state = DoorState.LOCKED
	_target_angle = 0.0
	if doorway:
		doorway.locked = true
	_emit_state()

func unlock() -> void:
	locked = false
	state = DoorState.CLOSED
	if doorway:
		doorway.locked = false
	_emit_state()

func _process(delta: float) -> void:
	if is_equal_approx(_angle, _target_angle):
		return
	_angle = move_toward(_angle, _target_angle, deg_to_rad(swing_speed_deg) * delta)
	if _hinge:
		_hinge.rotation.y = _angle

## Мгновенная установка (для тестов и скриптовых сцен, без анимации).
func set_open_immediate(value: bool) -> void:
	if state == DoorState.LOCKED:
		return
	var new_state: DoorState = DoorState.OPEN if value else DoorState.CLOSED
	var changed := state != new_state
	state = new_state
	_target_angle = _open_angle() if value else 0.0
	_angle = _target_angle
	if _hinge:
		_hinge.rotation.y = _angle
	if changed:
		_emit_state()

func _emit_state() -> void:
	var bus := get_node_or_null("/root/EventBus")
	if bus:
		bus.door_state_changed.emit(interactable_id, get_state_name())
	state_changed.emit(get_state_name())

# --- Сюжетный замок архива ---

func _subscribe_clock() -> void:
	if unlock_at_clock == "":
		return
	var bus := get_node_or_null("/root/EventBus")
	if bus and not bus.chapter_changed.is_connected(_on_chapter_changed):
		bus.chapter_changed.connect(_on_chapter_changed)
	var game := get_node_or_null("/root/Game")
	if game and game.get("chapter") != null:
		var chapter := String(game.chapter)
		var table: Dictionary = game.CHAPTER_CLOCK
		_on_chapter_changed(chapter, String(table.get(chapter, "")))

func _on_chapter_changed(_chapter_id: String, clock: String) -> void:
	if unlock_at_clock == "" or state != DoorState.LOCKED:
		return
	var now := _shift_minutes(clock)
	var gate := _shift_minutes(unlock_at_clock)
	if now >= 0 and gate >= 0 and now >= gate:
		unlock()

static func _minutes(clock: String) -> int:
	var parts := clock.split(":")
	if parts.size() != 2:
		return -1
	return int(parts[0]) * 60 + int(parts[1])

## Минуты от начала смены (23:00) с переносом через полночь.
static func _shift_minutes(clock: String) -> int:
	var m := _minutes(clock)
	if m < 0:
		return -1
	return (m - SHIFT_START_MIN + 1440) % 1440
