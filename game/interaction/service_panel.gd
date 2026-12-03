class_name ServicePanel
extends Interactable
## ServicePanel — техническая сервисная панель (W1.6, демонстрация механики
## предохранителя GDD §5.1 по решению пользователя). НЕ сюжетная дверь:
## не входит в DOORWAYS, без дверной анимации и таймингов, не ставит сюжетных
## флагов и не влияет на концовки и планировку.
##
## Механика требуемого предмета W1.4: без предохранителя взаимодействие
## отклоняется с подсказкой-причиной; с предохранителем панель открывается,
## предохранитель расходуется ПОСЛЕ успешного действия (атомарность W1.6).

var _is_open: bool = false
var _base_mesh: MeshInstance3D
var _cover: MeshInstance3D

func _ready() -> void:
	super()
	build()

func build() -> void:
	if _base_mesh != null:
		return
	action_verb = "Открыть"
	if display_name == "Объект":
		display_name = "Сервисная панель"
	required_item_id = "spare_fuse"
	required_item_hint = "Нужен запасной предохранитель"
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.25, 0.27, 0.30)
	mat.metallic = 0.4
	mat.roughness = 0.6
	_base_mesh = MeshInstance3D.new()
	var body := BoxMesh.new()
	body.size = Vector3(0.34, 0.44, 0.10)
	_base_mesh.mesh = body
	_base_mesh.material_override = mat
	add_child(_base_mesh)
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(0.45, 0.47, 0.50)
	cmat.metallic = 0.5
	cmat.roughness = 0.5
	_cover = MeshInstance3D.new()
	var cover_mesh := BoxMesh.new()
	cover_mesh.size = Vector3(0.30, 0.40, 0.04)
	_cover.mesh = cover_mesh
	_cover.material_override = cmat
	_cover.position = Vector3(0, 0, 0.06)
	add_child(_cover)
	var area := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(0.44, 0.54, 0.30)
	area.shape = sh
	add_child(area)

func is_open() -> bool:
	return _is_open

func block_reason(actor: Node3D) -> String:
	if _is_open:
		return "Панель уже открыта"
	return super(actor)

## Мгновенная смена состояния без дверной анимации: крышка снята, виден слот.
func _perform(_actor: Node3D) -> bool:
	if _is_open:
		return false
	_is_open = true
	_cover.visible = false
	state_changed.emit("open")
	return true
