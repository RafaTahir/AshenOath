extends RefCounted
## Instance finishes only. The prepared mesh, costume surface slots and
## full library of story materials remain available to their original owners.
const FINISH := preload("res://shaders/fitted_fibres.gdshader")
const TILE := "res://assets/grounded/dermis.res"
const RELIEF := "res://assets/grounded/rest_lines.res"
const EXPRESSION := {
	"p01":.65, "c02":.48, "c03":.37, "c04":1.14, "c05":1.12, "c06":.69,
	"c07":1.01, "c08":.93, "c09":1.24, "c10":.90, "c11":.59, "c12":.70
}
const SKIN := {
	"m01":Vector4(.15,.18,.92,.53), "m02":Vector4(.23,.18,1.,.59),
	"m03":Vector4(.20,.16,1.,.59), "m04":Vector4(.19,.15,.85,.55),
	"m05":Vector4(.119,.10,1.,.62),"m06":Vector4(.19,.052,1.69,1.06),
	"m07":Vector4(.106,.073,1.22,.74),"m08":Vector4(.24,.065,.72,.34),
	"m09":Vector4(.17,.16,1.01,.64), "m10":Vector4(.20,.107,1.53,1.12),
	"m11":Vector4(.23,.18,.87,.5), "m12":Vector4(.22,.25,.98,.69),
	"m13":Vector4(.18,.19,1.25,.81), "m14":Vector4(.18,.16,.91,.77),
	"m15":Vector4(.21,.21,1.12,.8), "m16":Vector4(.2,.15,.87,.68),
	"m17":Vector4(.14,.10,1.61,1.), "m18":Vector4(.18,.14,1.02,.75),
	"m19":Vector4(.19,.18,.85,.51), "m20":Vector4(.18,.14,1.03,.74)
}

# Weak references avoid pinning actor atlases after their zone retires.
static var _variants:Dictionary={}

static func _known(key:String) -> Material:
	var existing:=_variants.get(key) as WeakRef
	if existing!=null:
		return existing.get_ref() as Material
	return null

static func _save(key:String, result:Material) -> Material:
	if _variants.size()>200:
		for tag:String in _variants.keys():
			if _known(tag)==null:_variants.erase(tag)
	_variants[key]=weakref(result)
	return result

static func native_person(owner:Node3D,code:String) -> void:
	if code!="c01" and not EXPRESSION.has(code):return
	for part:MeshInstance3D in owner.find_children("*","MeshInstance3D",true,false):
		if part.mesh==null or part.skin==null:continue
		for i in part.mesh.get_surface_count():
			var original:=part.get_active_material(i) as StandardMaterial3D
			if original==null or original.detail_enabled or original.next_pass!=null:continue
			var label:=original.resource_name
			# The original eye tile, swappable story expressions and skin
			# drawings must remain standard materials with the same atlas.
			if label.ends_with("_PrivateAnatomyAtlas") and not original.normal_enabled and EXPRESSION.has(code):
				var key:="rest/"+str(original.get_instance_id())
				var skin:=_known(key)
				if skin==null:
					var paint:=original.duplicate(false) as StandardMaterial3D
					paint.normal_texture=load(RELIEF)
					if paint.normal_texture==null:
						push_error("Cannot load resting planes for "+code)
						continue
					paint.normal_enabled=true
					paint.normal_scale=EXPRESSION[code]
					paint.metallic_specular=.31
					skin=_save(key,paint)
				part.set_surface_override_material(i,skin)
			elif label in ["Anwen_Review_face_PBR","Anwen_Review_body_PBR","Anwen_Review_hair_PBR"]:
				# Keep the keeper's own sculpted normal and all its UV repairs.
				var key:="keeper/"+str(original.get_instance_id())
				var cloth:=_known(key)
				if cloth==null:
					var paint:=original.duplicate(false) as StandardMaterial3D
					paint.metallic_specular=.24
					if label=="Anwen_Review_body_PBR":
						paint.albedo_color*=Color(.86,.83,.82)
					elif label=="Anwen_Review_hair_PBR":
						paint.albedo_color*=Color(.85,.86,.89)
					else:paint.albedo_color*=Color(.96,.95,.94)
					cloth=_save(key,paint)
				part.set_surface_override_material(i,cloth)

static func dress(part:MeshInstance3D,code:String) -> void:
	if part==null or not part.mesh is ArrayMesh:return
	var shape:=part.mesh as ArrayMesh
	for i in shape.get_surface_count():
		var original:=part.get_active_material(i) as StandardMaterial3D
		if original==null or original.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED:continue
		var kind:=shape.surface_get_name(i)
		var fabric:=kind in ["cloth","linen"]
		var recipe:=Vector4.ZERO
		if code=="cloak":
			if i>2:continue
			recipe=Vector4(.104,.52,.88,.60)
			fabric=true
		elif fabric:recipe=Vector4(.21,.19,.81,.54)
		elif kind=="metal":recipe=Vector4(.26,.21,.76,.37)
		elif kind=="leather":recipe=Vector4(.29,.18,1.16,.65)
		elif code in SKIN and kind in ["bark","hide","wet","horn"]:
			recipe=SKIN[code]
			if kind=="horn" and code!="m10":recipe*=Vector4(1.34,.65,.64,.62)
		else:continue
		var key:="fit/"+code+"/"+str(original.get_instance_id())
		var finish:=_known(key)
		if finish==null:
			var surface:=ShaderMaterial.new()
			surface.resource_name=original.resource_name
			surface.shader=FINISH
			surface.set_shader_parameter("authored_atlas",original.albedo_texture)
			surface.set_shader_parameter("textured",original.albedo_texture!=null)
			surface.set_shader_parameter("has_colour",original.vertex_color_use_as_albedo)
			surface.set_shader_parameter("colour_is_srgb",original.vertex_color_is_srgb)
			surface.set_shader_parameter("ground",original.albedo_color)
			surface.set_shader_parameter("relief_tile",load(TILE))
			surface.set_shader_parameter("wear",recipe)
			surface.set_shader_parameter("fibre",fabric)
			var finish_roughness:=maxf(.55,original.roughness) if kind=="metal" else original.roughness
			var gloss:=minf(original.metallic_specular,.26 if fabric else .41)
			surface.set_shader_parameter("surface",Vector3(finish_roughness,gloss,original.metallic))
			finish=_save(key,surface)
		part.set_surface_override_material(i,finish)
