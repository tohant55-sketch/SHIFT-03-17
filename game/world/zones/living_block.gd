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
	_letter()

func _bunks() -> void:
	# V3: полноценные двухъярусные койки PropKit вместо постаментов.
	for z: float in [2.60, 5.20]:
		PropKit.bunk_bed(self, _body, Vector3(-10.70, 0.0, z), _mats)

func _wardrobe() -> void:
	PropKit.wardrobe(self, _body, Vector3(-6.60, 0.0, 7.20), _mats)
	var note := Factory.examinable(self, Vector3(-6.60, 1.35, 6.86), Vector3(0.50, 0.36, 0.06),
		Color(0.34, 0.30, 0.24), "locker_note", "Записка на шкафу",
		"«Если придёшь ночью — не включай передатчик до 03:17.\n"
		+ "Он слышит только в это время». Почерк Громова.", "doc_locker_note", true, false)
	note.use_custom_visual()
	Kit.decor(note, Vector3(0.29, 0.33, 0.005), Vector3.ZERO, _mats.get_mat("paper"))
	PropKit.print_on(note, "НЕ ВКЛЮЧАТЬ\nДО 03:17\n\nГромов", Vector3(0, 0, -0.004),
		Vector3(0, 180, 0), 0.00072)
	PropKit.archive_box(self, Vector3(-3.10, 0.0, 7.10), 0.0, _mats)
	PropKit.archive_box(self, Vector3(-3.10, 0.32, 7.10), 90.0, _mats)
	PropKit.collide(_body, Vector3(0.70, 0.62, 0.60), Vector3(-3.10, 0.31, 7.10))

func _table() -> void:
	PropKit.table_set(self, _body, Vector3(-5.40, 0.0, 3.60), _mats)
	var photo := Factory.examinable(self, Vector3(-5.40, 0.82, 3.60), Vector3(0.22, 0.10, 0.16),
		Color(0.52, 0.50, 0.46), "crew_photo", "Фотография смены",
		"Четверо у вышки, снег, все смеются. На обороте: «Волкова, Громов,\n"
		+ "Соколов и четвёртый». Имя четвёртого стёрто.", "doc_photo", true)

	photo.use_custom_visual()
	var print_back := Kit.decor(photo, Vector3(0.23, 0.003, 0.16),
		Vector3(0, -0.048, 0), _mats.get_mat("paper"))
	print_back.rotation_degrees.y = -14
	PropKit.print_on(print_back, "17.02.2016\nВолкова   Громов\nСоколов   ▬▬▬▬▬",
		Vector3(0, 0.002, 0), Vector3(-90, 0, 0), 0.00040)

func _kitchenette() -> void:
	PropKit.kitchenette(self, _body, Vector3(-9.20, 0.0, 7.20), _mats)
	PropKit.radiator(self, Vector3(-3.60, 0.0, 1.75), _mats)
	PropKit.collide(_body, Vector3(1.10, 0.55, 0.20), Vector3(-3.60, 0.40, 1.75))

func _lamps() -> void:
	Kit.ceiling_lamp(self, Vector3(-8.50, 0, 3.20), 3.00, 1.1, true, _mats)
	Kit.ceiling_lamp(self, Vector3(-5.00, 0, 5.80), 3.00, 0.9, true, _mats)
	var bedside := OmniLight3D.new()
	bedside.position = Vector3(-9.60, 1.10, 5.20)
	bedside.light_color = Color(0.90, 0.74, 0.52)
	bedside.light_energy = 0.7
	bedside.omni_range = 2.8
	add_child(bedside)

func _letter() -> void:
	var note: Array = ArchiveCase.NOTES["case_letter"]
	var item := Factory.examinable(self, Vector3(-6.07, 1.34, 6.86), Vector3(0.23,0.31,0.05),
		Color(0.63,0.56,0.40), "case_letter", note[0], note[1], "", false, false)
	PropKit.print_on(item, "ЛИЧНОЕ", Vector3(0,0,-0.03), Vector3(0,180,0), 0.0007)
