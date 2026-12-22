extends Node3D
## Exterior — наружная территория метеостанции (W1.3, GDD §3.2 п.5).
## Зимний двор, подход к входной двери, радиовышка, топливный бак, ограда.
## Реквизит масштабно согласован с PlayerController; интерактив появится в W1.4+.

const Kit := preload("res://world/blockout_kit.gd")
const L := preload("res://world/station_layout.gd")

var _mats: StationMaterials
var _body: StaticBody3D

func build(mats: StationMaterials) -> void:
	_mats = mats
	_body = StaticBody3D.new()
	_body.name = "ExteriorBody"
	_body.collision_layer = 1
	_body.collision_mask = 0
	add_child(_body)
	_ground()
	_path()
	_fence()
	_radio_tower()
	_signal_log()
	WeatherPost.build(self, _body, _mats)
	_fuel_tank()
	PropKit.furnish(self,"old_military_crate",Vector3(14.1,0.03,-5.7),Vector3(1.81,0.34,0.98),14)
	PropKit.furnish(self,"industrial_wall_lamp",Vector3(1.82,1.94,8.01),Vector3(0.3,0.46,0.16))
	_lighting()
	add_child(Blizzard.new())

func _ground() -> void:
	var half := L.YARD_HALF
	# V4: коллизия двора — плоская плита (порог ≤ 2 см у входа), а видимый снег —
	# дисплейс-поверхность SnowTerrain с сугробами у стен, ограды и объектов.
	PropKit.collide(_body, Vector3(half * 2.0, 0.4, half * 2.0), Vector3(0, -0.23, 0))
	var terrain := SnowTerrain.new()
	terrain.name = "SnowTerrain"
	terrain.build(_mats)
	add_child(terrain)
	var forest := WinterForest.new()
	forest.name = "WinterForest"
	add_child(forest)
	forest.build(terrain)

func _path() -> void:
	# Дорожка и крыльцо заподлицо с полом (порог ≤2 см) — без ступеней,
	# которые блокировали бы проход игрока через входную дверь.
	Kit.box(self, _body, Vector3(2.2, 0.06, 9.0), Vector3(0.5, -0.03, 12.4),
		_mats.get_mat("asphalt"))
	Kit.box(self, _body, Vector3(3.0, 0.16, 1.6), Vector3(0.5, -0.10, 8.7),
		_mats.get_mat("floor_concrete"))
	Kit.decor(self, Vector3(3.2, 0.10, 0.30), Vector3(0.5, 2.55, 8.35),
		_mats.get_mat("metal_dark"))

func _fence() -> void:
	var half := L.YARD_HALF - 1.0
	var mat := _mats.get_mat("metal_dark")
	for i in range(-6, 7):
		var t := float(i) * 4.6
		for p: Vector3 in [Vector3(t, 0, -half), Vector3(t, 0, half),
			Vector3(-half, 0, t), Vector3(half, 0, t)]:
			Kit.box(self, _body, Vector3(0.12, 2.4, 0.12), p + Vector3(0, 1.2, 0), mat)
	# Real mesh with opaque wires, open gaps and complete physical boundary.
	var shader := preload("res://world/shaders/chain_link.gdshader")
	for across_x: bool in [true,false]:
		var wire := ShaderMaterial.new()
		wire.shader = shader
		wire.set_shader_parameter("across_x",1.0 if across_x else 0.0)
		var dims := Vector3(half*2.0,1.85,0.025) if across_x else Vector3(0.025,1.85,half*2.0)
		for edge: float in [-half,half]:
			var p := Vector3(0,1.02,edge) if across_x else Vector3(edge,1.02,0)
			Kit.decor(self,dims,p,wire)
			PropKit.collide(_body,Vector3(dims.x,2.65,dims.z),p+Vector3(0,0.3,0))
	for y: float in [1.9]:
		Kit.decor(self, Vector3(half * 2.0, 0.06, 0.06), Vector3(0, y, -half), mat)
		Kit.decor(self, Vector3(half * 2.0, 0.06, 0.06), Vector3(0, y, half), mat)
		Kit.decor(self, Vector3(0.06, 0.06, half * 2.0), Vector3(-half, y, 0), mat)
		Kit.decor(self, Vector3(0.06, 0.06, half * 2.0), Vector3(half, y, 0), mat)

func _radio_tower() -> void:
	var base := L.TOWER_POS
	var mat := _mats.get_mat("metal")
	var h := 18.0
	var leg := 0.9
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			Kit.box(self, _body, Vector3(0.16, h, 0.16),
				base + Vector3(sx * leg, h * 0.5, sz * leg), mat)
	var rung := 0
	while rung < 9:
		var y := 1.2 + float(rung) * 1.9
		Kit.decor(self, Vector3(leg * 2.0, 0.08, 0.08), base + Vector3(0, y, -leg), mat)
		Kit.decor(self, Vector3(leg * 2.0, 0.08, 0.08), base + Vector3(0, y, leg), mat)
		Kit.decor(self, Vector3(0.08, 0.08, leg * 2.0), base + Vector3(-leg, y, 0), mat)
		Kit.decor(self, Vector3(0.08, 0.08, leg * 2.0), base + Vector3(leg, y, 0), mat)
		rung += 1
	# V4: раскосы секций и линза маяка.
	for rung_i in range(8):
		var y0 := 1.2 + float(rung_i) * 1.9
		for sgn: float in [-1.0, 1.0]:
			PropKit.part(self, Vector3(0.06, 2.5, 0.06),
				base + Vector3(0, y0 + 0.95, sgn * leg), mat,
				Vector3(0, 0, 45.0 * sgn))
			PropKit.part(self, Vector3(0.06, 2.5, 0.06),
				base + Vector3(sgn * leg, y0 + 0.95, 0), mat,
				Vector3(45.0 * sgn, 0, 0))
	Kit.decor(self, Vector3(0.10, 2.6, 0.10), base + Vector3(0, h + 1.3, 0), mat)
	var lens := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.16
	sm.height = 0.32
	lens.mesh = sm
	lens.position = base + Vector3(0, h + 2.4, 0)
	lens.material_override = _mats.get_mat("lamp_warm")
	add_child(lens)
	var beacon := OmniLight3D.new()
	beacon.position = base + Vector3(0, h + 2.4, 0)
	beacon.light_color = Color(0.85, 0.25, 0.20)
	beacon.light_energy = 1.4
	beacon.omni_range = 9.0
	add_child(beacon)

func _fuel_tank() -> void:
	var p := L.TANK_POS
	var mat := _mats.get_mat("metal_painted")
	# V4: горизонтальный цилиндр на седлах вместо короба.
	Kit.pipe(self, p + Vector3(-2.2, 1.5, 0), p + Vector3(2.2, 1.5, 0), 1.1, mat)
	for sx: float in [-1.6, 1.6]:
		Kit.box(self, _body, Vector3(0.4, 1.2, 2.0), p + Vector3(sx, 0.6, 0),
			_mats.get_mat("floor_concrete"))
	Kit.pipe(self, p + Vector3(-2.4, 0.5, -1.2), p + Vector3(-2.4, 0.5, -3.6), 0.09,
		_mats.get_mat("metal_dark"))
	Kit.pipe(self, p + Vector3(2.0, 2.6, 0), p + Vector3(2.0, 3.1, 0), 0.06,
		_mats.get_mat("metal_dark"))

func _lighting() -> void:
	#Cold moonlight + фонарь у входа: изоляция и читаемость силуэта.
	var moon := DirectionalLight3D.new()
	moon.name = "MoonLight"
	moon.rotation_degrees = Vector3(-38.0, -35.0, 0.0)
	moon.light_color = Color(0.52, 0.62, 0.80)
	moon.light_energy = 0.35
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 62.0
	moon.directional_shadow_blend_splits = true
	moon.shadow_blur = 1.65
	moon.shadow_opacity = 0.72
	add_child(moon)
	var pole := Vector3(3.6, 0.0, 10.2)
	# V4: опора-труба, консоль, козырёк светильника и направленный свет.
	Kit.pipe(self, pole, pole + Vector3(0, 4.2, 0), 0.08, _mats.get_mat("metal_dark"))
	Kit.pipe(self, pole + Vector3(0, 4.2, 0), pole + Vector3(0, 4.2, -0.5), 0.05,
		_mats.get_mat("metal_dark"))
	PropKit.part(self, Vector3(0.5, 0.14, 0.6), pole + Vector3(0, 4.14, -0.5),
		_mats.get_mat("metal_dark"))
	PropKit.part(self, Vector3(0.42, 0.04, 0.5), pole + Vector3(0, 4.06, -0.5),
		_mats.get_mat("lamp_warm"))
	var lamp := SpotLight3D.new()
	lamp.position = pole + Vector3(0, 4.0, -0.5)
	lamp.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	lamp.spot_angle = 58.0
	lamp.spot_range = 14.0
	lamp.light_color = Color(0.90, 0.78, 0.55)
	lamp.light_energy = 1.65
	lamp.shadow_enabled = false
	lamp.add_to_group(LightBudget.GROUP)
	add_child(lamp)
	# Directed pool at the weather field so important instruments are discoverable.
	var field := SpotLight3D.new()
	field.position = Vector3(-15.5,3.6,8.5)
	field.rotation_degrees = Vector3(-70,0,0)
	field.spot_range = 9.0
	field.spot_angle = 42.0
	field.light_color = Color(0.77,0.84,0.85)
	field.light_energy = 0.9
	field.add_to_group(LightBudget.GROUP)
	add_child(field)
	Kit.pipe(self,Vector3(-15.5,0,8.5),Vector3(-15.5,3.65,8.5),0.06,_mats.get_mat("metal_dark"))
	Kit.decor(self,Vector3(0.35,0.12,0.38),Vector3(-15.5,3.66,8.5),_mats.get_mat("metal_dark"))

func _signal_log() -> void:
	var p := L.TOWER_POS + Vector3(2.4,0,2.1)
	Kit.box(self, _body, Vector3(0.62,1.08,0.42), p + Vector3(0,0.54,0), _mats.get_mat("metal_painted"))
	var note: Array = ArchiveCase.NOTES["case_tower"]
	var factory := preload("res://interaction/interactable_factory.gd")
	var item := factory.examinable(self, p + Vector3(0,1.12,0), Vector3(0.46,0.08,0.30),
		Color(0.62,0.54,0.35), "case_tower", note[0], note[1], "", false, false)
	PropKit.print_on(item, "ПОСТ 17", Vector3(0,0.045,0), Vector3(-90,0,0), 0.0013)
