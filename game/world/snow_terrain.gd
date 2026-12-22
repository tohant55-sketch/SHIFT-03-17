class_name SnowTerrain
extends Node3D
## V4 visual overhaul: displa-поверхность снега двора (ArrayMesh ~6.3k трис)
## вместо плоской плиты. Сугробы — у стен здания, ограды и объектов;
## дорожка и крыльцо остаются плоскими (проход игрока, порог ≤ 2 см).
## Коллизию двора по-прежнему несёт плоский StaticBody3D экстерьера.

const L := preload("res://world/station_layout.gd")

const GRID := 128
const HALF := 100.0
# Exact exterior footprint, including wall thickness. Never emit snow triangles under the slab.
const BUILDING := Rect2(L.IN_X0 - L.WALL_EXT, L.IN_Z0 - L.WALL_EXT,
	L.IN_X1-L.IN_X0+2.0*L.WALL_EXT, L.IN_Z1-L.IN_Z0+2.0*L.WALL_EXT)

var _seed := 7
static var _cached_mesh: ArrayMesh

func build(mats: StationMaterials) -> void:
	if _cached_mesh != null:
		_spawn_mesh(mats)
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Insert exact wall-boundary coordinates, then omit the interior cells.
	# Merely lowering terrain vertices is insufficient: interpolated drifts
	# were penetrating the floor in rooms near the outside walls.
	var xs := _axis(BUILDING.position.x, BUILDING.end.x)
	var zs := _axis(BUILDING.position.y, BUILDING.end.y)
	for iz in range(zs.size()-1):
		for ix in range(xs.size()-1):
			var x0: float = xs[ix]
			var x1: float = xs[ix+1]
			var z0: float = zs[iz]
			var z1: float = zs[iz+1]
			if BUILDING.has_point(Vector2((x0+x1)*0.5,(z0+z1)*0.5)):
				continue
			var h00 := height_at(x0,z0)
			var h10 := height_at(x1,z0)
			var h01 := height_at(x0,z1)
			var h11 := height_at(x1,z1)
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

func _axis(first: float, last: float) -> Array[float]:
	var result: Array[float] = [first,last]
	for i in range(GRID+1):
		result.append(-HALF+2.0*HALF*float(i)/float(GRID))
	result.sort()
	return result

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
	if BUILDING.has_point(Vector2(x,z)):
		return -0.30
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
	# Service exit threshold also stays clear (no snow over the sill).
	if absf(z-4.50) < 0.90 and x > 11.6 and x < 14.0:
		h = -0.04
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
