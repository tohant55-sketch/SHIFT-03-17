class_name ItemPickup
extends Interactable
## ItemPickup — предмет в мире (W1.6). Подбор через существующую систему
## взаимодействий W1.4 (луч + E): предмет добавляется в InventorySystem.
##
## - Предмет НЕ исчезает из мира, если добавление не удалось (add_item false).
## - Уникальные предметы одноразовые: после подбора объект скрыт и выключен,
##   повторное взаимодействие не дублирует событие item_added.
## - Батареи фонаря (W1.5) и документы (W1.4) используют собственные типы и
##   в инвентарь не попадают.

@export var item_id: String = ""

var _taken: bool = false
var _mesh: MeshInstance3D

func _ready() -> void:
	super()
	build()

func build() -> void:
	if _mesh != null:
		return
	action_verb = "Взять"
	if display_name == "Объект":
		display_name = display_for(item_id)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.62, 0.38, 0.16)
	mat.roughness = 0.55
	_mesh = MeshInstance3D.new()
	var body := CylinderMesh.new()
	body.top_radius = 0.032
	body.bottom_radius = 0.032
	body.height = 0.151
	_mesh.mesh = body
	mat.albedo_color = Color("d9cdb5")
	_mesh.material_override = mat
	_mesh.rotation.z = PI/2
	_mesh.position.y = -0.01
	add_child(_mesh)
	var brass := StandardMaterial3D.new()
	brass.metallic = 0.6
	brass.roughness = 0.32
	brass.albedo_color = Color("c29b62")
	for sign_x in [-1,1]:
		var x: float = 0.075 * sign_x
		PropKit.Kit.pipe(self,Vector3(x-0.018,-0.01,0),Vector3(x+0.018,-0.01,0),0.037,brass)
	PropKit.print_on(self,"25А",Vector3(0,-0.009,-0.033),Vector3(0,180,0),0.00055)
	# Область наведения; без твёрдого тела — предмет не мешает проходу.
	var area := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(0.34, 0.34, 0.34)
	area.shape = sh
	add_child(area)

static func display_for(id: String) -> String:
	var def := InventoryConfig.definition_for(id)
	var name_value: Variant = def.get("display_name", "")
	if typeof(name_value) == TYPE_STRING and name_value != "":
		return name_value
	return "Предмет"

## Размещение предмета в зоне (вызывается модулями станции).
static func spawn(host: Node3D, pos: Vector3, node_id: String, id: String) -> ItemPickup:
	var pickup := ItemPickup.new()
	pickup.name = node_id
	pickup.interactable_id = node_id
	pickup.item_id = id
	pickup.display_name = display_for(id)
	pickup.position = pos
	host.add_child(pickup)
	return pickup

func is_taken() -> bool:
	return _taken

func _inventory() -> InventorySystem:
	return get_tree().get_first_node_in_group("inventory_system") as InventorySystem

func block_reason(actor: Node3D) -> String:
	var base_reason := super(actor)
	if base_reason != "":
		return base_reason
	var inv := _inventory()
	if inv == null:
		return "Нельзя взять"
	if not inv.can_add(item_id):
		return "Уже есть"
	return ""

func _perform(_actor: Node3D) -> bool:
	if _taken:
		return false
	var inv := _inventory()
	if inv == null:
		return false
	# Предмет остаётся в мире, пока добавление реально не succeeded.
	if not inv.add_item(item_id):
		return false
	_taken = true
	enabled = false
	visible = false
	return true
