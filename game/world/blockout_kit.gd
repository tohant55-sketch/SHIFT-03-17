class_name BlockoutKit
extends RefCounted
## BlockoutKit — модульный конструктор геометрии блокаута (W1.3).
## Один StaticBody3D на набор боксов + меши: корректные коллизии без сотен тел.
## Стены строятся сегментами вокруг проёмов — это исключает щели и сквозные стены.

## Бокс с визуалом и коллизией. collider — общий StaticBody3D набора.
static func box(
	host: Node3D, collider: StaticBody3D, size: Vector3, pos: Vector3, mat: Material
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = EdgeMesh.make(size) if collider == null and size.length() < 3.0 else mesh
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	host.add_child(mi)
	if collider != null:
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		cs.position = pos
		collider.add_child(cs)
	return mi

## Бокс только с визуалом (декор, не мешающий проходу).
static func decor(host: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	return box(host, null, size, pos, mat)

## Стена от a до b (точки на уровне пола), высотой height, толщиной thickness.
## openings: массив {offset, width, sill, top} — offset от точки a вдоль стены.
static func wall(
	host: Node3D, collider: StaticBody3D, a: Vector3, b: Vector3,
	height: float, thickness: float, openings: Array, mat: Material
) -> void:
	var delta := b - a
	var along_x := absf(delta.x) >= absf(delta.z)
	var length := delta.length()
	if length <= 0.001:
		return
	var dir := delta / length
	var sorted := openings.duplicate()
	sorted.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return p["offset"] < q["offset"])
	var cursor := 0.0
	for op: Dictionary in sorted:
		var half: float = op["width"] * 0.5
		var start: float = maxf(op["offset"] - half, 0.0)
		var stop: float = minf(op["offset"] + half, length)
		if start > cursor:
			_segment(host, collider, a, dir, along_x, cursor, start, 0.0, height, thickness, mat)
		var sill: float = op.get("sill", 0.0)
		var top: float = op.get("top", height)
		if sill > 0.0:
			_segment(host, collider, a, dir, along_x, start, stop, 0.0, sill, thickness, mat)
		if top < height:
			_segment(host, collider, a, dir, along_x, start, stop, top, height, thickness, mat)
		cursor = stop
	if cursor < length:
		_segment(host, collider, a, dir, along_x, cursor, length, 0.0, height, thickness, mat)

static func _segment(
	host: Node3D, collider: StaticBody3D, a: Vector3, dir: Vector3, along_x: bool,
	s: float, e: float, y0: float, y1: float, thickness: float, mat: Material
) -> void:
	var span := e - s
	var h := y1 - y0
	if span <= 0.001 or h <= 0.001:
		return
	var mid := a + dir * ((s + e) * 0.5)
	mid.y = (y0 + y1) * 0.5
	var size := Vector3(span, h, thickness) if along_x else Vector3(thickness, h, span)
	box(host, collider, size, mid, mat)

## Наличники дверного проёма — читаемость прохода и опора для будущей двери.
static func door_frame(
	host: Node3D, center: Vector3, along_x: bool, width: float, height: float,
	thickness: float, mat: Material
) -> void:
	var jamb := 0.07
	var depth := thickness + 0.05
	var off := width * 0.5 + jamb * 0.5
	for side: float in [-1.0, 1.0]:
		var p := center
		if along_x:
			p.x += side * off
		else:
			p.z += side * off
		p.y = height * 0.5
		var size := Vector3(jamb, height, depth) if along_x else Vector3(depth, height, jamb)
		decor(host, size, p, mat)
	var head := center
	head.y = height + jamb * 0.5
	var hs := Vector3(width + jamb * 2.0, jamb, depth) if along_x \
		else Vector3(depth, jamb, width + jamb * 2.0)
	decor(host, hs, head, mat)

## Оконное остекление + рама в проёме наружной стены.
static func window_glass(
	host: Node3D, center: Vector3, along_x: bool, width: float,
	sill: float, top: float, thickness: float, glass: Material, frame: Material
) -> void:
	var h := top - sill
	var c := center
	c.y = sill + h * 0.5
	var gs := Vector3(width, h, 0.04) if along_x else Vector3(0.04, h, width)
	decor(host, gs, c, glass)
	var bar := Vector3(width, 0.06, thickness + 0.02) if along_x \
		else Vector3(thickness + 0.02, 0.06, width)
	decor(host, bar, c, frame)
	var mullion := Vector3(0.06, h, thickness + 0.02) if along_x \
		else Vector3(thickness + 0.02, h, 0.06)
	decor(host, mullion, c, frame)

## Потолочный светильник: корпус + светящаяся панель + реальный источник света.
static func ceiling_lamp(
	host: Node3D, pos: Vector3, ceil_y: float, energy: float, warm: bool,
	mats: StationMaterials
) -> void:
	var housing := Vector3(1.10, 0.10, 0.28)
	decor(host, housing, Vector3(pos.x, ceil_y - 0.06, pos.z), mats.get_mat("metal_dark"))
	# V2: арматура плафона — отражатель и две трубы вместо светящегося бокса.
	decor(host, Vector3(1.02, 0.02, 0.24), Vector3(pos.x, ceil_y - 0.115, pos.z),
		mats.get_mat("metal"))
	var key := "lamp_warm" if warm else "lamp"
	var tubes: Array[MeshInstance3D] = []
	for dz: float in [-0.06, 0.06]:
		var tube := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.018
		cm.bottom_radius = 0.018
		cm.height = 0.96
		cm.radial_segments = 8
		cm.rings = 2
		tube.mesh = cm
		tube.basis = Basis(Quaternion(Vector3.UP, Vector3.RIGHT))
		tube.position = Vector3(pos.x, ceil_y - 0.15, pos.z + dz)
		tube.material_override = mats.get_mat(key)
		tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		host.add_child(tube)
		tubes.append(tube)
	var light := SpotLight3D.new()
	light.position = Vector3(pos.x, ceil_y - 0.22, pos.z)
	# V1: плафон светит вниз конусом (как реальная арматура) и даёт тени в рамках
	# бюджета LightBudget (постоянные источники), а не omni-кубом.
	light.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	light.spot_angle = 78.0
	light.spot_angle_attenuation = 0.85
	light.light_color = Color(0.86, 0.80, 0.66) if warm else Color(0.74, 0.82, 0.92)
	light.light_energy = energy * 0.72
	light.light_specular = 0.24
	light.shadow_blur = 1.6
	light.spot_range = 7.5
	light.shadow_enabled = false
	light.add_to_group(LightBudget.GROUP)
	host.add_child(light)
	# Скрываем светящиеся трубки вместе с выключенным светильником.
	for tube in tubes:
		tube.reparent(light, true)

## V2: труба/кабель-канал между двумя точками (CylinderMesh вместо бокса).
static func pipe(
	host: Node3D, a: Vector3, b: Vector3, radius: float, mat: Material
) -> MeshInstance3D:
	var dir := b - a
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = dir.length()
	cm.radial_segments = 12
	cm.rings = 2
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.position = (a + b) * 0.5
	mi.basis = Basis(Quaternion(Vector3.UP, dir.normalized()))
	mi.material_override = mat
	host.add_child(mi)
	return mi

## V2: полотно двери — филенки, обвязка, kick-планка, ручка-рычаг и петли.
## Канон ориентации: ширина по X, высота по Y, толщина по Z; контейнер поворачивает вызывающий.
static func door_leaf(host: Node3D, width: float, height: float, mats: StationMaterials) -> void:
	var t := 0.05
	decor(host, Vector3(width - 0.06, height - 0.06, t), Vector3(0, height * 0.5, 0),
		mats.get_mat("door"))
	for sx: float in [-1.0, 1.0]:
		decor(host, Vector3(0.07, height - 0.04, t + 0.012),
			Vector3(sx * (width * 0.5 - 0.045), height * 0.5, 0), mats.get_mat("door"))
	decor(host, Vector3(width - 0.06, 0.12, t + 0.012), Vector3(0, height - 0.10, 0),
		mats.get_mat("door"))
	decor(host, Vector3(width - 0.06, 0.16, t + 0.016), Vector3(0, 0.14, 0),
		mats.get_mat("metal_dark"))
	for py: float in [height * 0.66, height * 0.34]:
		decor(host, Vector3(width - 0.30, height * 0.22, t + 0.006), Vector3(0, py, 0),
			mats.get_mat("door"))
	decor(host, Vector3(0.05, 0.14, 0.03),
		Vector3(width * 0.5 - 0.10, 1.05, t * 0.5 + 0.02), mats.get_mat("metal_dark"))
	pipe(host, Vector3(width * 0.5 - 0.10, 1.05, t * 0.5 + 0.03),
		Vector3(width * 0.5 - 0.24, 1.05, t * 0.5 + 0.06), 0.014, mats.get_mat("metal"))
	for hy: float in [0.35, height - 0.35]:
		decor(host, Vector3(0.05, 0.14, t + 0.02), Vector3(-width * 0.5 + 0.05, hy, 0),
			mats.get_mat("metal_dark"))
