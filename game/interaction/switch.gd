class_name SwitchInteractable
extends Interactable
## SwitchInteractable — переключатель с реальным действием (W1.4).
## Меняет состояние питания и физически включает/выключает назначенные
## источники света, публикует EventBus.power_state_changed и сюжетный флаг.
## Головоломка питания (W2.4) опирается на этот же интерфейс.

@export var switch_id: String = "main_breaker"
@export var is_on: bool = false
@export var on_verb: String = "Включить"
@export var off_verb: String = "Выключить"
## Флаг Game, который выставляет переключатель (для сюжета и головоломок).
@export var story_flag: String = ""

var _targets: Array = []
var _panel: MeshInstance3D
var _lever: MeshInstance3D

func _ready() -> void:
	super()
	_build_visual()
	_apply()

## Назначение управляемых источников света (задаётся зоной при сборке).
func set_targets(lights: Array) -> void:
	_targets = lights.duplicate()
	_apply()

func add_target(light: Node3D) -> void:
	_targets.append(light)
	_apply()

func get_targets() -> Array:
	return _targets

func _build_visual() -> void:
	if _panel != null:
		return
	var body := StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	var size := Vector3(0.34, 0.46, 0.14)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.24, 0.25, 0.27)
	mat.roughness = 0.8
	mat.metallic = 0.35
	_panel = _box(size, Vector3(0, 0, 0), mat)
	body.add_child(_panel)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	body.add_child(cs)
	var lever_mat := StandardMaterial3D.new()
	lever_mat.albedo_color = Color(0.72, 0.55, 0.20)
	lever_mat.roughness = 0.6
	_lever = _box(Vector3(0.08, 0.16, 0.08), Vector3(0, 0, 0.11), lever_mat)
	body.add_child(_lever)
	var area := CollisionShape3D.new()
	var ash := BoxShape3D.new()
	ash.size = Vector3(0.44, 0.56, 0.40)
	area.shape = ash
	add_child(area)

func _box(size: Vector3, pos: Vector3, mat: StandardMaterial3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat
	return mi

func get_prompt(actor: Node3D) -> String:
	var reason := block_reason(actor)
	if reason != "":
		return reason
	return "%s: %s" % [off_verb if is_on else on_verb, display_name]

func _perform(_actor: Node3D) -> bool:
	set_state(not is_on)
	return true

## Реальное переключение: свет, флаг, событие шины.
func set_state(value: bool) -> void:
	if is_on == value:
		return
	is_on = value
	_apply()
	var game := get_node_or_null("/root/Game")
	if game and story_flag != "" and game.has_method("set_flag"):
		game.set_flag(story_flag, is_on)
	var bus := get_node_or_null("/root/EventBus")
	if bus:
		bus.power_state_changed.emit(is_on)
	state_changed.emit("on" if is_on else "off")

func _apply() -> void:
	for light in _targets:
		if is_instance_valid(light):
			light.visible = is_on
	if _lever:
		_lever.position.y = 0.09 if is_on else -0.09
		var mat := _lever.material_override as StandardMaterial3D
		if mat:
			mat.albedo_color = Color(0.78, 0.62, 0.22) if is_on else Color(0.42, 0.36, 0.24)
