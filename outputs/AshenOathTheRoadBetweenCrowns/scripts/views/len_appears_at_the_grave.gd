extends RefCounted

const SCENE := "res://assets/characters/len_arriving_at_the_grave.scn"
const SEEN := "len_appeared_at_the_empty_grave"

var body: MeshInstance3D
var whole: ArrayMesh
var sleeve: ArrayMesh
var hand: MeshInstance3D
var face: MeshInstance3D
var helmet: Node3D
var iron: Material
var linen: Material
var state: Node
var player: Node3D
var hand_bone := -1
var rig: Skeleton3D
var time := -1.
var next_look := 0.
var body_returned := false

static func install(plate: MeshInstance3D, profile: MeshInstance3D, skeleton: Skeleton3D, story: Node, still: bool):
	if not is_instance_valid(plate) or not is_instance_valid(profile) or not ResourceLoader.exists(SCENE,"PackedScene"):
		return null
	var scene := load(SCENE) as PackedScene
	if scene == null: return null
	var pieces := scene.instantiate()
	var cuff := pieces.get_node_or_null("WornLinen") as MeshInstance3D
	var arm := pieces.get_node_or_null("IronSleeve") as MeshInstance3D
	var fingers := pieces.get_node_or_null("SearchingHand") as MeshInstance3D
	if cuff == null or arm == null or fingers == null or plate.mesh.get_surface_count() != 2:
		pieces.free()
		return null
	_mount(cuff, plate, skeleton)
	if still or story.get_flag(SEEN, false) or str(story.get_flag("returned_soldier_fate","")) != "":
		pieces.free()
		return null
	var approach := new()
	approach.body = plate
	approach.whole = plate.mesh
	approach.face = profile
	approach.helmet = profile.get_parent() as Node3D
	approach.rig = skeleton
	approach.hand_bone = skeleton.find_bone("hand_r")
	approach.state = story
	approach.iron = plate.get_active_material(0)
	approach.linen = plate.get_active_material(1)
	approach.sleeve = arm.mesh
	approach.hand = fingers
	_mount(fingers,plate,skeleton)
	fingers.set_surface_override_material(0,approach.iron)
	fingers.hide()
	# Use the existing plate node. Parent visibility, skin, world transform and
	# the actor's visibility range still belong to its normal renderer.
	plate.mesh = approach.sleeve
	plate.set_surface_override_material(0,approach.iron)
	approach.helmet.hide()
	pieces.free()
	return approach

static func _mount(piece: MeshInstance3D, plate: MeshInstance3D, skeleton: Skeleton3D) -> void:
	piece.reparent(plate,false)
	piece.skin = plate.skin
	piece.skeleton = piece.get_path_to(skeleton)
	piece.layers = plate.layers
	piece.cast_shadow = plate.cast_shadow
	piece.lod_bias = plate.lod_bias
	piece.visibility_range_begin = plate.visibility_range_begin
	piece.visibility_range_end = plate.visibility_range_end
	piece.visibility_range_begin_margin = plate.visibility_range_begin_margin
	piece.visibility_range_end_margin = plate.visibility_range_end_margin
	piece.visibility_range_fade_mode = plate.visibility_range_fade_mode
	piece.custom_aabb = plate.custom_aabb if plate.custom_aabb.has_volume() else plate.get_aabb()

func advance(delta: float, speaking: bool, reduced: bool, settled: bool) -> bool:
	if not is_instance_valid(body) or not is_instance_valid(face): return true
	if reduced or speaking or settled:
		_finish(speaking)
		return true
	if time < 0.:
		next_look -= delta
		if next_look > 0.: return false
		next_look = .14
		if not _in_view(): return false
		time = 0.
	time += delta
	if time >= .44 and not body_returned: hand.show()
	if time >= .98 and not body_returned:
		_restore_body()
	if time >= 1.50:
		_finish(_in_view())
		return true
	return false

func _in_view() -> bool:
	var camera := body.get_viewport().get_camera_3d()
	if camera == null or not rig.is_visible_in_tree() or hand_bone < 0: return false
	if not is_instance_valid(player):
		player = body.get_tree().get_first_node_in_group("player") as Node3D
	if player == null or player.global_position.distance_squared_to(body.global_position) > 196.: return false
	var aim := rig.to_global(rig.get_bone_global_pose(hand_bone).origin)
	if not camera.is_position_in_frustum(aim): return false
	var query := PhysicsRayQueryParameters3D.create(camera.global_position,aim,1)
	if player is CollisionObject3D: query.exclude = [(player as CollisionObject3D).get_rid()]
	var hit := body.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty(): return true
	# The usual ground ray may meet Len's own body at the end of the segment.
	return Vector3(hit.position).distance_squared_to(aim) <= .30*.30

func _restore_body() -> void:
	body_returned = true
	if body.mesh == sleeve:
		body.mesh = whole
		body.set_surface_override_material(0,iron)
		body.set_surface_override_material(1,linen)
	hand.hide()
	helmet.show()
	face.hide()

func _finish(observed: bool) -> void:
	if not body_returned: _restore_body()
	face.show()
	hand.queue_free()
	if observed: state.call_deferred("set_flag",SEEN,true)
