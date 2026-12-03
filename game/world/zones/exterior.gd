extends Node3D
## Exterior — наружная территория метеостанции (W1.3, GDD §3.2 п.5).
## Зимний двор, подход к входной двери, радиовышка, топливный бак, ограда.
## Реквизит масштабно согласован с PlayerController; интерактив появится в W1.4+.

const Kit := preload("res://world/blockout_kit.gd")
const L := preload("res://world/station_layout.gd")

var _mats: StationMaterials
var _body: StaticBody3D

func build(mats: StationMaterials) -> void:
	_mats = mats
	_body = StaticBody3D.new()
	_body.name = "ExteriorBody"
	_body.collision_layer = 1
	_body.collision_mask = 0
	add_child(_body)
	_ground()
	_path()
	_fence()
	_radio_tower()
	_fuel_tank()
	_lighting()

func _ground() -> void:
	var half := L.YARD_HALF
	# Верх снега на −0.03 м: полы здания на 0.00 м, поверхности не совпадают
	# (иначе z-fighting), а перепад в 3 см капсула игрока проходит без ступени.
	Kit.box(self, _body, Vector3(half * 2.0, 0.4, half * 2.0),
		Vector3(0, -0.23, 0), _mats.get_mat("snow"))
	# Сугробы у стен — рваный силуэт вместо ровной плиты.
	for p: Vector3 in [Vector3(-13.5, 0, 3.0), Vector3(13.8, 0, -2.0),
		Vector3(-6.0, 0, 9.4), Vector3(7.5, 0, 9.6)]:
		Kit.box(self, _body, Vector3(4.2, 0.45, 2.4), p + Vector3(0, 0.22, 0),
			_mats.get_mat("snow"))

func _path() -> void:
	# Дорожка и крыльцо заподлицо с полом (порог ≤2 см) — без ступеней,
	# которые блокировали бы проход игрока через входную дверь.
	Kit.box(self, _body, Vector3(2.2, 0.06, 9.0), Vector3(0.5, -0.03, 12.4),
		_mats.get_mat("asphalt"))
	Kit.box(self, _body, Vector3(3.0, 0.16, 1.6), Vector3(0.5, -0.10, 8.7),
		_mats.get_mat("floor_concrete"))
	Kit.decor(self, Vector3(3.2, 0.10, 0.30), Vector3(0.5, 2.55, 8.35),
		_mats.get_mat("metal_dark"))

func _fence() -> void:
	var half := L.YARD_HALF - 1.0
	var mat := _mats.get_mat("metal_dark")
	for i in range(-6, 7):
		var t := float(i) * 4.6
		for p: Vector3 in [Vector3(t, 0, -half), Vector3(t, 0, half),
			Vector3(-half, 0, t), Vector3(half, 0, t)]:
			Kit.box(self, _body, Vector3(0.12, 2.4, 0.12), p + Vector3(0, 1.2, 0), mat)
	for y: float in [0.9, 1.9]:
		Kit.decor(self, Vector3(half * 2.0, 0.06, 0.06), Vector3(0, y, -half), mat)
		Kit.decor(self, Vector3(half * 2.0, 0.06, 0.06), Vector3(0, y, half), mat)
		Kit.decor(self, Vector3(0.06, 0.06, half * 2.0), Vector3(-half, y, 0), mat)
		Kit.decor(self, Vector3(0.06, 0.06, half * 2.0), Vector3(half, y, 0), mat)

func _radio_tower() -> void:
	var base := L.TOWER_POS
	var mat := _mats.get_mat("metal")
	var h := 18.0
	var leg := 0.9
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			Kit.box(self, _body, Vector3(0.16, h, 0.16),
				base + Vector3(sx * leg, h * 0.5, sz * leg), mat)
	var rung := 0
	while rung < 9:
		var y := 1.2 + float(rung) * 1.9
		Kit.decor(self, Vector3(leg * 2.0, 0.08, 0.08), base + Vector3(0, y, -leg), mat)
		Kit.decor(self, Vector3(leg * 2.0, 0.08, 0.08), base + Vector3(0, y, leg), mat)
		Kit.decor(self, Vector3(0.08, 0.08, leg * 2.0), base + Vector3(-leg, y, 0), mat)
		Kit.decor(self, Vector3(0.08, 0.08, leg * 2.0), base + Vector3(leg, y, 0), mat)
		rung += 1
	Kit.decor(self, Vector3(0.10, 2.6, 0.10), base + Vector3(0, h + 1.3, 0), mat)
	var beacon := OmniLight3D.new()
	beacon.position = base + Vector3(0, h + 2.4, 0)
	beacon.light_color = Color(0.85, 0.25, 0.20)
	beacon.light_energy = 1.4
	beacon.omni_range = 9.0
	add_child(beacon)

func _fuel_tank() -> void:
	var p := L.TANK_POS
	var mat := _mats.get_mat("metal_painted")
	Kit.box(self, _body, Vector3(4.4, 2.2, 2.2), p + Vector3(0, 1.5, 0), mat)
	for sx: float in [-1.6, 1.6]:
		Kit.box(self, _body, Vector3(0.4, 0.8, 2.4), p + Vector3(sx, 0.4, 0),
			_mats.get_mat("floor_concrete"))
	Kit.decor(self, Vector3(0.18, 0.18, 5.0), p + Vector3(-2.4, 0.5, -2.5),
		_mats.get_mat("metal_dark"))

func _lighting() -> void:
	#Cold moonlight + фонарь у входа: изоляция и читаемость силуэта.
	var moon := DirectionalLight3D.new()
	moon.name = "MoonLight"
	moon.rotation_degrees = Vector3(-38.0, -35.0, 0.0)
	moon.light_color = Color(0.52, 0.62, 0.80)
	moon.light_energy = 0.35
	moon.shadow_enabled = true
	add_child(moon)
	var pole := Vector3(3.6, 0.0, 10.2)
	Kit.box(self, _body, Vector3(0.16, 4.2, 0.16), pole + Vector3(0, 2.1, 0),
		_mats.get_mat("metal_dark"))
	Kit.decor(self, Vector3(0.5, 0.16, 0.5), pole + Vector3(0, 4.2, 0),
		_mats.get_mat("lamp_warm"))
	var lamp := OmniLight3D.new()
	lamp.position = pole + Vector3(0, 4.0, 0)
	lamp.light_color = Color(0.90, 0.78, 0.55)
	lamp.light_energy = 3.0
	lamp.omni_range = 13.0
	lamp.shadow_enabled = false
	add_child(lamp)
