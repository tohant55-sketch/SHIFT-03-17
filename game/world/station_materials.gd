class_name StationMaterials
extends RefCounted
## StationMaterials — материалы метеостанции (W1.3 blockout → V1 visual overhaul).
## С V1: PBR-сеты процедурных текстур (Base Color / Normal / Roughness), созданные
## tools/assetgen/texgen.py (manifest.json в res://assets/textures/); трипланарная
## проекция вместо UV боксов. При отсутствии текстур — graceful fallback к плоским
## цветам W1.3 (например, в голом headless-импорте без ассетов).

const TEX_ROOT := "res://assets/textures/"

## Соответствие ключей материалов W1.3 → текстурным сетам V1.
const SET_MAP := {
	"floor_concrete": "linoleum_floor",
	"floor_metal": "painted_metal_gray",
	"floor_wood": "wood_planks",
	"wall_concrete": "concrete_exterior",
	"wall_panel": "painted_metal_green",
	"wall_tile": "painted_metal_green",
	"ceiling": "painted_metal_gray",
	"trim_dark": "rusted_metal",
	"metal": "painted_metal_gray",
	"metal_dark": "rusted_metal",
	"metal_painted": "painted_metal_gray",
	"wood": "wood_planks",
	"snow": "snow",
	"asphalt": "concrete_exterior",
}

var _cache: Dictionary = {}
var _manifest: Dictionary = {}
var _manifest_loaded := false

func get_mat(key: String) -> StandardMaterial3D:
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.roughness = 0.92
	match key:
		"floor_concrete":
			m.albedo_color = Color(0.19, 0.20, 0.22)
			m.roughness = 0.96
		"floor_metal":
			m.albedo_color = Color(0.23, 0.24, 0.26)
			m.metallic = 0.45
			m.roughness = 0.62
		"floor_wood":
			m.albedo_color = Color(0.26, 0.22, 0.18)
			m.roughness = 0.90
		"wall_concrete":
			m.albedo_color = Color(0.33, 0.35, 0.38)
		"wall_panel":
			m.albedo_color = Color(0.24, 0.28, 0.31)
			m.roughness = 0.85
		"wall_tile":
			m.albedo_color = Color(0.38, 0.41, 0.43)
			m.roughness = 0.55
		"ceiling":
			m.albedo_color = Color(0.26, 0.27, 0.29)
		"trim_dark":
			m.albedo_color = Color(0.11, 0.12, 0.13)
			m.roughness = 0.75
		"metal":
			m.albedo_color = Color(0.37, 0.39, 0.42)
			m.metallic = 0.65
			m.roughness = 0.45
		"metal_dark":
			m.albedo_color = Color(0.17, 0.18, 0.20)
			m.metallic = 0.70
			m.roughness = 0.50
		"metal_painted":
			m.albedo_color = Color(0.28, 0.34, 0.36)
			m.metallic = 0.30
			m.roughness = 0.68
		"hazard":
			m.albedo_color = Color(0.50, 0.42, 0.14)
			m.roughness = 0.70
		"wood":
			m.albedo_color = Color(0.30, 0.25, 0.20)
		"linen":
			m.albedo_color = Color(0.61,0.65,0.63)
			m.roughness = 1.0
		"gauge_face":
			m.albedo_color = Color(0.68,0.68,0.57)
			m.roughness = 0.86
		"fabric":
			m.albedo_color = Color(0.30, 0.33, 0.36)
			m.roughness = 1.0
		"snow":
			m.albedo_color = Color(0.78, 0.82, 0.88)
			m.roughness = 0.78
		"asphalt":
			m.albedo_color = Color(0.16, 0.17, 0.18)
		"fence":
			m.albedo_color = Color(0.34, 0.36, 0.38, 0.42)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 0.90
			m.metallic = 0.60
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"glass":
			m.albedo_color = Color(0.55, 0.66, 0.74, 0.28)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 0.12
			m.metallic = 0.10
		"paper":
			m.albedo_color = Color(0.80, 0.74, 0.60)
		"sign":
			m.albedo_color = Color(0.075, 0.145, 0.145)
		"lamp":
			m.albedo_color = Color(0.80, 0.84, 0.88)
			m.emission_enabled = true
			m.emission = Color(0.72, 0.80, 0.88)
			m.emission_energy_multiplier = 0.64
		"lamp_warm":
			m.albedo_color = Color(0.85, 0.80, 0.68)
			m.emission_enabled = true
			m.emission = Color(0.85, 0.74, 0.52)
			m.emission_energy_multiplier = 0.57
		"screen":
			m.albedo_color = Color(0.10, 0.16, 0.18)
			m.emission_enabled = true
			m.emission = Color(0.16, 0.42, 0.40)
			m.emission_energy_multiplier = 0.9
		_:
			m.albedo_color = Color(0.32, 0.34, 0.37)
	if key == "wall_tile":
		DetailMaterial.apply(m,"square_tiled_wall",0.9,Color(0.52,0.64,0.61),0.42,true)
	elif key == "floor_metal":
		DetailMaterial.apply(m,"concrete_floor_worn_001",0.46,Color(0.67,0.71,0.73),0.56,true)
	elif key in ["fabric","linen"]:
		DetailMaterial.apply(m,"rough_linen",4.0,Color(0.57,0.62,0.62) if key == "linen" else Color(0.30,0.36,0.35),0.55)
	elif key in ["wall_panel", "wall_concrete", "ceiling", "floor_concrete", "floor_wood", "door", "snow", "asphalt", "roof"]:
		_finish_surface(m, key)
	elif key in ["sign","hazard","gauge_face"]:
		m.normal_texture = load("res://assets/station/plaster_nor_gl.jpg")
		m.normal_enabled = true
		m.normal_scale = 0.09
		m.roughness_texture = load("res://assets/station/plaster_Rough.jpg")
		m.uv1_triplanar = true
	elif key == "paper":
		_finish_surface(m,"wall_panel")
		m.albedo_color = Color("ead9b9")
		m.normal_scale = 0.06
		m.uv1_world_triplanar = false
		m.uv1_scale = Vector3.ONE * 2.0
	elif SET_MAP.has(key):
		_apply_set(m, SET_MAP[key])
		m.normal_scale = 0.38
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.uv1_world_triplanar = key not in ["metal", "metal_dark", "metal_painted", "trim_dark"]
	_cache[key] = m
	return m

# --- V1: текстурные PBR-сеты ---

func _load_manifest() -> void:
	_manifest_loaded = true
	var path := TEX_ROOT + "manifest.json"
	if not FileAccess.file_exists(path):
		return
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return
	var data: Variant = JSON.parse_string(f.get_as_text())
	if typeof(data) == TYPE_DICTIONARY and data.has("sets"):
		_manifest = data["sets"]

func _tex(set_name: String, tag: String) -> Texture2D:
	var entry: Dictionary = _manifest.get(set_name, {})
	var rel: String = str(entry.get(tag, ""))
	if rel == "":
		return null
	var path := TEX_ROOT + rel
	if not ResourceLoader.exists(path):
		return null
	return load(path)

func _apply_set(m: StandardMaterial3D, set_name: String) -> bool:
	if not _manifest_loaded:
		_load_manifest()
	if not _manifest.has(set_name):
		return false
	var alb := _tex(set_name, "albedo")
	if alb == null:
		return false
	m.albedo_color = Color.WHITE
	m.albedo_texture = alb
	var nrm := _tex(set_name, "normal")
	if nrm != null:
		m.normal_enabled = true
		m.normal_texture = nrm
	var rgh := _tex(set_name, "roughness")
	if rgh != null:
		m.roughness_texture = rgh
		m.roughness = 1.0
	var entry: Dictionary = _manifest[set_name]
	m.metallic = float(entry.get("metallic", 0.0))
	var uv := float(entry.get("uv", 0.5))
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(uv, uv, uv)
	return true


# Мировые координаты сохраняют рисунок на стыках сегментов над дверями.
func _finish_surface(m: StandardMaterial3D, key: String) -> void:
	var floor_mat := key.begins_with("floor_")
	var finish := "plaster"
	match key:
		"floor_concrete": finish = "lino"
		"floor_metal": finish = "stone"
		"floor_wood": finish = "planks"
		"wall_concrete": finish = "stone"
		"door": finish = "door"
		"snow": finish = "snow"
		"asphalt": finish = "icy_path"
		"roof": finish = "roof"
	var base := "res://assets/station/" + finish
	m.albedo_texture = load(base + "_Diffuse.jpg")
	m.normal_texture = load(base + "_nor_gl.jpg")
	m.roughness_texture = load(base + "_Rough.jpg")
	m.normal_enabled = true
	m.normal_scale = 0.42 if floor_mat else 0.34
	m.roughness = 0.96
	m.metallic = 0.0
	m.metallic_specular = 0.25
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.uv1_triplanar = true
	m.uv1_world_triplanar = key != "door"
	m.uv1_scale = Vector3.ONE * (0.32 if floor_mat else 0.24)
	match key:
		"wall_tile": m.albedo_color = Color(0.38, 0.54, 0.52)
		"ceiling": m.albedo_color = Color(0.64, 0.66, 0.65)
		"floor_concrete", "floor_metal": m.albedo_color = Color(0.58, 0.62, 0.64)
		"floor_wood": m.albedo_color = Color(0.73, 0.71, 0.68)
		"snow":
			m.albedo_color = Color(0.86,0.91,0.96)
			m.uv1_scale = Vector3.ONE * 0.48
			m.normal_scale = 0.65
		"asphalt":
			m.albedo_color = Color(0.75,0.78,0.81)
			m.uv1_scale = Vector3.ONE * 0.62
		"roof":
			m.albedo_color = Color(0.43,0.48,0.49)
			m.uv1_scale = Vector3.ONE * 0.55
		"door": m.albedo_color = Color(0.56, 0.66, 0.63)
		_: m.albedo_color = Color(0.82, 0.87, 0.85)
