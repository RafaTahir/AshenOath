extends RefCounted

const Hands = preload("res://scripts/views/character_arm_ik.gd")
const CUP := "res://assets/characters/bera_tin_cup.res"
const OLDER := "bera_child_1"
const YOUNGER := "bera_child_2"

## The two meshes are posed once, just like the other passengers. Their
## contact points travel with those same people from the bank to the deck.
static func pose(driver: Node, to_zone: Transform3D, id: String, sleeve_height: float) -> Dictionary:
	if driver == null or id not in [OLDER,YOUNGER] or not ResourceLoader.exists(CUP): return {}
	if id == YOUNGER and sleeve_height <= 0.0: return {}
	var rig := driver.get_skeleton() as Skeleton3D
	if rig == null: return {}
	var left := Hands.bind_gripping_hand(rig,"l",-1.0)
	var right := Hands.bind_gripping_hand(rig,"r",1.0)
	if left.is_empty() or right.is_empty(): return {}
	var l := Hands.world(rig,left.upper)
	var r := Hands.world(rig,right.upper)
	var across := (r-l).slide(Vector3.UP).normalized()
	var front: Vector3 = driver.get_visible_forward().slide(Vector3.UP).normalized()
	if across.is_zero_approx() or front.is_zero_approx(): return {}
	var elbow := Hands.world(rig,right.lower)
	var reach := r.distance_to(elbow)+elbow.distance_to(Hands.world(rig,right.hand))
	if reach < .2: return {}
	if id == OLDER:
		var aim := r + reach*(front*.56 - across*.34 - Vector3.UP*.49)
		var held := Hands.wrap_hand(rig,right,aim,Vector3.UP,across,front,.059,.70)
		if not held.is_finite(): return {}
		var left_wrist := Hands.world(rig,left.hand)
		var left_elbow := Hands.world(rig,left.lower)
		# The opposite arm keeps its original resting pose. The grasp is on
		# the back edge of its sleeve, above the hand, clear of the fingers.
		var cuff := left_wrist.lerp(left_elbow,.28) - front*.029 - across*.013
		return {"cup":to_zone*held,"sleeve":to_zone*cuff}
	var target := r + reach*(front*.67 - across*.14)
	var local := to_zone*target
	local.y = sleeve_height
	target = to_zone.affine_inverse()*local
	var resting: Array[Quaternion] = []
	for i in rig.get_bone_count(): resting.append(rig.get_bone_pose_rotation(i))
	var pinch := Hands.wrap_hand(rig,right,target,Vector3.UP,across,front,.015,.91)
	if not pinch.is_finite() or absf((to_zone*pinch).y-sleeve_height)>.020:
		for i in resting.size(): rig.set_bone_pose_rotation(i,resting[i])
		return {}
	return {"pinch":to_zone*pinch,"forward":(to_zone.basis*front).normalized()}

static func dress(posed: Node3D, contact: Dictionary) -> void:
	if contact.has("cup"):
		var cup := MeshInstance3D.new()
		cup.name = "GrandchildsTinCup"
		cup.mesh = load(CUP) as ArrayMesh
		cup.position = contact.cup
		posed.add_child(cup)
		cup.owner = posed
		posed.set_meta("sleeve",contact.sleeve)
	elif contact.has("pinch"):
		posed.set_meta("pinch",contact.pinch)
		posed.set_meta("forward",contact.forward)

static func sleeve_height(household: Node3D, younger_scale: float) -> float:
	var older := household.get_node_or_null(OLDER) as Node3D
	if older == null or not older.has_meta("sleeve"): return 0.0
	var mark: Vector3 = older.get_meta("sleeve")
	return (older.basis*mark).y / younger_scale

static func stand_together(household: Node3D) -> void:
	var older := household.get_node_or_null(OLDER) as Node3D
	var younger := household.get_node_or_null(YOUNGER) as Node3D
	if older == null or younger == null or not older.has_meta("sleeve") or not younger.has_meta("pinch"): return
	var face_towards := (older.position-younger.position).slide(Vector3.UP)
	if face_towards.is_zero_approx(): return
	var forward: Vector3 = younger.get_meta("forward")
	var grip: Vector3 = younger.get_meta("pinch")
	var sleeve: Vector3 = older.get_meta("sleeve")
	var allotted_center := older.position.lerp(younger.position,.5)
	younger.rotation.y = atan2(face_towards.x,face_towards.z)-atan2(forward.x,forward.z)
	var meet := older.transform*sleeve - younger.basis*grip
	younger.position = Vector3(meet.x,younger.position.y,meet.z)
	# Fit the joined pair inside their two standing places on the deck.
	var shift := (allotted_center-older.position.lerp(younger.position,.5)).slide(Vector3.UP)
	older.position += shift
	younger.position += shift
