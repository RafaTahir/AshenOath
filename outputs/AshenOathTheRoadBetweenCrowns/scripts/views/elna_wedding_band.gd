extends Node

const Interactable = preload("res://scripts/interactable.gd")
const Revision = preload("res://scripts/campaign_revision.gd")
const BINDING := "ElnaWeddingBandBinding"
const SOCKET := "ElnaWeddingBandSocket"
const FLAGS := ["novel_done_elna_ring", "novel_elna_account", "senn_fate", "novel_edition", Revision.FLAG]

var _state: Node
var _rig: Skeleton3D


## Returns the worn mesh for a camera that has already found Elna herself.
static func project(actor: Node3D, state: Node) -> Node3D:
	if not is_instance_valid(actor) or not actor is Interactable or actor.interaction_id != "widow_elna":
		return null
	var driver := actor.find_child("CharacterAnimationDriver", true, false)
	if not is_instance_valid(driver): return null
	var mesh := bind_named_actor(driver, state)
	return mesh if is_instance_valid(mesh) and mesh.is_visible_in_tree() else null


static func bind_named_actor(driver: Node, state: Node) -> MeshInstance3D:
	if not is_instance_valid(driver) or not is_instance_valid(state): return null
	var rig := driver.get("skeleton") as Skeleton3D
	if not is_instance_valid(rig): return null
	var actor := driver.get_parent()
	while actor != null and not actor is Interactable:
		actor = actor.get_parent()
	if actor == null or actor.interaction_id != "widow_elna" or not actor.is_ancestor_of(rig):
		return null
	var binding = driver.get_node_or_null(BINDING)
	if binding == null:
		binding = new()
		binding.name = BINDING
		binding._state = state
		binding._rig = rig
		driver.add_child(binding)
	elif binding._state != state:
		binding._disconnect_state()
		binding._state = state
		if binding.is_inside_tree(): binding._connect_state()
	return binding._sync()


func _enter_tree() -> void:
	_connect_state()
	# A streamed sector can enter the tree after its driver was configured.
	_sync.call_deferred()


func _exit_tree() -> void:
	_disconnect_state()


func _connect_state() -> void:
	if is_instance_valid(_state) and not _state.state_changed.is_connected(_story_changed):
		_state.state_changed.connect(_story_changed)


func _disconnect_state() -> void:
	if is_instance_valid(_state) and _state.state_changed.is_connected(_story_changed):
		_state.state_changed.disconnect(_story_changed)


func _story_changed(changes: Dictionary) -> void:
	var flags: Dictionary = changes.get("flags", {})
	if changes.has("*") or flags.has("*"):
		_sync()
		return
	for flag in FLAGS:
		if flags.has(flag):
			_sync()
			return


func _sync() -> MeshInstance3D:
	if not is_inside_tree() or not is_instance_valid(_state) or not is_instance_valid(_rig) or not _rig.is_inside_tree():
		return null
	var socket := _rig.get_node_or_null(SOCKET) as BoneAttachment3D
	if _state.get_flag("novel_done_elna_ring", false) != true or _state.get_flag("novel_elna_account", "") != "paragraph" \
			or _state.get_flag("senn_fate", "") != "testimony" or _state.get_flag("novel_edition", 0) != 1 \
			or Revision.from_state(_state) != Revision.EXPANDED:
		if socket != null: socket.free()
		return null
	if socket != null: return socket.get_node_or_null("WeddingBand") as MeshInstance3D
	return _fit_band()


func _fit_band() -> MeshInstance3D:
	var base := _rig.find_bone("ring_01_l")
	var next := _rig.find_bone("ring_02_l")
	var middle := _rig.find_bone("middle_01_l")
	if base < 0 or next < 0 or middle < 0 or _rig.get_bone_parent(next) != base: return null
	var rest := _rig.get_bone_global_rest(base)
	var bone_basis := _rig.global_basis * rest.basis
	var segment := _rig.global_basis * (_rig.get_bone_global_rest(next).origin - rest.origin)
	var toward_middle := _rig.global_basis * (_rig.get_bone_global_rest(middle).origin - rest.origin)
	var length := segment.length()
	if not is_finite(length) or length < 0.001 or not bone_basis.is_finite() or bone_basis.determinant() == 0.0:
		return null
	var y := segment / length
	var x := toward_middle.slide(y).normalized()
	if x.is_zero_approx(): return null
	var z := x.cross(y)
	# Section through C05's authored skin, 38% along the proximal phalanx.
	# The skin is offset toward the middle finger and is wider across the hand.
	var center := segment * 0.38 + (x * 0.119 + z * 0.076) * length
	var world_to_bone := bone_basis.inverse()
	var band := MeshInstance3D.new()
	band.name = "WeddingBand"
	var torus := TorusMesh.new()
	torus.inner_radius = length * 0.295
	torus.outer_radius = length * 0.347
	torus.rings = 32
	torus.ring_segments = 10
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color("#a89574")
	metal.metallic = 0.78
	metal.roughness = 0.38
	torus.material = metal
	band.mesh = torus
	band.transform = Transform3D(world_to_bone * Basis(x * 1.10, y * 1.9, z), world_to_bone * center)
	var socket := BoneAttachment3D.new()
	socket.name = SOCKET
	socket.bone_name = _rig.get_bone_name(base)
	_rig.add_child(socket)
	socket.add_child(band)
	return band
