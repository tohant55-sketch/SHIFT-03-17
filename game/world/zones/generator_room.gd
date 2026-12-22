extends Node3D
const Fuse := preload("res://systems/inventory/item_pickup.gd")
const PanelScript := preload("res://interaction/service_panel.gd")
const PuzzleScript := preload("res://puzzles/puzzle_power.gd")
const BoardScript := preload("res://interaction/switchboard_panel.gd")
## GeneratorRoom — генераторная и мастерская (GDD §3.2 п.2 «Техническое помещение», W1.3).
## Промышленный объём: потолок 3.8 м, агрегат, щит, топливопроводы, верстак.
## Головоломка питания (W2.4) получит здесь опорные точки.

const Kit := preload("res://world/blockout_kit.gd")
const Factory := preload("res://interaction/interactable_factory.gd")
const Battery := preload("res://systems/flashlight/battery_pickup.gd")

var _mats: StationMaterials
var _body: StaticBody3D
var _lights: Array = []

func build(mats: StationMaterials) -> void:
	_mats = mats
	_body = StaticBody3D.new()
	_body.name = "GeneratorBody"
	_body.collision_layer = 1
	_body.collision_mask = 0
	add_child(_body)
	Battery.spawn(self, Vector3(10.40, 0.99, -7.10), "battery_generator")
	_genset()
	_lamps()
	_switchboard()
	_pipes()
	_workshop()
	_power_puzzle()

func _genset() -> void:
	var p := Vector3(7.60, 0.0, -5.20)
	# Бетонное основание и корпус агрегата.
	Kit.box(self, _body, Vector3(4.20, 0.25, 2.60), p + Vector3(0, 0.125, 0),
		_mats.get_mat("floor_concrete"))
	Kit.box(self, _body, Vector3(3.40, 1.60, 2.00), p + Vector3(0, 1.05, 0),
		_mats.get_mat("metal_painted"))
	# Табличка агрегата — на южной грани корпуса, со стороны прохода (W3.1).
	# Прежняя позиция на крыше (y 1.95) была физически недостижима лучом
	# взаимодействия: корпус (y до 1.85, z -6.20…-4.20) перекрывал луч с любой
	# точки пола в пределах дальности 2.5 м (interaction_controller.gd:112-116),
	# а встать на основание высотой 0.25 м игрок не может — прыжка и step-up в
	# player_controller.gd нет. Следствие: examined:doc_genset недостижим →
	# beat_part1 не подтверждается → вся прогрессия 23:00 → 04:00 блокировалась.
	# id, заголовок, канонический текст и doc_id сохранены без изменений.
	Factory.examinable(self, p + Vector3(0, 1.35, 1.04), Vector3(1.20, 0.30, 0.08),
		Color(0.30, 0.33, 0.34), "genset_plate", "Табличка агрегата",
		"Дизель-генератор АД-30. Последний запуск — 02:14.\n"
		+ "Ниже нацарапано: «топлива до утра».", "doc_genset")
	Kit.box(self, _body, Vector3(1.00, 0.70, 1.20), p + Vector3(-2.10, 0.60, 0),
		_mats.get_mat("metal_dark"))
	# Выхлоп вверх к крыше.
	Kit.decor(self, Vector3(0.26, 2.10, 0.26), p + Vector3(1.20, 2.90, -0.5),
		_mats.get_mat("metal_dark"))
	# Предупреждающая разметка вокруг агрегата.
	for d: Vector3 in [Vector3(0, 0.02, 1.65), Vector3(0, 0.02, -1.65)]:
		Kit.decor(self, Vector3(4.60, 0.02, 0.18), p + d, _mats.get_mat("hazard"))

func _switchboard() -> void:
	# Электрощит — цель головоломки восстановления питания.
	Kit.box(self, _body, Vector3(1.80, 2.00, 0.35), Vector3(2.40, 1.10, -7.20),
		_mats.get_mat("metal_dark"))
	Kit.decor(self, Vector3(1.50, 1.60, 0.04), Vector3(2.40, 1.15, -7.01),
		_mats.get_mat("metal"))
	for i in range(3):
		Kit.decor(self, Vector3(0.16, 0.22, 0.06),
			Vector3(1.95 + float(i) * 0.45, 1.35, -6.98), _mats.get_mat("hazard"))
	# Главный рубильник: реально гасит и зажигает свет генераторной.
	Factory.power_switch(self, Vector3(2.40, 1.30, -6.92), "main_breaker",
		"Главный рубильник", _room_lights(), "power_restored", true)
	# Запасные батареи на стеллаже.
	Kit.box(self, _body, Vector3(1.40, 0.90, 0.50), Vector3(10.40, 0.45, -7.10),
		_mats.get_mat("metal"))
	for i in range(3):
		Kit.box(self, _body, Vector3(0.28, 0.24, 0.30),
			Vector3(9.95 + float(i) * 0.42, 1.02, -7.10), _mats.get_mat("trim_dark"))

func _pipes() -> void:
	# V2: трубы — цилиндры с фланцами вместо квадратных коробов.
	var mat := _mats.get_mat("metal")
	Kit.pipe(self, Vector3(1.40, 3.30, -7.30), Vector3(11.40, 3.30, -7.30), 0.10, mat)
	Kit.pipe(self, Vector3(11.30, 3.30, -7.40), Vector3(11.30, 3.30, -1.80), 0.10, mat)
	for x: float in [3.0, 6.4, 9.8]:
		Kit.pipe(self, Vector3(x, 3.30, -7.30), Vector3(x, 3.82, -7.30), 0.06,
			_mats.get_mat("metal_dark"))
		Kit.decor(self, Vector3(0.24, 0.06, 0.24), Vector3(x, 3.42, -7.30),
			_mats.get_mat("metal_dark"))
	Kit.pipe(self, Vector3(11.30, 0.30, -2.10), Vector3(11.30, 3.30, -2.10), 0.11, mat)

func _workshop() -> void:
	# W1.6: запасной предохранитель (GDD §5.1) и техническая панель с гейтом
	# предмета. Панель не сюжетная дверь: не входит в DOORWAYS, без флагов.
	Fuse.spawn(self, Vector3(7.30, 0.99, 7.10), "pickup_spare_fuse", "spare_fuse")
	var panel := PanelScript.new()
	panel.name = "workshop_panel"
	panel.interactable_id = "workshop_panel"
	panel.position = Vector3(8.70, 1.16, 7.10)
	add_child(panel)
	# Мастерская (юго-восток) — часть зоны генераторной.
	Kit.box(self, _body, Vector3(3.60, 0.08, 0.80), Vector3(7.60, 0.90, 7.10),
		_mats.get_mat("wood"))
	for x: float in [6.00, 9.20]:
		Kit.box(self, _body, Vector3(0.10, 0.86, 0.70), Vector3(x, 0.43, 7.10),
			_mats.get_mat("metal_dark"))
	Kit.box(self, _body, Vector3(0.60, 0.30, 0.40), Vector3(6.60, 1.09, 7.10),
		_mats.get_mat("metal"))
	# Стеллажи вдоль восточной стены. Второй стеллаж отнесён от служебного
	# выхода (проём z 3.9–5.1): прежняя позиция z=5.0 перекрывала проход.
	for z: float in [2.60, 6.60]:
		Kit.box(self, _body, Vector3(0.60, 2.00, 1.80), Vector3(11.20, 1.0, z),
			_mats.get_mat("metal"))
		for i in range(3):
			Kit.decor(self, Vector3(0.56, 0.05, 1.70),
				Vector3(11.20, 0.55 + float(i) * 0.6, z), _mats.get_mat("metal_dark"))
	Kit.box(self, _body, Vector3(1.20, 0.80, 1.00), Vector3(4.60, 0.40, 3.00),
		_mats.get_mat("wood"))

## Головоломка питания (W2.4): PuzzlePower + панель щита; лампы зоны
## синхронизируются по флагу сюжетного блекаута (W3.1) и по
## power_state_changed(true) (глобальное освещение — W3.6).
func _power_puzzle() -> void:
	var pz := PuzzleScript.new()
	pz.name = "PuzzlePower"
	add_child(pz)
	var bp := BoardScript.new()
	bp.name = "switchboard_panel"
	bp.interactable_id = "switchboard_panel"
	bp.position = Vector3(2.40, 1.80, -7.00)
	add_child(bp)
	_lights = _room_lights()
	var bus := get_node_or_null("/root/EventBus")
	if bus:
		bus.power_state_changed.connect(_on_power)
		bus.chapter_changed.connect(_on_chapter)
		bus.story_flag_set.connect(_on_story_flag)
	_sync_lights()


## Освещение генераторной (W3.1). Источник истины — PuzzlePower
## .is_blackout_active() (флаг blackout_part3, который ставит EventSystem после
## ЕСТЕСТВЕННОГО завершения реплики 03:17). Преждевременного отключения по
## входу в part3 больше нет: GDD §2.3 «После этого отключается электричество»
## идёт за репликой, а не за сменой главы.
## Охват честный: только лампы этой зоны; глобальное освещение станции — W3.6.
func _sync_lights() -> void:
	var on := not _blackout_active()
	for light: Variant in _lights:
		if is_instance_valid(light):
			(light as Node).set("visible", on)


func _blackout_active() -> bool:
	var pz := get_node_or_null("PuzzlePower")
	if pz == null or not pz.has_method("is_blackout_active"):
		return false
	return bool(pz.call("is_blackout_active"))


## Смена главы сама по себе свет не гасит: состояние перечитывается из флага.
func _on_chapter(_chapter_id: String, _clock: String) -> void:
	_sync_lights()


## Блекаут приходит как story_flag (blackout_part3) — гасим по факту флага.
## Прочие флаги игнорируются намеренно: Switch._apply() сам управляет светом
## (контракт W1.4 main_breaker), и полная пересинхронизация по любому флагу
## отменила бы физическое выключение рубильника.
func _on_story_flag(flag: String, _value: bool) -> void:
	if String(flag) != PuzzleScript.BLACKOUT_FLAG:
		return
	_sync_lights()


func _on_power(is_on: bool) -> void:
	if not is_on:
		return
	# Рубильник не может «отменить» сюжетное отключение: при активном блекауте
	# _sync_lights() гасит лампы, которые Switch._apply() только что включил;
	# после решения головоломки (блекаут не активен) лампы включаются.
	_sync_lights()


## Источники света, которыми управляет рубильник.
func _room_lights() -> Array:
	var out: Array = []
	for child in get_children():
		if child is OmniLight3D:
			out.append(child)
	return out

func _lamps() -> void:
	Kit.ceiling_lamp(self, Vector3(4.00, 0, -4.00), 3.80, 2.0, false, _mats)
	Kit.ceiling_lamp(self, Vector3(9.00, 0, -4.00), 3.80, 2.0, false, _mats)
	Kit.ceiling_lamp(self, Vector3(7.40, 0, 4.60), 3.20, 1.5, false, _mats)
	# Аварийный красный оттенок у щита — тревожный акцент.
	var warn := OmniLight3D.new()
	warn.position = Vector3(2.40, 2.30, -6.60)
	warn.light_color = Color(0.80, 0.35, 0.28)
	warn.light_energy = 0.8
	warn.omni_range = 4.0
	add_child(warn)
