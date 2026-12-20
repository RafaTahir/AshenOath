extends "res://scripts/views/mira_hand_fit.gd"

## A short lease on the registered copyist's bare left hand. Every length,
## curl axis and contact comes from that C02 hand in its original native skin.
const Presence = preload("res://scripts/character_presence.gd")
const Table = preload("res://scripts/builders/novel/tabletop.gd")
const SHEET := ^"Workpiece/CleanCorner"
var actor: Node3D
var paper: Marker3D
var left: Dictionary
var pad := Vector3.ZERO
var pad_frame := Basis.IDENTITY
var splay_axes := {}
var target := Vector3.ZERO
var above_paper := false
var amount := 0.0
var retired := false

## The ledger station used to put all of its paper 35 cm off the ground.
## Refit those same pieces as a trestle between Kael's original Use point
## and the end of Rook's actual kitchen walk at (-3.8, 0, 8.6).
static func fit_table(site: Node3D) -> void:
	var work := site.get_node_or_null(^"Workpiece") as Node3D
	if work == null or work.has_node(^"CleanCorner"): return
	var top: MeshInstance3D
	var writing: Array[MeshInstance3D] = []
	var corners: Array[MeshInstance3D] = []
	for child in work.get_children():
		var item := child as MeshInstance3D
		if item == null or not item.mesh is BoxMesh: continue
		var board := item.mesh as BoxMesh
		if board.size.is_equal_approx(Vector3(.78,.30,.47)):
			top = item
		else:
			writing.append(item)
			if board.size.is_equal_approx(Vector3(.22,.009,.24)): corners.append(item)
	if top == null or corners.size() != 4: return
	var board := top.mesh.duplicate() as BoxMesh
	board.size = Vector3(2.07,.054,.67)
	top.mesh = board
	top.position = Vector3(-.84,.807,.33)
	for sheet in writing:
		sheet.position += Vector3(-1.63,.534,.47)
	for x: float in [-1.69, .015]:
		for z: float in [.085, .58]:
			Table.box(work, Vector3(x,.39,z), Vector3(.064,.78,.061), Table.WOOD.darkened(.13))
		Table.box(work, Vector3(x,.22,.332), Vector3(.055,.064,.56), Table.WOOD.darkened(.06))
	# Use an actual point on the outermost paper, expressed in that sheet's
	# frame so changes to the published table fitting also carry the aim.
	var source := corners[0]
	var place := Marker3D.new()
	place.name = "CleanCorner"
	work.add_child(place)
	place.position = source.transform * Vector3(-.076,.0045,.073)

static func fit_hand(person: Node3D, animation: Node, site: Node3D, flour: ArrayMesh):
	if not is_instance_valid(person) or not is_instance_valid(animation) or flour == null: return null
	if Presence.has_protected_owner(person) or person.has_meta("cast_social_owner") or str(person.get_meta("locomotion_owner","")) not in ["","greyfen_life"]: return null
	var body := person.find_child("C02_MotionFittedAssembly", true, false) as MeshInstance3D
	var pins: Array = flour.get_meta("finger_flour", [])
	if body == null or body.skin == null or body.layers == 0 or not body.is_visible_in_tree() or pins.size() != 2: return null
	var hold := new()
	hold.name = "RookKeepsThePagesClean"
	hold.actor = person
	hold.paper = site.get_node_or_null(SHEET) as Marker3D
	if not hold.fit(animation) or hold.rig != body.get_node_or_null(body.skeleton) or not hold._free_hand() or not hold._fit_pads(body, pins):
		hold.free()
		return null
	hold._place()
	return hold

func _free_hand() -> bool:
	if driver.dead or driver.distance_suspended or driver.has_active_action() or driver.story_dialogue_active or not actor.is_visible_in_tree(): return false
	if is_instance_valid(driver.life_modifier) and (not str(driver.life_modifier.activity).is_empty() or not str(driver.life_modifier.carried_activity).is_empty()): return false
	if rig.has_node(^"SivsPailInRooksHand"):
		var load_at := rig.get_node(^"SivsPailInRooksHand").get("pail") as GeometryInstance3D
		if is_instance_valid(load_at) and load_at.is_visible_in_tree(): return false
	for child in rig.get_children():
		var socket := child as BoneAttachment3D
		if socket == null or socket.bone_name != &"hand_l": continue
		for item in socket.find_children("*", "GeometryInstance3D", true, false):
			if item.layers != 0 and item.is_visible_in_tree(): return false
	return true

func _fit_pads(body: MeshInstance3D, pins: Array) -> bool:
	left = arms[0]
	var wrist: Transform3D = rig.get_bone_global_rest(int(left.hand))
	var direction := Vector3.ZERO
	for row: Dictionary in pins:
		var slot := int(row.bind)
		var id := rig.find_bone(str(row.bone))
		if id < 0 or slot < 0 or slot >= body.skin.get_bind_count() or str(body.skin.get_bind_name(slot)) != str(row.bone): return false
		var native := wrist.affine_inverse() * rig.get_bone_global_rest(id) * body.skin.get_bind_pose(slot)
		pad += (native * Vector3(row.point)) * .5
		direction += native.basis.inverse().transposed() * Vector3(row.normal)
	var lengthwise := pad.normalized()
	var out := direction.slide(lengthwise).normalized()
	if out.is_zero_approx() or lengthwise.is_zero_approx(): return false
	pad_frame = Basis(lengthwise.cross(out), lengthwise, out).inverse()
	for joint: Dictionary in left.fingers:
		var id := int(joint.bone)
		var local := rig.get_bone_global_rest(id).basis.inverse() * wrist.basis
		splay_axes[id] = (local*out).normalized()
	return true

func _place() -> void:
	var shoulder := IK.world(rig, int(left.upper))
	var chest := shoulder.lerp(IK.world(rig, int(arms[1].upper)), .5)
	var near := Vector3.INF
	if paper != null: near = paper.global_position + Vector3.UP*.115
	var toward := near - shoulder
	above_paper = near.is_finite() and toward.dot(forward) > -.065 and toward.dot(across) < .19 and shoulder.distance_to(near) < reach*.97 + .095
	# Still at the reader's end or coming from the flour sacks: he keeps the
	# powder turned away from his coat without pretending to touch far paper.
	target = near if above_paper else chest - across*.16 + forward*.265 - Vector3.UP*.155

func start(stage: Node3D, reduced: bool) -> bool:
	if not is_instance_valid(actor) or not is_instance_valid(rig) or not _free_hand() or not Presence.claim(actor,"work",get_instance_id()):
		queue_free()
		return false
	rig.add_child(self)
	actor.set_meta("cast_work_cancel", retire)
	stage.tree_exiting.connect(retire, CONNECT_ONE_SHOT)
	actor.tree_exiting.connect(retire, CONNECT_ONE_SHOT)
	driver.set_locomotion_motion(Vector3.ZERO, true)
	amount = 1.0 if reduced else .35
	if not reduced:
		var settle := stage.create_tween()
		settle.tween_method(_weight, .35, 1., .70).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	return true

func _weight(value: float) -> void:
	amount = value

func _process_modification() -> void:
	if retired: return
	if not is_instance_valid(actor) or not is_instance_valid(driver) or not _free_hand() or int(actor.get_meta("cast_work_owner",0)) != get_instance_id():
		retire()
		return
	var shoulder := IK.world(rig, int(left.upper))
	var toward := (target - shoulder).slide(Vector3.UP).normalized()
	if toward.is_zero_approx(): toward = forward
	var along := (toward * .91 + Vector3.UP * (.26 if above_paper else .71)).normalized()
	var out := (Vector3.DOWN * (.81 if above_paper else .35) + forward*.65 - across*.34).slide(along).normalized()
	if out.is_zero_approx(): return
	var wrist := Basis(along.cross(out), along, out) * pad_frame
	var native_scale := (rig.global_basis * rig.get_bone_global_pose(int(left.hand)).basis).get_scale().abs()
	var goal := target - wrist * (native_scale*pad)
	var rest := IK.world(rig, int(left.hand))
	IK.solve(rig, left, rest.lerp(goal,amount), across, wrist, -across * .7 + Vector3.DOWN*.75, amount)
	for joint: Dictionary in left.fingers:
		var id := int(joint.bone)
		var digit := str(joint.digit)
		var open := digit in ["index","middle"]
		var curl := .052 if open else (.72 if digit == "ring" else .82)
		var spread := deg_to_rad(-5. if digit == "index" else 1.8) if open and str(rig.get_bone_name(id)).contains("_01_") else 0.
		var shape := (joint.rest as Quaternion) * Quaternion(splay_axes[id],spread) * Quaternion(joint.axis,float(joint.angle)*curl)
		rig.set_bone_pose_rotation(id,rig.get_bone_pose_rotation(id).slerp(shape,amount))

func retire() -> void:
	if retired: return
	retired = true
	active = false
	if is_instance_valid(actor): Presence.release(actor,"work",get_instance_id())
	if not is_queued_for_deletion(): queue_free()
