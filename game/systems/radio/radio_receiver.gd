extends Node3D
## RadioReceiver — мировой узел приёмника (W1.8, GDD §4.4): управление R (вкл/выкл)
## и T (следующая частота) ИСКЛЮЧИТЕЛЬНО в радиусе взаимодействия существующего
## Examinable radio_receiver (его позиция и get_interaction_distance(); отдельной
## системы дистанции нет). E не перехватывает: осмотр остаётся за Examinable (W1.4).
## Визуальная обратная связь (уточнение 2): Label3D-шкала с текущей частотой/статусом
## и блик подсветки ~0.5 c при каждом переключении.

const COLOR_CALM := Color(0.85, 0.90, 0.80)
const COLOR_BLINK := Color(1.0, 0.95, 0.55)

@export var target_id: String = "radio_receiver"

var _radio: Node
var _target: Node
var _dial: Label3D
var _blink: float = 0.0
var _last_on: bool = false
var _last_freq: float = -1.0

func _ready() -> void:
	_radio = get_node_or_null("/root/RadioSystem")
	_target = _find_target()
	_build_dial()
	_place_dial()
	_update_dial()

func _find_target() -> Node:
	for node: Node in get_tree().get_nodes_in_group("interactables"):
		if str(node.get("interactable_id")) == target_id:
			return node
	return null

func _build_dial() -> void:
	_dial = Label3D.new()
	_dial.name = "Dial"
	add_child(_dial)
	# Крупный кегль без теней: читаемость в software GL (риск §9 плана).
	_dial.font_size = 48
	_dial.modulate = COLOR_CALM
	_dial.pixel_size = 0.00112
	_dial.outline_size = 6

func _place_dial() -> void:
	if _dial == null or _target == null:
		return
	var point: Vector3 = _target.get_global_position()
	_dial.global_position = point + Vector3(0.0, -0.123, 0.30)
	_dial.rotation_degrees.x = -42.0

func _update_dial() -> void:
	if _dial == null or _radio == null:
		return
	if not _radio.is_on():
		_dial.text = "выкл"
	else:
		_dial.text = "%0.1f кГц" % float(_radio.get_frequency())

func _process(delta: float) -> void:
	# Шкала следит за состоянием RadioSystem целиком: авто-включение по главе
	# и любые внешние переключения тоже дают обновление и блик (обратная связь).
	if _radio != null and (_radio.is_on() != _last_on
			or not is_equal_approx(_radio.get_frequency(), _last_freq)):
		_last_on = _radio.is_on()
		_last_freq = _radio.get_frequency()
		_update_dial()
		_blink = 0.5
	if _target == null:
		_target = _find_target()
		if _target != null:
			_place_dial()
			_update_dial()
	if _blink > 0.0:
		_blink = maxf(0.0, _blink - delta)
		if _dial != null:
			_dial.modulate = COLOR_BLINK if _blink > 0.0 else COLOR_CALM

func _unhandled_input(event: InputEvent) -> void:
	# Вне радиуса приёмника управление радио полностью блокируется (уточнение 1).
	if _radio == null or not _in_range():
		return
	if event.is_action_pressed("radio"):
		_radio.toggle()
		_update_dial()
		_blink = 0.5
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("radio_tune"):
		if _radio.is_on():
			float(_radio.tune_next())
			_update_dial()
			_blink = 0.5
			get_viewport().set_input_as_handled()

## Радиус — механизм Examinable: его точка и его interaction_distance.
func _in_range() -> bool:
	if _target == null or not _target.has_method("get_interaction_distance"):
		return false
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return false
	var point: Vector3 = _target.get_global_position()
	var radius: float = float(_target.get_interaction_distance())
	return cam.global_position.distance_to(point) <= radius

func get_dial_text() -> String:
	if _dial == null:
		return ""
	return _dial.text

func is_blinking() -> bool:
	return _blink > 0.0
