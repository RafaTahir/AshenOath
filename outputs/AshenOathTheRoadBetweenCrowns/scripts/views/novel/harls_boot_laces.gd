extends "res://scripts/interactable.gd"

const SCENE := "res://assets/narrative_props/greyfen/harls_boot_laces.tscn"
const ID := "harls_boot_laces"
const Director = preload("res://scripts/views/novel/cinematic_direction.gd")
var state: Node
var laces: MeshInstance3D

static func install(context: ZoneBuildContext, grave: Node3D, ordinary_position: Vector3) -> void:
	if context.get_story_flag("novel_edition",0)!=1 or context.zone_root.has_node(ID): return
	if not ResourceLoader.exists(SCENE,"PackedScene"): return
	var packed := load(SCENE) as PackedScene
	if packed==null: return
	var mesh := packed.instantiate() as MeshInstance3D
	if mesh==null or mesh.mesh==null or not mesh.mesh.has_meta("laces"):
		if mesh!=null: mesh.free()
		return
	var spot:=new()
	spot.setup(ID,"story_activity","Examine the laces on Harl’s grave")
	spot.display_name="Harl’s boot laces"
	spot.state_label="Look at the laces"
	# The main clue can be removed after inspection. The stone still stands
	# at the same court position when that player comes back to see Elna.
	spot.position=grave.position if is_instance_valid(grave) else context.construction_host().river_safe_position(ordinary_position,.8)
	spot.state=context.story_state
	spot.laces=mesh
	spot.build_collision(.94)
	context.add_node(spot)
	spot.add_child(mesh)
	mesh.position.y=.048
	mesh.visibility_range_end=16.
	var focus:=Marker3D.new()
	focus.name="LacedStone"
	focus.position=mesh.mesh.get_meta("laces")
	mesh.add_child(focus)
	spot.set_meta("interaction_anchor",mesh.position+focus.position)
	context.construction_host()._connect_interactable(spot)
	spot._refresh()
	spot.state.state_changed.connect(spot._evidence_changed)

func _evidence_changed(changes: Dictionary) -> void:
	if changes.has("*") or changes.has("evidence"): _refresh()

func _refresh() -> void:
	set_interaction_enabled(state.has_evidence("grave_harl"))

func look(game: Node) -> void:
	if not is_interaction_enabled() or game.current_zone_id!="greyfen" or not game.zone_root.is_ancestor_of(self): return
	if not state.has_evidence("grave_harl") or not is_instance_valid(game.player) or game.player.global_position.distance_to(global_position)>2.8: return
	if game.hud._gameplay_surface_blocked() or game.story_action_in_progress: return
	var layer: Node = game.zone_root.get_node_or_null("StoryActivities/NovelScenes")
	if layer==null or not layer.pending.is_empty(): return
	var packs: Node = game.runtime_packs
	if packs != null and packs.needs_story_pack("novel_greyfen_elna"):
		if has_meta("waiting_for_scene_art"):
			return
		set_meta("waiting_for_scene_art", true)
		game.hud.toast("Downloading this scene…")
		var ready: bool = await packs.ensure_story_pack("novel_greyfen_elna", func() -> bool:
			return is_inside_tree() and not is_queued_for_deletion() and is_instance_valid(game.zone_root) and game.zone_root.is_ancestor_of(self) and game.input_router.is_gameplay_context() and is_instance_valid(game.player) and game.player.global_position.distance_to(global_position) <= 2.8
		)
		remove_meta("waiting_for_scene_art")
		if ready:
			look(game)
		elif is_inside_tree() and is_instance_valid(game.zone_root) and game.zone_root.is_ancestor_of(self):
			game.hud.toast("Elna’s scene could not download. Use the laces again to retry.")
		return
	if preload("res://scripts/views/novel/elna_tends_harls_herbs.gd").remember(layer,game,laces): return
	var shot:={"subject":"part:LacedStone","framing":"insert","target_height":0.,
		"axis":Vector3(.33,0,1.),"include_player":false,"elevation_degrees":48.,
		"distance":.65,"seconds":3.6,
		"caption":"Two boot laces lie across Harl’s stone. The braid is pale where it rubbed through the eyelets. Winter herbs grow around the edge."}
	Director.look_at_landmark(layer,game,ID,laces,shot,"Harl’s boot laces")
