extends Node
## DumpGeometry — выгрузка геометрии станции в JSON (W1.3).
## Работает в --headless (рендер не нужен): обходит Station и пишет каждый бокс
## с мировой позицией, базисом, размером и цветом материала.
## Запуск: godot --headless --path game res://tools/dump_geometry.tscn
## Каталог вывода: переменная окружения GEOM_DIR (по умолчанию res://_geom).
## Данные использует tools/render_station_views.py для офлайн-растеризации видов.

const StationScene := preload("res://world/station.tscn")
const L := preload("res://world/station_layout.gd")

func _ready() -> void:
	var station := StationScene.instantiate()
	add_child(station)
	var boxes: Array = []
	var lights: Array = []
	_walk(station, boxes, lights)
	var views: Dictionary = {}
	for zone_id: String in L.VIEWPOINTS.keys():
		var v: Dictionary = L.VIEWPOINTS[zone_id]
		var pos: Vector3 = v["pos"]
		var look: Vector3 = v["look"]
		views[zone_id] = {"pos": _v(pos), "look": _v(look)}
	var data := {
		"boxes": boxes,
		"lights": lights,
		"viewpoints": views,
		"zones": L.ZONES,
		"rooms": _rooms(),
		"doorways": _doorways(),
	}
	var dir := OS.get_environment("GEOM_DIR")
	if dir == "":
		dir = "res://_geom"
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir.path_join("station_geometry.json")
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		printerr("DUMP FAIL: cannot write ", path)
		get_tree().quit(1)
		return
	f.store_string(JSON.stringify(data))
	f.close()
	print("::warning::GEOMETRY_DUMP {\"boxes\": %d, \"lights\": %d, \"views\": %d}"
		% [boxes.size(), lights.size(), views.size()])
	print("DUMP OK -> ", path)
	get_tree().quit(0)

func _walk(node: Node, boxes: Array, lights: Array) -> void:
	for child in node.get_children():
		if child is MeshInstance3D and child.mesh is BoxMesh:
			var mi: MeshInstance3D = child
			var bm := mi.mesh as BoxMesh
			var t := mi.global_transform
			var size := bm.size
			var col := Color(0.55, 0.58, 0.62)
			var mat := mi.material_override as StandardMaterial3D
			if mat:
				col = mat.albedo_color
			boxes.append({
				"p": _v(t.origin),
				"bx": _v(t.basis.x), "by": _v(t.basis.y), "bz": _v(t.basis.z),
				"s": _v(size),
				"c": [col.r, col.g, col.b],
				"ceiling": mi.is_in_group("ceilings"),
			})
		elif child is OmniLight3D:
			lights.append({
				"p": _v(child.global_position),
				"c": [child.light_color.r, child.light_color.g, child.light_color.b],
				"e": child.light_energy, "r": child.omni_range,
			})
		_walk(child, boxes, lights)

func _rooms() -> Dictionary:
	var out: Dictionary = {}
	for room_id: String in L.ROOMS.keys():
		var r := L.room_rect(room_id)
		out[room_id] = {
			"rect": [r.position.x, r.position.y, r.size.x, r.size.y],
			"ceil": L.ROOMS[room_id]["ceil"],
			"zone": L.ROOMS[room_id]["zone"],
		}
	return out

func _doorways() -> Array:
	var out: Array = []
	for d: Dictionary in L.DOORWAYS:
		out.append({"id": d["id"], "axis": d["axis"], "at": d["at"], "pos": d["pos"],
			"w": d["w"], "h": d["h"], "locked": d["locked"]})
	return out

func _v(v: Vector3) -> Array:
	return [v.x, v.y, v.z]
