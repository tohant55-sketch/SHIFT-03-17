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
	var mat := _mats.get_mat("metal")
	for x: float in [-2.55, 0.55]:
		Kit.box(self, _body, Vector3(0.55, 2.20, 4.60), Vector3(x, 1.10, -4.60), mat)
		for i in range(4):
			Kit.decor(self, Vector3(0.60, 0.05, 4.50),
				Vector3(x, 0.45 + float(i) * 0.55, -4.60), _mats.get_mat("metal_dark"))

func _boxes() -> void:
	var mat := _mats.get_mat("wood")
	# Ящики прижаты к западному стеллажу — центральный проход свободен.
	for i in range(5):
		var z := -6.60 + float(i) * 0.95
		Kit.box(self, _body, Vector3(0.40, 0.30, 0.60), Vector3(-2.00, 0.15, z), mat)
	Kit.box(self, _body, Vector3(1.10, 0.75, 0.60), Vector3(-0.90, 0.38, -7.15), mat)

func _lamp() -> void:
	Kit.ceiling_lamp(self, Vector3(-1.00, 0, -4.60), 3.00, 0.6, false, _mats)
