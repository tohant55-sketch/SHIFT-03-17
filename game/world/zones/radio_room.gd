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
	_signal_note()
	_weather_terminal()
	# Мировой узел приёмника (W1.8): R/T в радиусе Examinable radio_receiver.
	var radio_ctl := RadioReceiverScript.new()
	radio_ctl.name = "RadioControl"
	add_child(radio_ctl)
	_radio_rack()
	_storage()
	_lamps()

func _operator_desk() -> void:
	for x: float in [-8.75, -6.45]:
		PropKit.furnish(self, "metal_office_desk", Vector3(x, 0, -6.90),
			Vector3(2.295, 0.78, 0.90))
	PropKit.collide(_body, Vector3(4.60, 0.06, 0.90), Vector3(-7.60, 0.75, -6.90))
	for x: float in [-9.62, -7.91, -7.29, -5.58]:
		PropKit.collide(_body, Vector3(0.49, 0.72, 0.80), Vector3(x, 0.36, -6.90))
	PropKit.furnish(self, "desk_lamp_arm_01", Vector3(-6.60, 0.78, -7.10),
		Vector3(0.16, 0.70, 0.48), 12.0)
	# Радиоприёмник — центральный сюжетный объект: осмотр открывает панель.
	var receiver := Factory.examinable(self, Vector3(-8.90, 0.95, -6.95),
		Vector3(0.70, 0.34, 0.42), Color(0.26, 0.30, 0.32), "radio_receiver",
		"Радиоприёмник", "Шкала замерла на 148.5 кГц. Сквозь шум проступает ровный тон,\n"
		+ "будто кто-то держит клавишу передачи. Приёмник тёплый — он работал недавно.",
		"doc_radio_scale")
	# Геометрия отдельно от области взаимодействия и шкалы частоты.
	receiver.use_custom_visual()
	PropKit.furnish(receiver, "vintage_radio_transceiver", Vector3(0, -0.17, 0),
		Vector3(0.68, 0.49, 0.42))
	# Частота на наклонной панели, рядом памятка по управлению.
	var dial := Kit.decor(receiver, Vector3(0.34, 0.096, 0.016),
		Vector3(0, -0.13, 0.292), _mats.get_mat("trim_dark"))
	dial.rotation_degrees.x = -42.0
	var card := Kit.decor(self, Vector3(0.35, 0.004, 0.19), Vector3(-8.26, 0.783, -6.73),
		_mats.get_mat("paper"))
	card.rotation_degrees.y = 8.0
	PropKit.print_on(card, "R   ПИТАНИЕ\nT   ЧАСТОТА", Vector3(0, 0.003, 0),
		Vector3(-90, 0, 0), 0.00087)
	# Монитор компьютера и клавиатура.
	# W3.2 (D-4/F18): экран монитора доступен EnemyDirector по группе;
	# шкала приёмника намеренно НЕ входит в группу (иначе «03:17» была бы на нём).
	PropKit.monitor(self, Vector3(-7.20, 1.02, -7.10), 180.0, _mats) 		.add_to_group("computer_screen")
	Kit.box(self, _body, Vector3(0.44, 0.03, 0.16), Vector3(-7.20, 0.80, -6.70),
		_mats.get_mat("trim_dark"))
	PropKit.keys(self, Vector3(-7.20, 0.818, -6.70), 19, 6, 0.021)
	PropKit.furnish(self, "wall_clock", Vector3(-7.18, 1.77, -7.605),
		Vector3(0.39, 0.39, 0.057))
	# Журнал наблюдений — ключевой документ, и телефон.
	var journal := Factory.examinable(self, Vector3(-6.30, 0.80, -6.80), Vector3(0.30, 0.05, 0.22),
		Color(0.46, 0.42, 0.34), "logbook", "Журнал наблюдений",
		"Последняя запись сделана в 03:17. Дальше страницы вырваны.\n"
		+ "На обложке карандашом: «Громов, не отвечай».", "doc_logbook", true)
	journal.use_custom_visual()
	PropKit.furnish(journal, "binder_notebook", Vector3(0, -0.019, 0),
		Vector3(0.36, 0.023, 0.20), -11.0)
	var phone := Factory.examinable(self, Vector3(-5.80, 0.84, -6.95), Vector3(0.22, 0.12, 0.20),
		Color(0.20, 0.21, 0.23), "phone", "Телефон",
		"В трубке слышно, как я дышу. Задерживаю дыхание.\nНа том конце делают ещё два вдоха и кладут трубку.")
	PropKit.keys(phone, Vector3(0.033, 0.064, 0.01), 3, 4, 0.029)
	var handle := _mats.get_mat("trim_dark")
	for dz: float in [-0.08, 0.08]:
		Kit.decor(phone, Vector3(0.065, 0.04, 0.062), Vector3(-0.066, 0.08, dz), handle)
	Kit.decor(phone, Vector3(0.045, 0.032, 0.19), Vector3(-0.066, 0.105, 0), handle)
	# Стул.
	PropKit.chair(self, Vector3(-7.82, 0.0, -5.90), 165.0)

func _radio_rack() -> void:
	# Аппаратная стойка у западной стены.
	var p := Vector3(-11.05, 0.0, -4.20)
	PropKit.rack(self, _body, p, _mats)
	# Карта территории на стене — осмотр без коллизии (плоская деталь).
	Factory.examinable(self, Vector3(-11.48, 1.65, -2.60), Vector3(0.06, 1.10, 1.70),
		Color(0.38, 0.34, 0.27), "territory_map", "Карта территории",
		"Красным обведён сектор у вышки. Подпись: «сигнал устойчив только здесь».\n"
		+ "Дата обводки — 2016 год.", "doc_map", false, false)

func _storage() -> void:
	PropKit.furnish(self,"vintage_binocular",Vector3(-4.77,1.105,-7.16),Vector3(0.2,0.073,0.2),18)
	PropKit.furnish(self,"medical_box",Vector3(-3.64,1.105,-7.20),Vector3(0.36,0.09,0.23),-9)
	Kit.box(self, _body, Vector3(1.60, 1.10, 0.45), Vector3(-4.20, 0.55, -7.20),
		_mats.get_mat("metal_painted"))
	PropKit.archive_box(self, Vector3(-4.10, 0.0, -2.20), 0.0, _mats)
	PropKit.archive_box(self, Vector3(-4.10, 0.32, -2.20), 90.0, _mats)
	PropKit.archive_box(self, Vector3(-3.60, 0.0, -2.20), 0.0, _mats)
	PropKit.collide(_body, Vector3(1.00, 0.66, 0.62), Vector3(-4.00, 0.33, -2.20))
	PropKit.radiator(self, Vector3(-6.00, 0.0, -1.75), _mats)
	PropKit.collide(_body, Vector3(1.10, 0.55, 0.20), Vector3(-6.00, 0.40, -1.75))

func _lamps() -> void:
	Kit.ceiling_lamp(self, Vector3(-8.20, 0, -5.40), 3.00, 1.6, false, _mats)
	Kit.ceiling_lamp(self, Vector3(-5.00, 0, -3.00), 3.00, 1.2, false, _mats)
	# Тёплая настольная лампа — акцент на рабочем месте.
	var desk := OmniLight3D.new()
	desk.position = Vector3(-6.60, 1.34, -6.82)
	desk.light_color = Color(0.92, 0.80, 0.58)
	desk.light_energy = 0.72
	desk.omni_range = 3.4
	add_child(desk)

func _signal_note() -> void:
	var note: Array = ArchiveCase.NOTES["case_signal"]
	var item := Factory.examinable(self, Vector3(-4.22, 1.14, -7.16), Vector3(0.36, 0.09, 0.24),
		Color(0.68,0.56,0.38), "case_signal", note[0], note[1], "", false, false)
	PropKit.print_on(item, "ПЕРЕХВАТ", Vector3(0,0.048,0), Vector3(-90,0,0), 0.001)

func _weather_terminal() -> void:
	var terminal := Factory.examinable(self, Vector3(-7.20,1.10,-6.76), Vector3(0.46,0.32,0.08),
		Color(0.1,0.14,0.14), "weather_terminal", "Терминал метеонаблюдений", "Сводка №17. Заполните показания трёх наружных приборов.", "", false, false)
	terminal.use_custom_visual()
	PropKit.print_on(terminal, "МЕТЕО / СВОДКА", Vector3(0,-0.19,0.06), Vector3.ZERO, 0.0009, Color(0.7,0.8,0.72))
