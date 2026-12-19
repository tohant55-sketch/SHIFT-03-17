class_name EnemyContext
extends RefCounted
## EnemyContext — слой доступа к миру для EnemyDirector (W3.2).
## Все обращения к дереву, autoload-слою и геометрии собраны здесь, чтобы директор
## содержал только модель присутствия и конечный автомат (§9.3: лимит строк).
##
## Правила (§1.3, §9.3, §9.4): контекст только ЧИТАЕТ мир. Он не вызывает
## RadioSystem.power_*/toggle/guard_message, PuzzlePower.*, FlashlightSystem.*,
## Game.set_chapter/advance_chapter и не меняет collision_mask/слой взаимодействия.
## Autoload-узлы находятся по пути /root (паттерн event_system.gd), игровые —
## по группам (паттерн radio_receiver.gd), поэтому жёстких путей к узлам сцены нет.

const GameScript := preload("res://autoload/game.gd")
const PuzzleScript := preload("res://puzzles/puzzle_power.gd")
const LayoutScript := preload("res://world/station_layout.gd")

const SCREEN_GROUP_DEFAULT := "computer_screen"
const AUDIO_GROUP := "audio_system"

var tree: SceneTree
var power_on: bool = true
var subtitle_left: float = 0.0
var radio_window_id: String = ""

var _player: Node3D


## Доступ к autoload-слою: "EventBus", "Game", "RadioSystem", "QuestSystem".
func autoload(autoload_name: String) -> Node:
	return _root_node(autoload_name)


func _root_node(autoload_name: String) -> Node:
	if tree == null:
		return null
	return tree.root.get_node_or_null(NodePath(autoload_name))


func chapter() -> String:
	var g := _root_node("Game")
	return String(g.get("chapter")) if g != null else ""


func state() -> int:
	var g := _root_node("Game")
	return int(g.get("state")) if g != null else -1


func has_flag(flag: String) -> bool:
	var g := _root_node("Game")
	return g != null and bool(g.call("has_flag", flag))


func set_flag(flag: String, value: bool) -> void:
	var g := _root_node("Game")
	if g != null and flag != "":
		g.call("set_flag", flag, value)


## Игрок: сначала явно переданный main.gd::setup(), затем группа "player",
## затем обход текущей сцены (сцен-тесты строят мир без main.gd).
func player() -> Node3D:
	if _player != null and is_instance_valid(_player) and _player.is_inside_tree():
		return _player
	if tree == null:
		return null
	var nodes := tree.get_nodes_in_group("player")
	if not nodes.is_empty():
		_player = nodes[0] as Node3D
		return _player
	var root := tree.current_scene
	if root != null:
		_player = _find_player_in(root)
	return _player


func set_player(node: Node3D) -> void:
	_player = node


func _find_player_in(node: Node) -> Node3D:
	if node is PlayerController:
		return node as Node3D
	for child: Node in node.get_children():
		var found := _find_player_in(child)
		if found != null:
			return found
	return null


func camera() -> Camera3D:
	var p := player()
	if p == null or not p.has_method("get_camera"):
		return null
	return p.call("get_camera") as Camera3D


func player_zone() -> String:
	var p := player()
	if p == null:
		return ""
	return LayoutScript.zone_at(p.global_position)


func move_state() -> int:
	var p := player()
	if p == null or not p.has_method("get_move_state"):
		return PlayerController.MoveState.IDLE
	return int(p.call("get_move_state"))


## §7.1 п.4: «фонарь включён» — существующим публичным API
## FlashlightSystem.get_light().visible (своего is_on() у системы нет, а править
## принятый файл W1.5 этап не должен).
func flashlight_on() -> bool:
	if tree == null:
		return false
	var nodes := tree.get_nodes_in_group("flashlight_system")
	if nodes.is_empty():
		return false
	var fl: Node = nodes[0]
	if not fl.has_method("get_light"):
		return false
	var light: Variant = fl.call("get_light")
	return light != null and bool((light as Node3D).visible)


## Блекаут активен = сюжетный флаг установлен И питание не восстановлено
## (§7.3: восстановление питания снимает проявление, но факт сюжета остаётся).
func blackout_active() -> bool:
	return has_flag(PuzzleScript.BLACKOUT_FLAG) and not power_on


func lights_on() -> bool:
	return power_on and not blackout_active()


func inspect_open() -> bool:
	if tree == null:
		return false
	var panel := tree.get_first_node_in_group("inspect_panel")
	return panel != null and panel.has_method("is_open") and bool(panel.call("is_open"))


func radio_guarded() -> bool:
	var r := _root_node("RadioSystem")
	if r != null and r.has_method("is_guarded") and bool(r.call("is_guarded")):
		return true
	return radio_window_id != ""


func audio_system_present() -> bool:
	if tree == null:
		return false
	return not tree.get_nodes_in_group(AUDIO_GROUP).is_empty()


## Экран компьютера (§6.6, D-4): узел группы computer_screen в мире.
func screen_host(group: String) -> Node3D:
	if tree == null:
		return null
	var name := group if group != "" else SCREEN_GROUP_DEFAULT
	var nodes := tree.get_nodes_in_group(name)
	if nodes.is_empty():
		return null
	return nodes[0] as Node3D


## Дверь как Interactable: перебор группы "interactables" и сравнение
## interactable_id — прецедент radio_receiver.gd::_find_target().
func door_node(door_id: String) -> Node3D:
	if tree == null:
		return null
	for node: Node in tree.get_nodes_in_group("interactables"):
		if String(node.get("interactable_id")) == door_id:
			return node as Node3D
	return null


## Входная дверь (§3.3, разовый прирост присутствия): единственный проём
## corridor → exterior в StationLayout.DOORWAYS.
func exit_door_id() -> String:
	var doors: Array = LayoutScript.DOORWAYS
	for entry: Variant in doors:
		var d := entry as Dictionary
		if String(d.get("to", "")) == LayoutScript.ZONE_EXTERIOR \
				and String(d.get("from", "")) == LayoutScript.ZONE_CORRIDOR:
			return String(d.get("id", ""))
	return ""


func paused() -> bool:
	return tree != null and tree.paused
