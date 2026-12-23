extends Node
## Тесты локации метеостанции (W1.3).
## Часть 1 — структура и связность (без физики).
## Часть 2 — реальная физика: коллизии, отсутствие провалов, обход всех зон через проёмы.

const StationScene := preload("res://world/station.tscn")
const PlayerScene := preload("res://player/player_controller.tscn")
const L := preload("res://world/station_layout.gd")

var _check: Callable
var _station: Station

func run(check: Callable) -> void:
	_check = check
	_station = StationScene.instantiate()
	add_child(_station)
	_structure_tests()
	_visual_tests()
	await _physics_tests()
	_station.free()

func _structure_tests() -> void:
	_check.call(_station != null and _station.is_inside_tree(), "station: scene loads")
	for zone_id: String in L.ZONES:
		_check.call(_station.has_zone(zone_id), "station: zone present — " + zone_id)
		_check.call(_station.get_zone_node(zone_id) != null, "station: node built — " + zone_id)
	_check.call(_station.has_zone(L.ZONE_ARCHIVE), "station: archive annex present (GDD)")
	var doors := _station.get_doorways()
	_check.call(doors.size() == L.DOORWAYS.size(), "station: all doorways registered")
	var locked_ok := true
	var open_count := 0
	for dw: Doorway in doors:
		if dw.locked:
			locked_ok = locked_ok and dw.leaf != null
		else:
			open_count += 1
	_check.call(locked_ok, "station: locked doorway has closed leaf")
	_check.call(open_count == 7, "station: seven passable doorways")
	# Связность: из коридора достижимы все пять зон.
	var graph := _station.get_zone_graph()
	var seen := _reachable(graph, L.ZONE_CORRIDOR)
	for zone_id: String in L.ZONES:
		_check.call(seen.has(zone_id), "connectivity: reachable — " + zone_id)
	# Проёмы соразмерны игроку (рост 1.8, диаметр капсулы 0.7).
	var size_ok := true
	for dw: Doorway in doors:
		if dw.height < 1.95 or dw.width < 0.95:
			size_ok = false
	_check.call(size_ok, "doorways: clear player height and width")
	# Точки спавна попадают в свою зону.
	for zone_id: String in L.ZONES:
		var spawn := _station.get_zone_spawn(zone_id)
		_check.call(_station.get_zone_at(spawn) == zone_id, "spawn: inside zone — " + zone_id)
	var views := _station.get_viewpoints()
	var views_ok := true
	for zone_id: String in L.ZONES:
		views_ok = views_ok and views.has(zone_id)
	_check.call(views_ok, "station: viewpoints for all zones")

func _reachable(graph: Dictionary, start: String) -> Array:
	var seen: Array = [start]
	var queue: Array = [start]
	while queue.size() > 0:
		var cur: String = queue.pop_front()
		for n: String in graph[cur]:
			if not seen.has(n):
				seen.append(n)
				queue.append(n)
	return seen

func _physics_tests() -> void:
	# Ускоряем прогон: шаг физики остаётся 1/60, кадров в секунду больше.
	Engine.time_scale = 3.0
	var p: PlayerController = PlayerScene.instantiate()
	add_child(p)
	# Оседание на пол в каждой зоне — проверка отсутствия провалов.
	for zone_id: String in L.ZONES:
		p.velocity = Vector3.ZERO
		p.global_position = _station.get_zone_spawn(zone_id) + Vector3(0, 0.4, 0)
		for i in range(45):
			await get_tree().physics_frame
		_check.call(p.is_on_floor(), "physics: floor holds — " + zone_id)
		_check.call(p.global_position.y > -0.35, "physics: no fall-through — " + zone_id)
	# Глухая стена не пропускает игрока (идём перпендикулярно, x=2.5 — вне проёмов).
	p.set_physics_process(false)
	p.velocity = Vector3.ZERO
	p.global_position = Vector3(2.5, 0.05, 0.0)
	var wall := await _walk_path(p, [Vector3(2.5, 0, -4.0)])
	_check.call(p.global_position.z > -1.45, "collision: solid wall blocks player")
	_check.call(wall["min_y"] > -0.35, "collision: no floor gap near wall")
	# Запертый архив недоступен.
	p.velocity = Vector3.ZERO
	p.global_position = Vector3(-1.0, 0.05, 0.0)
	var arch := await _walk_path(p, [Vector3(-1.0, 0, -4.0)])
	_check.call(p.global_position.z > -1.45, "collision: locked archive blocks player")
	_check.call(arch["min_y"] > -0.35, "collision: no gap at archive door")
	# Обход всех зон из коридора через дверные проёмы.
	# W1.4: двери закрыты по умолчанию — открываем их тем же действием,
	# которым пользуется игрок (Interactable.interact), и идём дальше.
	for zone_id: String in [L.ZONE_RADIO, L.ZONE_GENERATOR, L.ZONE_LIVING, L.ZONE_EXTERIOR]:
		_open_route_doors(zone_id)
		p.velocity = Vector3.ZERO
		p.global_position = L.SPAWNS[L.ZONE_CORRIDOR]
		var res := await _walk_path(p, _path_to(zone_id))
		_check.call(res["arrived"], "traversal: walked into — " + zone_id)
		_check.call(_station.get_zone_at(p.global_position) == zone_id,
			"traversal: zone detected — " + zone_id)
		_check.call(res["min_y"] > -0.35, "traversal: no fall-through — " + zone_id)
	p.free()
	Engine.time_scale = 1.0

## Открывает двери на маршруте в зону (реальное действие W1.4, не телепорт).
func _open_route_doors(zone_id: String) -> void:
	var ids := {
		L.ZONE_RADIO: ["d_radio"],
		L.ZONE_GENERATOR: ["d_generator"],
		L.ZONE_LIVING: ["d_living"],
		L.ZONE_EXTERIOR: ["d_vestibule", "d_main_exit"],
	}
	for door_id: String in ids.get(zone_id, []):
		for node in get_tree().get_nodes_in_group("interactables"):
			if node is Door and node.interactable_id == door_id:
				node.interact(null)
				node.set_open_immediate(true)

## Маршрут через проёмы: подход, пересечение стены, вход в зону.
func _path_to(zone_id: String) -> Array:
	match zone_id:
		L.ZONE_RADIO:
			return [Vector3(-7.4, 0, -0.6), Vector3(-7.4, 0, -1.4),
				Vector3(-7.4, 0, -2.4), Vector3(-7.4, 0, -4.5)]
		L.ZONE_GENERATOR:
			return [Vector3(6.4, 0, -0.6), Vector3(6.4, 0, -1.4),
				Vector3(6.4, 0, -2.4), Vector3(4.2, 0, -3.0)]
		L.ZONE_LIVING:
			return [Vector3(-7.0, 0, 0.6), Vector3(-7.0, 0, 1.4),
				Vector3(-7.0, 0, 2.4), Vector3(-7.0, 0, 4.5)]
		L.ZONE_EXTERIOR:
			return [Vector3(0.5, 0, 0.6), Vector3(0.5, 0, 1.4), Vector3(0.5, 0, 4.5),
				Vector3(0.5, 0, 7.0), Vector3(0.5, 0, 7.8), Vector3(0.5, 0, 9.6),
				Vector3(0.5, 0, 13.0)]
	return []

## Ведёт тело игрока по точкам реальной физикой (move_and_slide), минуя ввод.
func _walk_path(p: PlayerController, points: Array) -> Dictionary:
	var min_y := 999.0
	var arrived := true
	var dt := 1.0 / float(Engine.physics_ticks_per_second)
	for target: Vector3 in points:
		var ok := false
		for i in range(300):
			var to := target - p.global_position
			to.y = 0.0
			if to.length() < 0.30:
				ok = true
				break
			var dir := to.normalized()
			var vy := p.velocity.y
			if p.is_on_floor():
				vy = -0.5
			else:
				vy -= 20.0 * dt
			p.velocity = Vector3(dir.x * 2.6, vy, dir.z * 2.6)
			p.move_and_slide()
			min_y = minf(min_y, p.global_position.y)
			await get_tree().physics_frame
		if not ok:
			arrived = false
			break
	return {"arrived": arrived, "min_y": min_y}

func _visual_tests() -> void:
	var models := {}
	var valid := true
	for prop: Node in get_tree().get_nodes_in_group("station_props"):
		if not _station.is_ancestor_of(prop):
			continue
		models[prop.scene_file_path.get_file()] = true
		var parts := prop.find_children("*", "MeshInstance3D", true, false)
		valid = valid and not parts.is_empty()
		for part: MeshInstance3D in parts:
			valid = valid and part.mesh != null and part.get_active_material(0) != null
	_check.call(valid and models.size() >= 14, "station: detailed props load with materials")
	var signs := get_tree().get_nodes_in_group("room_signs")
	_check.call(signs.size() == 6, "station: room signs cover six corridor doors")
	var corridor := _station.get_zone_node(L.ZONE_CORRIDOR)
	var sw := corridor.get_node("corridor_lights") as SwitchInteractable
	var linked := sw.get_targets().size() == 6
	for on: bool in [false, true]:
		sw.set_state(on)
		for lamp: Light3D in sw.get_targets():
			linked = linked and lamp.is_visible_in_tree() == on and lamp.get_child_count() == 2
			for tube: Node3D in lamp.get_children():
				linked = linked and tube.is_visible_in_tree() == on
	_check.call(linked, "station: switch controls corridor spots and luminous tubes")
