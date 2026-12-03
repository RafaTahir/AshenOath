extends SceneTree

const ACTOR := "saga_nessa|res://assets_external/design_pack_v1/humans/C11_Nessa.glb"
const TARGET := "res://assets/characters/nessas_bakery_complexion.res"

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		push_error("Pass the directory containing the two C11 skin layers.")
		quit(1)
		return
	var records: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var key := ACTOR
	if not records.has(key):
		for id: String in records:
			if id.ends_with("|res://assets_external/design_pack_v1/humans/C11_Nessa.glb"):
				key = id
				break
	if not records.has(key):
		push_error("The prepared C11 face is missing.")
		quit(1)
		return
	var donor: Node = load(records[key].path).instantiate()
	var body := donor.find_child("C11_MotionFittedAssembly",true,false) as MeshInstance3D
	var original := body.get_active_material(0) as StandardMaterial3D
	var material := original.duplicate(false) as StandardMaterial3D
	material.set_meta("source_atlas",original.albedo_texture.resource_path)
	donor.free()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[0].path_join("uv.json")))
	var start := Vector2(data.start[0],data.start[1])
	var span := Vector2(data.span[0],data.span[1])
	material.uv1_scale = Vector3(1.0/span.x,1.0/span.y,1.0)
	material.uv1_offset = Vector3(-start.x/span.x,-start.y/span.y,0)
	material.albedo_texture = _texture(args[0].path_join("skin.png"),"Nessa's freckled skin")
	material.detail_albedo = _texture(args[0].path_join("warmth.png"),"Uneven warmth across the cheeks")
	material.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	material.detail_uv_layer = BaseMaterial3D.DETAIL_UV_1
	material.detail_enabled = false
	material.resource_name = "Nessa at the bakehouse"
	var result := ResourceSaver.save(material,TARGET,ResourceSaver.FLAG_COMPRESS)
	if result == OK:
		print("C11 face: original skin and separate bakehouse warmth; %d bytes" % FileAccess.open(TARGET,FileAccess.READ).get_length())
	else:
		push_error(error_string(result))
	quit(result)

func _texture(path: String, label: String) -> PortableCompressedTexture2D:
	var image := Image.load_from_file(path)
	image.generate_mipmaps()
	var texture := PortableCompressedTexture2D.new()
	texture.resource_name = label
	texture.set_keep_compressed_buffer(true)
	texture.create_from_image(image,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	return texture
