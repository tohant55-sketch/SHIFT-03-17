class_name StationMaterials
extends RefCounted
## StationMaterials — процедурные материалы блокаута (W1.3).
## Холодная палитра суровой зимней метеостанции: бетон, крашеный металл,
## потёртое дерево, снег. Без внешних ассетов — лицензионно чисто (docs/ASSETS_AND_LICENSES.md).

var _cache: Dictionary = {}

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
		"fabric":
			m.albedo_color = Color(0.30, 0.33, 0.36)
			m.roughness = 1.0
		"snow":
			m.albedo_color = Color(0.78, 0.82, 0.88)
			m.roughness = 0.78
		"asphalt":
			m.albedo_color = Color(0.16, 0.17, 0.18)
		"glass":
			m.albedo_color = Color(0.55, 0.66, 0.74, 0.28)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 0.12
			m.metallic = 0.10
		"lamp":
			m.albedo_color = Color(0.80, 0.84, 0.88)
			m.emission_enabled = true
			m.emission = Color(0.72, 0.80, 0.88)
			m.emission_energy_multiplier = 1.6
		"lamp_warm":
			m.albedo_color = Color(0.85, 0.80, 0.68)
			m.emission_enabled = true
			m.emission = Color(0.85, 0.74, 0.52)
			m.emission_energy_multiplier = 1.2
		"screen":
			m.albedo_color = Color(0.10, 0.16, 0.18)
			m.emission_enabled = true
			m.emission = Color(0.16, 0.42, 0.40)
			m.emission_energy_multiplier = 0.9
		_:
			m.albedo_color = Color(0.32, 0.34, 0.37)
	_cache[key] = m
	return m
