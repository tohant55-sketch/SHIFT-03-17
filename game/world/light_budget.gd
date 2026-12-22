class_name LightBudget
extends Node
## Stable key lights, one per principal room. No changes when the camera moves.
const GROUP := "station_lamps"
const SOURCES := [Vector2(9,-4),Vector2(-8.2,-5.4),Vector2(-8.5,3.2),
	Vector2(-0.5,0),Vector2(-1,-4.6),Vector2(7.4,4.6)]

func _ready() -> void:
	_refresh.call_deferred()

func _refresh() -> void:
	var count := 3 if RenderingServer.get_rendering_device() == null else SOURCES.size()
	for lamp: Node in get_tree().get_nodes_in_group(GROUP):
		if not lamp is Light3D or not get_parent().is_ancestor_of(lamp): continue
		var point := Vector2(lamp.position.x,lamp.position.z)
		lamp.shadow_enabled = SOURCES.slice(0,count).has(point)
		lamp.shadow_opacity = 0.74
		lamp.shadow_bias = 0.055
		lamp.shadow_normal_bias = 0.75
