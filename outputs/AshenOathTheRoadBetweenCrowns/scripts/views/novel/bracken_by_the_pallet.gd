extends RefCounted

const PREPARED := "res://assets_external/characters_prepared/companions/bracken.scn"
const BODY := "M13_CompiledPrivateBody"
const FABRIC = preload("res://scripts/views/novel/pell_covered_foot.gdshader")
# Contact on the underside of the actual M13 muzzle, vertex 4632 in the
# retained glTF. Use the three original joint influences with the private
# mesh's own bind transforms, independent of vertex ordering on import.
const MUZZLE := Vector3(.06135796,.34769660,.72007630)
const INFLUENCES := {"Jaw":.59644216, "Head":.36672014, "Body":.03683769}
# Row 29, outward edging of the 34-row lap in author_pell.py::quilt.
const HEM := Vector3(.24967223,.27049315,.77407141)
const REACH := Vector2(.480,.755)

var body: Node3D
var live_mesh: MeshInstance3D
var cast: Node3D
var rig: Skeleton3D
var player: AnimationPlayer
var mesh: MeshInstance3D
var sleep_clip := &""
var bound := PackedInt32Array()
var bones := PackedInt32Array()
var weights := PackedFloat32Array()
var head := -1
var sleeping: Quaternion
var pitch_axis: Vector3
var yaw_axis: Vector3
var materials: Array[ShaderMaterial] = []
var old_layers := -1

static func local_companion(game: Node):
	var actor = game.zone_root.get_node_or_null("Bracken")
	if actor == null or not actor.is_visible_in_tree() or not actor.adopted or actor.command != "follow": return null
	if actor.zone_id != "greyfen" or actor.placement_pending or actor.sheltering or actor.care_kind != "": return null
	if actor.trial_direction.is_finite() or actor.scent_remaining > 0.0 or actor.global_position.distance_to(game.player.global_position)>4.0: return null
	if not is_instance_valid(actor.visual) or not actor.visual.is_visible_in_tree(): return null
	var native := actor.visual.find_child(BODY,true,false) as MeshInstance3D
	if native == null or native.mesh == null or native.skin == null or not native.is_visible_in_tree(): return null
	if not ResourceLoader.exists(PREPARED,"PackedScene"): return null
	var source := load(PREPARED) as PackedScene
	if source == null: return null
	var shot = new()
	shot.body = actor
	shot.live_mesh = native
	if not shot._prepare(source,actor.visual.scale):
		if is_instance_valid(shot.cast): shot.cast.free()
		return null
	return shot

func _prepare(source: PackedScene, native_scale: Vector3) -> bool:
	cast = source.instantiate() as Node3D
	if cast == null: return false
	cast.name = "BrackenBesidePell"
	cast.scale = native_scale
	cast.rotation.y = -.98
	mesh = cast.find_child(BODY,true,false) as MeshInstance3D
	if mesh == null or mesh.mesh != live_mesh.mesh or mesh.skin == null: return false
	rig = mesh.get_node_or_null(mesh.skeleton) as Skeleton3D
	player = cast.find_child("AnimationPlayer",true,false) as AnimationPlayer
	if rig == null or player == null: return false
	for clip in player.get_animation_list():
		if str(clip).get_file() == "Sleep":
			sleep_clip = clip
			break
	if sleep_clip == &"": return false
	for key: String in INFLUENCES:
		var bone := rig.find_bone(key)
		if bone < 0: return false
		var slot := -1
		for i in mesh.skin.get_bind_count():
			if mesh.skin.get_bind_name(i) == StringName(key) or (mesh.skin.get_bind_name(i) == &"" and mesh.skin.get_bind_bone(i) == bone):
				slot = i
				break
		if slot < 0: return false
		bound.append(slot)
		bones.append(bone)
		weights.append(float(INFLUENCES[key]))
	head = rig.find_bone("Head")
	# Use this particular companion's finished scales, including local
	# material overrides. The prepared mesh and rig are shared resources.
	for i in mesh.mesh.get_surface_count():
		mesh.set_surface_override_material(i,live_mesh.get_active_material(i))
	return true

func arrange(pallet: Node3D, child: MeshInstance3D) -> void:
	pallet.add_child(cast)
	# The private scene's authored Sleep holds the legs, plates and tail.
	# Animate only Head from that base, in the rig's actual pitched axes.
	player.play(sleep_clip)
	player.seek(player.get_animation(sleep_clip).length*.50,true)
	player.pause()
	rig.force_update_all_bone_transforms()
	sleeping = rig.get_bone_pose_rotation(head)
	var local_head := (rig.global_basis*rig.get_bone_global_pose(head).basis).orthonormalized()
	pitch_axis = (local_head.inverse()*cast.global_basis.x).normalized()
	yaw_axis = (local_head.inverse()*cast.global_basis.y).normalized()
	_look(0.0,1.0)
	var contact := pallet.to_local(_jaw_world())
	cast.position += Vector3(REACH.x-contact.x,0,REACH.y-contact.z)
	var settled := pallet.to_local(_jaw_world())
	# Let a little wool yield against the breadth of the jaw, without covering
	# its front edge, or raising the animal's feet above the hearthstones.
	var reach := settled - HEM + Vector3(.0008,.0015,-.0004)
	var child_mesh := child.mesh as ArrayMesh
	for id in ["Coverlet","Selvedge"]:
		var index := child_mesh.surface_find_by_name(id)
		if index < 0: continue
		var old := child.get_active_material(index) as StandardMaterial3D
		if old == null: continue
		var cloth := ShaderMaterial.new()
		cloth.shader = FABRIC
		cloth.set_shader_parameter("weave",old.albedo_texture)
		cloth.set_shader_parameter("wool",old.albedo_color)
		cloth.set_shader_parameter("roughness",old.roughness)
		cloth.set_shader_parameter("hem",HEM)
		cloth.set_shader_parameter("reach",reach)
		cloth.set_shader_parameter("stretch",0.)
		child.set_surface_override_material(index,cloth)
		materials.append(cloth)
	old_layers = live_mesh.layers
	live_mesh.layers = 0
	pallet.tree_exiting.connect(release,CONNECT_ONE_SHOT)

func _jaw_world() -> Vector3:
	var point := Vector3.ZERO
	for i in bones.size():
		var skinning := rig.get_bone_global_pose(bones[i])*mesh.skin.get_bind_pose(bound[i])
		point += (skinning*MUZZLE)*weights[i]
	return rig.to_global(point)

func _look(lift: float, settle: float) -> void:
	var pitch := Quaternion(pitch_axis,-.32*lift+.065*settle)
	var turn := Quaternion(yaw_axis,-.18*lift-.038*settle)
	rig.set_bone_pose_rotation(head,(sleeping*turn*pitch).normalized())
	rig.force_update_all_bone_transforms()

func set_passage(t: float) -> void:
	var attention := smoothstep(.055,.26,t)*(1.-smoothstep(.57,.83,t))
	_look(attention,smoothstep(.57,.83,t))
	var stretch := smoothstep(.27,.58,t)
	for material in materials: material.set_shader_parameter("stretch",stretch)

func release() -> void:
	if old_layers >= 0 and is_instance_valid(live_mesh) and live_mesh.layers == 0:
		live_mesh.layers = old_layers
	old_layers = -1
