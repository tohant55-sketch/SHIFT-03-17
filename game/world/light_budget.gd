class_name LightBudget
extends Node
## LightBudget — V1 visual overhaul: бюджет теней динамических источников.
## Тени дороги (особенно на программном GL), поэтому одновременно их дают не все
## лампы станции, а только K ближайших к игроку: K=6 в Forward+ и K=3 в
## gl_compatibility (CI/llvmpipe). Источники регистрируются в группе "station_lamps".
## Механики не затрагивает: влияет только на shadow_enabled рендер-узлов.

const GROUP := "station_lamps"
const TICK := 0.4
const K_FORWARD := 6
const K_COMPAT := 3

var _tick := 0.0

func _process(delta: float) -> void:
	_tick += delta
	if _tick < TICK:
		return
	_tick = 0.0
	_refresh()

func _is_compat() -> bool:
	return RenderingServer.get_rendering_device() == null

func _refresh() -> void:
	var k := K_COMPAT if _is_compat() else K_FORWARD
	var player := get_node_or_null("/root/Main/Player")
	var origin := Vector3.ZERO
	if player is Node3D:
		origin = player.global_position
	var lamps: Array = get_tree().get_nodes_in_group(GROUP)
	lamps.sort_custom(_nearer.bind(origin))
	for i in lamps.size():
		var lamp := lamps[i] as Light3D
		if lamp == null:
			continue
		lamp.shadow_enabled = i < k

func _nearer(a: Node, b: Node, origin: Vector3) -> bool:
	var da := INF
	var db := INF
	if a is Node3D:
		da = (a as Node3D).global_position.distance_to(origin)
	if b is Node3D:
		db = (b as Node3D).global_position.distance_to(origin)
	return da < db
