extends RefCounted
## The near-temple landmark follows the actual captured sliver. The surrounding
## clipped hair belongs to Tor; only the forge variant displays the filings.

const MODEL := "res://assets/characters/tor_forge_hair.res"
const GROOM := ^"TorWorkHair"
const FILINGS := "ForgeFilings"
static var _hidden_metal: ShaderMaterial

static func attach(owner: Node3D) -> void:
	if not is_instance_valid(owner): return
	var body := owner.find_child("C04_MotionFittedAssembly",true,false) as MeshInstance3D
	if body==null or body.skin==null or body.has_node(GROOM) or not ResourceLoader.exists(MODEL,"ArrayMesh"): return
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	if rig==null: return
	var cut := load(MODEL) as ArrayMesh
	if cut==null: return
	var hair := MeshInstance3D.new()
	hair.name="TorWorkHair"
	hair.mesh=cut
	hair.skin=body.skin
	hair.layers=body.layers
	hair.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hair.visibility_range_begin=body.visibility_range_begin
	hair.visibility_range_end=body.visibility_range_end
	hair.visibility_range_begin_margin=body.visibility_range_begin_margin
	hair.visibility_range_end_margin=body.visibility_range_end_margin
	hair.visibility_range_fade_mode=body.visibility_range_fade_mode
	hair.lod_bias=body.lod_bias
	hair.custom_aabb=body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	body.add_child(hair)
	hair.skeleton=hair.get_path_to(rig)
	var slot:=cut.surface_find_by_name(FILINGS)
	if slot<0: return
	hair.set_surface_override_material(slot,_hidden())
	# The prominent sliver is bound wholly to the native Head joint. A real
	# bone socket moves the close-view marker with it without a frame callback.
	var binds: PackedInt32Array=cut.get_meta("temple_binds")
	if binds.size()!=1: return
	var bind:=binds[0]
	var head:=body.skin.get_bind_name(bind)
	if rig.find_bone(head)<0: return
	var socket:=rig.get_node_or_null(^"TorTempleSocket") as BoneAttachment3D
	if socket==null:
		socket=BoneAttachment3D.new()
		socket.name="TorTempleSocket"
		socket.bone_name=head
		rig.add_child(socket)
	var marker:=socket.get_node_or_null(^"TorForgeTemple") as Marker3D
	if marker==null:
		marker=Marker3D.new()
		marker.name="TorForgeTemple"
		socket.add_child(marker)
	marker.position=body.skin.get_bind_pose(bind)*Vector3(cut.get_meta("temple_point"))
	marker.visible=false
	hair.set_meta("filing_marker",weakref(marker))

static func set_filings_visible(owner: Node3D, show_iron: bool) -> void:
	if not is_instance_valid(owner): return
	var hair:=owner.find_child("TorWorkHair",true,false) as MeshInstance3D
	if hair==null: return
	var mesh:=hair.mesh as ArrayMesh
	var slot:=mesh.surface_find_by_name(FILINGS)
	if slot<0: return
	hair.set_surface_override_material(slot,null if show_iron else _hidden())
	var target: WeakRef=hair.get_meta("filing_marker",null)
	if target!=null:
		var marker:=target.get_ref() as Marker3D
		if marker!=null: marker.visible=show_iron

static func _hidden() -> Material:
	if _hidden_metal==null:
		var shader:=Shader.new()
		# A constant discard loses its fragment output on WebGL. Keep the covered surface invisible.
		shader.code="shader_type spatial; render_mode unshaded, depth_draw_never; uniform bool covered = true; void fragment() { if (covered) { discard; } }"
		_hidden_metal=ShaderMaterial.new()
		_hidden_metal.shader=shader
	return _hidden_metal
