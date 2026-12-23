class_name SwitchboardPanel
extends Interactable
## SwitchboardPanel — электрощит головоломки питания (W2.4, GDD §5.1).
## part3, сюжетное отключение произошло и не решено: открывает SwitchboardUI
## (тумблеры + применить). До part3, до блекаута и после решения: статус через
## существующий InspectPanel (inspection_requested), без новых слоёв UI.
## main_breaker (W1.4) не трогает.
## W3.1: гейт блекаута — первая линия двойной защиты (вторая в PuzzlePower
## .try_solve): UI щита не открывается раньше критической сцены 03:17.

const GameScript := preload("res://autoload/game.gd")
const UiScript := preload("res://ui/switchboard_ui.gd")

var _ui: Node


func _ready() -> void:
	super()
	_build()


func _build() -> void:
	action_verb = "Открыть"
	if display_name == "Объект":
		display_name = "Электрощит"
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.22, 0.24, 0.27)
	mat.metallic = 0.5
	mat.roughness = 0.5
	var base := MeshInstance3D.new()
	base.mesh = EdgeMesh.make(Vector3(0.60, 0.50, 0.08))
	base.material_override = mat
	add_child(base)
	var mats := StationMaterials.new()
	for i in 4:
		var x := -0.195+0.13*i
		PropKit.part(self,Vector3(0.09,0.15,0.032),Vector3(x,0.06,0.052),mats.get_mat("metal_dark"))
		PropKit.part(self,Vector3(0.057,0.069,0.041),Vector3(x,0.04,0.079),mats.get_mat("hazard"),Vector3(-19,0,0))
		PropKit.print_on(self,["I","II","III","IV"][i],Vector3(x,0.175,0.048),Vector3.ZERO,0.0012,Color("d9d4bc"))
	var area := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(0.70, 0.60, 0.30)
	area.shape = sh
	add_child(area)


func is_ui_open() -> bool:
	return _ui != null and bool(_ui.is_open())


func _perform(_actor: Node3D) -> bool:
	var puzzle := _puzzle()
	var game := get_node_or_null("/root/Game")
	if puzzle == null or game == null:
		return false
	var bus := get_node_or_null("/root/EventBus")
	var playing := int(game.state) == int(GameScript.State.PLAYING)
	if puzzle.is_solved():
		if bus:
			bus.inspection_requested.emit("Электрощит",
					"Питание станции восстановлено.")
		return true
	if not playing or String(game.chapter) != "part3" \
			or not puzzle.is_blackout_active():
		# W3.1: до сюжетного отключения щит штатный — UI не открывается,
		# попытка решения невозможна (двойная защита с PuzzlePower.try_solve).
		if bus:
			bus.inspection_requested.emit("Электрощит", "Питание штатное.")
		return true
	var ui := _ui_node()
	ui.open_with(_actor, puzzle)
	return true


func _puzzle() -> Node:
	var parent := get_parent()
	if parent == null:
		return null
	return parent.get_node_or_null("PuzzlePower")


func _ui_node() -> Node:
	if _ui == null or not is_instance_valid(_ui):
		_ui = UiScript.new()
		_ui.name = "SwitchboardUI"
		add_child(_ui)
	return _ui
