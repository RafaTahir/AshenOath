extends "res://scripts/interactable.gd"

## Pell holds the drawing at the existing lower lights of the street-facing
## kitchen window. Each light retains its original surrounding timber.
const Director = preload("res://scripts/views/novel/cinematic_direction.gd")
const Keeps = preload("res://scripts/views/novel/pell_keeps_her_drawing.gd")
const Casement = preload("res://scripts/views/novel/pell_kitchen_casement.gd")
const Text = preload("res://scripts/source_text.gd")
const SCENE := "res://assets/narrative_props/greyfen/pell_at_the_fold_window.tscn"
const STATION := "pell_at_the_fold_window"
const QUEST := "main_teeth_in_rain"
const HOUSE := ^"DressedVillageHouse_ShrineFrame"
const PLACE := Vector3(-1.536, 0.0, -1.888)
const STAND := Vector3(-1.52, 1.14, -2.23)
const LABEL := "Look at the drawing in the kitchen window"
const TITLE := "Pell at the kitchen window"
const CAPTION := "Pell holds the drawing to the glass. Above the hat and the six long arms, her eyes look out into the lane."

var host: Node
var house: Node3D
var window: Node3D
var films: Array[WeakRef] = []
var glazing: Casement
var observing: WeakRef
var bedside := false

static func project(game: Node):
	if not is_instance_valid(game) or game.current_zone_id!="greyfen" or not is_instance_valid(game.zone_root): return null
	var home := game.zone_root.get_node_or_null(HOUSE) as Node3D
	if home==null: return null
	var existing = home.get_node_or_null(NodePath(STATION))
	if existing!=null:
		existing.refresh()
		return existing
	var shell := home.get_node_or_null("AuthoredHouse") as MeshInstance3D
	if shell==null or shell.mesh==null or not is_instance_valid(game.story_state) or not is_instance_valid(game.quests): return null
	var edge := new()
	edge.setup(STATION,"field_observation",LABEL)
	edge.display_name = Text.localize("The drawing in the kitchen window")
	edge.host = game
	edge.house = home
	edge.position = STAND
	edge.build_collision(.78)
	edge.visible = false
	edge.set_interaction_enabled(false)
	home.add_child(edge)
	game._connect_interactable(edge,game.zone_root)
	game.story_state.changed.connect(edge.refresh)
	game.quests.changed.connect(edge.refresh)
	edge._find_existing_film()
	return edge

static func earned(state: Node,quests: Node) -> bool:
	if not is_instance_valid(state) or not is_instance_valid(quests): return false
	var edition: Variant = state.get_flag("novel_edition",0)
	if typeof(edition) not in [TYPE_INT,TYPE_FLOAT] or edition!=1: return false
	var listened: Variant = state.get_flag("novel_heard_farmer_toma_pell_drawing",false)
	return typeof(listened)==TYPE_BOOL and listened and quests.is_active(QUEST) and not quests.is_completed(QUEST) \
		and not quests.is_objective_done(QUEST,"fight_bog_wretch")

func get_context_prompt() -> String:
	return Text.localize(Keeps.LABEL if bedside else LABEL)

func _enter_tree() -> void:
	if not get_tree().node_added.is_connected(_film_entered): get_tree().node_added.connect(_film_entered)
	# A sector restored from the cache may have lost or gained the receipt.
	call_deferred("_find_existing_film")

func _find_existing_film() -> void:
	if not is_inside_tree() or not is_instance_valid(host) or not is_instance_valid(host.zone_root): return
	var current := host.zone_root.get_node_or_null("StoryActivities/NovelScenes/CinematicDirection") as Director
	if current!=null: _film_entered(current)
	refresh()

func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_film_entered): get_tree().node_added.disconnect(_film_entered)
	films.clear()
	if is_instance_valid(window): window.hide()
	if glazing!=null: glazing.show_child(false)

func _film_entered(node: Node) -> void:
	if not node is Director or not is_instance_valid(house) or not is_instance_valid(host): return
	var film := node as Director
	if film.scene_id==STATION or not is_instance_valid(host.zone_root) or not host.zone_root.is_ancestor_of(film) or not host.zone_root.is_ancestor_of(self): return
	if not films.any(func(ref: WeakRef): return ref.get_ref()==film):
		films.append(weakref(film))
		film.tree_exiting.connect(_film_leaves.bind(weakref(film)), CONNECT_ONE_SHOT)
	# The interior's native daughter can be staged in the same frame.
	# Hide the window owner synchronously before that stage is dressed.
	_set_present(false)

func _film_leaves(exiting: WeakRef) -> void:
	for i in range(films.size()-1,-1,-1):
		if films[i].get_ref()==null or films[i].get_ref()==exiting.get_ref(): films.remove_at(i)
	call_deferred("refresh")

func refresh() -> void:
	if not is_inside_tree() or not is_instance_valid(host) or not is_instance_valid(house): return
	var active_zone: bool = host.current_zone_id=="greyfen" and is_instance_valid(host.zone_root) and host.zone_root.is_ancestor_of(self)
	var show_child: bool = active_zone and films.is_empty() and earned(host.story_state,host.quests)
	var return_to_pell: bool = show_child and Keeps.after_rail(host.story_state)
	if observing != null and bedside != return_to_pell:
		var previous := observing.get_ref() as Director
		observing = null
		if previous != null: previous.skip()
	bedside = return_to_pell
	prompt = Keeps.LABEL if bedside else LABEL
	display_name = Text.localize("Pell in the fold kitchen" if bedside else "The drawing in the kitchen window")
	if show_child and not bedside and not is_instance_valid(window):
		if ResourceLoader.exists(SCENE,"PackedScene"):
			var packed := load(SCENE) as PackedScene
			if packed!=null: _fit_window(packed)
	_set_present(show_child and (bedside or is_instance_valid(window)))

func _fit_window(packed: PackedScene) -> void:
	glazing=Casement.fit(house)
	if glazing==null: return
	window = packed.instantiate() as Node3D
	if window==null: return
	var girl := window.get_node_or_null("Pell") as MeshInstance3D
	var paper := window.get_node_or_null("PellsFeedBill") as MeshInstance3D
	var focus := window.get_node_or_null("DrawingAndEyes") as Marker3D
	if girl==null or girl.mesh==null or paper==null or paper.mesh==null or focus==null:
		window.free()
		window=null
		return
	window.position = PLACE - STAND
	window.rotation.y = PI
	var sheet: Vector3 = girl.mesh.get_meta("sheet",paper.position)
	var eyes: Vector3 = girl.mesh.get_meta("eyes",Vector3(0,1.29,-.13))
	paper.position = sheet
	paper.rotation.z = float(girl.mesh.get_meta("roll",-.037))
	focus.position = sheet.lerp(eyes,.43)
	add_child(window)

func _set_present(value: bool) -> void:
	if glazing!=null: glazing.show_child(value and not bedside)
	if is_instance_valid(window): window.visible=value and not bedside
	if not value and observing!=null:
		var current:=observing.get_ref() as Director
		observing=null
		if current!=null and not current.is_queued_for_deletion(): current.skip()
	visible=value
	set_interaction_enabled(value)

func look(game: Node) -> void:
	if game!=host or not is_interaction_enabled() or not earned(game.story_state,game.quests): return
	if game.current_zone_id!="greyfen" or not game.zone_root.is_ancestor_of(self): return
	if not is_instance_valid(game.player) or game.player.global_position.distance_squared_to(global_position)>6.25: return
	var viewpoint: Vector3 = Basis(Vector3.UP, PI).inverse() * (house.to_local(game.player.global_position) - PLACE)
	if viewpoint.z < 0.14 or absf(viewpoint.x) > 1.48: return
	if game.story_action_in_progress or not str(game.pending_ending).is_empty() or game._story_has_active_combat(): return
	if game.get_tree().paused or not game.input_router.is_gameplay_context() or game.hud._gameplay_surface_blocked(): return
	var novel: Node = game.zone_root.get_node_or_null("StoryActivities/NovelScenes")
	if novel==null or not novel.pending.is_empty(): return
	var packs: Node = game.runtime_packs
	if bedside and Keeps.after_rail(game.story_state) and packs != null and packs.needs_story_pack("novel_greyfen_pell"):
		if has_meta("waiting_for_scene_art"):
			return
		set_meta("waiting_for_scene_art", true)
		game.hud.toast("Downloading this scene…")
		var ready: bool = await packs.ensure_story_pack("novel_greyfen_pell", func() -> bool:
			return is_inside_tree() and not is_queued_for_deletion() and is_instance_valid(game.zone_root) and game.zone_root.is_ancestor_of(self) and game.input_router.is_gameplay_context() and is_instance_valid(game.player) and game.player.global_position.distance_to(global_position) <= 2.5
		)
		remove_meta("waiting_for_scene_art")
		if ready:
			look(game)
		elif is_inside_tree() and is_instance_valid(game.zone_root) and game.zone_root.is_ancestor_of(self):
			game.hud.toast("Pell’s scene could not download. Use the window again to retry.")
		return
	if bedside and Keeps.after_rail(game.story_state):
		if Director.play_landmark_sequence(novel,game,STATION,1,self,[Keeps.shot()],Text.localize(Keeps.TITLE)):
			observing = weakref(novel.get_node("CinematicDirection"))
		else:
			game.hud.toast(Text.localize(Keeps.CAPTION),5.)
		return
	if not is_instance_valid(window) or not window.is_visible_in_tree(): return
	var axis := (window.global_basis.z + window.global_basis.x*.09).slide(Vector3.UP).normalized()
	var shot := {"subject":"part:DrawingAndEyes","framing":"insert","axis":axis,"distance":.59,"interior_eye":^"FoldLaneEye",
		"elevation_degrees":2.0,"include_player":false,"seconds":4.2,"target_height":0.0,"caption":Text.localize(CAPTION)}
	if Director.look_at_landmark(novel,game,STATION,window,shot,Text.localize(TITLE)):
		observing=weakref(novel.get_node("CinematicDirection"))
