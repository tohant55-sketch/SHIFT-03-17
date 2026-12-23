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
	PropKit.furnish(self,"korean_fire_extinguisher_01",Vector3(10.7,0,-1.03),Vector3(0.23,0.66,0.25),180.0)
	_lamps()
	_furniture()
	_observation_notice()
	PropKit.furnish(self,"rubber_boots",Vector3(-1.28,0.01,5.92),Vector3(0.82,0.36,0.29),164)
	PropKit.furnish(self,"metal_trash_can",Vector3(-11.13,0,0.80),Vector3(1.05,0.65,0.42),-10)
	for x: float in [-9.7,4.7,8.6]:
		PropKit.furnish(self,"industrial_wall_lamp",Vector3(x,1.96,-1.20),Vector3(0.24,0.37,0.14))
		var pool := OmniLight3D.new()
		pool.position = Vector3(x,2.1,-0.98)
		pool.omni_range = 1.65
		pool.light_color = Color("efc58d")
		pool.light_energy = 0.42
		pool.add_to_group(LightBudget.GROUP)
		add_child(pool)

const SIGNS := {
	"d_radio": "01   РАДИОРУБКА", "d_archive": "02   АРХИВ",
	"d_generator": "03   ГЕНЕРАТОРНАЯ", "d_living": "04   ЖИЛОЙ БЛОК",
	"d_vestibule": "ВЫХОД", "d_workshop": "05   МАСТЕРСКАЯ",
}

func _skirting() -> void:
	# Делим обшивку по тем же проёмам, что и несущую стену.
	for wall: float in [L.PART_N, L.PART_S]:
		var inward := -signf(wall)
		var z := wall + inward * L.WALL_INT * 0.5
		var start := L.IN_X0
		for door: Dictionary in L.DOORWAYS:
			if door["axis"] != "x" or not is_equal_approx(door["at"], wall):
				continue
			var x := float(door["pos"])
			var clear := float(door["w"]) * 0.5 + 0.06
			_cladding(start, x - clear, z, inward)
			start = x + clear
			_sign(x, z, inward, SIGNS[door["id"]])
		_cladding(start, L.IN_X1, z, inward)

func _cladding(left: float, right: float, z: float, inward: float) -> void:
	var width := right - left
	var x := (right + left) * 0.5
	Kit.decor(self, Vector3(width, 1.12, 0.024), Vector3(x, 0.56, z + inward * 0.012),
		_mats.get_mat("wall_tile"))
	for y: float in [0.055, 1.12]:
		Kit.decor(self, Vector3(width, 0.10 if y < 1.0 else 0.034, 0.045),
			Vector3(x, y, z + inward * 0.023), _mats.get_mat("trim_dark"))

func _sign(x: float, z: float, inward: float, caption: String) -> void:
	var center := Vector3(x, 2.45, z + inward * 0.026)
	Kit.decor(self, Vector3(1.34, 0.24, 0.045), center, _mats.get_mat("sign"))
	var label := Label3D.new()
	label.text = caption
	label.font_size = 60
	label.pixel_size = 0.0019
	label.outline_size = 0
	label.modulate = Color(0.82, 0.80, 0.67)
	label.position = center + Vector3.BACK * inward * 0.026
	label.rotation.y = PI if inward < 0 else 0.0
	label.double_sided = false
	label.add_to_group("room_signs")
	add_child(label)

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
	PropKit.radiator(self, Vector3(-4.6, 0.0, 1.18), _mats)
	PropKit.collide(_body, Vector3(1.20, 0.60, 0.18), Vector3(-4.6, 0.42, 1.18))
	var board := Factory.examinable(self, Vector3(2.6, 1.55, -1.22), Vector3(1.60, 1.00, 0.06),
		Color(0.36, 0.33, 0.27), "duty_board", "Стенд дежурств",
		"График смен на февраль 2016. После 17-го числа графа пустая.\n"
		+ "Внизу приписка: «смена принята в 23:00, Соколов М.».", "doc_duty_board",
		false, false)
	PropKit.print_on(board, "ГРАФИК ДЕЖУРСТВ     /     ФЕВРАЛЬ  2016",
		Vector3(0, 0.395, 0.036), Vector3.ZERO, 0.00115, Color(0.93, 0.87, 0.72))
	for i in 3:
		var sheet := Kit.decor(board, Vector3(0.41, 0.58, 0.005),
			Vector3((i - 1) * 0.48, -0.05, 0.035), _mats.get_mat("paper"))
		sheet.rotation_degrees.z = (i - 1) * 3.0
		var dates := ["01 — 07", "08 — 14", "15 — 21"]
		var lines := "ГРОМОВ\nВОЛКОВА\nСОКОЛОВ" if i < 2 else "СОКОЛОВ\n17   /   23:00\n_________"
		PropKit.print_on(sheet, dates[i] + "\n\n" + lines, Vector3(0, 0, 0.005),
			Vector3.ZERO, 0.0010)
	Kit.box(self, _body, Vector3(0.70, 0.95, 0.22), Vector3(9.6, 1.35, 1.16),
		_mats.get_mat("metal_dark"))
	# Щиток коридора: отдельный переключатель, реально гасит свет коридора.
	Factory.power_switch(self, Vector3(9.6, 1.35, 1.02), "corridor_lights",
		"Щиток освещения", _corridor_lights(), "", true)
	# Тамбур: скамья и вешалка у входа.
	PropKit.bench(self, _body, Vector3(-1.0, 0.0, 6.6), _mats)
	PropKit.coat_rack(self, Vector3(2.85, 0.0, 4.2), _mats)
	Kit.decor(self, Vector3(1.60, 0.02, 1.20), Vector3(0.5, 0.0, 7.0),
		_mats.get_mat("trim_dark"))

func _corridor_lights() -> Array:
	var out: Array = []
	for child in get_children():
		if child is Light3D:
			out.append(child)
	return out

func _lamps() -> void:
	for x: float in [-9.5, -5.0, -0.5, 4.0, 8.5]:
		Kit.ceiling_lamp(self, Vector3(x, 0, 0), 2.80, 1.5, false, _mats)
	Kit.ceiling_lamp(self, Vector3(0.5, 0, 4.6), 2.80, 1.2, true, _mats)

func _observation_notice() -> void:
	var p := Vector3(2.86,1.6,5.25)
	Kit.decor(self,Vector3(0.045,0.72,0.82),p,_mats.get_mat("sign"))
	PropKit.print_on(self,"МЕТЕОСВОДКА\nТЕМПЕРАТУРА   /   БУДКА\nДАВЛЕНИЕ   /   СЛУЖ. ВЫХОД\nВЕТЕР   /   ВЫШКА\nОТЧЁТ   /   РАДИОРУБКА",p+Vector3(-0.027,0,0),Vector3(0,-90,0),0.00086,Color(0.81,0.86,0.78))
