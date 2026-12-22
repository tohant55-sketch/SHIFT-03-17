class_name SnowTerrain
extends Node3D
## V4 visual overhaul: displa-поверхность снега двора (ArrayMesh ~6.3k трис)
## вместо плоской плиты. Сугробы — у стен здания, ограды и объектов;
## дорожка и крыльцо остаются плоскими (проход игрока, порог ≤ 2 см).
## Коллизию двора по-прежнему несёт плоский StaticBody3D экстерьера.

const L := preload("res://world/station_layout.gd")

const GRID := 128
const HALF := 100.0

var _seed := 7
static var _cached_mesh: ArrayMesh

func build(mats: StationMaterials) -> void:
	if _cached_mesh != null:
		_spawn_mesh(mats)
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grid: Array = []
	for iz in range(GRID + 1):
		var row: Array = []
		for ix in range(GRID + 1):
			var x := -HALF + 2.0 * HALF * float(ix) / float(GRID)
			var z := -HALF + 2.0 * HALF * float(iz) / float(GRID)
			row.append(height_at(x, z))
		grid.append(row)
	for iz in range(GRID):
		for ix in range(GRID):
			var x0 := -HALF + 2.0 * HALF * float(ix) / float(GRID)
			var x1 := -HALF + 2.0 * HALF * float(ix + 1) / float(GRID)
			var z0 := -HALF + 2.0 * HALF * float(iz) / float(GRID)
			var z1 := -HALF + 2.0 * HALF * float(iz + 1) / float(GRID)
			var h00: float = grid[iz][ix]
			var h10: float = grid[iz][ix + 1]
			var h01: float = grid[iz + 1][ix]
			var h11: float = grid[iz + 1][ix + 1]
			_vertex(st, Vector3(x0, h00, z0))
			_vertex(st, Vector3(x1, h10, z0))
			_vertex(st, Vector3(x0, h01, z1))
			_vertex(st, Vector3(x1, h10, z0))
			_vertex(st, Vector3(x1, h11, z1))
			_vertex(st, Vector3(x0, h01, z1))
	st.generate_normals()
	st.generate_tangents()
	_cached_mesh = st.commit()
	_spawn_mesh(mats)

func _spawn_mesh(mats: StationMaterials) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "SnowSurface"
	mi.mesh = _cached_mesh
	mi.material_override = mats.get_mat("snow")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _vertex(st: SurfaceTool, p: Vector3) -> void:
	st.set_uv(Vector2(p.x,p.z) * 0.25)
	st.add_vertex(p)

## Высота снега в точке двора.
func height_at(x: float, z: float) -> float:
	var h := -0.03
	h += 0.10 * (_noise2(x * 0.15, z * 0.15) - 0.5)
	h += 0.04 * (_noise2(x * 0.55, z * 0.55) - 0.5)
	# Сугробы у стен здания (signed distance к прямоугольнике оболочки).
	var sd := maxf(absf(x) - 12.4, absf(z) - 8.6)
	if absf(sd) < 1.8:
		var t := 1.0 - absf(sd) / 1.8
		h += 0.50 * t * t * (0.6 + 0.4 * _noise2(x * 0.4 + 13.0, z * 0.4))
	# Сугробы у ограды.
	var sdf := maxf(absf(x) - 29.0, absf(z) - 29.0)
	if absf(sdf) < 1.0:
		var tf := 1.0 - absf(sdf)
		h += 0.35 * tf * tf
	# Дорожка и крыльцо — утоптаны и плоские.
	if absf(x - 0.5) < 1.6 and z > 7.4 and z < 17.6:
		h = -0.03 + 0.015 * (_noise2(x * 1.2, z * 1.2) - 0.5)
	# Плавный рельеф за оградой, не меняет коллизию игрового двора.
	var outside := maxf(absf(x),absf(z))
	if outside > 31.0:
		var blend := smoothstep(31.0,44.0,outside)
		h += blend * (1.6 * (_noise2(x*0.045,z*0.045)-0.25) + 0.55 * _noise2(x*0.16,z*0.16))
	return maxf(h, -0.09)

func _noise2(x: float, y: float) -> float:
	var xi := int(floorf(x))
	var yi := int(floorf(y))
	var xf := x - floorf(x)
	var yf := y - floorf(y)
	var u := xf * xf * (3.0 - 2.0 * xf)
	var v := yf * yf * (3.0 - 2.0 * yf)
	var a := _hash(xi, yi)
	var b := _hash(xi + 1, yi)
	var c := _hash(xi, yi + 1)
	var d := _hash(xi + 1, yi + 1)
	return lerp(lerp(a, b, u), lerp(c, d, u), v)

func _hash(x: int, y: int) -> float:
	var h := (x * 374761393 + y * 668265263) ^ _seed
	h = (h ^ (h >> 13)) * 1274126177
	h = h ^ (h >> 16)
	return float(h & 1023) / 1023.0
