extends SceneTree

## Only the original eye UV island is dressed. Its paired unwrapped shells
## have opposite handedness. The native lid meshes keep their own material.
const SOURCE := "res://assets_external/characters_prepared/characters/059afcf524f89e085d260a6e.scn"
const OUT := "res://assets/characters/senn_tower_eyes.res"
const PAINT := """shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, diffuse_burley, specular_schlick_ggx;
uniform sampler2D optical : source_color, filter_linear_mipmap, repeat_disable;
uniform float poor_sleep : hint_range(0.,1.) = 0.;
void fragment() {
	vec2 dx = dFdx(UV);
	vec2 dy = dFdy(UV);
	float side = step(0., dx.x*dy.y-dx.y*dy.x);
	if (UV.x < .52 || UV.x > .755 || UV.y < .55 || UV.y > .947) { discard; }
	vec2 island = clamp((UV-vec2(.5))*vec2(4.,2.),vec2(.003),vec2(.997));
	vec2 tile = .5*(island+vec2(side,poor_sleep));
	ALBEDO = textureGrad(optical,tile,dx*vec2(2.,1.),dy*vec2(2.,1.)).rgb;
	METALLIC = 0.;
	ROUGHNESS = .48;
	SPECULAR = .42;
	ALPHA = 1.;
}
"""
func _initialize() -> void:
	var actor := (load(SOURCE) as PackedScene).instantiate()
	var body := actor.find_child("C07_MotionFittedAssembly",true,false) as MeshInstance3D
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	var a := body.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var slots: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var stride := slots.size()/points.size()
	var landmarks := {}
	for side: String in ["L","R"]:
		var bone := rig.find_bone("Face_Eye_"+side)
		var tip := Vector3(0,0,-INF)
		var sample := -1
		for i in points.size():
			if points[i].z<=tip.z: continue
			for j in stride:
				var offset := i*stride+j
				if weights[offset]<.5: continue
				var s := slots[offset]
				var mapped := rig.find_bone(body.skin.get_bind_name(s))
				if mapped<0: mapped=body.skin.get_bind_bone(s)
				if mapped==bone:
					tip=points[i]
					sample=i
					break
		if sample<0:
			push_error("Senn's original eye is absent.")
			actor.free()
			quit(1)
			return
		var binds := PackedInt32Array()
		var blend := PackedFloat32Array()
		for j in stride:
			var offset := sample*stride+j
			if weights[offset]>0:
				binds.append(slots[offset])
				blend.append(weights[offset])
		landmarks[side] = {"binds":binds,"weights":blend,"point":tip}
	actor.free()
	var image := Image.load_from_file(OS.get_cmdline_user_args()[0])
	image.generate_mipmaps()
	var texture := PortableCompressedTexture2D.new()
	texture.set_keep_compressed_buffer(true)
	texture.create_from_image(image,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	var shader := Shader.new()
	shader.code=PAINT
	var material := ShaderMaterial.new()
	material.resource_name="Captain Senn's grey eyes"
	material.shader=shader
	material.render_priority=1
	material.set_shader_parameter("optical",texture)
	material.set_meta("pupils",landmarks)
	var error := ResourceSaver.save(material,OUT,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if error==OK: print("Baked Senn native corneal finish; left pupil ",landmarks.L.point," and right ",landmarks.R.point)
	else: push_error(error_string(error))
	quit(error)
