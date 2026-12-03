extends Node3D
## Corridor — главный коридор и входной тамбур (W1.3).
## Связующий «хребет» станции: из него доступны все зоны.
## Ширина 2.6 м, потолок 2.8 м — комфортный проход для капсулы игрока (r=0.35).

const Kit := preload("res://world/blockout_kit.gd")
const Factory := preload("res://interaction/interactable_factory.gd")
const Battery := preload("res://systems/flashlight/battery_pickup.gd")
const L := preload("res://world/station_layout.gd")

var _mats: StationMaterials
var _body: StaticBody3D

func build(mats: StationMaterials) -> void:
	_mats = mats
	_body = StaticBody3D.new()
	_body.name = "CorridorBody"
	_body.collision_layer = 1
	_body.collision_mask = 0
	add_child(_body)
	Battery.spawn(self, Vector3(-1.60, 0.55, 6.60), "battery_vestibule")
	_skirting()
	_services()
	_lamps()
	_furniture()

func _skirting() -> void:
	# Плинтус и подшивная панель — снимают «коробочность» голых стен.
	var mat := _mats.get_mat("trim_dark")
	for z: float in [L.COR_Z0 + 0.04, L.COR_Z1 - 0.04]:
		Kit.decor(self, Vector3(23.3, 0.12, 0.06), Vector3(0, 0.06, z), mat)
	var panel := _mats.get_mat("wall_tile")
	for z: float in [L.COR_Z0 + 0.03, L.COR_Z1 - 0.03]:
		Kit.decor(self, Vector3(23.3, 1.05, 0.04), Vector3(0, 0.62, z), panel)

func _services() -> void:
	# Кабельный лоток и трубы под потолком — промышленная архитектура.
	var mat := _mats.get_mat("metal_dark")
	Kit.decor(self, Vector3(23.0, 0.10, 0.34), Vector3(0, 2.58, -0.95), mat)
	for x: float in [-8.0, -2.0, 4.0, 10.0]:
		Kit.decor(self, Vector3(0.08, 0.22, 0.08), Vector3(x, 2.70, -0.95), mat)
	Kit.decor(self, Vector3(23.0, 0.14, 0.14), Vector3(0, 2.62, 1.02),
		_mats.get_mat("metal"))

func _furniture() -> void:
	# Радиатор, стенд с картой территории и щиток — заготовки под интерактив W1.4.
	Kit.box(self, _body, Vector3(1.20, 0.60, 0.18), Vector3(-4.6, 0.42, 1.18),
		_mats.get_mat("metal_painted"))
	Factory.examinable(self, Vector3(2.6, 1.55, -1.22), Vector3(1.60, 1.00, 0.06),
		Color(0.36, 0.33, 0.27), "duty_board", "Стенд дежурств",
		"График смен на февраль 2016. После 17-го числа графа пустая.\n"
		+ "Внизу приписка: «смена принята в 23:00, Соколов М.».", "doc_duty_board",
		false, false)
	Kit.box(self, _body, Vector3(0.70, 0.95, 0.22), Vector3(9.6, 1.35, 1.16),
		_mats.get_mat("metal_dark"))
	# Щиток коридора: отдельный переключатель, реально гасит свет коридора.
	Factory.power_switch(self, Vector3(9.6, 1.35, 1.02), "corridor_lights",
		"Щиток освещения", _corridor_lights(), "", true)
	# Тамбур: скамья и вешалка у входа.
	Kit.box(self, _body, Vector3(1.80, 0.45, 0.45), Vector3(-1.0, 0.23, 6.6),
		_mats.get_mat("wood"))
	Kit.box(self, _body, Vector3(0.10, 1.80, 1.40), Vector3(2.85, 0.90, 4.2),
		_mats.get_mat("metal_painted"))
	Kit.decor(self, Vector3(1.60, 0.02, 1.20), Vector3(0.5, 0.0, 7.0),
		_mats.get_mat("trim_dark"))

func _corridor_lights() -> Array:
	var out: Array = []
	for child in get_children():
		if child is OmniLight3D:
			out.append(child)
	return out

func _lamps() -> void:
	for x: float in [-9.5, -5.0, -0.5, 4.0, 8.5]:
		Kit.ceiling_lamp(self, Vector3(x, 0, 0), 2.80, 1.5, false, _mats)
	Kit.ceiling_lamp(self, Vector3(0.5, 0, 4.6), 2.80, 1.2, true, _mats)
