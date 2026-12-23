class_name PropKit
extends RefCounted
## Пропорции мебели задаются в метрах. Статические коллизии отделены от декора.
const Kit := preload("res://world/blockout_kit.gd")

## GLB подготовлены с центром на полу и фасадом по +Z.
## Все экземпляры используют общие материалы и меши PackedScene.
static func furnish(host: Node3D, model: String, p: Vector3, size: Vector3, yaw := 0.0) -> void:
	var path := "res://assets/station/" + model + ".glb"
	if not ResourceLoader.exists(path): path = "res://assets/props/" + model + ".glb"
	var scene := load(path) as PackedScene
	var prop := scene.instantiate() as Node3D
	var mesh := prop as MeshInstance3D
	if mesh == null:
		mesh = prop.find_children("*", "MeshInstance3D", true, false).front() as MeshInstance3D
	assert(mesh != null, "Ожидается объединённая модель " + model)
	var bounds := mesh.get_aabb()
	prop.scale = size / bounds.size
	prop.rotation_degrees.y = yaw
	prop.position = p - prop.basis * (bounds.get_center() - Vector3.UP * bounds.size.y * 0.5)
	prop.add_to_group("station_props")
	host.add_child(prop)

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
	mi.mesh = EdgeMesh.make(size)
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
		furnish(host, "throw_pillows_01", p + Vector3(-0.66,y + 0.18,0), Vector3(0.44,0.15,0.57), 90.0)
		_part(host,Vector3(1.10,0.078,0.84),p+Vector3(0.30,y+0.20,0),cloth)
		_part(host,Vector3(0.24,0.048,0.85),p+Vector3(-0.13,y+0.25,0),mats.get_mat("linen"),Vector3(0,-2,0))
		for edge in [-0.412,0.412]:
			Kit.pipe(host,p+Vector3(-0.22,y+0.216,edge),p+Vector3(0.81,y+0.216,edge),0.009,mats.get_mat("linen"))
	for ry: float in [0.70, 1.05, 1.40]:
		_part(host, Vector3(0.04, 0.04, 0.30), p + Vector3(0.93, ry, -0.44), frame)
	_part(host, Vector3(0.04, 1.30, 0.04), p + Vector3(0.93, 0.95, -0.30), frame)
	_part(host, Vector3(0.04, 1.30, 0.04), p + Vector3(0.93, 0.95, -0.58), frame)
	collide(body, Vector3(2.00, 1.70, 0.90), p + Vector3(0, 0.85, 0))

## Шкаф в жилом блоке.
static func wardrobe(host: Node3D, body: StaticBody3D, p: Vector3, _mats: StationMaterials) -> void:
	furnish(host, "painted_wooden_cabinet", p, Vector3(1.58, 1.77, 0.60), 180.0)
	collide(body, Vector3(1.60, 1.77, 0.60), p + Vector3(0, 0.885, 0))

static func chair(host: Node3D, p: Vector3, rot_y: float) -> void:
	furnish(host, "SchoolChair_01", p, Vector3(0.48, 0.91, 0.56), rot_y)

static func table_set(host: Node3D, body: StaticBody3D, p: Vector3, _mats: StationMaterials) -> void:
	furnish(host, "painted_wooden_table", p, Vector3(1.60, 0.77, 0.90))
	chair(host, p + Vector3(-0.54, 0, 0.65), 166.0)
	chair(host, p + Vector3(0.55, 0, 0.69), 191.0)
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
	furnish(host, "vintage_electric_kettle", p + Vector3(0.13, 0.905, -0.07),
		Vector3(0.31, 0.30, 0.24), 168.0)
	furnish(host, "plastic_thermos", p + Vector3(0.69,0.905,-0.06),Vector3(0.15,0.32,0.13),18.0)
	collide(body, Vector3(2.40, 0.90, 0.65), p + Vector3(0, 0.45, 0))

## ЭЛТ-монитор: корпус, экран (возвращается для групп), ножка. Фасад по -Z.
static func monitor(
	host: Node3D, p: Vector3, rot_y: float, mats: StationMaterials
) -> MeshInstance3D:
	var shell := mats.get_mat("metal_dark")
	_part(host, Vector3(0.50, 0.40, 0.44), p, shell, Vector3(0, rot_y, 0))
	var frame := Basis(Vector3.UP,deg_to_rad(rot_y))
	for i in 12:
		_part(host,Vector3(0.012,0.007,0.245),p+frame*Vector3(-0.175+i*0.032,0.201,0.04),mats.get_mat("trim_dark"),Vector3(0,rot_y,0))
	for i in 3:
		var q := p+frame*Vector3(0.08+i*0.047,-0.163,-0.218)
		Kit.pipe(host,q,q+frame*Vector3(0,0,-0.014),0.012,mats.get_mat("metal"))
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

## Модули стеллажей идут вдоль Z, проход ограничивает одна простая форма.
static func shelving(
	host: Node3D, body: StaticBody3D, p: Vector3, length: float, _mats: StationMaterials
) -> void:
	var count := maxi(1, roundi(length / 1.16))
	var width := length / count
	for i in count:
		var at := p + Vector3.BACK * (width * (i + 0.5) - length * 0.5)
		furnish(host, "steel_frame_shelves_01", at, Vector3(width - 0.01, 2.20, 0.55), 90.0)
	collide(body, Vector3(0.55, 2.20, length), p + Vector3(0, 1.10, 0))

static func archive_box(host: Node3D, p: Vector3, rot_y: float, _mats: StationMaterials) -> void:
	furnish(host, "cardboard_box_01", p, Vector3(0.40, 0.32, 0.52), rot_y)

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
static func bench(host: Node3D, body: StaticBody3D, p: Vector3, _mats: StationMaterials) -> void:
	furnish(host, "painted_wooden_bench", p, Vector3(1.80, 0.88, 0.48), 180.0)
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
	var engine := (load("res://assets/props/ad30.glb") as PackedScene).instantiate() as Node3D
	host.add_child(engine)
	engine.position = p
	engine.add_to_group("station_props")
	for mesh: MeshInstance3D in engine.find_children("*","MeshInstance3D",true,false):
		for i in mesh.mesh.get_surface_count():
			var base := mesh.mesh.surface_get_material(i) as StandardMaterial3D
			if base == null or base.resource_name not in ["Enamel","Casting","Turned steel"]: continue
			var coat := base.duplicate() as StandardMaterial3D
			coat.normal_texture = load("res://assets/textures/painted_metal_gray_normal.png")
			coat.normal_enabled = true
			coat.normal_scale = 0.23
			coat.roughness_texture = load("res://assets/textures/painted_metal_gray_roughness.png")
			coat.roughness = 0.86
			coat.uv1_triplanar = true
			coat.uv1_scale = Vector3.ONE*1.35
			mesh.set_surface_override_material(i,coat)
	Kit.pipe(host,p+Vector3(-1.24,2.59,-0.83),p+Vector3(-1.24,2.59,-2.46),0.084,mats.get_mat("metal_dark"))
	for dz in [-1.12,-2.34]:
		Kit.pipe(host,p+Vector3(-1.24,2.59,dz),p+Vector3(-1.24,2.59,dz-0.085),0.121,mats.get_mat("metal"))
	collide(body, Vector3(3.40, 1.60, 2.00), p + Vector3(0, 1.05, 0))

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
			0.09, mats.get_mat("gauge_face"))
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

## Печать на бумаге в мировых координатах, без подсветки сквозь стены.
static func print_on(host: Node3D, words: String, p: Vector3, angles: Vector3,
		pixel: float, ink := Color(0.16, 0.14, 0.12)) -> void:
	var label := Label3D.new()
	label.text = words
	label.font_size = 48
	label.outline_size = 0
	label.modulate = ink
	label.shaded = true
	label.double_sided = false
	label.pixel_size = pixel
	label.position = p
	label.rotation_degrees = angles
	host.add_child(label)

## Клавиши используют один меш на всю клавиатуру.
static func keys(host: Node3D, p: Vector3, cols: int, rows: int, step: float) -> void:
	var cap := BoxMesh.new()
	cap.size = Vector3(step * 0.86, 0.008, step * 0.84)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.47, 0.44, 0.39)
	cap.material = mat
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = cap
	batch.instance_count = cols * rows
	for i in batch.instance_count:
		var x := (i % cols - (cols - 1) * 0.5) * step
		var z := (floorf(float(i) / cols) - (rows - 1) * 0.5) * step
		batch.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(x, 0, z)))
	var keys_node := MultiMeshInstance3D.new()
	keys_node.multimesh = batch
	keys_node.position = p
	host.add_child(keys_node)
