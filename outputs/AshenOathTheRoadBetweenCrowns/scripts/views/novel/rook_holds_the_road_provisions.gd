extends "res://scripts/views/novel/rook_carters_sign.gd"

## On the question before his sign the real C02 leans the short turns into
## one arm and the brown loaf into the other. Only the two arms are borrowed.
var loop: MeshInstance3D
var bread: MeshInstance3D
var holds: Array[Dictionary] = []

static func begin_carry(game: Node, rook: Node3D, art: PackedScene) -> void:
	var talker := rook.get_node_or_null("StoryPerformance")
	if not is_instance_valid(talker) or not talker.active or talker.listener != game.player: return
	var native := rook.find_child("C02_MotionFittedAssembly",true,false) as MeshInstance3D
	if native == null or native.mesh == null or native.skin == null or not native.is_visible_in_tree(): return
	var carry := new()
	carry.name = "RookWithTheRoadProvisions"
	carry.host = game
	carry.zone = game.zone_root
	carry.actor = rook
	carry.body = native
	carry.talk = talker
	carry.preferences = game.settings
	if not is_instance_valid(talker.driver) or not carry.fit(talker.driver) or native.get_node_or_null(native.skeleton) != carry.rig or not carry._owns_hands() or not carry._empty():
		carry.free()
		return
	for side: String in ["l", "r"]:
		var bound := IK.bind_gripping_hand(carry.rig, side, -1. if side == "l" else 1.)
		if bound.is_empty():
			carry.free()
			return
		carry.holds.append(bound)
	var props := art.instantiate()
	carry.loop = props.get_node("ShortCoil").duplicate() as MeshInstance3D
	if not bool(game.story_state.get_flag("rook_north_loaf_taken", false)):
		carry.bread = props.get_node("Provisions/NessasLoaf").duplicate() as MeshInstance3D
	props.free()
	carry.process_mode = Node.PROCESS_MODE_ALWAYS
	carry.rig.add_child(carry)
	for item: MeshInstance3D in [carry.loop, carry.bread]:
		if item == null: continue
		carry.add_child(item)
		item.top_level = true
		item.layers = native.layers
		item.hide()
	game.hud.dialogue_speech_interrupted.connect(carry.retire,CONNECT_ONE_SHOT)
	game.hud.dialogue_closed.connect(carry.retire,CONNECT_ONE_SHOT)
	rook.tree_exiting.connect(carry.retire,CONNECT_ONE_SHOT)
	native.visibility_changed.connect(carry._visibility)

func _process_modification() -> void:
	if not _owns_hands() or not _empty() or rig.has_node(^"SivsPailInRooksHand"):
		retire()
		return
	var right := (IK.world(rig,holds[1].upper)-IK.world(rig,holds[0].upper)).slide(Vector3.UP).normalized()
	var front: Vector3 = driver.get_visible_forward().slide(Vector3.UP).slide(right).normalized()
	if front.is_zero_approx() or right.is_zero_approx(): return
	for i in holds.size():
		var item := loop if i == 0 else bread
		if item == null: continue
		var arm := holds[i]
		var side: Vector3 = right * float(arm.side)
		var ribs := IK.world(rig,arm.upper) + Vector3.DOWN*reach*.52 + front*.117 - side*.051
		# Each bundle faces slightly out from the coat. Its low rim rests on
		# curled fingers while the upper edge nestles inside the bent elbow.
		var up := (Vector3.UP*.49 + side*.86 + front*.16).normalized()
		var axis := front.slide(up).normalized()
		var frame := Basis(up.cross(axis), up, axis)
		var peg: Vector3 = loop.mesh.get_meta("carry_grip") if i == 0 else Vector3(.026,.010,.054)
		var point := ribs - Vector3.UP*.044 + front*.047
		var shaft := (frame * Vector3(loop.mesh.get_meta("carry_axis"))).normalized() if i == 0 else front
		var solved := IK.wrap_hand(rig,arm,point,shaft,right,front,.005 if i == 0 else .019,.54 if i==0 else .27)
		if not solved.is_finite():
			item.hide()
			continue
		item.global_transform = Transform3D(frame,solved-frame*peg)
		item.show()

func retire() -> void:
	if is_instance_valid(loop): loop.hide()
	if is_instance_valid(bread): bread.hide()
	super.retire()
