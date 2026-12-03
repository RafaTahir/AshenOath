extends RefCounted

const Grip = preload("res://scripts/views/novel/elna_bell_grip.gd")
const IK = preload("res://scripts/views/character_arm_ik.gd")
const Leather = preload("res://scripts/views/novel/harl_bell_leather.gd")
const Cast = preload("res://scripts/views/novel/field_cast.gd")
const Presence = preload("res://scripts/character_presence.gd")

var game: Node
var elna: Node3D
var custody: String
var closing: Dictionary
var draw_bell: Callable
var can_receive:=false
var still:=false
var lens:=Vector3.BACK

static func passage(choice: String, first: Dictionary, second: Dictionary, dresser: Callable) -> Dictionary:
	var arrangement:=new()
	arrangement.custody=choice
	arrangement.closing=second
	arrangement.draw_bell=dresser
	first.site_arrangement=arrangement
	return {"shots":[first]}

func bind_site(owner: Node, site: Node3D, shot: Dictionary) -> bool:
	game=owner
	elna=Cast.resident(game.zone_root,"widow_elna")
	if game.current_zone_id!="greyfen" or elna!=site or not is_instance_valid(elna) or not elna.is_visible_in_tree(): return false
	if game.story_state.get_flag("novel_bell_custody","")!=custody: return false
	var settings: Node=game.input_router.settings_manager
	still=settings!=null and settings.settings.get("reduced_motion",false)
	var performance:=Grip.prepare(elna,false) as Grip
	if performance!=null:
		lens=(performance.front()+performance.across()*.32).normalized()
		shot.axis=lens
		shot.elevation_degrees=14.
		shot.distance=.43
		var kael: CharacterBody3D=owner.player
		if custody=="loan" and not Presence.has_protected_owner(elna) and Grip.free_left(kael):
			var receiver:=Grip.prepare(kael,true) as Grip
			if receiver!=null:
				can_receive=meeting(performance,receiver).is_finite()
				receiver.free()
		performance.free()
	if lens.is_zero_approx(): lens=Vector3.BACK
	return true

func followup_shots() -> Array:
	var reaction:=closing.duplicate()
	reaction.site_arrangement=self
	reaction.axis=lens
	reaction.distance=1.98
	reaction.target_height=1.24
	reaction.include_player=can_receive
	if custody=="loan" and not can_receive:
		reaction.caption="Elna offers Harl’s bell by the leather."
	return [reaction]

func dress(stage: Node3D) -> void:
	var director:=stage.get_parent()
	draw_bell.call(director.get_parent(),stage,int(director.shot_index),self)

static func meeting(giver: Grip, receiver: Grip) -> Vector3:
	var start:=IK.world(giver.rig,giver.shoulder_r)
	var end:=IK.world(receiver.rig,receiver.shoulder_l)
	var line:=(end-start).slide(Vector3.UP).normalized()
	if line.is_zero_approx() or line.dot(giver.front())<.10 or (-line).dot(receiver.front())<.12: return Vector3.INF
	var a:=giver.reach(giver.right)
	var b:=receiver.reach(receiver.left)
	var center:=start.lerp(end,a/(a+b))-Vector3.UP*minf(a,b)*.34
	# Reserve room for wrist-to-fingertip offsets and a little bend in both elbows.
	if start.distance_to(center)>a*.83 or end.distance_to(center)>b*.83: return Vector3.INF
	return center

func hold(stage: Node3D, bell: Node3D, mouth: Node3D, cut: int) -> bool:
	if Presence.has_protected_owner(elna): return false
	var giver:=Grip.prepare(elna,false) as Grip
	if giver==null: return false
	var routine:=Holding.new()
	routine.run=self
	routine.giver=giver
	routine.bell=bell
	routine.mouth=mouth
	routine.cut=cut
	if not Presence.claim(elna,"work",routine.get_instance_id()):
		giver.free()
		routine.free()
		return false
	if can_receive and (cut==1 or still):
		var candidate:=Grip.prepare(game.player,true) as Grip
		if candidate!=null:
			if meeting(giver,candidate).is_finite(): routine.receiver=candidate
			else: candidate.free()
	stage.add_child(routine)
	routine.start()
	return true

class Holding extends Node:
	var run: RefCounted
	var giver: Grip
	var receiver: Grip
	var bell: Node3D
	var mouth: Node3D
	var cut:=0
	var t:=0.
	var passed:=false
	var caught:=false
	var actual_catch:=Vector3.INF
	var stop: Callable

	func start() -> void:
		var stage:=get_parent()
		stop=Callable(stage.get_parent(),"skip")
		run.elna.tree_exiting.connect(stop,CONNECT_ONE_SHOT|CONNECT_DEFERRED)
		giver.update_contact=_giver_contact
		giver.rig.add_child(giver)
		if receiver!=null:
			receiver.update_contact=_kael_contact
			receiver.rig.add_child(receiver)
		var grip:=_goal()
		_place(grip,_basis())
		if run.still: set_process(false)

	func _process(delta: float) -> void:
		t=minf(t+delta,3.2)
		if not is_instance_valid(run.elna) or not run.elna.is_visible_in_tree() or run.elna.get_meta("cast_work_owner",0)!=get_instance_id():
			if stop.is_valid(): stop.call_deferred()
			set_process(false)

	func _progress() -> float:
		return 1. if run.still else smoothstep(.20,1.38,t)

	func _goal() -> Vector3:
		var sh:=IK.world(giver.rig,giver.shoulder_r)
		var across:=giver.across()
		var front:=giver.front()
		var length:=giver.reach(giver.right)
		var held:=sh+front*(length*.43)-across*(length*.15)-Vector3.UP*(length*.46)
		if receiver!=null:
			var contact: Vector3=run.meeting(giver,receiver)
			if contact.is_finite(): return held.lerp(contact,_progress())
		if cut==0 and not run.still: return held
		# On refusal the bell stays in her two hands. With Kael out of
		# reach, only the offer moves forward; never bridge the distance.
		if run.custody=="declined":
			return held+(-front*.044-across*.025+Vector3.UP*.012)*_progress()
		return held+front*.075*_progress()

	func _basis() -> Basis:
		var presentation:=Basis.looking_at(-run.lens,Vector3.UP)
		var opening:=1.79 if run.still else lerpf(1.68,1.85,smoothstep(.14,1.78,t))
		var tilt: float=opening if cut==0 else lerpf(1.85,.51,_progress())
		if run.still: tilt=1.68
		return presentation*Basis(Vector3.RIGHT,-tilt)

	func _giver_contact(_hand: Grip) -> void:
		if not is_inside_tree() or not is_instance_valid(bell) or not is_instance_valid(giver.rig): return
		var frame:=_basis()
		var center:=_goal()
		var across:=giver.across()
		var front:=giver.front()
		var open: float=.48 if cut==0 else .78
		if run.custody=="declined": open=lerpf(.53,.95,_progress()) if cut==1 or run.still else .53
		if caught:
			var release: float=.55 if run.still else smoothstep(1.44,2.20,t)
			open=lerpf(.60,.16,release)
			center+=across*.047*release-front*.036*release
		var actual:=IK.wrap_hand(giver.rig,giver.right,center,frame.x,across,front,.006,open)
		if not actual.is_finite(): return
		if not passed: _place(actual,frame)
		# The free hand supports the other side near the filed rim. Its fingers
		# only leave after the live recipient has closed his fingers on the loop.
		var support:=bell.to_global(Leather.RIM)
		if caught and not run.still:
			support-=front*.078*smoothstep(1.65,2.45,t)
			support.y-=.043*smoothstep(1.65,2.45,t)
		IK.wrap_hand(giver.rig,giver.left,support,frame.z,across,front,.018,.39 if caught else .50)

	func _kael_contact(_hand: Grip) -> void:
		if not is_inside_tree() or not is_instance_valid(bell) or not is_instance_valid(receiver.rig): return
		var frame:=_basis()
		var joint_goal: Vector3=run.meeting(giver,receiver)
		if not joint_goal.is_finite(): return
		var handle:=joint_goal+frame*(Leather.KAEL-Leather.ELNA)
		var sh:=IK.world(receiver.rig,receiver.shoulder_l)
		var resting:=sh+receiver.front()*.17+Vector3.DOWN*(receiver.reach(receiver.left)*.78)
		var close_in:=1. if run.still else smoothstep(.40,1.44,t)
		var take:=resting.lerp(handle,close_in)
		if passed and not run.still: take+=receiver.front()*(-.044*smoothstep(1.92,2.60,t))
		actual_catch=IK.wrap_hand(receiver.rig,receiver.left,take,frame.x,receiver.across(),receiver.front(),.006,lerpf(.20,.76,close_in))
		if not actual_catch.is_finite(): return
		if not caught and close_in>.96 and actual_catch.distance_to(bell.to_global(Leather.KAEL))<.024:
			caught=true
		if caught and (run.still or t>=1.83): passed=true
		if passed:
			bell.global_transform=Transform3D(frame,actual_catch-frame*Leather.KAEL)
			mouth.global_position=bell.to_global(Vector3(0,.012,0))

	func _place(held: Vector3, frame: Basis) -> void:
		bell.global_transform=Transform3D(frame,held-frame*Leather.ELNA)
		mouth.global_position=bell.to_global(Vector3(0,.012,0))

	func _exit_tree() -> void:
		if is_instance_valid(run.elna):
			if stop.is_valid() and run.elna.tree_exiting.is_connected(stop): run.elna.tree_exiting.disconnect(stop)
			Presence.release(run.elna,"work",get_instance_id())
		if is_instance_valid(receiver): receiver.retire()
		if is_instance_valid(giver): giver.retire()
