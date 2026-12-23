class_name Blizzard
extends GPUParticles3D
## V4 visual overhaul: метель — завеса снега в дворе. Внутри здания выключена
## (эмиттер следует за игроком и гаснет в помещениях), бюджет 1600 частиц.

func _ready() -> void:
	name = "Blizzard"
	amount = 1600
	lifetime = 7.0
	local_coords = false
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(24.0, 3.0, 24.0)
	pm.direction = Vector3(-1.0, -0.35, 0.15)
	pm.spread = 8.0
	pm.initial_velocity_min = 6.0
	pm.initial_velocity_max = 9.0
	pm.gravity = Vector3(-2.0, -1.2, 0.3)
	if "turbulence_enabled" in pm:
		pm.set("turbulence_enabled", true)
		pm.set("turbulence_noise_scale", 6.0)
		pm.set("turbulence_noise_strength", 2.5)
	process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.05, 0.05)
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.90, 0.93, 0.98, 0.85)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	q.material = sm
	draw_pass_1 = q
	visible = false
	emitting = false

func _process(_delta: float) -> void:
	var pl := get_node_or_null("/root/Main/Player")
	var p: Vector3
	if pl is Node3D:
		p = pl.global_position
	else:
		var cam := get_viewport().get_camera_3d()
		if cam == null:
			return
		p = cam.global_position
	global_position = p + Vector3(6.0, 2.0, 0.0)
	var outside := not SnowTerrain.BUILDING.has_point(Vector2(p.x,p.z))
	if not outside and emitting:
		emitting = false
		restart()
	visible = outside
	emitting = outside
