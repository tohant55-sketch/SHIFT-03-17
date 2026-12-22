class_name DetailMaterial
extends RefCounted
## Scanned CC0 material maps, reused for world finishes and first-person equipment.
static func apply(material: StandardMaterial3D, set_id: String, tile: float, tint: Color, strength: float, world := false) -> void:
	var base := "res://assets/detail/" + set_id
	material.albedo_texture = load(base + "_Diffuse.jpg") as Texture2D
	material.normal_texture = load(base + "_nor_gl.jpg") as Texture2D
	material.roughness_texture = load(base + "_Rough.jpg") as Texture2D
	material.normal_enabled = true
	material.normal_scale = strength
	material.albedo_color = tint
	material.roughness = 1.0
	material.metallic = 0.0
	material.metallic_specular = 0.3
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	material.uv1_scale = Vector3.ONE * tile
	material.uv1_triplanar = true
	material.uv1_world_triplanar = world
