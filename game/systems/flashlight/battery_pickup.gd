class_name BatteryPickup
extends Interactable
## BatteryPickup — батарея для фонаря (W1.5). Наследник Interactable (W1.4):
## ядро взаимодействия не меняется, батарея — новый тип объекта.
##
## Модель подбора: одноразовое мгновенное пополнение заряда фонаря.
## - При неполном заряде батарея пополняет (кламп до 100) и расходуется.
## - При полном заряде подбор не происходит и батарея остаётся в мире
##   (подсказка «Заряд полон»), повторного начисления нет.
## - После расхода батарея скрыта и отключена — повтор не начисляет заряд.
## Хранение батарей в инвентаре — W1.6; здесь батарея используется сразу.

const Config := preload("res://systems/flashlight/flashlight_config.gd")

@export var charge_amount: float = Config.BATTERY_CHARGE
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
		display_name = "Батарея"
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.30, 0.34, 0.38)
	mat.metallic = 0.5
	mat.roughness = 0.5
	_mesh = MeshInstance3D.new()
	var body := CylinderMesh.new()
	body.top_radius = 0.045
	body.bottom_radius = 0.045
	body.height = 0.18
	_mesh.mesh = body
	_mesh.material_override = mat
	add_child(_mesh)
	var tip := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.018
	tm.bottom_radius = 0.022
	tm.height = 0.025
	tip.mesh = tm
	var tmat := StandardMaterial3D.new()
	tmat.albedo_color = Color(0.75, 0.60, 0.20)
	tip.material_override = tmat
	tip.position = Vector3(0, 0.101, 0)
	PropKit.print_on(self,"+\n1.5 В",Vector3(0,0.019,0.046),Vector3.ZERO,0.0004,Color("ffdaa2"))
	add_child(tip)
	# Область наведения; без твёрдого тела — батарея не блокирует игрока.
	var area := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(0.34, 0.40, 0.34)
	area.shape = sh
	add_child(area)

## Размещение батареи в зоне (вызывается модулями станции).
static func spawn(host: Node3D, pos: Vector3, id: String) -> BatteryPickup:
	var b := BatteryPickup.new()
	b.name = id
	b.interactable_id = id
	b.display_name = "Батарея"
	b.position = pos
	host.add_child(b)
	return b

func is_taken() -> bool:
	return _taken

func _flashlight() -> FlashlightSystem:
	return get_tree().get_first_node_in_group("flashlight_system") as FlashlightSystem

func block_reason(actor: Node3D) -> String:
	var base_reason := super(actor)
	if base_reason != "":
		return base_reason
	var fl := _flashlight()
	if fl and fl.charge >= Config.MAX_CHARGE - 0.001:
		return "Заряд полон"
	return ""

func _perform(_actor: Node3D) -> bool:
	if _taken:
		return false
	var fl := _flashlight()
	if fl == null:
		return false
	var added := fl.add_charge(charge_amount)
	# Не расходовать батарею, если пополнение не произошло (полный заряд).
	if added <= 0.0:
		return false
	_taken = true
	enabled = false
	visible = false
	return true
