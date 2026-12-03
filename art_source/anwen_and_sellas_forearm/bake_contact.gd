extends SceneTree

## Bake the one close detail and its camera contact points. Fabrics retain
## the materials of the same Sella who wiped Oren's chin at the porch.
const BASE := "res://assets/narrative_props/prologue/anwen_and_sellas_forearm"
const SELLA := "res://assets/narrative_props/prologue/sella_at_the_porch.res"
var textile := {}
var keeper_skin: Texture2D

func _initialize() -> void:
	var dir := OS.get_cmdline_user_args()[0]
	var document: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("stage.json")))
	var original := load(SELLA) as ArrayMesh
	for i in original.get_surface_count():
		textile[original.surface_get_name(i).to_lower()] = original.surface_get_material(i)
	var atl := Image.load_from_file(dir.path_join("keeper.png"))
	atl.generate_mipmaps()
	var texture := PortableCompressedTexture2D.new()
	texture.resource_name="Anwen's shrine-hand atlas"
	texture.create_from_image(atl,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY,false,.93)
	keeper_skin=texture
	var mesh := ArrayMesh.new()
	mesh.resource_name="The keeper's hand on Sella's forearm"
	for name: String in document.parts:
		var part: Dictionary=document.parts[name]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=_points(part.pos)
		arrays[Mesh.ARRAY_NORMAL]=_points(part.norm)
		var uv := PackedVector2Array()
		for i in range(0,part.uv.size(),2): uv.append(Vector2(part.uv[i],part.uv[i+1]))
		var colors := PackedColorArray()
		for i in range(0,part.color.size(),3): colors.append(Color(part.color[i],part.color[i+1],part.color[i+2]))
		arrays[Mesh.ARRAY_TEX_UV]=uv
		arrays[Mesh.ARRAY_COLOR]=colors
		arrays[Mesh.ARRAY_INDEX]=PackedInt32Array(part.idx)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		var slot := mesh.get_surface_count()-1
		mesh.surface_set_material(slot,_material(name))
		mesh.surface_set_name(slot,name)
	var marks := {}
	for key: String in document.markers:
		var v: Array = document.markers[key]
		marks[key] = Vector3(v[0],v[1],v[2])
		mesh.set_meta(key,marks[key])
	var err := ResourceSaver.save(mesh,BASE+".res",ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if err==OK:
		var root := MeshInstance3D.new()
		root.name="AnwenAndSellasForearm"
		root.mesh=load(BASE+".res")
		for key: String in marks:
			if key=="ThumbnailNormal": continue
			var pin := Marker3D.new()
			pin.name=key
			root.add_child(pin)
			pin.owner=root
			pin.position=marks[key]
			if key in ["CrescentView","PairView"]:
				var center: Vector3=marks.ThumbCrescent if key=="CrescentView" else marks.PairFocus
				pin.basis=Basis.looking_at((center-pin.position).normalized(),Vector3.UP)
			elif key=="ThumbCrescent":
				pin.basis=Basis.looking_at(-(marks.ThumbnailNormal as Vector3),Vector3.UP)
		var scene := PackedScene.new()
		err=scene.pack(root)
		if err==OK: err=ResourceSaver.save(scene,BASE+".tscn")
		root.free()
	if err==OK: print("Baked paired shrine contact. ",marks)
	else: push_error(error_string(err))
	quit(err)

func _material(id: String) -> Material:
	if textile.has(id): return textile[id]
	var mat := StandardMaterial3D.new()
	mat.resource_name = id.capitalize()
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.metallic_specular=.23
	mat.roughness=.83
	match id:
		"keeper":
			mat.albedo_texture=keeper_skin
			mat.roughness=.65
		"keratin":
			mat.roughness=.52
			mat.metallic_specular=.37
		"cuticle": mat.roughness=.70
		"thumbnail crescent":
			mat.roughness=.94
			mat.metallic_specular=.10
		"flax welt": mat.albedo_color=Color("#b39d80")
		"hands","sleeves","cuffs":
			# The porch sculpt labels some surfaces with individual capitalized
			# resource names. A matching native finish may still own that part.
			for material: Material in textile.values():
				if material.resource_name.to_lower()=="sella "+id: return material
			push_error("Sella's original fabric is absent: "+id)
	return mat

func _points(source: Array) -> PackedVector3Array:
	var points := PackedVector3Array()
	for i in range(0,source.size(),3): points.append(Vector3(source[i],source[i+1],source[i+2]))
	return points
