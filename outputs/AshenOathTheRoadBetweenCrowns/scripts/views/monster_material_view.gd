extends RefCounted
## One immutable material variant per native surface. No process or extra pass.
const PROFILE_PATH := "res://data/monster_material_profiles.json"
const OPAQUE := preload("res://shaders/monster_pigment.gdshader")
const COATED := preload("res://shaders/monster_pigment_clearcoat.gdshader")
const BOG_AMBER := preload("res://shaders/bog_memory_amber.gdshader")
const ASHWING_MEMBRANE := preload("res://shaders/ashwing_membrane.gdshader")
const PigmentMaterial := preload("res://scripts/views/monster_pigment_material.gd")
# Tiling follows the measured scale of the UV islands on the shipped skins.
# Each pair describes repeats, normal amplitude and colour variation, then
# the tint multiplier on raised flakes and the roughness of exposed grain.
const WEATHER := {
	"M01_PeatSkin": [Vector4(3.1, 3.7, .60, .49), Vector4(.81, .88, .71, .71)],
	"Wychwood_Stalker_Main": [Vector4(6.1, 3.2, .57, .46), Vector4(.96, .92, .78, .74)],
	"M03_WaterloggedOliveHide": [Vector4(3.1, 3.7, .72, .64), Vector4(.95, 1.12, .80, .55)],
	"M03_PeatRootLigature": [Vector4(5.1, 1.7, .65, .68), Vector4(.82, .89, .75, .83)],
	"M04_PittedIron": [Vector4(5.2, 4.6, .67, .56), Vector4(1.33, .88, .65, .68)],
	"M04_FuneraryLinen": [Vector4(6.7, 3.9, .38, .42), Vector4(.84, .81, .67, .89)],
	"M05_ClaySkin": [Vector4(6.2, 5.1, .87, .76), Vector4(.85, .71, .65, .72)],
	"M05_Bronze": [Vector4(4.3, 4.7, .65, .51), Vector4(.56, 1.21, 1.17, .48)],
	"M05_Iron": [Vector4(3.8, 4.5, .46, .62), Vector4(1.21, .91, .73, .63)],
	"M05_Harness": [Vector4(3.7, 1.7, .39, .49), Vector4(1.25, 1.12, .89, .63)],
	"M06_WeatheredBark": [Vector4(48., 14., 1.20, .99), Vector4(1.26, 1.31, 1.05, .87)],
	"M06_OldHeartwood": [Vector4(11., 3.5, .89, .81), Vector4(.84, .74, .66, .74)],
	"M07_RecoveryAtlas": [Vector4(55., 26., .84, .69), Vector4(1.25, .82, .64, .72)],
	"M08_RecoveryAtlas": [Vector4(30., 7.2, .41, .30), Vector4(1.08, .99, .90, .84)],
	"M09_RecoveryAtlas": [Vector4(16., 16., 1.01, .92), Vector4(1.41, 1.27, 1.02, .61), 1],
	"M10_RecoveryAtlas": [Vector4(11.5, 6.6, 1.12, .99), Vector4(1.42, 1.36, 1.13, .56), 2],
	"M11_RecoveryAtlas": [Vector4(5.9, 4.3, .59, .51), Vector4(1.17, 1.15, 1.28, .60), 2],
	"M12_RecoveryAtlas": [Vector4(13., 10., .87, .83), Vector4(1.42, 1.20, 1.07, .47), 1],
	"M13_RecoveryAtlas": [Vector4(32., 15., .83, .76), Vector4(1.24, 1.14, .86, .68), 2],
	"M14_RecoveryAtlas": [Vector4(13., 5.9, .74, .84), Vector4(1.28, 1.11, .90, .58), 2],
	"M15_RecoveryAtlas": [Vector4(32., 16., .94, .84), Vector4(1.36, 1.39, .94, .49), 2],
	"M16_RecoveryAtlas": [Vector4(3.8, 3.2, .59, .64), Vector4(.99, 1.01, 1.30, .53), 2],
	"M17_RecoveryAtlas": [Vector4(30., 10., 1.17, .94), Vector4(1.19, 1.32, .92, .88), 3],
	"M18_RecoveryAtlas": [Vector4(16.6, 9.2, .70, .78), Vector4(.92, 1.26, 1.36, .53), 2],
	"M19_OliveGreyHide": [Vector4(3.8, 2.8, .53, .49), Vector4(.89, .76, .70, .68)],
	"M20_CharcoalOliveHide": [Vector4(3.6, 4.3, .73, .60), Vector4(1.07, .94, .78, .70)]
}

static var _profiles: Dictionary = {}
static var _revision := ""
static var _loaded := false
static var _variants: Dictionary = {}

static func prepare(root: Node3D, source: String) -> bool:
	if not source.begins_with("res://assets_external/design_pack_v1/creatures/"):
		return true
	_load_profiles()
	var profile: Dictionary = _profiles.get(source, {})
	if profile.is_empty():
		push_error("Native creature has no material profile: " + source)
		return false
	var replacements: Array[Dictionary] = []
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null or str(mesh.name).to_lower().contains("shadow"):
			continue
		for surface in mesh.mesh.get_surface_count():
			var original: Material = mesh.get_active_material(surface)
			var pigment := original as PigmentMaterial
			if pigment != null:
				original = pigment.native_material
			if not original is BaseMaterial3D:
				push_error("Creature palette requires a native PBR surface: " + source)
				return false
			var native := original as BaseMaterial3D
			var name := native.resource_name
			if not profile.materials.has(name) or native.albedo_texture == null:
				push_error("Creature palette has no textured surface recipe: %s [%s]" % [source, name])
				return false
			var variant := _variant(native, profile.materials[name], source)
			if variant == null:
				return false
			replacements.append({"mesh": mesh, "surface": surface, "material": variant})
	if replacements.is_empty():
		push_error("Creature palette has no native surfaces: " + source)
		return false
	for replacement in replacements:
		var mesh := replacement.mesh as MeshInstance3D
		mesh.material_override = null
		mesh.set_surface_override_material(int(replacement.surface), replacement.material)
	return true

static func clear_material_cache() -> void:
	# Live instances keep their own references. Released zones must not retain
	# every deferred creature atlas through this shared variant cache.
	_variants.clear()

static func _load_profiles() -> void:
	if _loaded:
		return
	_loaded = true
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(PROFILE_PATH))
	if not data is Dictionary or int(data.get("schema_version", 0)) != 1:
		push_error("Creature material profile schema is invalid")
		return
	_revision = str(data.palette_revision)
	for raw: Dictionary in data.assets.values():
		_profiles[str(raw.source)] = raw

static func _variant(native: BaseMaterial3D, recipe: Dictionary, source: String) -> Material:
	# A zero-strength recipe keeps the complete native surface, including
	# layered transparency/depth behavior that a color grade must not replace.
	if float(recipe.strength) == 0.0:
		return native
	var key := var_to_str([native, source, recipe, _revision])
	if _variants.has(key):
		return _variants[key]
	# The audited source contract is deliberately narrow. Do not silently lose
	# new alpha/culling/UV/PBR features if future authoring changes the sources.
	if native.cull_mode != BaseMaterial3D.CULL_DISABLED or native.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		push_error("Unsupported native creature surface mode: %s (cull=%d, alpha=%d)" % [native.resource_name, native.cull_mode, native.transparency])
		return null
	if native.ao_enabled or native.emission_enabled or native.uv1_triplanar or native.clearcoat_texture != null:
		push_error("Unsupported native creature PBR feature: " + native.resource_name)
		return null
	var material := PigmentMaterial.new()
	material.resource_name = native.resource_name
	material.shader = COATED if native.clearcoat_enabled else OPAQUE
	if native.resource_name == "M03_OpaqueAmberCore":
		material.shader = BOG_AMBER
	elif native.resource_name == "M07_RecoveryAtlas":
		material.shader = ASHWING_MEMBRANE
	material.render_priority = native.render_priority
	material.native_material = native
	material.source_path = source
	material.palette_revision = _revision
	var painted_path := str(recipe.get("authored_albedo", ""))
	var atlas := native.albedo_texture
	if not painted_path.is_empty():
		atlas = load(painted_path) as Texture2D
		if atlas == null:
			push_error("Missing painted creature hide: " + painted_path)
			return null
	material.set_shader_parameter("authored_atlas", atlas)
	var final_albedo := not painted_path.is_empty() and not bool(recipe.get("retain_palette", false))
	material.set_shader_parameter("hand_painted_albedo", final_albedo)
	var surface_color:=native.albedo_color
	if native.resource_name in ["M01_PeatSkin", "M19_OliveGreyHide", "M20_CharcoalOliveHide"]:
		# Preserve the painted UV details, including woad, cuts and eye rims.
		# Compress the highly saturated diffuse response only on these hides.
		var cast:=Color(.94,.89,.83) if native.resource_name!="M19_OliveGreyHide" else Color(.88,.90,.93)
		surface_color*=cast
	material.set_shader_parameter("authored_tint", surface_color)
	material.set_shader_parameter("vertex_color_enabled", native.vertex_color_use_as_albedo)
	material.set_shader_parameter("authored_uv_scale", Vector2(native.uv1_scale.x, native.uv1_scale.y))
	material.set_shader_parameter("authored_uv_offset", Vector2(native.uv1_offset.x, native.uv1_offset.y))
	for name in ["neutral_color", "warm_color", "cool_color"]:
		material.set_shader_parameter(name, Color(str(recipe[name])))
	material.set_shader_parameter("pigment_strength", float(recipe.strength))
	# Each detail is authored against one named native surface's UV layout.
	match native.resource_name:
		"M01_PeatSkin":
			material.set_shader_parameter("anatomy_detail", 1)
		"Wychwood_Stalker_Main":
			material.set_shader_parameter("anatomy_detail", 2)
		"M19_CaughtTokenCord":
			material.set_shader_parameter("anatomy_detail", 3)
		"M20_WornTusk":
			material.set_shader_parameter("anatomy_detail", 4)
		"M19_OliveGreyHide":
			material.set_shader_parameter("anatomy_detail", 5)
		"M20_CharcoalOliveHide":
			material.set_shader_parameter("anatomy_detail", 6)
	for name in ["chroma_preservation", "highlight_preservation", "value_gain"]:
		material.set_shader_parameter(name, float(recipe[name]))
	material.set_shader_parameter("atlas_regions", str(recipe.method) == "atlas_regions")
	material.set_shader_parameter("normal_enabled", native.normal_enabled and native.normal_texture != null)
	material.set_shader_parameter("authored_normal", native.normal_texture)
	material.set_shader_parameter("authored_normal_scale", native.normal_scale)
	var roughness := native.roughness
	if native.resource_name == "M04_PittedIron":
		roughness = maxf(.61, roughness)
	material.set_shader_parameter("authored_roughness", roughness)
	material.set_shader_parameter("authored_metallic", native.metallic)
	material.set_shader_parameter("authored_specular", native.metallic_specular)
	material.set_shader_parameter("authored_clearcoat", native.clearcoat if native.clearcoat_enabled else 0.0)
	material.set_shader_parameter("authored_clearcoat_roughness", native.clearcoat_roughness)
	if native is ORMMaterial3D:
		material.set_shader_parameter("authored_roughness_map", native.orm_texture)
		material.set_shader_parameter("authored_metallic_map", native.orm_texture)
		material.set_shader_parameter("roughness_textured", native.orm_texture != null)
		material.set_shader_parameter("metallic_textured", native.orm_texture != null)
	elif native is StandardMaterial3D:
		material.set_shader_parameter("authored_roughness_map", native.roughness_texture)
		material.set_shader_parameter("authored_metallic_map", native.metallic_texture)
		material.set_shader_parameter("roughness_textured", native.roughness_texture != null)
		material.set_shader_parameter("metallic_textured", native.metallic_texture != null)
		material.set_shader_parameter("roughness_channel", _channel(native.roughness_texture_channel))
		material.set_shader_parameter("metallic_channel", _channel(native.metallic_texture_channel))
	if WEATHER.has(native.resource_name):
		var tile := load("res://assets/grounded/dermis.res") as Texture2D
		if tile == null:
			push_error("Missing creature relief for " + native.resource_name)
			return null
		var finish: Array = WEATHER[native.resource_name]
		material.set_shader_parameter("relief_tile", tile)
		material.set_shader_parameter("cuticle", finish[0])
		material.set_shader_parameter("dust_tint", finish[1])
		material.set_shader_parameter("plate_layout", finish[2] if finish.size() > 2 else 0)
	_variants[key] = material
	return material

static func _channel(index: int) -> Vector4:
	match index:
		BaseMaterial3D.TEXTURE_CHANNEL_RED: return Vector4(1, 0, 0, 0)
		BaseMaterial3D.TEXTURE_CHANNEL_GREEN: return Vector4(0, 1, 0, 0)
		BaseMaterial3D.TEXTURE_CHANNEL_BLUE: return Vector4(0, 0, 1, 0)
		BaseMaterial3D.TEXTURE_CHANNEL_ALPHA: return Vector4(0, 0, 0, 1)
		_: return Vector4(0.3333333, 0.3333333, 0.3333333, 0)
