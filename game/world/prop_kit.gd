class_name PropKit
extends RefCounted
## PropKit — V3 visual overhaul: параметрический реквизит станции (мебель,
## стойки, стеллажи, радиаторы). Сборка из BoxMesh/CylinderMesh с реальными
## пропорциями и читаемыми деталями; коллизия — только основной массив
## (один StaticBody3D на зону, как в W1.3). Канон ориентации: «фасад» по -Z,
## если не указано иное; вызывающий поворачивает контейнер при необходимости.

const Kit := preload("res://world/blockout_kit.gd")

## Публичная деталь с поворотом (раскосы, козырьки, наклонные панели).
static func part(
	host: Node3D, size: Vector3, pos: Vector3, mat: Material,
	rot: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	return _part(host, size, pos, mat, rot)

static func _part(
	host: Node3D, size: Vector3, pos: Vector3, mat: Material,
	rot: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.rotation_degrees = rot
	mi.material_override = mat
	host.add_child(mi)
	return mi

static func collide(body: StaticBody3D, size: Vector3, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	cs.position = pos
	body.add_child(cs)

## Двухъярусная койка: стойки-трубы, рамы, матрас, подушка, одеяло, лесенка.
static func bunk_bed(host: Node3D, body: StaticBody3D, p: Vector3, mats: StationMaterials) -> void:
	var frame := mats.get_mat("metal_dark")
	var cloth := mats.get_mat("fabric")
	for sx: float in [-0.95, 0.95]:
		for sz: float in [-0.42, 0.42]:
			Kit.pipe(host, p + Vector3(sx, 0.0, sz), p + Vector3(sx, 1.70, sz), 0.03, frame)
	for y: float in [0.45, 1.35]:
		for sz: float in [-0.44, 0.44]:
			_part(host, Vector3(1.96, 0.06, 0.06), p + Vector3(0, y - 0.06, sz), frame)
		for sx: float in [-0.95, 0.95]:
			_part(host, Vector3(0.06, 0.06, 0.90), p + Vector3(sx, y - 0.06, 0), frame)
		_part(host, Vector3(1.90, 0.10, 0.86), p + Vector3(0, y + 0.02, 0), frame)
		_part(host, Vector3(1.86, 0.12, 0.80), p + Vector3(0, y + 0.12, 0), cloth)
		_part(host, Vector3(0.38, 0.10, 0.56), p + Vector3(-0.68, y + 0.22, 0),
			mats.get_mat("snow"))
		_part(host, Vector3(1.10, 0.07, 0.84), p + Vector3(0.30, y + 0.20, 0), cloth)
	for ry: float in [0.70, 1.05, 1.40]:
		_part(host, Vector3(0.04, 0.04, 0.30), p + Vector3(0.93, ry, -0.44), frame)
	_part(host, Vector3(0.04, 1.30, 0.04), p + Vector3(0.93, 0.95, -0.30), frame)
	_part(host, Vector3(0.04, 1.30, 0.04), p + Vector3(0.93, 0.95, -0.58), frame)
	collide(body, Vector3(2.00, 1.70, 0.90), p + Vector3(0, 0.85, 0))

## Металлический шкаф: корпус, две двери с ручками и жалюзи, ножки, крыша.
static func wardrobe(host: Node3D, body: StaticBody3D, p: Vector3, mats: StationMaterials) -> void:
	var shell := mats.get_mat("metal_painted")
	_part(host, Vector3(1.56, 2.00, 0.56), p + Vector3(0, 1.10, 0), shell)
	for sx: float in [-0.40, 0.40]:
		_part(host, Vector3(0.74, 1.80, 0.03), p + Vector3(sx, 1.10, -0.30), shell)
		_part(host, Vector3(0.03, 0.18, 0.05),
			p + Vector3(sx - signf(sx) * 0.30, 1.10, -0.33), mats.get_mat("metal_dark"))
		for vy: float in [1.72, 1.78]:
			_part(host, Vector3(0.34, 0.02, 0.02), p + Vector3(sx, vy, -0.32),
				mats.get_mat("metal_dark"))
	for sx: float in [-0.72, 0.72]:
		for sz: float in [-0.24, 0.24]:
			_part(host, Vector3(0.06, 0.10, 0.06), p + Vector3(sx, 0.05, sz),
				mats.get_mat("metal_dark"))
	_part(host, Vector3(1.62, 0.04, 0.62), p + Vector3(0, 2.12, 0), mats.get_mat("metal"))
	collide(body, Vector3(1.60, 2.10, 0.60), p + Vector3(0, 1.05, 0))

## Стул: сиденье, спинка, четыре ножки. Спинка по +Z канонически.
static func chair(host: Node3D, p: Vector3, rot_y: float, mats: StationMaterials) -> void:
	var seat := mats.get_mat("fabric")
	var leg := mats.get_mat("metal_dark")
	_part(host, Vector3(0.44, 0.06, 0.44), p + Vector3(0, 0.45, 0), seat,
		Vector3(0, rot_y, 0))
	_part(host, Vector3(0.44, 0.50, 0.06), p + Vector3(0, 0.72, 0.20), seat,
		Vector3(0, rot_y, 0))
	for sx: float in [-0.18, 0.18]:
		for sz: float in [-0.18, 0.18]:
			_part(host, Vector3(0.04, 0.44, 0.04), p + Vector3(sx, 0.22, sz), leg,
				Vector3(0, rot_y, 0))

## Стол с двумя стульями и нижней полкой.
static func table_set(host: Node3D, body: StaticBody3D, p: Vector3, mats: StationMaterials) -> void:
	var top := mats.get_mat("wood")
	var leg := mats.get_mat("metal_dark")
	_part(host, Vector3(1.60, 0.06, 0.90), p + Vector3(0, 0.74, 0), top)
	_part(host, Vector3(1.40, 0.04, 0.70), p + Vector3(0, 0.30, 0), top)
	for sx: float in [-0.70, 0.70]:
		for sz: float in [-0.35, 0.35]:
			_part(host, Vector3(0.06, 0.72, 0.06), p + Vector3(sx, 0.36, sz), leg)
	chair(host, p + Vector3(-0.75, 0, 0.62), 180.0, mats)
	chair(host, p + Vector3(0.75, 0, 0.62), 180.0, mats)
	collide(body, Vector3(1.60, 0.78, 0.90), p + Vector3(0, 0.39, 0))

## Кухонный блок: тумба, столешница, мойка с краном, фасады, верхний шкаф, чайник.
static func kitchenette(
	host: Node3D, body: StaticBody3D, p: Vector3, mats: StationMaterials
) -> void:
	var shell := mats.get_mat("metal_painted")
	_part(host, Vector3(2.40, 0.85, 0.62), p + Vector3(0, 0.43, 0), shell)
	_part(host, Vector3(2.44, 0.05, 0.66), p + Vector3(0, 0.88, 0), mats.get_mat("metal"))
	for fx: float in [-0.78, 0.0, 0.78]:
		_part(host, Vector3(0.72, 0.70, 0.03), p + Vector3(fx, 0.42, -0.32), shell)
		_part(host, Vector3(0.10, 0.03, 0.04), p + Vector3(fx, 0.72, -0.34),
			mats.get_mat("metal_dark"))
	_part(host, Vector3(0.50, 0.08, 0.40), p + Vector3(-0.70, 0.86, 0), mats.get_mat("metal_dark"))
	Kit.pipe(host, p + Vector3(-0.70, 0.90, 0.14), p + Vector3(-0.70, 1.12, 0.14), 0.02,
		mats.get_mat("metal"))
	Kit.pipe(host, p + Vector3(-0.70, 1.12, 0.14), p + Vector3(-0.70, 1.12, -0.02), 0.02,
		mats.get_mat("metal"))
	_part(host, Vector3(1.20, 0.70, 0.35), p + Vector3(0, 2.05, 0.15), mats.get_mat("wood"))
	var kettle := p + Vector3(0.75, 0.98, 0.05)
	Kit.pipe(host, kettle, kettle + Vector3(0, 0.18, 0), 0.09, mats.get_mat("metal"))
	Kit.pipe(host, kettle + Vector3(0.09, 0.12, 0), kettle + Vector3(0.16, 0.16, 0), 0.02,
		mats.get_mat("metal"))
	collide(body, Vector3(2.40, 0.90, 0.65), p + Vector3(0, 0.45, 0))

## ЭЛТ-монитор: корпус, экран (возвращается для групп), ножка. Фасад по -Z.
static func monitor(
	host: Node3D, p: Vector3, rot_y: float, mats: StationMaterials
) -> MeshInstance3D:
	var shell := mats.get_mat("metal_dark")
	_part(host, Vector3(0.50, 0.40, 0.44), p, shell, Vector3(0, rot_y, 0))
	var off := Vector3(0, 0.02, -0.23).rotated(Vector3.UP, deg_to_rad(rot_y))
	var screen := _part(host, Vector3(0.40, 0.30, 0.02), p + off,
		mats.get_mat("screen"), Vector3(0, rot_y, 0))
	_part(host, Vector3(0.20, 0.06, 0.20), p + Vector3(0, -0.23, 0), shell)
	return screen

## Аппаратная стойка: рама, блоки с ручками-шкалами и индикаторами. Фасад по +X.
static func rack(host: Node3D, body: StaticBody3D, p: Vector3, mats: StationMaterials) -> void:
	var shell := mats.get_mat("metal_dark")
	_part(host, Vector3(0.66, 2.00, 1.56), p + Vector3(0, 1.0, 0), shell)
	for i in range(5):
		var y := 0.40 + float(i) * 0.36
		_part(host, Vector3(0.04, 0.28, 1.44), p + Vector3(0.34, y, 0), mats.get_mat("metal"))
		for k in range(3):
			var z := -0.45 + float(k) * 0.45
			Kit.pipe(host, p + Vector3(0.36, y + 0.05, z), p + Vector3(0.42, y + 0.05, z),
				0.035, mats.get_mat("metal_dark"))
		_part(host, Vector3(0.02, 0.05, 0.24), p + Vector3(0.37, y - 0.08, -0.45),
			mats.get_mat("screen"))
	_part(host, Vector3(0.70, 0.06, 1.60), p + Vector3(0, 2.02, 0), shell)
	collide(body, Vector3(0.70, 2.00, 1.60), p + Vector3(0, 1.0, 0))

## Стеллаж вдоль Z: стойки, полки, косые связи.
static func shelving(
	host: Node3D, body: StaticBody3D, p: Vector3, length: float, mats: StationMaterials
) -> void:
	var post := mats.get_mat("metal")
	for sx: float in [-0.26, 0.26]:
		for sz: float in [-length * 0.5 + 0.05, length * 0.5 - 0.05]:
			_part(host, Vector3(0.05, 2.20, 0.05), p + Vector3(sx, 1.10, sz), post)
	for i in range(4):
		var y := 0.45 + float(i) * 0.55
		_part(host, Vector3(0.58, 0.04, length), p + Vector3(0, y, 0),
			mats.get_mat("metal_dark"))
	_part(host, Vector3(0.04, 0.04, length), p + Vector3(0, 2.18, 0), post)
	collide(body, Vector3(0.55, 2.20, length), p + Vector3(0, 1.10, 0))

## Архивный короб с крышкой и ярлыком.
static func archive_box(host: Node3D, p: Vector3, rot_y: float, mats: StationMaterials) -> void:
	_part(host, Vector3(0.40, 0.28, 0.58), p + Vector3(0, 0.14, 0), mats.get_mat("wood"),
		Vector3(0, rot_y, 0))
	_part(host, Vector3(0.42, 0.03, 0.60), p + Vector3(0, 0.29, 0), mats.get_mat("wood"),
		Vector3(0, rot_y, 0))
	_part(host, Vector3(0.12, 0.08, 0.01), p + Vector3(0, 0.18, -0.30),
		mats.get_mat("snow"), Vector3(0, rot_y, 0))

## Радиатор: секции-пластины и две трубы обвязки.
static func radiator(host: Node3D, p: Vector3, mats: StationMaterials) -> void:
	var fin := mats.get_mat("metal_painted")
	for i in range(7):
		_part(host, Vector3(0.05, 0.55, 0.16), p + Vector3(-0.48 + float(i) * 0.16, 0.42, 0), fin)
	Kit.pipe(host, p + Vector3(-0.55, 0.18, 0), p + Vector3(0.55, 0.18, 0), 0.03,
		mats.get_mat("metal"))
	Kit.pipe(host, p + Vector3(-0.55, 0.66, 0), p + Vector3(0.55, 0.66, 0), 0.03,
		mats.get_mat("metal"))

## Скамья тамбура и вешалка.
static func bench(host: Node3D, body: StaticBody3D, p: Vector3, mats: StationMaterials) -> void:
	var wood := mats.get_mat("wood")
	for sz: float in [-0.14, 0.0, 0.14]:
		_part(host, Vector3(1.80, 0.04, 0.12), p + Vector3(0, 0.45, sz), wood)
	for sx: float in [-0.80, 0.80]:
		_part(host, Vector3(0.06, 0.44, 0.40), p + Vector3(sx, 0.22, 0),
			mats.get_mat("metal_dark"))
	collide(body, Vector3(1.80, 0.50, 0.45), p + Vector3(0, 0.25, 0))

static func coat_rack(host: Node3D, p: Vector3, mats: StationMaterials) -> void:
	var metal := mats.get_mat("metal_dark")
	Kit.pipe(host, p, p + Vector3(0, 1.80, 0), 0.03, metal)
	Kit.pipe(host, p + Vector3(-0.20, 0.02, 0), p + Vector3(0.20, 0.02, 0), 0.05, metal)
	for a in range(4):
		var ang := float(a) * 90.0 + 45.0
		var dir := Vector3(cos(deg_to_rad(ang)), 0.35, sin(deg_to_rad(ang))).normalized()
		Kit.pipe(host, p + Vector3(0, 1.70, 0), p + Vector3(0, 1.70, 0) + dir * 0.22, 0.015,
			metal)

## Дизель-генератор: блок с рёбрами, альтернатор, коллектор, выхлоп, радиатор.
static func genset(host: Node3D, body: StaticBody3D, p: Vector3, mats: StationMaterials) -> void:
	var painted := mats.get_mat("metal_painted")
	var dark := mats.get_mat("metal_dark")
	var metal := mats.get_mat("metal")
	_part(host, Vector3(2.20, 1.10, 1.20), p + Vector3(-0.40, 0.85, 0), painted)
	for i in range(6):
		_part(host, Vector3(0.06, 0.30, 1.24),
			p + Vector3(-1.30 + float(i) * 0.36, 1.50, 0), painted)
	Kit.pipe(host, p + Vector3(0.80, 1.05, 0), p + Vector3(1.90, 1.05, 0), 0.42, metal)
	Kit.pipe(host, p + Vector3(1.90, 1.05, 0), p + Vector3(2.05, 1.05, 0), 0.30, dark)
	Kit.pipe(host, p + Vector3(-0.40, 1.45, -0.30), p + Vector3(1.20, 1.45, -0.30),
		0.07, dark)
	Kit.pipe(host, p + Vector3(1.20, 1.45, -0.30), p + Vector3(1.20, 3.60, -0.50),
		0.11, dark)
	for i in range(5):
		_part(host, Vector3(0.04, 0.90, 0.06),
			p + Vector3(-1.45, 0.90, -0.50 + float(i) * 0.25), metal)
	_part(host, Vector3(0.10, 0.90, 1.10), p + Vector3(-1.52, 0.90, 0), dark)
	_part(host, Vector3(0.50, 0.40, 0.30), p + Vector3(0.60, 1.60, 0.50), dark)
	Kit.pipe(host, p + Vector3(0.85, 1.65, 0.50), p + Vector3(0.95, 1.65, 0.50),
		0.05, metal)
	_part(host, Vector3(1.00, 0.70, 1.20), p + Vector3(-2.10, 0.60, 0), dark)
	collide(body, Vector3(3.40, 1.60, 2.00), p + Vector3(0, 1.05, 0))
	collide(body, Vector3(1.00, 0.70, 1.20), p + Vector3(-2.10, 0.60, 0))

## Электрощит: двери, приборы со стрелками, рубильники, жалюзи. Фасад по +Z.
static func switchboard(
	host: Node3D, body: StaticBody3D, p: Vector3, mats: StationMaterials
) -> void:
	var dark := mats.get_mat("metal_dark")
	_part(host, Vector3(1.80, 2.00, 0.35), p + Vector3(0, 1.10, 0), dark)
	for sx: float in [-0.45, 0.45]:
		_part(host, Vector3(0.80, 1.70, 0.04), p + Vector3(sx, 1.10, 0.19),
			mats.get_mat("metal"))
		_part(host, Vector3(0.04, 0.16, 0.05),
			p + Vector3(sx - signf(sx) * 0.34, 1.10, 0.22), dark)
	for i in range(3):
		var mx := -0.45 + float(i) * 0.45
		Kit.pipe(host, p + Vector3(mx, 1.72, 0.18), p + Vector3(mx, 1.72, 0.26),
			0.09, mats.get_mat("snow"))
		_part(host, Vector3(0.02, 0.06, 0.02), p + Vector3(mx, 1.76, 0.26), dark)
		Kit.pipe(host, p + Vector3(mx, 0.80, 0.20), p + Vector3(mx, 0.98, 0.24),
			0.025, dark)
	for vy: float in [0.30, 0.36]:
		_part(host, Vector3(1.60, 0.03, 0.03), p + Vector3(0, vy, 0.19),
			mats.get_mat("hazard"))
	collide(body, Vector3(1.80, 2.00, 0.35), p + Vector3(0, 1.10, 0))

## Верстак: полка, тиски с винтом, полка-инструмент с подвесом.
static func workbench(
	host: Node3D, body: StaticBody3D, p: Vector3, mats: StationMaterials
) -> void:
	var wood := mats.get_mat("wood")
	var dark := mats.get_mat("metal_dark")
	var metal := mats.get_mat("metal")
	_part(host, Vector3(3.60, 0.08, 0.80), p + Vector3(0, 0.90, 0), wood)
	_part(host, Vector3(3.40, 0.06, 0.60), p + Vector3(0, 0.30, 0), wood)
	for sx: float in [-1.60, 1.60]:
		_part(host, Vector3(0.10, 0.86, 0.70), p + Vector3(sx, 0.43, 0), dark)
	_part(host, Vector3(0.30, 0.16, 0.24), p + Vector3(-1.00, 1.02, 0), metal)
	_part(host, Vector3(0.10, 0.10, 0.30), p + Vector3(-0.80, 1.00, 0), dark)
	Kit.pipe(host, p + Vector3(-0.72, 1.00, 0), p + Vector3(-0.60, 1.00, 0), 0.02, metal)
	_part(host, Vector3(3.40, 0.90, 0.04), p + Vector3(0, 1.60, 0.38), wood)
	for i in range(4):
		_part(host, Vector3(0.05, 0.30, 0.03),
			p + Vector3(-1.20 + float(i) * 0.80, 1.40, 0.36), metal)
	collide(body, Vector3(3.60, 0.94, 0.80), p + Vector3(0, 0.47, 0))
