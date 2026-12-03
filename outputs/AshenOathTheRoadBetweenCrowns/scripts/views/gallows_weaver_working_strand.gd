extends Node3D
## A single strand belongs to this quiet animal's habitat. Only its contact
## point follows the foreleg; both fastenings stay on the wood and living root.
const Ecology = preload("res://scripts/models/ecology_response.gd")
const Director = preload("res://scripts/views/novel/cinematic_direction.gd")
const Text = preload("res://scripts/source_text.gd")
const ART := "res://assets/characters/gallows_weaver/old_frame_and_root.res"
const STATION := "design_ecology:gallows_weaver"
const NAME := ^"WorkingSilk"
const ACTION := "watch_the_weavers_strand"
const BONE := &"Leg1_0_1"

var actor: Area3D
var driver: Node
var host: Node
var rig: Skeleton3D
var ecology: Ecology
var foot := -1
var pin := Vector3.ZERO
var root_end := Vector3.ZERO
var timber_end := Vector3.ZERO
var chord := Vector3.ZERO
var held := Vector3.ZERO
var contact := 0.
var tension := 0.
var tightened := false
var last_center := Vector3.INF
var last_sag := -1.
var fibre: ImmediateMesh
var sheen: StandardMaterial3D
var focus: Marker3D
var eye: Marker3D

static func install(area: Area3D,controller: Node,motion: Ecology,game: Node) -> void:
	if area.interaction_id!=STATION or str(area.get_meta("design_ecology",{}).get("zone",""))!="deep_wood": return
	var owner:=area.get_node_or_null(NAME)
	if owner!=null:
		owner.ecology=motion
		return
	var mesh:=controller.character_root.find_child("M14_RuntimeAssembly",true,false) as MeshInstance3D
	var skeleton:=controller.get_skeleton() as Skeleton3D
	if mesh==null or mesh.skin==null or skeleton==null or mesh.get_node_or_null(mesh.skeleton)!=skeleton: return
	var joint:=skeleton.find_bone(BONE)
	if joint<0 or not ResourceLoader.exists(ART,"ArrayMesh"): return
	var art:=load(ART) as ArrayMesh
	if art==null: return
	var binds: Dictionary=art.get_meta("toe_binds",{})
	if not binds.has(BONE): return
	var view:=new()
	view.name=NAME.get_name(0)
	view.actor=area
	view.driver=controller
	view.host=game
	view.rig=skeleton
	view.ecology=motion
	view.foot=joint
	view.pin=binds[BONE]
	area.add_child(view)
	view._dress(art)

func _dress(art: ArrayMesh) -> void:
	# Measure the rig's bind pose once. The structure must not rotate or
	# slide across the ground when Investigate turns the actual character.
	var tip:=rig.to_global(rig.get_bone_global_rest(foot)*pin)
	var body:=rig.find_bone(&"Body")
	var middle:=rig.to_global(rig.get_bone_global_rest(body).origin) if body>=0 else actor.global_position
	var outside:=(tip-middle).slide(Vector3.UP).normalized()
	if outside.is_zero_approx(): outside=Vector3.BACK
	var earth:=actor.global_position.y+.012
	global_transform=Transform3D(Basis(Vector3.UP.cross(outside),Vector3.UP,outside),Vector3(tip.x,earth,tip.z))
	var support:=MeshInstance3D.new()
	support.name="AbandonedFrameAndForkedRoot"
	support.mesh=art
	support.visibility_range_end=18.
	support.visibility_range_end_margin=2.
	add_child(support)
	root_end=art.get_meta("root_seat")
	timber_end=art.get_meta("post_seat")
	var t: float=-root_end.x/(timber_end.x-root_end.x)
	var across:=root_end.lerp(timber_end,t)
	support.scale.y=clampf((tip.y-earth)/across.y,.30,1.85)
	root_end=support.transform*root_end
	timber_end=support.transform*timber_end
	chord=root_end.lerp(timber_end,t)
	var thread:=MeshInstance3D.new()
	thread.name="PearlSilk"
	fibre=ImmediateMesh.new()
	thread.mesh=fibre
	thread.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	thread.visibility_range_end=14.
	thread.custom_aabb=AABB(Vector3(-.68,-.04,-.32),Vector3(1.45,.64,.72))
	sheen=StandardMaterial3D.new()
	sheen.resource_name="Drawn pearl silk"
	sheen.albedo_color=Color("#c2bca8")
	sheen.roughness=.46
	sheen.metallic=.12
	sheen.cull_mode=BaseMaterial3D.CULL_DISABLED
	add_child(thread)
	focus=Marker3D.new()
	focus.name="ThreadAtTheRoot"
	focus.position=chord+Vector3.UP*.105
	add_child(focus)
	eye=Marker3D.new()
	eye.name="SilkEye"
	add_child(eye)
	held=chord
	_draw(chord,.042)
	var sight:=VisibleOnScreenNotifier3D.new()
	sight.aabb=AABB(Vector3(-1.2,-.08,-.45),Vector3(2.10,1.6,1.50))
	add_child(sight)
	sight.screen_entered.connect(set_process.bind(true))
	sight.screen_exited.connect(set_process.bind(false))
	set_process(sight.is_on_screen())

func _process(delta: float) -> void:
	if not is_instance_valid(rig) or not is_instance_valid(host.player) or not is_instance_valid(driver) or not is_instance_valid(host.zone_root) or not host.zone_root.is_ancestor_of(actor): return
	var prefs: Node=host.input_router.settings_manager
	var reduced: bool=prefs!=null and prefs.settings.get("reduced_motion",false)
	if reduced or driver.distance_suspended or driver.dead or driver.action_active or driver.story_dialogue_active or host.zone_transition_pending or host.player.global_position.distance_squared_to(global_position)>144.:
		contact=0.
		_draw(chord,0. if reduced or tightened else .042)
		return
	var sample: Dictionary=driver.observation_motion_sample()
	var feeding:=ecology.state==Ecology.State.FIRST_ACTIVITY and str(sample.get("clip","")).get_file().to_lower()=="feed"
	var phase:=float(sample.get("phase",0.))
	if feeding:
		# The native upper and lower Leg1_0 tracks share a pulse centred on
		# phase .28. Follow their skinned end, release as its weight comes off.
		var take:=smoothstep(.02,.12,phase)*(1.-smoothstep(.30,.49,phase))
		var point:=to_local(rig.to_global(rig.get_bone_global_pose(foot)*pin))
		# Investigate can offset/yaw the whole animal before the clip crossfade.
		if point.distance_squared_to(chord)<.055 and take>.001:
			held=point
			contact=take
		else: contact=move_toward(contact,0.,delta*7.)
		if phase >= .28 and contact > .5: tightened = true
		if not tightened: tension=smoothstep(.05,.28,phase)
	else:
		# The strand releases from the last physical point. It never chases
		# a retreating foot nor drives the existing Investigate/return clips.
		contact=move_toward(contact,0.,delta*6.)
		if not tightened: tension=move_toward(tension,0.,delta*2.)
	var taut:=1. if tightened else tension
	var sag := lerpf(.042, .0018, taut)
	# At the start of a later pull the foot gathers a small bight in the
	# same line. Between pulls the straight, seated strand holds its shape.
	if feeding:
		sag = maxf(sag, .030 * contact * (1. - smoothstep(.12, .28, phase)))
	var center:=chord.lerp(held,contact)
	center.y=maxf(.006,center.y-(1.-contact)*sag*.58)
	_draw(center,sag)

func _draw(center: Vector3,sag: float) -> void:
	if center.distance_squared_to(last_center)<.0000003 and absf(sag-last_sag)<.0004: return
	last_center=center
	last_sag=sag
	fibre.clear_surfaces()
	fibre.surface_begin(Mesh.PRIMITIVE_TRIANGLES,sheen)
	var old := PackedVector3Array()
	var old_normals := PackedVector3Array()
	for i in 19:
		var t: float=(i%9)/9.
		var a:=root_end if i<9 else center
		var b:=center if i<9 else timber_end
		if i==18: t=1.
		var point:=a.lerp(b,t)
		point.y=maxf(.003,point.y-4.*t*(1.-t)*sag)
		var axis:=a.direction_to(b)
		var radial:=axis.cross(Vector3.UP).normalized()
		var normal:=radial.cross(axis)
		var ring := PackedVector3Array()
		var normals := PackedVector3Array()
		var flare := 1. + .60 * exp(-float(mini(i, 18 - i)) * 2.)
		for j in 5:
			var angle:=TAU*j/5.
			var outward := radial * cos(angle) + normal * sin(angle)
			normals.append(outward)
			ring.append(point + outward * .00165 * flare)
		if i>0:
			for j in 5:
				var k:=(j+1)%5
				_vertex(old[j], old_normals[j])
				_vertex(ring[k], normals[k])
				_vertex(old[k], old_normals[k])
				_vertex(old[j], old_normals[j])
				_vertex(ring[j], normals[j])
				_vertex(ring[k], normals[k])
		old = ring
		old_normals = normals
	fibre.surface_end()

func _vertex(point: Vector3, outward: Vector3) -> void:
	fibre.surface_set_normal(outward)
	fibre.surface_add_vertex(point)

static func field_note_actions(area: Area3D, observed: bool) -> Array:
	var actions := [{"type":"close", "label":"Leave it undisturbed"}]
	if observed and area.get("interaction_id") == STATION and area.get_node_or_null(NAME) != null:
		actions.append({"type":"everyday_action", "operation":ACTION, "station":area.get_instance_id(),
			"label":Text.localize("Watch the working strand"), "record_in_history":false})
	return actions

static func watch(game: Node,action: Dictionary) -> void:
	var id:=int(action.get("station",0))
	var area:=instance_from_id(id) as Area3D if id>0 else null
	if area==null or area.get("interaction_id")!=STATION or game.current_zone_id!="deep_wood" or not game.zone_root.is_ancestor_of(area): return
	var display:=area.get_node_or_null(NAME)
	if display!=null: display._watch(game)

func _watch(game: Node) -> void:
	if host!=game or not is_inside_tree() or not is_visible_in_tree() or not game.story_state.has_evidence(STATION) or game._story_has_active_combat(): return
	if not is_instance_valid(game.player) or game.player.global_position.distance_squared_to(actor.global_position)>16. or not game.input_router.is_gameplay_context(): return
	var layer:=game.zone_root.get_node_or_null("StoryActivities/NovelScenes") as Node
	if layer==null: layer=actor
	elif not layer.pending.is_empty(): return
	var size: Vector2=game.get_viewport().get_visible_rect().size
	eye.position=focus.position+Vector3(-.15,.46,2.55 if size.x<size.y else 1.62)
	var text: String=actor.get_meta("design_ecology").observation
	# The close view stays with the live animal through its next native pull.
	# It can always be skipped. Reduced Motion keeps the laid strand still.
	var prefs: Node=game.input_router.settings_manager
	var still: bool=prefs!=null and prefs.settings.get("reduced_motion",false)
	var seconds:=4.8
	if not still:
		match ecology.state:
			Ecology.State.FIRST_ACTIVITY:
				var sample: Dictionary = driver.observation_motion_sample()
				var until_pull := fposmod(.28 - float(sample.get("phase", 0.)), 1.) * float(sample.get("duration", 1.))
				var feed_left := maxf(0., float(ecology.profile.calm[0]) - ecology.elapsed)
				if until_pull + .1 > feed_left:
					seconds += feed_left + float(ecology.profile.calm[1])
			Ecology.State.SECOND_ACTIVITY:
				seconds += maxf(0., float(ecology.profile.calm[1]) - ecology.elapsed)
			Ecology.State.RETURN:
				seconds += maxf(0., float(ecology.profile.settle) - ecology.elapsed)
			Ecology.State.ALERT:
				seconds += maxf(0., float(ecology.profile.alert) - ecology.elapsed) + float(ecology.profile.settle)
	var shot:={"subject":"part:ThreadAtTheRoot","interior_eye":^"SilkEye","framing":"insert","include_player":false,
		"target_height":0.,"seconds":seconds,"caption":Text.localize(text)}
	Director.look_at_landmark(layer,game,"gallows_weaver_silk",self,shot,Text.localize("A web that remembers no crime"))
