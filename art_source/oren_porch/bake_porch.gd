extends SceneTree
## Offline static figure. ChinGrease is its own transparent surface so a
## single instance can fade the pastry mark under Sella's thumb.
const FINISH := {
	"OrenSkin":["#ffffff","skin",.67], "WarmEyes":["#f2e9d3","eyes",.40],
	"Brows":["#4c392f","",.88], "Nails":["#d5aa94","",.45],
	"BlackUnderThumbnail":["#272322","",.32], "ChinGrease":["#ffffff","pastry",.18],
	"ChestnutHair":["#4b392f","",.84], "CopperHair":["#594235","",.80],
	"GoodShirt":["#b4a187","flax",.95], "WornLinen":["#c6b89d","",.97],
	"TurnedCuffs":["#b8a788","flax",.96], "CuffThread":["#c5b59a","",.96],
	"Boots":["#57483c","pattern",.84], "Breeches":["#535049","pattern",.94],
	"DampWool":["#5d5147","wool",.85], "CoatFacing":["#807663","wool",.94],
	"HornButtons":["#877357","",.63]}
var textures := {}

func _initialize() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://porch.json"))
	var mesh := ArrayMesh.new()
	mesh.resource_name = "Oren looking up on the Greyfen porch"
	for key: String in data.parts:
		var part: Dictionary = data.parts[key]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _vectors(part.p)
		arrays[Mesh.ARRAY_NORMAL] = _vectors(part.n)
		var uv := PackedVector2Array()
		for i in range(0,part.uv.size(),2):
			uv.append(Vector2(part.uv[i],part.uv[i+1]))
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(part.i)
		if part.has("color"):
			var colors := PackedColorArray()
			for i in range(0,part.color.size(),3):
				colors.append(Color(part.color[i],part.color[i+1],part.color[i+2]))
			arrays[Mesh.ARRAY_COLOR] = colors
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		var i := mesh.get_surface_count()-1
		mesh.surface_set_name(i,key)
		mesh.surface_set_material(i,_material(key))
	for key: String in data.marks:
		var m: Array=data.marks[key]
		mesh.set_meta(key,Vector3(m[0],m[1],m[2]))
	var error := ResourceSaver.save(mesh,OS.get_cmdline_user_args()[0],ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if error == OK:
		print("Baked Oren's porch figure: ",mesh.get_surface_count()," surfaces, bounds=",mesh.get_aabb(), ", chin=",mesh.get_meta("chin_mark"))
	else: push_error(error_string(error))
	quit(error)

func _vectors(data: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in range(0,data.size(),3):
		out.append(Vector3(data[i],data[i+1],data[i+2]))
	return out

func _material(key: String) -> StandardMaterial3D:
	var spec: Array=FINISH[key]
	var mat:=StandardMaterial3D.new()
	mat.resource_name=key
	mat.albedo_color=Color(spec[0])
	mat.roughness=spec[2]
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	if key == "OrenSkin":
		mat.vertex_color_use_as_albedo=true
		mat.vertex_color_is_srgb=true
	if key == "ChinGrease":
		mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.texture_repeat=false
		mat.render_priority=1
	var file: String=spec[1]
	if not file.is_empty():
		if not textures.has(file):
			var image:=Image.load_from_file("res://"+file+".png")
			image.generate_mipmaps()
			var tex:=PortableCompressedTexture2D.new()
			tex.set_keep_compressed_buffer(true)
			tex.create_from_image(image,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
			tex.resource_name="Oren porch "+file
			textures[file]=tex
		mat.albedo_texture=textures[file]
	return mat
