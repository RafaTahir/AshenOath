extends SceneTree

const SHAPES := ["Offended","CollectApple"]
const FINISH := {
	"Skin":["#e8d9cc","skin",.79], "HazelEyes":["#e0d9bd","eyes",.39],
	"Brows":["#5e4735","",.91], "Hair":["#543929","",.87], "CopperHair":["#694936","",.89],
	"HairTie":["#655c48","weave",.94], "Chemise":["#b5a688","weave",.94],
	"TurnedCuffs":["#a5977a","weave",.96], "Hose":["#6c6556","weave",.96],
	"Shoes":["#544337","weave",.85], "MossWool":["#647263","weave",.96],
	"FrockHem":["#89917d","weave",.95], "OchreCheck":["#e2d8ca","apron",.95],
	"Pocket":["#b9b0a2","apron",.96], "ApronHem":["#9f805f","weave",.96],
	"WaistTie":["#766344","weave",.95], "DressLinen":["#dbd3b7","weave",.96],
	"LooseLinen":["#d1c6a8","weave",.97],
	"ApplePeel":["#ffffff","peel",.51], "AppleFlesh":["#ffffff","flesh",.78],
	"AppleBlush":["#dfae8a","flesh",.69], "AppleBite":["#ede3c6","flesh",.78],
	"ApplePith":["#d7b285","flesh",.85],
}
var textures := {}
var fruit_shader := Shader.new()

func _initialize() -> void:
	# A separate uniform on each instance's fruit materials works with the
	# web compatibility renderer. The offsets move the single cut segment.
	fruit_shader.code = """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D fruit_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float fruit_roughness = 0.72;
uniform vec3 offer_offset = vec3(0.0);
uniform bool offered = false;
void vertex() { VERTEX += offer_offset; }
void fragment() {
	if (!offered) { discard; }
	ALBEDO = texture(fruit_tex, UV).rgb * tint.rgb;
	ROUGHNESS = fruit_roughness;
	SPECULAR = 0.28;
}
"""
	var waiting: Dictionary = _load_json("Waiting")
	var poses: Array[Dictionary]=[]
	var mesh := ArrayMesh.new()
	mesh.resource_name = "The child at the shrine with her wrist linen"
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
	for title: String in SHAPES:
		mesh.add_blend_shape(title)
		poses.append(_load_json(title))
	for key: String in waiting:
		var part: Dictionary = waiting[key]
		var pos := _vecs(part.p)
		var normals := _vecs(part.n)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = pos
		arrays[Mesh.ARRAY_NORMAL] = normals
		var uv := PackedVector2Array()
		for i in range(0,part.uv.size(),2): uv.append(Vector2(part.uv[i],part.uv[i+1]))
		arrays[Mesh.ARRAY_TEX_UV]=uv
		arrays[Mesh.ARRAY_INDEX]=PackedInt32Array(part.i)
		var shapes := []
		for pose in poses:
			var target := _vecs(pose[key].p)
			var shifted := _vecs(pose[key].n)
			for i in target.size():
				target[i]-=pos[i]
				shifted[i]-=normals[i]
			var shape := []
			shape.resize(Mesh.ARRAY_MAX)
			shape[Mesh.ARRAY_VERTEX]=target
			shape[Mesh.ARRAY_NORMAL]=shifted
			shapes.append(shape)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,shapes)
		var idx := mesh.get_surface_count()-1
		mesh.surface_set_name(idx,key)
		mesh.surface_set_material(idx,_surface(key))
	var source := _load_json("marks")
	var landmarks := {}
	for pose_key: String in source:
		var entry := {}
		for key: String in source[pose_key]:
			var v: Array=source[pose_key][key]
			entry[key]=Vector3(v[0],v[1],v[2])
		landmarks[pose_key]=entry
	mesh.set_meta("shrine_marks",landmarks)
	var destination := OS.get_cmdline_user_args()[0]
	var error := ResourceSaver.save(mesh,destination,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if error==OK: print("Baked ",destination," bounds ",mesh.get_aabb()," marks ",landmarks)
	else: push_error(error_string(error))
	quit(error)

func _load_json(id: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://"+id+".json"))

func _vecs(data: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(data.size()/3)
	for i in out.size(): out[i]=Vector3(data[i*3],data[i*3+1],data[i*3+2])
	return out

func _image(id: String) -> PortableCompressedTexture2D:
	if not textures.has(id):
		var im := Image.load_from_file("res://"+id+".png")
		im.generate_mipmaps()
		var tex := PortableCompressedTexture2D.new()
		tex.set_keep_compressed_buffer(true)
		tex.create_from_image(im,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY,false,.89)
		textures[id]=tex
	return textures[id]

func _surface(key: String) -> Material:
	var row: Array=FINISH[key]
	if key.begins_with("Apple"):
		var paint := ShaderMaterial.new()
		paint.resource_name = key
		paint.shader = fruit_shader
		paint.set_shader_parameter("fruit_tex",_image(row[1]))
		paint.set_shader_parameter("fruit_roughness",float(row[2]))
		paint.set_shader_parameter("tint",Color(row[0]))
		return paint
	var mat := StandardMaterial3D.new()
	mat.resource_name = key
	mat.albedo_color=Color(row[0])
	mat.roughness=row[2]
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	if row[1]!="": mat.albedo_texture=_image(row[1])
	return mat
