extends "bake_mare.gd"
## Reuse the mare baker’s four-weight native surface format. The fold wrapper
## supplies the original mare skin. The prologue keeps its earlier native body.
const PATCH := "res://assets/narrative_props/greyfen/brams_mare_parted_foreleg.res"

func _initialize() -> void:
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	var hair := StandardMaterial3D.new()
	hair.resource_name = "Bay cannon hair pressed in two directions"
	hair.vertex_color_use_as_albedo = true
	hair.vertex_color_is_srgb = true
	hair.roughness = .81
	hair.metallic_specular = .28
	hair.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mesh := ArrayMesh.new()
	mesh.resource_name = "The place the linen lay"
	_surface(mesh,raw.surface,"Parted foreleg hair",hair)
	mesh.set_meta("nap_centre",_v(raw.point))
	mesh.set_meta("nap_normal",_v(raw.normal))
	mesh.set_meta("nap_bone",str(raw.bone))
	var error := ResourceSaver.save(mesh,PATCH,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	print("Baked parted foreleg ",error_string(error))
	# The common scene baker allocates these before _initialize; this cut owns
	# just the foreground mesh.
	root3d.free()
	skeleton.free()
	quit(error)
