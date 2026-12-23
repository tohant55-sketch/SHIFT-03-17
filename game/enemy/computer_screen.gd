class_name ComputerScreen
extends Node3D
## ComputerScreen — сообщение на экране существующего монитора (W3.2).
## GDD §6.2 п.4 «На экране компьютера появляется неизвестное сообщение» и §3.2 п.1
## (компьютер в главной комнате). Монитор в мире уже существует (W1.3,
## radio_room.gd::_operator_desk: корпус (-7.20, 1.02, -7.10), экран
## (-7.20, 1.04, -6.87), материал "screen" с эмиссией) — геометрия и материалы
## мира НЕ меняются: Label3D становится дочерним узлом найденного по группе
## экрана, поэтому рассинхрон координат невозможен (находка F18, решение D-4).
##
## Текст принят пользователем (B-7 time_0317): только каноническое время смены
## (GDD §2.3 ч.3, §8.3). Новых документов, находок, записей журнала и сюжетных
## строк не создаётся: Label3D — не Interactable, document_id не появляется.

const GROUP := "computer_screen"
## Локальное смещение от центра экрана (у PropKit.monitor лицевая грань на −0.01 по Z).
const LABEL_OFFSET := Vector3(0.0, 0.0, -0.016)
## Зелёный монохром старого терминала — согласуется с эмиссией материала screen
## (0.16, 0.42, 0.40).
const TEXT_COLOR := Color(0.62, 0.95, 0.86, 1.0)
const OUTLINE_COLOR := Color(0.05, 0.18, 0.16, 1.0)

var _label: Label3D
var _host: Node3D
var _alpha: float = 0.0
var _shown: bool = false


func _ready() -> void:
	_build_label()
	visible = false
	process_mode = Node.PROCESS_MODE_PAUSABLE


func _build_label() -> void:
	_label = Label3D.new()
	_label.name = "ScreenText"
	# Прецедент проекта — Label3D-шкала приёмника (radio_receiver.gd::_build_dial):
	# крупный кегль, малый pixel_size, читаемость в software GL (CI-скриншоты W1.8).
	# §10.3: pixel_size 0.004. Кегль 36 подобран под габариты экрана мира
	# (PropKit.monitor 0.40 × 0.30 м, radio_room.gd::_operator_desk): строка «03:17»
	# занимает ~0.36 × 0.10 м и целиком лежит в плоскости экрана.
	_label.font_size = 36
	_label.pixel_size = 0.004
	_label.modulate = TEXT_COLOR
	_label.outline_size = 6
	_label.outline_modulate = OUTLINE_COLOR
	_label.shaded = false
	_label.double_sided = true
	_label.no_depth_test = false
	_label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	_label.fixed_size = false
	_label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	_label.rotation.y = PI
	_label.text = ""
	add_child(_label)


## Привязка к реальному экрану мира. Возвращает false, если узел группы не найден:
## директор тогда не запускает событие (исход expired), а не рисует текст «в воздухе».
func attach(host: Node3D) -> bool:
	if host == null or not is_instance_valid(host) or not host.is_inside_tree():
		return false
	_host = host
	var parent := get_parent()
	if parent == null:
		# Первый показ: узел становится дочерним экрану, координаты локальные.
		host.add_child(self)
	elif parent != host:
		# Родитель сменился (пересборка зоны) — переносим без сохранения
		# глобальной трансформации: привязка всегда к центру экрана.
		reparent(host, false)
	position = LABEL_OFFSET
	return true


func get_host() -> Node3D:
	return _host


func is_attached() -> bool:
	return _host != null and is_instance_valid(_host)


## Показ сообщения. lines — из данных (manifest.lines); для W3.2 это ["03:17"].
func show_message(lines: Array) -> void:
	var text := ""
	for line: Variant in lines:
		if text != "":
			text += "\n"
		text += str(line)
	if _label:
		_label.text = text
	_shown = true
	visible = true
	set_alpha(0.0)


func set_alpha(value: float) -> void:
	_alpha = clampf(value, 0.0, 1.0)
	if _label:
		_label.modulate = Color(TEXT_COLOR.r, TEXT_COLOR.g, TEXT_COLOR.b, _alpha)
	if _shown and _alpha <= 0.02:
		visible = false
	elif _shown:
		visible = true


func get_alpha() -> float:
	return _alpha


func hide_now() -> void:
	_shown = false
	visible = false
	set_alpha(0.0)
	if _label:
		_label.text = ""


func is_text_visible() -> bool:
	return _shown and visible and _alpha > 0.02 and _label != null and _label.text != ""


func get_text() -> String:
	return _label.text if _label != null else ""


func is_shown() -> bool:
	return _shown
