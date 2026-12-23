class_name PresenceFigure
extends Node3D
## PresenceFigure — процедурный силуэт «Неизвестного» (W3.2, GDD §6.1, §7).
##
## Границы (docs/W3-2-PLAN.md §1.3, §9.3, §10.1):
## - НИКАКОЙ коллизии: нет StaticBody3D/Area3D/CollisionShape3D, поэтому фигура
##   не блокирует игрока, проходы, двери, луч взаимодействия (mask 3) и
##   головоломки; игрок проходит сквозь неё (§7.5).
## - Никаких новых источников света (GDD §11.3, RK-10): материал shaded, силуэт
##   читается контрастом к снегу (0.78/0.82/0.88) и лунному свету (0.35).
## - Никакого перемещения к игроку и скелетной анимации: поворот только по yaw в
##   момент появления (face_toward) — погоня исключена (GDD §6.1, §6.2).
## - Узел создаётся директором ОДИН раз в _ready и переиспользуется: появления —
##   это show_at()/set_alpha()/hide_now(), а не инстанцирование (§5.1, §9.3).
##
## Композиция (§10.1): капсула-пальто r 0.26 / h 1.55, плечи 0.62 × 0.30 × 0.26,
## голова-сфера r 0.15 — итоговый рост 1.85 м (игрок 1.80). Дополнено деталями
## силуэта (ботинки, руки, воротник, планка пальто), чтобы фигура не читалась
## примитивной заглушкой (требование пользователя к визуальному качеству);
## габарит и базовые примитивы §10.1 сохранены.

## Полный рост силуэта, м — сверяется с policy.figure_height в enemy_events.json.
const FIGURE_HEIGHT := 1.85
## Опорная точка проверки видимости (§7.1 п.1): камера → global_position + 1.5.
const VIEW_HEIGHT := 1.5
## Для позы у окна (§10.1): видимая часть силуэта — на уровне подоконника + 0.35.
const VIEW_HEIGHT_WINDOW := 1.40

## Почти чёрная шершавая ткань (§10.1).
const BODY_COLOR := Color(0.035, 0.038, 0.045, 1.0)
const HEAD_COLOR := Color(0.055, 0.058, 0.066, 1.0)

var _mat: StandardMaterial3D
var _head_mat: StandardMaterial3D
var _meshes: Array[MeshInstance3D] = []
var _alpha: float = 0.0
var _shown: bool = false
var _stance: String = "stand"


func _ready() -> void:
	_build_materials()
	_build_body()
	# Проявлений нет, пока директор не вызвал show_at().
	visible = false
	process_mode = Node.PROCESS_MODE_PAUSABLE


func _build_materials() -> void:
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = BODY_COLOR
	_mat.roughness = 1.0
	_mat.metallic = 0.0
	# Прозрачность нужна только для плавного появления/исчезновения (§10.2):
	# fade идёт через albedo_color.a, а не щелчком visible.
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	_mat.cull_mode = BaseMaterial3D.CULL_BACK
	_head_mat = _mat.duplicate() as StandardMaterial3D
	_head_mat.albedo_color = HEAD_COLOR


func _build_body() -> void:
	# V5: полноценная фигура вместо капсульной заглушки: плащ-юбка конусом,
	# торс, покатые плечи, руки-цилиндры, воротник-стойка, шапка с полями,
	# ботинки, пояс и планка. Рост 1.85 м и опорные высоты §10.1 сохранены.
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0.16, 0.10, 0.30), Vector3(side * 0.12, 0.05, 0.05), _mat)
	# Плащ: юбка-конус от пояса до щиколоток + торс.
	_cyl(0.24, 0.36, 0.95, Vector3(0.0, 0.58, 0.0), _mat)
	_cyl(0.235, 0.26, 0.50, Vector3(0.0, 1.28, 0.0), _mat)
	# Покатые плечи §10.1 (габарит 0.62 по X).
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0.20, 0.16, 0.26), Vector3(side * 0.24, 1.46, 0.0), _mat,
			Vector3(0, 0, side * -14.0))
	_box(Vector3(0.40, 0.22, 0.26), Vector3(0.0, 1.47, 0.0), _mat)
	# Руки вдоль тела, слегка наружу; кисти ниже полы плаща.
	for side: float in [-1.0, 1.0]:
		_cyl(0.055, 0.065, 0.60, Vector3(side * 0.315, 1.10, 0.02), _mat,
			Vector3(0, 0, side * 6.0))
		_box(Vector3(0.09, 0.14, 0.11), Vector3(side * 0.345, 0.76, 0.03), _mat)
	# Планка застёжки, пояс, полы плаща.
	_box(Vector3(0.09, 0.66, 0.05), Vector3(0.0, 1.02, 0.245), _mat)
	_box(Vector3(0.46, 0.07, 0.42), Vector3(0.0, 1.04, 0.0), _mat)
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0.14, 0.05, 0.10), Vector3(side * 0.16, 0.86, 0.27), _mat)
	# Воротник-стойка конусом, шея, голова §10.1 (верх 1.85).
	_cyl(0.13, 0.19, 0.12, Vector3(0.0, 1.585, 0.0), _mat)
	_cyl(0.055, 0.055, 0.06, Vector3(0.0, 1.62, 0.0), _head_mat)
	_sphere(0.15, Vector3(0.0, 1.70, 0.0), _head_mat)
	# Шапка-ушанка: купол + поля.
	_sphere(0.155, Vector3(0.0, 1.775, 0.0), _mat)
	_cyl(0.16, 0.16, 0.05, Vector3(0.0, 1.72, 0.0), _mat)

func _box(size: Vector3, pos: Vector3, mat: StandardMaterial3D,
	rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot
	# Тени силуэта выключены: меньше артефактов и нагрузки в программном GL (CI).
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_meshes.append(mi)
	return mi


func _cyl(rt: float, rb: float, h: float, pos: Vector3, mat: StandardMaterial3D,
	rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = rt
	mesh.bottom_radius = rb
	mesh.height = h
	mesh.radial_segments = 14
	mesh.rings = 3
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_meshes.append(mi)
	return mi

func _sphere(radius: float, pos: Vector3, mat: StandardMaterial3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_meshes.append(mi)
	return mi


# --- Публичный API (директор) ---

## Появление: pos — основание силуэта (y = пол/земля), stance — поза из данных.
## Повторный вызов переставляет ЕДИНСТВЕННЫЙ экземпляр: дублей не создаёт.
func show_at(pos: Vector3, stance: String) -> void:
	_stance = stance
	global_position = pos
	rotation = Vector3.ZERO
	_apply_stance()
	_shown = true
	visible = true
	set_alpha(0.0)


## Поворот к игроку в момент появления (только yaw, наклон не меняется):
## «он смотрит на тебя». Перемещения к игроку нет — это не погоня (§1.3, §7.2).
func face_toward(target: Vector3) -> void:
	var flat := Vector3(target.x, global_position.y, target.z)
	if flat.distance_to(global_position) < 0.05:
		return
	var dir := (flat - global_position).normalized()
	rotation.y = atan2(dir.x, dir.z) + PI


## Минимальные вариации позы (§10.1): stand прямо, doorway/window — лёгкий наклон,
## чтобы силуэт не был идентичным во всех проявлениях.
func _apply_stance() -> void:
	match _stance:
		"doorway":
			rotation.z = deg_to_rad(2.5)
		"window":
			rotation.z = deg_to_rad(-1.5)
		_:
			rotation.z = 0.0


func set_alpha(value: float) -> void:
	_alpha = clampf(value, 0.0, 1.0)
	if _mat:
		_mat.albedo_color = Color(BODY_COLOR.r, BODY_COLOR.g, BODY_COLOR.b, _alpha)
	if _head_mat:
		_head_mat.albedo_color = Color(HEAD_COLOR.r, HEAD_COLOR.g, HEAD_COLOR.b, _alpha)
	# Полностью прозрачный силуэт скрываем: нет артефактов сортировки со стеклом.
	visible = _shown and _alpha > 0.02


func get_alpha() -> float:
	return _alpha


## Мгновенное снятие проявления (потеря цели, подавление, сброс, новая игра).
func hide_now() -> void:
	_shown = false
	_alpha = 0.0
	if _mat:
		_mat.albedo_color = Color(BODY_COLOR.r, BODY_COLOR.g, BODY_COLOR.b, 0.0)
	if _head_mat:
		_head_mat.albedo_color = Color(HEAD_COLOR.r, HEAD_COLOR.g, HEAD_COLOR.b, 0.0)
	visible = false


func is_figure_visible() -> bool:
	return _shown and visible and _alpha > 0.02


func is_shown() -> bool:
	return _shown


func get_stance() -> String:
	return _stance


## Точка для frustum/raycast-проверки (§7.1): для позы у окна — на уровне
## светового проёма (§10.1), иначе — 1.5 м от основания.
func get_view_point() -> Vector3:
	var h := VIEW_HEIGHT_WINDOW if _stance == "window" else VIEW_HEIGHT
	return global_position + Vector3(0.0, h, 0.0)


func get_figure_height() -> float:
	return FIGURE_HEIGHT


func get_mesh_count() -> int:
	return _meshes.size()


## Коллизий у фигуры нет и не должно быть (§1.3, §9.3): проверка для тестов.
func has_any_collision() -> bool:
	for child: Node in get_children():
		if child is CollisionObject3D or child is CollisionShape3D:
			return true
	return false
