extends Node3D
## The child belongs to the opening shrine. First contact with its real keeper
## picks up the existing conversation as soon as the dressing is finished.
const ACTION := "remember_anwens_first_patient"
const LABEL := "Remember the girl at the shrine"
const NAME := "AnwensFirstPatient"
const SEEN := "novel_saw_anwens_patient"
const SCENE := "res://assets/narrative_props/greyfen/shrine_wrist_girl.tscn"
const Director = preload("res://scripts/views/novel/cinematic_direction.gd")
const Cast = preload("res://scripts/views/novel/field_cast.gd")
const Surface = preload("res://scripts/spatial_surface_contract.gd")
const Hands = preload("res://scripts/views/novel/anwen_dressing_hands.gd")
const SECONDS := 4.35

var host: Node
var girl: Node3D
var shot_focus: Marker3D
var active_visit := false
var left_with_apple := false
var sample_in := 0.

static func _met_keeper(state: Node, quests: Node) -> bool:
	return state.get_flag(SEEN, false) or state.get_flag("opening_care_introduced", false) \
		or state.get_flag("design_cast_introduction:anwen", false) or state.has_evidence("person:anwen") \
		or quests.is_objective_done("main_road_of_crows", "speak_anwen") or quests.is_completed("main_road_of_crows")

static func _first_visit(state: Node, quests: Node) -> bool:
	return state.get_flag("novel_edition", 0) == 1 and not _met_keeper(state, quests)

static func install(context: ZoneBuildContext, at: Vector3) -> void:
	if context.zone_root.has_node(NAME): return
	var site:=new()
	site.name=NAME
	site.position=at
	site.host=context.construction_host().coordinator
	context.add_node(site)
	# A returning player only needs the location until they ask to remember.
	site.set_physics_process(_first_visit(context.story_state, context.quests))

static func can_remember(game: Node, keeper: Node3D) -> bool:
	if not is_instance_valid(game) or game.current_zone_id != "greyfen" or not is_instance_valid(game.zone_root): return false
	if not is_instance_valid(keeper) or not is_instance_valid(game.player) or keeper.is_queued_for_deletion(): return false
	var site = game.zone_root.get_node_or_null(NAME)
	if site == null or site.active_visit or not site.is_visible_in_tree() or site.is_queued_for_deletion(): return false
	if keeper != Cast.resident(game.zone_root, "sister_anwen") or not keeper.is_visible_in_tree() or not keeper.is_interaction_enabled(): return false
	return _met_keeper(game.story_state, game.quests) and keeper.global_position.distance_to(site.global_position) <= 1.6 \
		and keeper.global_position.distance_to(game.player.global_position) <= 3.1

static func remember(layer: Node, game: Node, keeper: Node3D) -> void:
	if not can_remember(game, keeper) or not game.input_router.is_gameplay_context() or game.get_tree().paused: return
	if game._story_has_active_combat() or (is_instance_valid(layer) and not layer.pending.is_empty()): return
	var site = game.zone_root.get_node(NAME)
	var owner_layer: Node = layer if is_instance_valid(layer) else site
	if not site._play(owner_layer, keeper, true) and is_instance_valid(game.hud):
		game.hud.toast("The wrist dressing can be remembered when Anwen’s hands are free at the shrine.", 4.)

static func before_greeting(game: Node, keeper: Node3D) -> bool:
	if game.current_zone_id!="greyfen" or not is_instance_valid(game.zone_root): return false
	var site=game.zone_root.get_node_or_null(NAME)
	return site!=null and site._visit(keeper)

func _physics_process(delta: float) -> void:
	sample_in-=delta
	if sample_in>0. or active_visit: return
	sample_in=.24
	if not is_instance_valid(host) or not is_instance_valid(host.player) or get_parent()!=host.zone_root: return
	var distance: float=host.player.global_position.distance_to(global_position)
	if left_with_apple:
		var camera:=get_viewport().get_camera_3d()
		if not is_instance_valid(girl) or distance>5.5 or (camera!=null and not camera.is_position_in_frustum(girl.global_position+Vector3.UP*.65)):
			_retire_patient()
		return
	if not _first_visit(host.story_state,host.quests):
		_retire_patient()
		return
	if distance>11. or not is_visible_in_tree(): return
	var keeper:=Cast.resident(host.zone_root,"sister_anwen")
	if not is_instance_valid(keeper) or not keeper.is_visible_in_tree() or keeper.global_position.distance_to(global_position)>1.6:
		if girl!=null: girl.hide()
		return
	if girl==null: _seat(keeper)
	elif not girl.visible: girl.show()

func _retire_patient() -> void:
	set_physics_process(false)
	left_with_apple = false
	if is_instance_valid(girl):
		girl.hide()
		girl.queue_free()
		girl = null

func _seat(keeper: Node3D) -> bool:
	var driver:=keeper.find_child("CharacterAnimationDriver",true,false)
	if driver==null or not driver.is_valid(): return false
	var front: Vector3=driver.get_visible_forward().slide(Vector3.UP).normalized()
	if front.is_zero_approx(): return false
	var across:=front.cross(Vector3.UP)
	var feet:=keeper.global_position+front*.51-across*.025
	var excluded: Array[RID]=[host.player.get_rid()]
	var ground:=Surface.support_hit(keeper.get_world_3d().direct_space_state,feet+Vector3.UP*.28,feet-Vector3.UP*.30,excluded)
	if ground.is_empty() or ground.normal.y<.78: return false
	if not is_instance_valid(girl):
		if not ResourceLoader.exists(SCENE,"PackedScene"): return false
		var packed:=load(SCENE) as PackedScene
		if packed==null: return false
		var child:=packed.instantiate() as Node3D
		if child==null or not child.has_method("set_gesture"):
			if child!=null: child.free()
			return false
		girl=child
		add_child(girl)
		girl.set_gesture(.18,0.,false)
	girl.global_position=ground.position
	girl.global_basis=Basis(Vector3.UP,atan2(-front.x,-front.z))
	girl.show()
	if not is_instance_valid(shot_focus):
		shot_focus=Marker3D.new()
		shot_focus.name="DressingFocus"
		add_child(shot_focus)
	return true

func _visit(keeper: Node3D) -> bool:
	if active_visit or left_with_apple or not _first_visit(host.story_state,host.quests): return false
	if keeper.global_position.distance_to(global_position)>1.6 or keeper.global_position.distance_to(host.player.global_position)>3.1: return false
	if girl==null and not _seat(keeper): return false
	if not girl.is_visible_in_tree() or not keeper.is_visible_in_tree(): return false
	return _play(self, keeper, false)

func _play(layer: Node, keeper: Node3D, memory: bool) -> bool:
	var visit:=Dressing.new()
	visit.memory=memory
	visit.yard=self
	visit.keeper=keeper
	var shots: Array=[{"site_arrangement":visit,"subject":"part:DressingFocus","framing":"reaction",
		"include_player":false,"target_height":0.,"distance":1.74,"seconds":SECONDS,
		"caption":"“It won’t stop itching just because you look offended.” Anwen tucks in the linen. The girl takes the piece of apple."}]
	var continuation := Callable() if memory else _greet.bind(weakref(keeper))
	return Director.play_landmark_sequence(layer,host,"anwen_first_patient",0,self,shots,"Anwen at the shrine",continuation)

func _greet(who: WeakRef) -> void:
	var keeper:=who.get_ref() as Node3D
	if not is_inside_tree() or get_parent()!=host.zone_root or not is_instance_valid(keeper) or not keeper.is_visible_in_tree(): return
	if keeper.global_position.distance_to(host.player.global_position)>3.1 or host.get_tree().paused or not host.input_router.is_gameplay_context(): return
	left_with_apple=true
	girl.set_gesture(.05,1.,true)
	host.story_state.set_flag(SEEN,true)
	host.story_save_pending=true
	host._handle_interaction(keeper)

class Dressing extends RefCounted:
	var yard: Node3D
	var keeper: Node3D
	var lease
	var reduced := false
	var memory := false

	func bind_site(game: Node, _site: Node3D, shot: Dictionary) -> bool:
		var had_patient := is_instance_valid(yard.girl)
		var previous := Transform3D.IDENTITY
		var was_visible := false
		if memory:
			if had_patient:
				previous = yard.girl.transform
				was_visible = yard.girl.visible
			if not yard._seat(keeper): return false
		var face:=yard.girl.find_child("Face",true,false) as Node3D
		var wrist:=yard.girl.find_child("WrappedWrist",true,false) as Node3D
		if face!=null and wrist!=null:
			lease=Hands.begin(game,keeper,yard.girl)
		if lease==null:
			if memory:
				if had_patient:
					yard.girl.transform = previous
					yard.girl.visible = was_visible
				else:
					yard._retire_patient()
			return false
		var settings: Node=game.input_router.settings_manager
		reduced=settings!=null and settings.settings.get("reduced_motion",false)
		lease.perform(0.,reduced)
		var to_keeper: Vector3=(keeper.global_position-yard.girl.global_position).slide(Vector3.UP).normalized()
		var side:=Vector3.UP.cross(to_keeper)
		# From beside the child, her face and Anwen’s hands are both in
		# profile. Keep the conversation path past the bench behind camera.
		shot.axis=(side+to_keeper*.18).normalized()
		var child_focus:=face.global_position.lerp(wrist.global_position,.52)
		yard.shot_focus.global_position=child_focus+to_keeper*.14
		yard.active_visit=true
		return true

	func dress(stage: Node3D) -> void:
		stage.tree_exiting.connect(_release,CONNECT_ONE_SHOT)
		if memory:
			var director := stage.get_parent()
			lease.tree_exiting.connect(director.skip, CONNECT_DEFERRED | CONNECT_ONE_SHOT)
		if not reduced: stage.create_tween().tween_method(_pose,0.,1.,SECONDS)

	func _pose(t: float) -> void:
		if is_instance_valid(lease): lease.perform(t,false)

	func _release() -> void:
		if is_instance_valid(lease): lease.release()
		lease=null
		if is_instance_valid(yard):
			yard.active_visit=false
			if memory: yard._retire_patient()
			elif is_instance_valid(yard.girl) and not yard.left_with_apple: yard.girl.set_gesture(.18,0.,false)
