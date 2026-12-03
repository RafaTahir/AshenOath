extends SceneTree

const RIG := "res://assets_external/characters_prepared/monsters/5da1537a47b82ffbd14adf0d.scn"
const FINISH := {
	"Face and neck":["#eee9e0",.79,"skin"],
	"Brown-grey eyes":["#e3dfce",.48,"eyes"],
	"Worn brows":["#493d35",.89,""],
	"Short undergrowth":["#46413a",.89,""],
	"Combed locks":["#4b473e",.83,""],
	"Grey temples":["#68665b",.90,""],
	"Slipped work coat":["#625e52",.94,"wool"],
	"Turned wool and shoulder seams":["#746c5b",.94,"wool"],
}
var folder := ""
var textures := {}

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0]
	var source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("cut.json")))
	var scene := load(RIG) as PackedScene
	var live := scene.instantiate() if scene!=null else null
	var plate := live.find_child("M04_FittedArmourAssembly",true,false) as MeshInstance3D if live!=null else null
	if plate==null or plate.skin==null:
		push_error("M04 native skin unavailable for Halvern.")
		if live!=null: live.free()
		quit(1)
		return
	var ids := {}
	for k in plate.skin.get_bind_count(): ids[str(plate.skin.get_bind_name(k))]=k
	var remap := PackedInt32Array()
	for key: String in source.names: remap.append(int(ids.get(key,-1)))
	var mesh := ArrayMesh.new()
	mesh.resource_name = "Halvern, at the sanctuary doorway"
	for key: String in source.parts:
		var cut: Dictionary = source.parts[key]
		var p := _points(cut.p)
		var joints := PackedInt32Array(cut.j)
		var weights := PackedFloat32Array(cut.w)
		for i in joints.size():
			var id := remap[joints[i]]
			if id < 0 and weights[i] > .00001:
				push_error("No native M04 binding for "+key)
				live.free()
				quit(1)
				return
			joints[i]=maxi(0,id)
		var uv := PackedVector2Array()
		for i in range(0,cut.uv.size(),2): uv.append(Vector2(cut.uv[i],cut.uv[i+1]))
		var data := []
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX]=p
		data[Mesh.ARRAY_NORMAL]=_points(cut.n)
		if cut.has("tangent"): data[Mesh.ARRAY_TANGENT]=PackedFloat32Array(cut.tangent)
		data[Mesh.ARRAY_TEX_UV]=uv
		data[Mesh.ARRAY_BONES]=joints
		data[Mesh.ARRAY_WEIGHTS]=weights
		data[Mesh.ARRAY_INDEX]=PackedInt32Array(cut.tri)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		var slot := mesh.get_surface_count()-1
		mesh.surface_set_name(slot,key)
		mesh.surface_set_material(slot,_material(key))
	var marks := {}
	for key: String in source.marks:
		var mark: Dictionary = source.marks[key]
		var points := []
		for sample: Array in mark.samples: points.append([sample[0],sample[1],_v(sample[2])])
		marks[key]={"samples":points,"normal":_v(mark.normal)}
	mesh.set_meta("anatomy",marks)
	var finger: Dictionary=source.right_index_pad
	finger.point=_v(finger.point)
	finger.outward=_v(finger.outward)
	mesh.set_meta("right_index_pad",finger)
	var err := ResourceSaver.save(mesh,args[1],ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	live.free()
	print("Halvern native cut: ",error_string(err),". ",mesh.get_surface_count()," surfaces.")
	quit(err)

func _material(key: String) -> StandardMaterial3D:
	var spec: Array=FINISH[key]
	var mat := StandardMaterial3D.new()
	mat.resource_name="Halvern · "+key
	mat.roughness=spec[1]
	mat.albedo_color=Color(spec[0])
	mat.metallic_specular=.30
	if key not in ["Face and neck","Brown-grey eyes"]:
		mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	if str(spec[2])!="": mat.albedo_texture=_texture(spec[2])
	if key=="Face and neck":
		mat.normal_enabled=true
		mat.normal_texture=_texture("skin_normal")
		mat.normal_scale=.32
	# A small, incident-light rim against the old iron. The eyes, skin and
	# wool remain opaque and properly dark outside the lamp's reach.
	if key in ["Face and neck","Short undergrowth","Slipped work coat"]:
		mat.rim_enabled=true
		mat.rim=.13
		mat.rim_tint=.50
	return mat

func _texture(key: String) -> Texture2D:
	if textures.has(key): return textures[key]
	var image:=Image.load_from_file(folder.path_join(key+".png"))
	image.generate_mipmaps()
	var tex:=PortableCompressedTexture2D.new()
	tex.set_keep_compressed_buffer(true)
	tex.create_from_image(image,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY,key=="skin_normal",.91)
	tex.resource_name="Halvern "+key
	textures[key]=tex
	return tex

func _v(a:Array) -> Vector3: return Vector3(a[0],a[1],a[2])

func _points(a:Array) -> PackedVector3Array:
	var p:=PackedVector3Array()
	p.resize(a.size()/3)
	for i in p.size(): p[i]=Vector3(a[i*3],a[i*3+1],a[i*3+2])
	return p
