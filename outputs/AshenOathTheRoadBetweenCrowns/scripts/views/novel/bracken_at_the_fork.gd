extends RefCounted

## A single, optional view after the actual first lift. All three weights and the
## original pack belong to the shot. Bracken stays on his own feet throughout.
const Surface = preload("res://scripts/spatial_surface_contract.gd")
const TravelPack = preload("res://scripts/views/kael_travel_pack.gd")
const PackPose = preload("res://scripts/views/novel/bracken_fork_pose.gd")
const Pattern := "res://assets/narrative_props/deep_wood/fork_load.tscn"
const STATION := "novel_loaded_ground_0"
const AIM := "NerasTestLoad"
const SECONDS := 3.75

var game: Node
var floor_anchor: Node3D
var stones: Node3D
var pose: PackPose
var third: MeshInstance3D
var first_foot := Vector3.ZERO
var ground_under_foot := Vector3.ZERO
var travel := Vector3.ZERO
var focus := Vector3.ZERO
var still := false

static func passage() -> Dictionary:
	return {"shots":[{"site_arrangement":new(), "subject":"node:"+AIM, "framing":"insert",
		"include_player":false, "target_height":0., "seconds":SECONDS,
		"elevation_degrees":27., "distance":.80,
		"caption":"Three stones weigh down the spare shirt in Kael’s pack."}]}

func bind_site(owner: Node, site: Node3D, shot: Dictionary) -> bool:
	if owner.current_zone_id!="deep_wood" or site.get("interaction_id")!=STATION: return false
	if owner.story_state.get_flag("novel_step_loaded_ground",0)!=1 or owner.story_state.get_flag("novel_done_loaded_ground",false)==true: return false
	if owner.player.global_position.distance_to(site.global_position)>3.3 or not ResourceLoader.exists(Pattern,"PackedScene"): return false
	var scene:=load(Pattern) as PackedScene
	if scene==null: return false
	var pattern:=scene.instantiate() as MeshInstance3D
	if pattern==null: return false
	var weights:=pattern.get_node_or_null("ThreeStones") as Node3D
	if pattern.mesh==null or weights==null or weights.get_node_or_null("Weight3") is not MeshInstance3D:
		pattern.free()
		return false
	game=owner
	var bracken=owner.zone_root.get_node_or_null("Bracken")
	# Do not interrupt another deliberate companion interaction with a fallback shot.
	if is_instance_valid(bracken) and bracken.is_visible_in_tree() and (bracken.care_kind!="" or bracken.trial_direction.is_finite() or bracken.scent_remaining>0.):
		pattern.free()
		return false
	pose=PackPose.at_fork(owner,site,bracken)
	var floor_point:=site.global_position
	var axis: Vector3=(owner.player.global_position-floor_point).slide(Vector3.UP).normalized()
	if axis.is_zero_approx(): axis=Vector3.BACK
	if pose!=null:
		var muzzle:=pose.muzzle()
		var toward_view: Vector3=(pose.outside*.82+pose.forward*.58).normalized()
		var at_mouth:=_ground(muzzle+toward_view*.050,pose.body)
		var pad:=pose.pad()
		var away: Vector3=(owner.player.global_position-pad).slide(Vector3.UP).normalized()
		if away.is_zero_approx(): away=pose.outside
		var at_foot:=_ground(pad+away*.033,pose.body)
		if not at_mouth.is_finite() or not at_foot.is_finite() or absf(at_foot.y-pose.body.global_position.y)>.09 or absf(at_mouth.y-pose.body.global_position.y)>.10:
			pose.free()
			pose=null
		else:
			floor_point=at_mouth
			ground_under_foot=at_foot
			travel=away
	if pose!=null:
		# The open rim is in front of the actual muzzle from this side. Bracken is
		# larger than the sack. His shoulders, legs and tail stay outside it.
		var muzzle:=pose.muzzle()
		axis=(pose.outside*.82+pose.forward*.58).normalized()
		first_foot=pose.pad()
		shot.axis=axis
		shot.elevation_degrees=12.
		shot.distance=clampf(first_foot.distance_to(muzzle)*1.40+.38,1.12,1.72)
		shot.caption="Bracken lifts his head over the open flap. One hind foot nudges a stone toward Kael."
	else:
		shot.axis=axis
	floor_anchor=Node3D.new()
	floor_anchor.name="KaelsPackAtTheFork"
	owner.zone_root.add_child(floor_anchor)
	floor_anchor.global_position=floor_point
	floor_anchor.global_rotation.y=atan2(axis.x,axis.z)
	if not TravelPack.set_down(owner.player,floor_anchor):
		pattern.free()
		_release()
		return false
	var pouch:=floor_anchor.get_node_or_null("KaelsGroundedPack") as MeshInstance3D
	if pouch==null:
		pattern.free()
		_release()
		return false
	pouch.mesh=pattern.mesh
	pattern.remove_child(weights)
	floor_anchor.add_child(weights)
	stones=weights
	pattern.free()
	third=stones.get_node("Weight3") as MeshInstance3D
	focus=floor_anchor.to_global(Vector3(0.,.183,0.))
	if pose!=null:
		var foot_side:=ground_under_foot
		third.global_position=foot_side
		pose.push_direction=travel
		focus=focus.lerp(foot_side,.38).lerp(pose.muzzle()+Vector3.UP*.055,.21)
	var settings: Node=owner.input_router.settings_manager
	still=settings!=null and settings.settings.get("reduced_motion",false)
	return true

func _ground(point: Vector3, actor: CharacterBody3D) -> Vector3:
	var base:=Vector3(point.x,actor.global_position.y,point.z)
	var excluded: Array[RID]=[actor.get_rid(),game.player.get_rid()]
	var hit:=Surface.support_hit(actor.get_world_3d().direct_space_state,base+Vector3.UP*.40,base-Vector3.UP*.38,excluded)
	return hit.position if not hit.is_empty() and hit.normal.y>.82 else Vector3.INF

func dress(stage: Node3D) -> void:
	var aim:=Marker3D.new()
	aim.name=AIM
	stage.add_child(aim)
	aim.global_position=focus
	stage.tree_exiting.connect(_release,CONNECT_ONE_SHOT)
	if pose==null: return
	pose.rig.add_child(pose)
	var end:=Callable(stage.get_parent(),"skip")
	pose.body.tree_exiting.connect(end,CONNECT_ONE_SHOT|CONNECT_DEFERRED)
	var performance:=Footfall.new()
	performance.pose=pose
	performance.rock=third
	performance.from=third.global_position
	performance.original=third.global_basis
	performance.toward=travel
	performance.reduced=still
	stage.add_child(performance)
	performance.begin()

func _release() -> void:
	if is_instance_valid(pose):
		pose.active=false
		if pose.get_parent()!=null: pose.queue_free()
		else: pose.free()
	pose=null
	if is_instance_valid(floor_anchor):
		if is_instance_valid(game) and is_instance_valid(game.player): TravelPack.pick_up(game.player,floor_anchor)
		floor_anchor.hide()
		floor_anchor.queue_free()
	floor_anchor=null

class Footfall extends Node:
	var pose: PackPose
	var rock: MeshInstance3D
	var from:=Vector3.ZERO
	var toward:=Vector3.ZERO
	var original:=Basis.IDENTITY
	var elapsed:=0.
	var contact:=false
	var reduced:=false
	var roll_time:=0.
	var stone_points:=PackedVector3Array()
	func begin() -> void:
		stone_points=rock.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		if reduced:
			pose.look_lift=.58
			pose.kick=.42
			_move_stone(1.)
			set_process(false)
	func _process(delta: float) -> void:
		if not is_instance_valid(pose) or not is_instance_valid(rock): return
		elapsed+=delta
		pose.look_lift=smoothstep(.12,.84,elapsed)*(1.-.56*smoothstep(2.27,3.34,elapsed))
		if not contact and elapsed>=1.22:
			pose.kick=smoothstep(1.22,1.56,elapsed)
		else:
			pose.kick=1.-smoothstep(.05,.46,roll_time) if contact else 0.
		# The real skinned outside edge of the pad reaches this stone before it
		# rolls free. Sample after the native pose, including on slow frame rates.
		if not contact and pose.pad_advance>.013: contact=true
		if contact:
			roll_time=minf(.54,roll_time+delta)
			_move_stone(1.-pow(1.-roll_time/.54,2))
		if elapsed>=3.44: set_process(false)
	func _move_stone(t: float) -> void:
		var axis:=Vector3.UP.cross(toward).normalized()
		rock.global_basis=Basis(axis,t*2.88)*original
		# Rest the irregular stone's actual, rotated low point on the ground.
		var low:=INF
		for vertex in stone_points: low=minf(low,(rock.global_basis*vertex).y)
		rock.global_position=from+toward*t*.128+Vector3.UP*(-low+.010*sin(t*PI))
