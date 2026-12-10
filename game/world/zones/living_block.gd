extends Node3D
## LivingBlock — жилой блок (GDD §3.2 п.4 «Спальная комната», W1.3).
## Койки, шкаф, стол, кухонный угол. Масштаб бытовой, потолок 3.0 м.
## События в спальне (GDD) подключаются позже через EventBus.

const Kit := preload("res://world/blockout_kit.gd")
const Factory := preload("res://interaction/interactable_factory.gd")
const Battery := preload("res://systems/flashlight/battery_pickup.gd")

var _mats: StationMaterials
var _body: StaticBody3D

func build(mats: StationMaterials) -> void:
	_mats = mats
	_body = StaticBody3D.new()
	_body.name = "LivingBody"
	_body.collision_layer = 1
	_body.collision_mask = 0
	add_child(_body)
	Battery.spawn(self, Vector3(-8.60, 0.99, 7.20), "battery_living")
	_bunks()
	_wardrobe()
	_table()
	_kitchenette()
	_lamps()

func _bunks() -> void:
	var frame := _mats.get_mat("metal_dark")
	var cloth := _mats.get_mat("fabric")
	for z: float in [2.60, 5.20]:
		var p := Vector3(-10.70, 0.0, z)
		for sx: float in [-0.95, 0.95]:
			for sz: float in [-0.42, 0.42]:
				Kit.box(self, _body, Vector3(0.08, 1.70, 0.08),
					p + Vector3(sx, 0.85, sz), frame)
		for y: float in [0.45, 1.35]:
			Kit.box(self, _body, Vector3(2.00, 0.10, 0.90), p + Vector3(0, y, 0), frame)
			Kit.box(self, _body, Vector3(1.94, 0.14, 0.84), p + Vector3(0, y + 0.12, 0), cloth)
			Kit.decor(self, Vector3(0.40, 0.10, 0.60), p + Vector3(-0.70, y + 0.24, 0), cloth)

func _wardrobe() -> void:
	Kit.box(self, _body, Vector3(1.60, 2.10, 0.60), Vector3(-6.60, 1.05, 7.20),
		_mats.get_mat("wood"))
	Factory.examinable(self, Vector3(-6.60, 1.35, 6.86), Vector3(0.50, 0.36, 0.06),
		Color(0.34, 0.30, 0.24), "locker_note", "Записка на шкафу",
		"«Если придёшь ночью — не включай передатчик до 03:17.\n"
		+ "Он слышит только в это время». Почерк Громова.", "doc_locker_note", true, false)
	Kit.decor(self, Vector3(0.04, 1.90, 0.04), Vector3(-6.60, 1.05, 6.88),
		_mats.get_mat("trim_dark"))
	for x: float in [-6.95, -6.25]:
		Kit.decor(self, Vector3(0.06, 0.22, 0.06), Vector3(x, 1.10, 6.86),
			_mats.get_mat("metal"))
	Kit.box(self, _body, Vector3(0.70, 0.50, 0.50), Vector3(-3.10, 0.25, 7.10),
		_mats.get_mat("wood"))

func _table() -> void:
	Kit.box(self, _body, Vector3(1.60, 0.06, 0.90), Vector3(-5.40, 0.74, 3.60),
		_mats.get_mat("wood"))
	for sx: float in [-0.70, 0.70]:
		for sz: float in [-0.35, 0.35]:
			Kit.box(self, _body, Vector3(0.08, 0.72, 0.08),
				Vector3(-5.40 + sx, 0.36, 3.60 + sz), _mats.get_mat("metal_dark"))
	for x: float in [-6.15, -4.65]:
		Kit.box(self, _body, Vector3(0.44, 0.08, 0.44), Vector3(x, 0.45, 3.60),
			_mats.get_mat("wood"))
		Kit.box(self, _body, Vector3(0.44, 0.50, 0.08), Vector3(x, 0.72, 3.82),
			_mats.get_mat("wood"))
	Factory.examinable(self, Vector3(-5.40, 0.82, 3.60), Vector3(0.22, 0.10, 0.16),
		Color(0.52, 0.50, 0.46), "crew_photo", "Фотография смены",
		"Четверо у вышки, снег, все смеются. На обороте: «Волкова, Громов,\n"
		+ "Соколов и четвёртый». Имя четвёрстого стёрто.", "doc_photo", true)

func _kitchenette() -> void:
	Kit.box(self, _body, Vector3(2.40, 0.90, 0.65), Vector3(-9.20, 0.45, 7.20),
		_mats.get_mat("metal_painted"))
	Kit.decor(self, Vector3(2.44, 0.05, 0.68), Vector3(-9.20, 0.92, 7.20),
		_mats.get_mat("metal"))
	Kit.box(self, _body, Vector3(0.60, 0.30, 0.45), Vector3(-9.90, 1.09, 7.20),
		_mats.get_mat("metal_dark"))
	Kit.box(self, _body, Vector3(1.20, 0.70, 0.35), Vector3(-9.20, 2.05, 7.35),
		_mats.get_mat("wood"))
	Kit.box(self, _body, Vector3(1.10, 0.55, 0.20), Vector3(-3.60, 0.40, 1.75),
		_mats.get_mat("metal_painted"))

func _lamps() -> void:
	Kit.ceiling_lamp(self, Vector3(-8.50, 0, 3.20), 3.00, 1.1, true, _mats)
	Kit.ceiling_lamp(self, Vector3(-5.00, 0, 5.80), 3.00, 0.9, true, _mats)
	var bedside := OmniLight3D.new()
	bedside.position = Vector3(-9.60, 1.10, 5.20)
	bedside.light_color = Color(0.90, 0.74, 0.52)
	bedside.light_energy = 0.7
	bedside.omni_range = 2.8
	add_child(bedside)
