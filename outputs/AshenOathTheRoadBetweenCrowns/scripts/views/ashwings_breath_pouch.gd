extends MeshInstance3D

## The attack packet owns the entire breath. This view moves only the real
## throat skin. The separately weighted jaw, neck and wings keep their clips.
const FITTED_WINGS := "res://assets/characters/ashwing_membranes.res"
const ART := "res://assets/characters/ashwings_breath_pouch.res"
const PIECE := ^"AshwingBreathPouch"
const BREATH := "ash_breath"
const JawSmoke := preload("res://scripts/views/ashwing_smoke_at_the_jaw.gd")
static var _remaining_body: WeakRef

var _enemy: CharacterBody3D
var _driver: Node
var _settings: Node
var _finish: ShaderMaterial
var _fill := 0.
var _smoke: JawSmoke

static func attach(mapped: Node3D,actor: CharacterBody3D) -> void:
	if not is_instance_valid(mapped) or not is_instance_valid(actor) or actor.enemy_id!="ashwing": return
	var body:=mapped.find_child("M07_CompiledPrivateBody",true,false) as MeshInstance3D
	if body==null or body.skin==null or body.has_node(PIECE): return
	var source:=body.mesh as ArrayMesh
	if source==null or source.resource_path!=FITTED_WINGS or source.get_surface_count()!=1: return
	var rig:=body.get_node_or_null(body.skeleton) as Skeleton3D
	if rig==null or not ResourceLoader.exists(ART,"ArrayMesh"): return
	var art:=load(ART) as ArrayMesh
	if art==null or art.get_blend_shape_count()!=2 or not art.has_meta(&"body_index_cuts"): return
	var original:=body.get_active_material(0)
	if original==null: return
	var skin:=_coat(original,art)
	if skin==null: return
	var retained:=_retained_shell(source,art)
	if retained==null: return
	var pouch:=new()
	pouch.name=PIECE.get_name(0)
	pouch.mesh=art
	pouch.skin=body.skin
	pouch.layers=body.layers
	pouch.cast_shadow=body.cast_shadow
	pouch.visibility_range_begin=body.visibility_range_begin
	pouch.visibility_range_end=body.visibility_range_end
	pouch.visibility_range_begin_margin=body.visibility_range_begin_margin
	pouch.visibility_range_end_margin=body.visibility_range_end_margin
	pouch.visibility_range_fade_mode=body.visibility_range_fade_mode
	pouch.lod_bias=body.lod_bias
	pouch.custom_aabb=body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	pouch.set_surface_override_material(0,skin)
	pouch._finish=skin
	pouch._enemy=actor
	body.mesh=retained
	body.set_surface_override_material(0,original)
	body.add_child(pouch)
	pouch.set_process(false)
	pouch.skeleton=pouch.get_path_to(rig)
	pouch.visibility_changed.connect(pouch._visibility_changed)
	actor.windup_started.connect(pouch._windup)
	actor.special_attack_interrupted.connect(pouch._retire.unbind(3))
	actor.special_attack_resolved.connect(pouch._retire.unbind(6))
	actor.attack_resolved.connect(pouch._retire.unbind(3))
	actor.died.connect(pouch._retire.unbind(1))

static func _coat(source: Material,art: ArrayMesh) -> ShaderMaterial:
	var surface:=art.surface_get_material(0) as ShaderMaterial
	if surface==null: return null
	var copy:=surface.duplicate(false) as ShaderMaterial
	if source is ShaderMaterial:
		var donor:=source as ShaderMaterial
		if donor.shader==null or donor.get_shader_parameter("authored_atlas")==null: return null
		var parameters:={}
		for spec in copy.shader.get_shader_uniform_list():
			parameters[spec.name]=true
		for spec in donor.shader.get_shader_uniform_list():
			if not parameters.has(spec.name) or spec.name in [&"throat_hide",&"intake"]: continue
			var value: Variant=donor.get_shader_parameter(spec.name)
			if value!=null: copy.set_shader_parameter(spec.name,value)
	elif source is BaseMaterial3D:
		var donor:=source as BaseMaterial3D
		if donor.albedo_texture==null: return null
		copy.set_shader_parameter("authored_atlas",donor.albedo_texture)
		copy.set_shader_parameter("authored_tint",donor.albedo_color)
		copy.set_shader_parameter("hand_painted_albedo",true)
		copy.set_shader_parameter("authored_roughness",donor.roughness)
		copy.set_shader_parameter("authored_metallic",donor.metallic)
		copy.set_shader_parameter("authored_specular",donor.metallic_specular)
	else:
		return null
	return copy

## Keep the existing packed vertex, skin, UV and attribute buffers, replacing
## just the indices at each original LOD. If the fitted asset changes shape,
## the original full drake continues to render until its throat is recooked.
static func _retained_shell(source: ArrayMesh,art: ArrayMesh) -> ArrayMesh:
	if _remaining_body!=null:
		var cached:=_remaining_body.get_ref() as ArrayMesh
		if cached!=null: return cached
	var surfaces: Array=source.get("_surfaces")
	var record: Dictionary=surfaces[0].duplicate(false)
	if int(record.vertex_count)!=int(art.get_meta(&"source_vertex_count")): return null
	var cuts: Array=art.get_meta(&"body_index_cuts")
	var lods: Array=record.get("lods",[]).duplicate()
	if cuts.size()!=1+lods.size()/2: return null
	var full: PackedByteArray=record.index_data
	var kept:=_keep(full,cuts[0])
	if kept.is_empty(): return null
	var width:=int(full.size()/int(record.index_count))
	record.index_data=kept
	record.index_count=kept.size()/width
	for i in range(1,lods.size(),2):
		var reduced:=_keep(lods[i],cuts[1+i/2])
		if reduced.is_empty(): return null
		lods[i]=reduced
	if not lods.is_empty(): record.lods=lods
	var result:=ArrayMesh.new()
	result.resource_name="Ashwing’s original body around its working throat"
	result.set("_surfaces",[record])
	result.custom_aabb=source.custom_aabb
	result.surface_set_name(0,source.surface_get_name(0))
	result.surface_set_material(0,source.surface_get_material(0))
	# The original whole-body shadow also includes the extracted pouch. The
	# split meshes cast from their actual geometry, including the held breath.
	_remaining_body=weakref(result)
	return result

static func _keep(raw: PackedByteArray,recipe: Dictionary) -> PackedByteArray:
	if raw.size()!=int(recipe.bytes) or hash(raw)!=int(recipe.checksum): return PackedByteArray()
	var spans: PackedInt32Array=recipe.keep
	var kept:=PackedByteArray()
	for i in range(0,spans.size(),2):
		kept.append_array(raw.slice(spans[i],spans[i+1]))
	return kept

func _windup(actor: Node) -> void:
	_retire()
	if actor!=_enemy or not _owns_breath(): return
	if _smoke==null: _smoke=JawSmoke.attach(self)
	_driver=_enemy.animation_driver
	if is_instance_valid(_driver):
		_driver.action_started.connect(_retire.unbind(1),CONNECT_ONE_SHOT)
	if is_instance_valid(_enemy.player):
		var input: Node=_enemy.player.get("input_source") as Node
		if is_instance_valid(input): _settings=input.get("settings_manager") as Node
	_tick_breath()
	set_process(true)

func _owns_breath() -> bool:
	return is_instance_valid(_enemy) and is_visible_in_tree() and not _enemy.dead and _enemy.encounter_active \
			and _enemy.attack_windup_total>0. and _enemy.pending_attack_time>0. and _enemy._boss_attack_id()==BREATH

func _process(_delta: float) -> void:
	if not _owns_breath():
		_retire()
		return
	_tick_breath()

func _tick_breath() -> void:
	var elapsed:=1.-clampf(float(_enemy.pending_attack_time)/float(_enemy.attack_windup_total),0.,1.)
	var still: bool=is_instance_valid(_settings) and _settings.settings.get("reduced_motion",false)==true
	# One held, recognizable outline for reduced motion. In ordinary play,
	# folds open early enough to see the gathering breath before the release.
	var intake := .91 if still else .14+.86*smoothstep(0.,.83,elapsed)
	_shape(intake)
	if _smoke!=null: _smoke.draw_breath(intake,.57 if still else elapsed)

func _visibility_changed() -> void:
	if not is_visible_in_tree(): _retire()

func _retire() -> void:
	set_process(false)
	if is_instance_valid(_driver) and _driver.action_started.is_connected(_retire.unbind(1)):
		_driver.action_started.disconnect(_retire.unbind(1))
	_driver=null
	_settings=null
	if _smoke!=null: _smoke.hide()
	_shape(0.)

func _shape(value: float) -> void:
	if is_equal_approx(_fill,value): return
	_fill=value
	var gathered:=value/.44 if value<=.44 else (1.-value)/.56
	set_blend_shape_value(0,clampf(gathered,0.,1.))
	set_blend_shape_value(1,clampf((value-.44)/.56,0.,1.))
	_finish.set_shader_parameter("intake",value)
