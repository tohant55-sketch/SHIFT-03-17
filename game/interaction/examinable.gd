class_name Examinable
extends Interactable
## Examinable — предмет, который можно осмотреть (W1.4).
## Реальное действие: открывает панель осмотра с текстом и, если задан
## document_id, регистрирует находку в сюжете (Game + EventBus).
## Сам предмет — меши с коллизией, поэтому его нельзя пройти насквозь.

@export_multiline var inspect_text: String = ""
@export var inspect_title: String = ""
## Ключевой документ (GDD §7): при осмотре засчитывается находка.
@export var document_id: String = ""
@export var key_document: bool = false
@export var prop_size: Vector3 = Vector3(0.4, 0.3, 0.3)
@export var prop_color: Color = Color(0.30, 0.31, 0.33)
@export var solid: bool = true

var _mesh: MeshInstance3D
var _body: StaticBody3D

func _ready() -> void:
	super()
	build()

func build() -> void:
	if _mesh != null:
		return
	action_verb = "Осмотреть"
	if inspect_title == "":
		inspect_title = display_name
	var mat := StandardMaterial3D.new()
	mat.albedo_color = prop_color
	mat.roughness = 0.85
	mat.uv1_triplanar = true
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.uv1_scale = Vector3.ONE * 1.6
	mat.normal_enabled = true
	mat.normal_scale = 0.14
	mat.normal_texture = load("res://assets/station/plaster_nor_gl.jpg")
	if interactable_id in ["genset_plate","archive_terminal"]:
		mat.metallic = 0.45
		mat.roughness_texture = load("res://assets/textures/painted_metal_gray_roughness.png")
		mat.normal_texture = load("res://assets/textures/painted_metal_gray_normal.png")
	else:
		mat.albedo_texture = load("res://assets/station/plaster_Diffuse.jpg")
		mat.albedo_color = prop_color.lightened(0.12)
	_mesh = MeshInstance3D.new()
	_mesh.mesh = EdgeMesh.make(prop_size)
	_mesh.material_override = mat
	add_child(_mesh)
	if solid:
		_body = StaticBody3D.new()
		_body.name = "Body"
		_body.collision_layer = 1
		_body.collision_mask = 0
		add_child(_body)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = prop_size
		cs.shape = sh
		_body.add_child(cs)
	var area := CollisionShape3D.new()
	var ash := BoxShape3D.new()
	ash.size = prop_size + Vector3(0.12, 0.12, 0.12)
	area.shape = ash
	add_child(area)

## Оставляем исходную область наведения для предметов с отдельной моделью.
func use_custom_visual() -> void:
	_mesh.hide()

func get_interaction_point() -> Vector3:
	return global_position

func _perform(_actor: Node3D) -> bool:
	var bus := get_node_or_null("/root/EventBus")
	if bus:
		bus.inspection_requested.emit(inspect_title, inspect_text)
	if document_id == "":
		return true
	var game := get_node_or_null("/root/Game")
	# Повторный осмотр снова открывает панель, но находка и запись в журнале —
	# однократные события: повтор не дублирует document_found/journal_entry_added.
	if game and game.has_method("has_flag") and game.has_flag("examined:" + document_id):
		return true
	if game and game.has_method("register_key_document") and key_document:
		game.register_key_document(document_id)
	if game and game.has_method("set_flag"):
		game.set_flag("examined:" + document_id, true)
	if bus:
		bus.document_found.emit(document_id)
		bus.journal_entry_added.emit({
			"id": document_id,
			"title": inspect_title,
			"text": inspect_text,
			"key": key_document,
		})
	return true
