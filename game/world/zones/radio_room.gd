extends Node3D
## RadioRoom — радиорубка, она же «Главная комната» по GDD §3.2 п.1 (W1.3).
## Рабочее место оператора: стол, радиоприёмник, компьютер, журнал, карта, телефон.
## Оборудование пока статичный реквизит; интерактив подключается в W1.4/W2.1.

const Kit := preload("res://world/blockout_kit.gd")
const Factory := preload("res://interaction/interactable_factory.gd")
const Battery := preload("res://systems/flashlight/battery_pickup.gd")
const RadioReceiverScript := preload("res://systems/radio/radio_receiver.gd")

var _mats: StationMaterials
var _body: StaticBody3D

func build(mats: StationMaterials) -> void:
	_mats = mats
	_body = StaticBody3D.new()
	_body.name = "RadioBody"
	_body.collision_layer = 1
	_body.collision_mask = 0
	add_child(_body)
	Battery.spawn(self, Vector3(-9.50, 0.87, -6.80), "battery_radio")
	_operator_desk()
	# Мировой узел приёмника (W1.8): R/T в радиусе Examinable radio_receiver.
	var radio_ctl := RadioReceiverScript.new()
	radio_ctl.name = "RadioControl"
	add_child(radio_ctl)
	_radio_rack()
	_storage()
	_lamps()

func _operator_desk() -> void:
	var top := _mats.get_mat("wood")
	var leg := _mats.get_mat("metal_dark")
	# Длинная столешница вдоль северной стены, высота 0.75 м (эргономика).
	Kit.box(self, _body, Vector3(4.60, 0.06, 0.90), Vector3(-7.60, 0.75, -6.90), top)
	for x: float in [-9.70, -5.50]:
		Kit.box(self, _body, Vector3(0.08, 0.72, 0.80), Vector3(x, 0.36, -6.90), leg)
	# Радиоприёмник — центральный сюжетный объект: осмотр открывает панель.
	var receiver := Factory.examinable(self, Vector3(-8.90, 0.95, -6.95),
		Vector3(0.70, 0.34, 0.42), Color(0.26, 0.30, 0.32), "radio_receiver",
		"Радиоприёмник", "Шкала замерла на 148.5 кГц. Сквозь шум проступает ровный тон,\n"
		+ "будто кто-то держит клавишу передачи. Приёмник тёплый — он работал недавно.",
		"doc_radio_scale")
	Kit.decor(receiver, Vector3(0.34, 0.14, 0.03), Vector3(0, 0.04, 0.22),
		_mats.get_mat("screen"))
	# Монитор компьютера и клавиатура.
	Kit.box(self, _body, Vector3(0.56, 0.38, 0.06), Vector3(-7.20, 1.02, -7.10),
		_mats.get_mat("metal_dark"))
	# W3.2 (D-4/F18): экран монитора становится доступен EnemyDirector по группе.
	# Геометрия, материал и положение мира не меняются — только регистрация;
	# шкала приёмника выше намеренно НЕ входит в группу (иначе «03:17» appeared бы
	# на приёмнике.
	Kit.decor(self, Vector3(0.50, 0.32, 0.02), Vector3(-7.20, 1.02, -7.06),
		_mats.get_mat("screen")).add_to_group("computer_screen")
	Kit.box(self, _body, Vector3(0.44, 0.03, 0.16), Vector3(-7.20, 0.80, -6.70),
		_mats.get_mat("trim_dark"))
	# Журнал наблюдений — ключевой документ, и телефон.
	Factory.examinable(self, Vector3(-6.30, 0.80, -6.80), Vector3(0.30, 0.05, 0.22),
		Color(0.46, 0.42, 0.34), "logbook", "Журнал наблюдений",
		"Последняя запись сделана в 03:17. Дальше страницы вырваны.\n"
		+ "На обложке карандашом: «Громов, не отвечай».", "doc_logbook", true)
	Factory.examinable(self, Vector3(-5.80, 0.84, -6.95), Vector3(0.22, 0.12, 0.20),
		Color(0.20, 0.21, 0.23), "phone", "Телефон",
		"Линия мертва. В трубке только собственный вдох и далёкий щелчок реле.")
	# Стул.
	Kit.box(self, _body, Vector3(0.48, 0.08, 0.48), Vector3(-7.60, 0.46, -5.90),
		_mats.get_mat("fabric"))
	Kit.box(self, _body, Vector3(0.48, 0.55, 0.08), Vector3(-7.60, 0.75, -5.68),
		_mats.get_mat("fabric"))
	Kit.box(self, _body, Vector3(0.10, 0.44, 0.10), Vector3(-7.60, 0.22, -5.90),
		_mats.get_mat("metal_dark"))

func _radio_rack() -> void:
	# Аппаратная стойка у западной стены.
	var p := Vector3(-11.05, 0.0, -4.20)
	Kit.box(self, _body, Vector3(0.70, 2.00, 1.60), p + Vector3(0, 1.0, 0),
		_mats.get_mat("metal_dark"))
	for i in range(4):
		var y := 0.55 + float(i) * 0.42
		Kit.decor(self, Vector3(0.04, 0.26, 1.40), p + Vector3(0.36, y, 0),
			_mats.get_mat("metal"))
		Kit.decor(self, Vector3(0.02, 0.06, 0.30), p + Vector3(0.38, y + 0.06, -0.4),
			_mats.get_mat("screen"))
	# Карта территории на стене — осмотр без коллизии (плоская деталь).
	Factory.examinable(self, Vector3(-11.48, 1.65, -2.60), Vector3(0.06, 1.10, 1.70),
		Color(0.38, 0.34, 0.27), "territory_map", "Карта территории",
		"Красным обведён сектор у вышки. Подпись: «сигнал устойчив только здесь».\n"
		+ "Дата обводки — 2016 год.", "doc_map", false, false)

func _storage() -> void:
	Kit.box(self, _body, Vector3(1.60, 1.10, 0.45), Vector3(-4.20, 0.55, -7.20),
		_mats.get_mat("metal_painted"))
	Kit.box(self, _body, Vector3(0.90, 0.90, 0.60), Vector3(-4.10, 0.45, -2.20),
		_mats.get_mat("wood"))
	Kit.box(self, _body, Vector3(1.10, 0.55, 0.20), Vector3(-6.00, 0.40, -1.75),
		_mats.get_mat("metal_painted"))

func _lamps() -> void:
	Kit.ceiling_lamp(self, Vector3(-8.20, 0, -5.40), 3.00, 1.6, false, _mats)
	Kit.ceiling_lamp(self, Vector3(-5.00, 0, -3.00), 3.00, 1.2, false, _mats)
	# Тёплая настольная лампа — акцент на рабочем месте.
	var desk := OmniLight3D.new()
	desk.position = Vector3(-6.60, 1.25, -6.60)
	desk.light_color = Color(0.92, 0.80, 0.58)
	desk.light_energy = 1.1
	desk.omni_range = 3.4
	add_child(desk)
