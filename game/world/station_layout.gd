class_name StationLayout
extends RefCounted
## StationLayout — единый источник правды по планировке метеостанции (W1.3).
## Все размеры в метрах, масштаб согласован с PlayerController (рост 1.8, радиус 0.35).
## Оси: X — восток(+)/запад(-), Z — юг(+)/север(-). Пол комнат на y=0.
## Комнаты и проёмы описаны данными, геометрия строится StationStructure —
## это исключает щели и дублирование общих стен.

const WALL_EXT := 0.30
const WALL_INT := 0.20
const DOOR_H := 2.15
const DOOR_W := 1.20
const WIN_SILL := 1.05
const WIN_TOP := 2.25

# Внутренние границы здания (по внутренним граням наружных стен).
const IN_X0 := -11.65
const IN_X1 := 11.65
const IN_Z0 := -7.65
const IN_Z1 := 7.65
# Коридор — связующий «хребет» здания.
const COR_Z0 := -1.30
const COR_Z1 := 1.30
# Центры продольных перегородок коридора.
const PART_N := -1.40
const PART_S := 1.40
# Границы комнат по Z (северные и южные).
const NORTH_Z0 := -7.65
const NORTH_Z1 := -1.50
const SOUTH_Z0 := 1.50
const SOUTH_Z1 := 7.65

const ZONE_EXTERIOR := "exterior"
const ZONE_CORRIDOR := "corridor"
const ZONE_RADIO := "radio"
const ZONE_GENERATOR := "generator"
const ZONE_LIVING := "living"
const ZONE_ARCHIVE := "archive"

## Пять игровых зон W1.3 (архив — закрытый пристрой по GDD, вне обязательного обхода).
const ZONES := [ZONE_EXTERIOR, ZONE_CORRIDOR, ZONE_RADIO, ZONE_GENERATOR, ZONE_LIVING]

## Прямоугольники помещений [x0, z0, x1, z1] + высота потолка + зона.
const ROOMS := {
	"radio": {"rect": [-11.65, -7.65, -3.20, -1.50], "ceil": 3.00, "zone": ZONE_RADIO},
	"archive": {"rect": [-3.00, -7.65, 1.00, -1.50], "ceil": 3.00, "zone": ZONE_ARCHIVE},
	"generator": {"rect": [1.20, -7.65, 11.65, -1.50], "ceil": 3.80, "zone": ZONE_GENERATOR},
	"corridor": {"rect": [-11.65, -1.30, 11.65, 1.30], "ceil": 2.80, "zone": ZONE_CORRIDOR},
	"living": {"rect": [-11.65, 1.50, -2.20, 7.65], "ceil": 3.00, "zone": ZONE_LIVING},
	"vestibule": {"rect": [-2.00, 1.50, 3.00, 7.65], "ceil": 2.80, "zone": ZONE_CORRIDOR},
	"workshop": {"rect": [3.20, 1.50, 11.65, 7.65], "ceil": 3.20, "zone": ZONE_GENERATOR},
}

## Дверные проёмы: связь зон, размеры, сторона петель, замок.
## axis: "x" — стена тянется по X, "z" — по Z. at — координата стены.
const DOORWAYS := [
	{"id": "d_radio", "axis": "x", "at": PART_N, "pos": -7.40, "w": 1.20, "h": DOOR_H,
		"from": ZONE_CORRIDOR, "to": ZONE_RADIO, "locked": false, "hinge_left": true},
	{"id": "d_archive", "axis": "x", "at": PART_N, "pos": -1.00, "w": 1.10, "h": DOOR_H,
		"from": ZONE_CORRIDOR, "to": ZONE_ARCHIVE, "locked": true, "hinge_left": true},
	{"id": "d_generator", "axis": "x", "at": PART_N, "pos": 6.40, "w": 1.50, "h": 2.30,
		"from": ZONE_CORRIDOR, "to": ZONE_GENERATOR, "locked": false, "hinge_left": false},
	{"id": "d_living", "axis": "x", "at": PART_S, "pos": -7.00, "w": 1.20, "h": DOOR_H,
		"from": ZONE_CORRIDOR, "to": ZONE_LIVING, "locked": false, "hinge_left": true},
	{"id": "d_vestibule", "axis": "x", "at": PART_S, "pos": 0.50, "w": 1.80, "h": 2.30,
		"from": ZONE_CORRIDOR, "to": ZONE_CORRIDOR, "locked": false, "hinge_left": true},
	{"id": "d_workshop", "axis": "x", "at": PART_S, "pos": 7.40, "w": 1.20, "h": DOOR_H,
		"from": ZONE_CORRIDOR, "to": ZONE_GENERATOR, "locked": false, "hinge_left": false},
	{"id": "d_main_exit", "axis": "x", "at": 7.80, "pos": 0.50, "w": 1.40, "h": 2.20,
		"from": ZONE_CORRIDOR, "to": ZONE_EXTERIOR, "locked": false, "hinge_left": true},
	{"id": "d_service_exit", "axis": "z", "at": 11.80, "pos": 4.50, "w": 1.20, "h": 2.15,
		"from": ZONE_GENERATOR, "to": ZONE_EXTERIOR, "locked": false, "hinge_left": false},
]

## Окна наружных стен: offset вдоль стены, ширина.
const WINDOWS_NORTH := [-9.0, -5.5, 3.0, 8.0]
const WINDOWS_SOUTH := [-9.0, -5.0, 6.0, 9.5]
const WINDOWS_WEST := [-4.5, 4.5]
const WINDOWS_EAST := [-4.5]

## Точки появления игрока по зонам (для тестов и спавна).
const SPAWNS := {
	ZONE_CORRIDOR: Vector3(0.0, 0.15, 0.0),
	ZONE_RADIO: Vector3(-7.40, 0.15, -4.50),
	ZONE_GENERATOR: Vector3(4.20, 0.15, -3.00),
	ZONE_LIVING: Vector3(-7.00, 0.15, 4.50),
	ZONE_EXTERIOR: Vector3(0.50, 0.15, 13.00),
	ZONE_ARCHIVE: Vector3(-0.90, 0.15, -4.50),
}

## Точки съёмки для скриншотов: позиция камеры и точка взгляда.
const VIEWPOINTS := {
	ZONE_EXTERIOR: {"pos": Vector3(2.0, 1.70, 19.0), "look": Vector3(0.5, 2.60, 7.8)},
	ZONE_CORRIDOR: {"pos": Vector3(-10.60, 1.65, 0.0), "look": Vector3(6.0, 1.50, 0.0)},
	ZONE_RADIO: {"pos": Vector3(-10.80, 1.65, -2.10), "look": Vector3(-5.5, 1.30, -6.8)},
	ZONE_GENERATOR: {"pos": Vector3(2.00, 1.70, -2.10), "look": Vector3(9.5, 1.40, -6.8)},
	ZONE_LIVING: {"pos": Vector3(-2.90, 1.65, 6.60), "look": Vector3(-9.8, 1.20, 3.40)},
	ZONE_ARCHIVE: {"pos": Vector3(-2.70, 1.65, -2.00), "look": Vector3(0.2, 1.30, -6.8)},
}

const YARD_HALF := 30.0
const TOWER_POS := Vector3(-19.0, 0.0, -15.0)
const TANK_POS := Vector3(16.5, 0.0, -6.0)

static func room_rect(room_id: String) -> Rect2:
	var r: Array = ROOMS[room_id]["rect"]
	return Rect2(r[0], r[1], r[2] - r[0], r[3] - r[1])

static func room_center(room_id: String) -> Vector3:
	var r := room_rect(room_id)
	return Vector3(r.position.x + r.size.x * 0.5, 0.0, r.position.y + r.size.y * 0.5)

## Прямоугольники зоны в плане XZ (зона может включать несколько помещений).
static func zone_rects(zone_id: String) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for room_id: String in ROOMS.keys():
		if ROOMS[room_id]["zone"] == zone_id:
			out.append(room_rect(room_id))
	if zone_id == ZONE_EXTERIOR:
		out.append(Rect2(-YARD_HALF, -YARD_HALF, YARD_HALF * 2.0, YARD_HALF * 2.0))
	return out

static func zone_at(point: Vector3) -> String:
	var p := Vector2(point.x, point.z)
	# Сначала помещения: двор перекрывает здание, поэтому проверяем его последним.
	for room_id: String in ROOMS.keys():
		if room_rect(room_id).has_point(p):
			return ROOMS[room_id]["zone"]
	for r: Rect2 in zone_rects(ZONE_EXTERIOR):
		if r.has_point(p):
			return ZONE_EXTERIOR
	return ""

static func doorway_center(d: Dictionary) -> Vector3:
	if d["axis"] == "x":
		return Vector3(d["pos"], 0.0, d["at"])
	return Vector3(d["at"], 0.0, d["pos"])
