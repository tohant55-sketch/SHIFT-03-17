extends Node3D
## StationStructure — полы, потолки, наружный контур и перегородки (W1.3).
## Строится строго из StationLayout: общие стены возводятся один раз,
## проёмы вырезаются сегментами — щели и дубли коллизий исключены.

const Kit := preload("res://world/blockout_kit.gd")
const L := preload("res://world/station_layout.gd")
const DoorwayScript := preload("res://world/doorway.gd")
const Factory := preload("res://interaction/interactable_factory.gd")

var _mats: StationMaterials
var _body: StaticBody3D

func build(mats: StationMaterials) -> void:
	_mats = mats
	_body = StaticBody3D.new()
	_body.name = "StructureBody"
	_body.collision_layer = 1
	_body.collision_mask = 0
	add_child(_body)
	_build_floors()
	_build_ceilings()
	_build_shell()
	_build_partitions()
	_build_doorways()

func _slab(rect: Rect2, top_y: float, thick: float, mat: Material) -> MeshInstance3D:
	var size := Vector3(rect.size.x, thick, rect.size.y)
	var pos := Vector3(
		rect.position.x + rect.size.x * 0.5, top_y - thick * 0.5,
		rect.position.y + rect.size.y * 0.5)
	return Kit.box(self, _body, size, pos, mat)

func _build_floors() -> void:
	# Полы с запасом 0.1 под перегородки — стыки перекрыты, провалиться некуда.
	var pad := 0.12
	for room_id: String in L.ROOMS.keys():
		var r := L.room_rect(room_id).grow(pad)
		var key := "floor_concrete"
		if room_id == "generator" or room_id == "workshop":
			key = "floor_metal"
		elif room_id == "living":
			key = "floor_wood"
		_slab(r, 0.0, 0.30, _mats.get_mat(key))

func _build_ceilings() -> void:
	for room_id: String in L.ROOMS.keys():
		var r := L.room_rect(room_id).grow(0.12)
		var h: float = L.ROOMS[room_id]["ceil"]
		var mi := _slab(r, h + 0.25, 0.25, _mats.get_mat("ceiling"))
		# Группа нужна съёмке плана сверху (tools/capture_views.gd).
		mi.add_to_group("ceilings")

func _openings_for(wall_id: String) -> Array:
	var out: Array = []
	for d: Dictionary in L.DOORWAYS:
		if _doorway_wall_id(d) == wall_id:
			out.append({"offset": d["pos"], "width": d["w"], "sill": 0.0, "top": d["h"]})
	return out

func _doorway_wall_id(d: Dictionary) -> String:
	if d["axis"] == "x":
		if is_equal_approx(d["at"], L.PART_N):
			return "part_n"
		if is_equal_approx(d["at"], L.PART_S):
			return "part_s"
		if d["at"] > 0.0:
			return "shell_s"
		return "shell_n"
	return "shell_e" if d["at"] > 0.0 else "shell_w"

func _windows(offsets: Array, from: float) -> Array:
	var out: Array = []
	for o: float in offsets:
		out.append({"offset": o - from, "width": 1.60, "sill": L.WIN_SILL, "top": L.WIN_TOP})
	return out

func _build_shell() -> void:
	var h := 3.90
	var t := L.WALL_EXT
	var mat := _mats.get_mat("wall_concrete")
	# Северная и южная наружные стены (по X).
	var nx0 := Vector3(L.IN_X0 - t, 0, L.IN_Z0 - t * 0.5)
	var nx1 := Vector3(L.IN_X1 + t, 0, L.IN_Z0 - t * 0.5)
	var n_ops := _windows(L.WINDOWS_NORTH, nx0.x)
	n_ops.append_array(_shift_ops("shell_n", nx0.x))
	Kit.wall(self, _body, nx0, nx1, h, t, n_ops, mat)
	var sx0 := Vector3(L.IN_X0 - t, 0, L.IN_Z1 + t * 0.5)
	var sx1 := Vector3(L.IN_X1 + t, 0, L.IN_Z1 + t * 0.5)
	var s_ops := _windows(L.WINDOWS_SOUTH, sx0.x)
	s_ops.append_array(_shift_ops("shell_s", sx0.x))
	Kit.wall(self, _body, sx0, sx1, h, t, s_ops, mat)
	# Западная и восточная (по Z).
	var wz0 := Vector3(L.IN_X0 - t * 0.5, 0, L.IN_Z0 - t)
	var wz1 := Vector3(L.IN_X0 - t * 0.5, 0, L.IN_Z1 + t)
	Kit.wall(self, _body, wz0, wz1, h, t, _windows(L.WINDOWS_WEST, wz0.z), mat)
	var ez0 := Vector3(L.IN_X1 + t * 0.5, 0, L.IN_Z0 - t)
	var ez1 := Vector3(L.IN_X1 + t * 0.5, 0, L.IN_Z1 + t)
	var e_ops := _windows(L.WINDOWS_EAST, ez0.z)
	e_ops.append_array(_shift_ops("shell_e", ez0.z))
	Kit.wall(self, _body, ez0, ez1, h, t, e_ops, mat)
	_glazing()
	_roof()
	_facade()

func _glazing() -> void:
	var glass := _mats.get_mat("glass")
	var frame := _mats.get_mat("metal_dark")
	for x: float in L.WINDOWS_NORTH:
		Kit.window_glass(self, Vector3(x, 0, L.IN_Z0 - L.WALL_EXT * 0.5), true,
			1.60, L.WIN_SILL, L.WIN_TOP, L.WALL_EXT, glass, frame)
	for x: float in L.WINDOWS_SOUTH:
		Kit.window_glass(self, Vector3(x, 0, L.IN_Z1 + L.WALL_EXT * 0.5), true,
			1.60, L.WIN_SILL, L.WIN_TOP, L.WALL_EXT, glass, frame)
	for z: float in L.WINDOWS_WEST:
		Kit.window_glass(self, Vector3(L.IN_X0 - L.WALL_EXT * 0.5, 0, z), false,
			1.60, L.WIN_SILL, L.WIN_TOP, L.WALL_EXT, glass, frame)
	for z: float in L.WINDOWS_EAST:
		Kit.window_glass(self, Vector3(L.IN_X1 + L.WALL_EXT * 0.5, 0, z), false,
			1.60, L.WIN_SILL, L.WIN_TOP, L.WALL_EXT, glass, frame)

func _roof() -> void:
	var size := Vector3(24.6, 0.35, 16.6)
	var slab := Kit.box(self, _body, size, Vector3(0, 4.07, 0), _mats.get_mat("metal_dark"))
	slab.add_to_group("ceilings")
	# Двускатная кровля поверх несущей плиты. Наклон, фальцы, карнизы.
	var pitch := 13.0
	for side: float in [-1,1]:
		var panel := PropKit.part(self, Vector3(24.9,0.12,8.65), Vector3(0,5.08,side*4.18), _mats.get_mat("roof"), Vector3(side*pitch,0,0))
		panel.add_to_group("ceilings")
		var crust := PropKit.part(self, Vector3(24.5,0.10,8.25), Vector3(0,5.20,side*4.11), _mats.get_mat("snow"), Vector3(side*pitch,0,0))
		crust.add_to_group("ceilings")
		for x in [-11.4,-5.7,0.0,5.7,11.4]:
			var seam := PropKit.part(self,Vector3(0.06,0.09,8.4),Vector3(x,5.27,side*4.18),_mats.get_mat("metal_dark"), Vector3(side*pitch,0,0))
			seam.add_to_group("ceilings")
		var gutter := Kit.decor(self,Vector3(25.0,0.18,0.24),Vector3(0,4.14,side*8.46),_mats.get_mat("metal_dark"))
		gutter.add_to_group("ceilings")
	var ridge := Kit.decor(self,Vector3(24.9,0.16,0.33),Vector3(0,6.11,0),_mats.get_mat("roof"))
	ridge.add_to_group("ceilings")
	# Торцевые треугольники закрывают чердачное пространство.
	for x: float in [-12.18,12.18]:
		var mesh := SurfaceTool.new()
		mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
		for p: Vector3 in [Vector3(x,4.22,-8.25),Vector3(x,6.03,0),Vector3(x,4.22,8.25),Vector3(x,4.22,8.25),Vector3(x,6.03,0),Vector3(x,4.22,-8.25)]:
			mesh.set_uv(Vector2(p.z,p.y)*0.4)
			mesh.add_vertex(p)
		mesh.generate_normals()
		var end := MeshInstance3D.new()
		end.mesh = mesh.commit()
		end.material_override = _mats.get_mat("roof")
		end.add_to_group("ceilings")
		add_child(end)

func _facade() -> void:
	var dark := _mats.get_mat("metal_dark")
	var metal := _mats.get_mat("metal_painted")
	# Верхние водостоки и оголовки по четырём углам, не пересекающие проёмы.
	for x: float in [-11.35,11.35]:
		for z: float in [-8.0,8.0]:
			Kit.pipe(self,Vector3(x,0.26,z),Vector3(x,3.98,z),0.065,dark)
			Kit.pipe(self,Vector3(x,3.98,z),Vector3(x,4.18,z+signf(z)*0.36),0.065,dark)
			Kit.pipe(self,Vector3(x,0.26,z),Vector3(x,0.12,z+signf(z)*0.34),0.065,dark)
			for y: float in [0.7,2.1,3.5]:
				Kit.decor(self,Vector3(0.20,0.10,0.16),Vector3(x,y,z),metal)
	# Наружные отливы под окнами.
	for z: float in [-8.0,8.0]:
		var offsets: Array = L.WINDOWS_NORTH if z < 0 else L.WINDOWS_SOUTH
		for x: float in offsets:
			PropKit.part(self,Vector3(1.82,0.06,0.34),Vector3(x,1.022,z),dark,Vector3(signf(z)*6,0,0))
	for x: float in [-12.0,12.0]:
		var offsets: Array = L.WINDOWS_WEST if x < 0 else L.WINDOWS_EAST
		for z: float in offsets:
			PropKit.part(self,Vector3(0.34,0.06,1.82),Vector3(x,1.022,z),dark,Vector3(0,0,-signf(x)*6))
	# Несущий козырёк, табличка объекта, крепёж над дверью.
	PropKit.part(self,Vector3(3.35,0.12,1.36),Vector3(0.5,2.88,8.46),_mats.get_mat("roof"),Vector3(7,0,0))
	PropKit.part(self,Vector3(3.22,0.10,1.22),Vector3(0.5,3.00,8.44),_mats.get_mat("snow"),Vector3(7,0,0))
	for x: float in [-0.95,1.95]:
		Kit.pipe(self,Vector3(x,2.36,8.02),Vector3(x,2.83,8.92),0.035,dark)
	Kit.decor(self,Vector3(2.40,0.42,0.09),Vector3(0.5,3.34,8.02),_mats.get_mat("sign"))
	PropKit.print_on(self,"МЕТЕОСТАНЦИЯ № 17",Vector3(0.5,3.37,8.072),Vector3.ZERO,0.0027,Color(0.81,0.85,0.80))
	PropKit.print_on(self,"2014   /   СЕВЕРНЫЙ УЧАСТОК",Vector3(0.5,3.23,8.072),Vector3.ZERO,0.0015,Color(0.68,0.74,0.70))

func _build_partitions() -> void:
	var t := L.WALL_INT
	var mat := _mats.get_mat("wall_panel")
	# Продольные стены коридора — общие для всех комнат, строятся один раз.
	Kit.wall(self, _body,
		Vector3(L.IN_X0, 0, L.PART_N), Vector3(L.IN_X1, 0, L.PART_N),
		3.90, t, _shift_ops("part_n", L.IN_X0), mat)
	Kit.wall(self, _body,
		Vector3(L.IN_X0, 0, L.PART_S), Vector3(L.IN_X1, 0, L.PART_S),
		3.90, t, _shift_ops("part_s", L.IN_X0), mat)
	# Поперечные перегородки между комнатами.
	for x: float in [-3.10, 1.10]:
		Kit.wall(self, _body,
			Vector3(x, 0, L.NORTH_Z0), Vector3(x, 0, L.NORTH_Z1), 3.90, t, [], mat)
	for x: float in [-2.10, 3.10]:
		Kit.wall(self, _body,
			Vector3(x, 0, L.SOUTH_Z0), Vector3(x, 0, L.SOUTH_Z1), 3.90, t, [], mat)

## Смещения проёмов/окон в локальные координаты стены (от её начала).
func _shift_ops(wall_id: String, origin: float) -> Array:
	var out: Array = []
	for op: Dictionary in _openings_for(wall_id):
		out.append({"offset": op["offset"] - origin, "width": op["width"],
			"sill": op["sill"], "top": op["top"]})
	return out

func _build_doorways() -> void:
	for d: Dictionary in L.DOORWAYS:
		var dw: Doorway = DoorwayScript.new()
		dw.name = d["id"]
		dw.doorway_id = d["id"]
		dw.from_zone = d["from"]
		dw.to_zone = d["to"]
		dw.width = d["w"]
		dw.height = d["h"]
		dw.along_x = d["axis"] == "x"
		dw.hinge_left = d["hinge_left"]
		dw.locked = d["locked"]
		dw.position = L.doorway_center(d)
		add_child(dw)
		var thick := L.WALL_EXT if d["id"].begins_with("d_main") \
			or d["id"].begins_with("d_service") else L.WALL_INT
		Kit.door_frame(self, dw.position, dw.along_x, dw.width, dw.height,
			thick, _mats.get_mat("trim_dark"))
		# W1.4: в каждом проёме — реальная дверь с состояниями и коллизией.
		var swing := 1.0
		if d["axis"] == "x" and d["at"] > 0.0:
			swing = -1.0
		var unlock_clock := "04:00" if d["id"] == "d_archive" else ""
		Factory.door_in_doorway(self, dw, swing, unlock_clock)
