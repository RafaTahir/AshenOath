extends SceneTree

const BRAM := "res://assets_external/environment/forest/Wychwood_corpse_Evidence.res"
const ORIGINAL := "res://assets_external/characters_universal/runtime/Villager_Male_Atlas.gltf"
const ATLAS := "res://assets_external/characters_universal/runtime/Villager_Male_Atlas.png"
const OUTPUT := "res://assets/narrative_props/wychwood/kael_checks_bram.res"

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args[0]=="neck":
		quit(_neck(args[1]))
	else:
		quit(_hand(args[1]))

func _neck(path: String) -> int:
	var road := load(BRAM) as ArrayMesh
	var actor := (load(ORIGINAL) as PackedScene).instantiate()
	var body := actor.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
	var source := body.mesh.surface_get_arrays(0)
	var posed := road.surface_get_arrays(0)
	var tex := Image.load_from_file(ProjectSettings.globalize_path(ATLAS))
	var verts: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
	var faces: PackedInt32Array = source[Mesh.ARRAY_INDEX]
	var uv: PackedVector2Array = source[Mesh.ARRAY_TEX_UV]
	var patch := []
	for i in range(0,faces.size(),3):
		var tri := faces.slice(i,i+3)
		var low := minf(verts[tri[0]].y,minf(verts[tri[1]].y,verts[tri[2]].y))
		var high := maxf(verts[tri[0]].y,maxf(verts[tri[1]].y,verts[tri[2]].y))
		if low>1.71 or high<1.40: continue
		var item := []
		for j in tri:
			var sample := tex.get_pixel(clampi(floori(uv[j].x*tex.get_width()),0,tex.get_width()-1),clampi(floori(uv[j].y*tex.get_height()),0,tex.get_height()-1))
			item.append([_coords(verts[j]),_coords(posed[Mesh.ARRAY_VERTEX][j]),_coords(posed[Mesh.ARRAY_NORMAL][j]),[sample.r,sample.g,sample.b]])
		patch.append(item)
	actor.free()
	var f := FileAccess.open(path,FileAccess.WRITE)
	if f==null: return FileAccess.get_open_error()
	f.store_string(JSON.stringify(patch,"",true,true))
	return OK

func _coords(v: Vector3) -> Array:
	return [v.x,v.y,v.z]

func _v(a: Array) -> Vector3:
	return Vector3(a[0],a[1],a[2])

func _vectors(a: Array) -> PackedVector3Array:
	var values := PackedVector3Array()
	for row in a: values.append(_v(row))
	return values

func _hand(folder: String) -> int:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder+"/posed.json"))
	var mesh := ArrayMesh.new()
	mesh.resource_name="Kael checks the carter before lifting the page"
	for item: Dictionary in data.parts:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=_vectors(item.p)
		arrays[Mesh.ARRAY_NORMAL]=_vectors(item.n)
		var uv := PackedVector2Array()
		for v: Array in item.uv: uv.append(Vector2(v[0],v[1]))
		arrays[Mesh.ARRAY_TEX_UV]=uv
		arrays[Mesh.ARRAY_INDEX]=PackedInt32Array(item.i)
		var idx := mesh.get_surface_count()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		var img := Image.load_from_file(folder+"/"+item.image)
		img.generate_mipmaps()
		var texture := PortableCompressedTexture2D.new()
		texture.set_keep_compressed_buffer(true)
		texture.create_from_image(img,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY,false,.88)
		var mat := StandardMaterial3D.new()
		mat.resource_name=item.material
		mat.albedo_texture=texture
		mat.roughness=item.roughness
		mesh.surface_set_material(idx,mat)
		mesh.surface_set_name(idx,item.material)
	for key in ["neck","outward","wrist","lens","retreat"]:
		mesh.set_meta(key,_v(data[key]))
	var err := ResourceSaver.save(mesh,OUTPUT,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if err==OK: print("Cooked Kael's hand at Bram's neck: ",FileAccess.get_size(OUTPUT)," bytes, ",mesh.get_surface_count()," original character materials.")
	return err
