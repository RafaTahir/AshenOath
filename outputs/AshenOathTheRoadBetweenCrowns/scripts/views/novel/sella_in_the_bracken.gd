extends "res://scripts/interactable.gd"
## A voluntary look beside the feathers, during the one journey when Sella is still here.
const FIGURE := "res://assets/narrative_props/wychwood/sella_with_the_shawl.tscn"
const STATION := "sella_in_the_bracken"
const ROAD := "main_road_of_crows"
const Director = preload("res://scripts/views/novel/cinematic_direction.gd")
const Text = preload("res://scripts/source_text.gd")
const VERGE := Vector3(2.30,0.0,-.45)
const NEAR_HAND := Vector3(0,.065,.26)
const CAPTION := "Sella’s hand is closed around the yellow-edged shawl."
var _state: Node
var _quests: Node
var _figure: MeshInstance3D
var _film: WeakRef

static func install(context: ZoneBuildContext, feathers: Node3D) -> void:
	if feathers.has_node(NodePath(STATION)): return
	var area:=new()
	area.setup(STATION,"field_observation","Examine the yellow-edged shawl")
	area.state_label="Examine"
	area.position=VERGE+NEAR_HAND
	area._state=context.story_state
	area._quests=context.quests
	area.build_collision(1.20)
	feathers.add_child(area)
	context.construction_host()._connect_interactable(area)
	area._state.changed.connect(area.refresh)
	area._quests.changed.connect(area.refresh)
	area.refresh()

static func on_the_road(state: Node, quests: Node) -> bool:
	if not is_instance_valid(state) or not is_instance_valid(quests): return false
	var edition: Variant=state.get_flag("novel_edition",0)
	if typeof(edition) not in [TYPE_INT,TYPE_FLOAT] or edition!=1: return false
	if not quests.is_active(ROAD) or not quests.is_objective_done(ROAD,"fight_ghoulkin"): return false
	if quests.is_completed(ROAD) or quests.is_objective_done(ROAD,"return_village"): return false
	if quests.is_active("main_bell_beneath_greyfen") or quests.is_completed("main_bell_beneath_greyfen"): return false
	var report: Variant=state.get_flag("evidence_report","")
	if report is String and not report.is_empty(): return false
	if state.get_flag("novel_oren_buried",false)==true: return false
	# Each of these steps requires a new physical interaction back at Greyfen
	# or at its graves. An initial ever-visited Greyfen marker proves no return.
	for visit: String in ["mira_basin","two_pass","two_doors"]:
		if state.get_flag("novel_done_"+visit,false)==true: return false
		var count: Variant=state.get_flag("novel_step_"+visit,0)
		if typeof(count) in [TYPE_INT,TYPE_FLOAT] and count>0: return false
	return true

func refresh() -> void:
	var available:=on_the_road(_state,_quests)
	if available and _figure==null:
		if ResourceLoader.exists(FIGURE,"PackedScene"):
			var scene:=load(FIGURE) as PackedScene
			if scene!=null:
				_figure=scene.instantiate() as MeshInstance3D
				if _figure!=null:
					# The geometry rests on the actual split-ground top at y=0. The
					# Use centre is raised separately over the hand nearer the road.
					_figure.position=-NEAR_HAND
					add_child(_figure)
					_place_marks()
	available=available and is_instance_valid(_figure) and _figure.mesh!=null and _figure.has_node("HandGrip")
	visible=available
	set_interaction_enabled(available)
	if not available and _film != null:
		var current := _film.get_ref() as Director
		_film = null
		if current != null and not current.is_queued_for_deletion(): current.skip()

func _place_marks() -> void:
	if _figure.mesh==null: return
	for pair: Array in [["HandGrip","hand_grip"],["YellowEdge","yellow_edge"],["CoveredShoulder","covered_shoulder"]]:
		var at: Variant=_figure.mesh.get_meta(pair[1],null)
		if at is Vector3:
			var mark:=Marker3D.new()
			mark.name=pair[0]
			mark.position=at
			_figure.add_child(mark)

func look(game: Node) -> void:
	if not is_interaction_enabled() or not on_the_road(_state,_quests): return
	if game.current_zone_id!="wychwood" or not is_instance_valid(game.zone_root) or not game.zone_root.is_ancestor_of(self): return
	if not is_instance_valid(game.player) or game.player.global_position.distance_squared_to(global_position)>6.25: return
	if game.story_action_in_progress or not str(game.pending_ending).is_empty() or game.get_tree().paused or not game.input_router.is_gameplay_context(): return
	if game._story_has_active_combat() or game.hud._gameplay_surface_blocked(): return
	var layer:=game.zone_root.get_node_or_null("StoryActivities/NovelScenes") as Node
	if layer==null or not layer.pending.is_empty() or not is_instance_valid(_figure) or not _figure.is_visible_in_tree(): return
	var caption:=Text.localize(CAPTION)
	var shot: Dictionary={"subject":"part:HandGrip","framing":"insert","target_height":0.0,
		"axis":Vector3(.38,0,1.0),"distance":.69,"include_player":false,"seconds":4.2,"caption":caption}
	if Director.look_at_landmark(layer,game,STATION,_figure,shot,Text.localize("Sella in the bracken")):
		_film=weakref(layer.get_node("CinematicDirection"))
