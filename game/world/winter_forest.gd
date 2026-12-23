class_name WinterForest
extends Node3D
## Instanced photogrammetry-derived vegetation. Beyond the fence, no collision
## or individual physics nodes; the player never reaches the distant meshes.
const TREE := "res://assets/station/fir_sapling.glb"
const TREE_B := "res://assets/station/fir_sapling_b.glb"
const ROCK := "res://assets/station/rock_07.glb"
const LOG := "res://assets/station/dead_tree_trunk_02.glb"

func build(terrain: SnowTerrain) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 317
	var trees: Array[Transform3D] = []
	# Three irregular belts extending from the perimeter into the fog.
	for ring in range(3):
		var radius := 36.0 + ring * 18.0
		var amount := 32 + ring * 13
		for i in range(amount):
			var a := TAU * float(i) / float(amount) + rng.randf_range(-0.035,0.035)
			var r := radius + rng.randf_range(-4.0,5.0)
			var p := Vector3(cos(a)*r,0,sin(a)*r)
			if maxf(absf(p.x),absf(p.z)) < 31.0:
				continue
			p.y = terrain.height_at(p.x,p.z) - 0.04
			var height := rng.randf_range(4.0,10.5)
			var width := height * rng.randf_range(0.32,0.49)
			var transform := Transform3D(Basis(Vector3.UP,rng.randf_range(0,TAU)).scaled(Vector3(width,height,width)),p)
			trees.append(transform)
	# Close visible clusters outside the fence leave the station sight lines open.
	for p0 in [Vector3(-32,0,8),Vector3(-34,0,-12),Vector3(32,0,-7),Vector3(36,0,15),Vector3(10,0,-34),Vector3(-12,0,-36)]:
		var p: Vector3 = p0
		p.y = terrain.height_at(p.x,p.z)
		trees.append(Transform3D(Basis(Vector3.UP,rng.randf_range(0,TAU)).scaled(Vector3(2.4,6.6,2.4)),p))
	var variant: Array[Transform3D] = []
	var primary: Array[Transform3D] = []
	for i in trees.size():
		if i % 3 == 0:
			variant.append(trees[i])
		else:
			primary.append(trees[i])
	_batch("ForestTrees",TREE,primary,true)
	_batch("ForestTreesB",TREE_B,variant,true)
	var rocks: Array[Transform3D] = []
	var logs: Array[Transform3D] = []
	for i in range(34):
		var a := rng.randf_range(0,TAU)
		var r := rng.randf_range(33,55)
		var p := Vector3(cos(a)*r,0,sin(a)*r)
		if maxf(absf(p.x),absf(p.z)) < 30:
			continue
		p.y = terrain.height_at(p.x,p.z) - 0.2
		var s := rng.randf_range(0.7,2.2)
		rocks.append(Transform3D(Basis(Vector3.UP,a).scaled(Vector3(s,s*0.52,s*0.8)),p))
		if i % 4 == 0:
			logs.append(Transform3D(Basis(Vector3.UP,a).scaled(Vector3(2.3,1.0,0.9)),p))
	_batch("ForestRocks",ROCK,rocks,false)
	_batch("FallenTrunks",LOG,logs,false)

func _batch(id: String, path: String, requested: Array[Transform3D], tree := false) -> void:
	var scene := load(path) as PackedScene
	var prop := scene.instantiate() as Node3D
	var mesh := prop as MeshInstance3D
	if mesh == null:
		mesh = prop.find_children("*","MeshInstance3D",true,false).front() as MeshInstance3D
	var bounds := mesh.get_aabb()
	var normalized := Transform3D(Basis.from_scale(Vector3.ONE / bounds.size), -(bounds.get_center() - Vector3.UP * bounds.size.y * 0.5) / bounds.size)
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh.mesh
	batch.instance_count = requested.size()
	for i in requested.size():
		batch.set_instance_transform(i, requested[i] * normalized)
	var mi := MultiMeshInstance3D.new()
	mi.name = id
	mi.multimesh = batch
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if tree else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mi)
	prop.free()
