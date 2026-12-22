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
	_case_files()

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

func _case_files() -> void:
	var factory := preload("res://interaction/interactable_factory.gd")
	var locations := {
		"archive_manifest": Vector3(-2.20, 1.40, -6.25),
		"archive_cipher": Vector3(-2.20, 1.43, -3.50),
		"archive_tape_a": Vector3(0.23, 1.40, -2.95),
		"archive_tape_c": Vector3(-2.20, 1.40, -5.05),
		"archive_tape_b": Vector3(0.23, 1.40, -5.85),
	}
	for id: String in locations:
		var note: Array = ArchiveCase.NOTES[id]
		var item := factory.examinable(self, locations[id], Vector3(0.16, 0.21, 0.28),
			Color(0.58,0.50,0.34), id, note[0], note[1], "", false, false)
		if id.begins_with("archive_tape"):
			item.use_custom_visual()
			var sign_x := -1.0 if locations[id].x > 0 else 1.0
			for dx: float in [-0.048,0.048]:
				Kit.pipe(item,Vector3(dx-0.007,0,0),Vector3(dx+0.007,0,0),0.112,_mats.get_mat("metal"))
			Kit.pipe(item,Vector3(-0.043,0,0),Vector3(0.043,0,0),0.099,_mats.get_mat("wood"))
			for j in 6:
				var p := Vector3(0.055*sign_x,cos(j*TAU/6)*0.074,sin(j*TAU/6)*0.074)
				Kit.pipe(item,p,p+Vector3(sign_x*0.004,0,0),0.019,_mats.get_mat("trim_dark"))
			Kit.pipe(item,Vector3.ZERO,Vector3(0.075*sign_x,0,0),0.042,_mats.get_mat("gauge_face"))
		PropKit.print_on(item, id.right(1).to_upper() if id.begins_with("archive_tape") else ("СПИСОК" if id == "archive_manifest" else "ШИФР"),
			Vector3(-0.085 if locations[id].x > 0 else 0.085, 0, 0),
			Vector3(0, -90 if locations[id].x > 0 else 90, 0), 0.00155)
	var terminal := factory.examinable(self, Vector3(-0.91, 1.03, -6.93),
		Vector3(0.65,0.48,0.32), Color(0.19,0.26,0.25), "archive_terminal",
		"Архивный шкаф", "Служебный замок. Сопоставьте цифры и записи.", "", false, false)
	for x in [-0.156,0.156]:
		Kit.decor(terminal,Vector3(0.294,0.44,0.014),Vector3(x,0,0.162),_mats.get_mat("metal"))
		Kit.pipe(terminal,Vector3(x,-0.11,0.17),Vector3(x,-0.11,0.20),0.036,_mats.get_mat("trim_dark"))
		Kit.decor(terminal,Vector3(0.008,0.038,0.008),Vector3(x,-0.11,0.2),_mats.get_mat("metal"))
	Kit.decor(terminal,Vector3(0.46,0.15,0.014),Vector3(0,0.06,0.178),_mats.get_mat("metal_dark"))
	PropKit.print_on(terminal, "ДЕЛО 17", Vector3(0,0.06,0.187), Vector3.ZERO, 0.0019,
		Color(0.8,0.85,0.68))
