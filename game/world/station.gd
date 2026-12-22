class_name Station
extends Node3D
## Station — единая связанная локация метеостанции (W1.3).
## Собирает структуру здания и пять зон (+ закрытый архив по GDD).
## Публичный API используется тестами, спавном игрока и будущими системами
## (двери W1.4, фонарь W1.5, звук W2.8) — без жёстких путей к узлам.

const L := preload("res://world/station_layout.gd")
const StructureScript := preload("res://world/station_structure.gd")
const ExteriorScript := preload("res://world/zones/exterior.gd")
const CorridorScript := preload("res://world/zones/corridor.gd")
const RadioScript := preload("res://world/zones/radio_room.gd")
const GeneratorScript := preload("res://world/zones/generator_room.gd")
const LivingScript := preload("res://world/zones/living_block.gd")
const ArchiveScript := preload("res://world/zones/archive_annex.gd")

var _mats: StationMaterials
var _zones: Dictionary = {}
var _built: bool = false

func _ready() -> void:
	add_to_group("station")
	build()

func build() -> void:
	if _built:
		return
	_built = true
	_mats = StationMaterials.new()
	_environment()
	var structure: Node3D = StructureScript.new()
	structure.name = "Structure"
	add_child(structure)
	structure.build(_mats)
	_add_zone(L.ZONE_EXTERIOR, "Exterior", ExteriorScript)
	_add_zone(L.ZONE_CORRIDOR, "Corridor", CorridorScript)
	_add_zone(L.ZONE_RADIO, "RadioRoom", RadioScript)
	_add_zone(L.ZONE_GENERATOR, "GeneratorRoom", GeneratorScript)
	_add_zone(L.ZONE_LIVING, "LivingBlock", LivingScript)
	_add_zone(L.ZONE_ARCHIVE, "ArchiveAnnex", ArchiveScript)

func _add_zone(zone_id: String, node_name: String, zone_script: GDScript) -> void:
	var zone: Node3D = zone_script.new()
	zone.name = node_name
	add_child(zone)
	zone.build(_mats)
	_zones[zone_id] = zone

func _environment() -> void:
	# V1 visual overhaul: ночное полярное небо вместо плоского цвета,
	# объёмный туман и SSAO/glow (Forward+; в gl_compatibility деградируют мягко).
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.012, 0.020, 0.048)
	sm.sky_horizon_color = Color(0.055, 0.075, 0.105)
	sm.ground_horizon_color = Color(0.090, 0.105, 0.130)
	sm.ground_bottom_color = Color(0.020, 0.022, 0.028)
	sm.sun_angle_max = 6.0
	sm.sun_curve = 0.02
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.28, 0.32, 0.38)
	env.ambient_light_energy = 0.42
	env.fog_enabled = true
	env.fog_light_color = Color(0.25, 0.30, 0.38)
	env.fog_density = 0.006
	env.fog_sky_affect = 0.6
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.006
	env.volumetric_fog_albedo = Color(0.55, 0.62, 0.72)
	env.volumetric_fog_anisotropy = 0.35
	# Высотный профиль тумана есть не во всех версиях движка — ставим через guard.
	if "volumetric_fog_height" in env:
		env.set("volumetric_fog_height", 1.6)
	if "volumetric_fog_height_density" in env:
		env.set("volumetric_fog_height_density", 0.6)
	env.ssao_enabled = true
	env.ssao_intensity = 1.35
	env.ssao_radius = 0.6
	env.glow_enabled = true
	env.glow_intensity = 0.19
	env.glow_strength = 0.85
	env.glow_bloom = 0.035
	env.glow_hdr_threshold = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.adjustment_enabled = true
	env.adjustment_contrast = 0.975
	env.adjustment_saturation = 0.90
	var we := WorldEnvironment.new()
	we.name = "StationEnvironment"
	we.environment = env
	add_child(we)
	var budget := LightBudget.new()
	budget.name = "LightBudget"
	add_child(budget)

# --- Публичный API ---

func get_zone_ids() -> Array:
	return L.ZONES.duplicate()

func has_zone(zone_id: String) -> bool:
	return _zones.has(zone_id)

func get_zone_node(zone_id: String) -> Node3D:
	return _zones.get(zone_id)

func get_zone_spawn(zone_id: String) -> Vector3:
	return L.SPAWNS.get(zone_id, Vector3.ZERO)

func get_zone_at(point: Vector3) -> String:
	return L.zone_at(point)

func get_zone_rects(zone_id: String) -> Array[Rect2]:
	return L.zone_rects(zone_id)

func get_viewpoints() -> Dictionary:
	return L.VIEWPOINTS.duplicate(true)

func get_doorways() -> Array:
	var out: Array = []
	for node in get_tree().get_nodes_in_group("doorways"):
		if node is Doorway and is_ancestor_of(node):
			out.append(node)
	return out

## Граф связности зон по дверным проёмам (запертые исключаются).
func get_zone_graph() -> Dictionary:
	var graph: Dictionary = {}
	for zone_id: String in L.ZONES:
		graph[zone_id] = []
	for dw: Doorway in get_doorways():
		if dw.locked:
			continue
		var a := dw.from_zone
		var b := dw.to_zone
		if graph.has(a) and graph.has(b) and a != b:
			if not graph[a].has(b):
				graph[a].append(b)
			if not graph[b].has(a):
				graph[b].append(a)
	return graph
