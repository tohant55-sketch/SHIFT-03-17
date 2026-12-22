extends Node3D
## ArchiveAnnex — закрытый архив (GDD §3.2 п.3), пристрой к коридору.
## По GDD доступ открывается в финале (04:00), поэтому проём заперт (Doorway.locked).
## В обязательный обход пяти зон W1.3 не входит; геометрия готова к W2.5/W2.6.

const Kit := preload("res://world/blockout_kit.gd")

var _mats: StationMaterials
var _body: StaticBody3D

func build(mats: StationMaterials) -> void:
	_mats = mats
	_body = StaticBody3D.new()
	_body.name = "ArchiveBody"
	_body.collision_layer = 1
	_body.collision_mask = 0
	add_child(_body)
	_shelving()
	_boxes()
	_lamp()

func _shelving() -> void:
	# V3: стеллажи со стойками и полками вместо сплошных коробов.
	for x: float in [-2.55, 0.55]:
		PropKit.shelving(self, _body, Vector3(x, 0.0, -4.60), 4.60, _mats)

func _boxes() -> void:
	# Ящики прижаты к западному стеллажу — центральный проход свободен.
	for i in range(5):
		var z := -6.60 + float(i) * 0.95
		PropKit.archive_box(self, Vector3(-2.00, 0.0, z), 0.0, _mats)
	for i in range(4):
		PropKit.archive_box(self,
			Vector3(-2.55, 0.47 + float(i / 2) * 0.55, -3.40 - float(i % 2) * 0.70),
			0.0, _mats)
	PropKit.archive_box(self, Vector3(-0.90, 0.0, -7.15), 90.0, _mats)
	PropKit.archive_box(self, Vector3(-0.90, 0.32, -7.15), 0.0, _mats)
	PropKit.collide(_body, Vector3(1.10, 0.66, 0.62), Vector3(-0.90, 0.33, -7.15))

func _lamp() -> void:
	Kit.ceiling_lamp(self, Vector3(-1.00, 0, -4.60), 3.00, 0.6, false, _mats)
