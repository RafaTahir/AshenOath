extends "res://scripts/interactable.gd"

const Director = preload("res://scripts/views/novel/cinematic_direction.gd")
const Road = preload("res://scripts/views/novel/sella_in_the_bracken.gd")
const Hand = preload("res://scripts/views/novel/kael_lays_brams_stone.gd")
const Text = preload("res://scripts/source_text.gd")
const ART := "res://assets/narrative_props/wychwood/stone_beside_bram.tscn"
const KEY := "brams_roadside_stone"
const RECEIPT := "bram_roadside_stone_laid"
const LAY := "Lay a stone beside Bram"
const LOOK := "Look at the stone beside Bram"
const WORDS := "A flat riverstone rests in the mud beside Bram’s temple."
const TITLE := "A stone beside Bram"
const QUEST := "main_road_of_crows"

var state: Node
var quests: Node
var zone: Node3D
var body: MeshInstance3D
var stone: MeshInstance3D
var temple := Vector3.ZERO
var outside := Vector3.ZERO
var placed := false
var running: WeakRef

static func install(context: ZoneBuildContext, bram: MeshInstance3D) -> void:
	if bram==null or bram.mesh==null or not bram.mesh.has_meta("carter_head") or bram.has_node(NodePath(KEY)): return
	var site:=new()
	site.setup(KEY,"field_observation",LAY)
	site.body=bram
	site.state=context.story_state
	site.quests=context.quests
	site.zone=context.zone_root
	site.visible=false
	site.set_interaction_enabled(false)
	site.build_collision(.86)
	bram.add_child(site)
	context.construction_host()._connect_interactable(site)
	site.state.changed.connect(site.refresh)
	site.quests.changed.connect(site.refresh)
	bram.visibility_changed.connect(site.refresh)
	site.tree_entered.connect(site.refresh,CONNECT_DEFERRED)
	site.call_deferred("refresh")

func _can_lay() -> bool:
	return Road.on_the_road(state,quests) and (quests.is_objective_done(QUEST,"bram") or state.get_flag("road_evidence_bram",false)==true)

func refresh() -> void:
	if not is_inside_tree() or not is_instance_valid(body): return
	placed=state.get_flag(RECEIPT,false)==true
	var eligible: bool=state.get_flag("novel_edition",0)==1 and body.is_visible_in_tree() and body.layers!=0 \
		and state.get_flag("novel_oren_buried",false)!=true and state.get_flag("novel_done_willow_frame",false)!=true \
		and (placed or _can_lay())
	if eligible and stone==null: _fit_stone()
	eligible=eligible and is_instance_valid(stone)
	if is_instance_valid(stone): stone.visible=eligible and placed
	prompt=LOOK if placed else LAY
	display_name=Text.localize("The stone beside Bram" if placed else "Bram beside the cart")
	visible=eligible
	set_interaction_enabled(eligible)
	if not eligible and running!=null:
		var film:=running.get_ref() as Director
		running=null
		if film!=null and not film.is_queued_for_deletion(): film.skip()

func get_context_prompt() -> String:
	return Text.localize(prompt)

func get_prompt_model() -> Dictionary:
	var model:=super.get_prompt_model()
	model.verb=Text.localize("Look at" if placed else "Lay")
	model.subject=Text.localize("the stone beside Bram" if placed else "a stone beside Bram")
	return model

func _fit_stone() -> void:
	if not ResourceLoader.exists(ART,"PackedScene"): return
	var scene:=load(ART) as PackedScene
	if scene==null: return
	var item:=scene.instantiate() as MeshInstance3D
	if item==null: return
	var mesh:=item.mesh
	if mesh==null or not mesh.has_meta("ground_xz") or not mesh.has_meta("bram_temple"):
		item.free()
		return
	var xz: Vector2=mesh.get_meta("ground_xz")
	var spot:=body.to_global(Vector3(xz.x,0.,xz.y))
	var ground:=_road_surface(spot)
	if not ground.is_finite():
		item.free()
		return
	temple=mesh.get_meta("bram_temple")
	outside=mesh.get_meta("approach")
	global_position=ground
	set_meta("interaction_reach",1.35)
	stone=item
	add_child(stone)
	stone.transform=Transform3D(Basis(Vector3.UP,.43),Vector3.ZERO)
	for mark_name: String in ["HeadAndStone","RoadsideEye"]:
		var mark:=Marker3D.new()
		mark.name=mark_name
		add_child(mark)

# The collision box ends at y=0. Read the visible integrated ground/road
# triangles once; a shallow layer of road mud may sit above that box.
func _road_surface(spot: Vector3) -> Vector3:
	var visuals:=zone.find_children("WychwoodIntegratedGround_*","MeshInstance3D",true,false)
	visuals.append_array(zone.find_children("MudRoad*","MeshInstance3D",true,false))
	var best: Vector3=Vector3.INF
	for item in visuals:
		var ground:=item as MeshInstance3D
		if ground==null or ground.mesh==null or not ground.is_visible_in_tree(): continue
		var here:=ground.to_local(spot)
		var box:=ground.get_aabb().grow(.001)
		if here.x<box.position.x or here.x>box.end.x or here.z<box.position.z or here.z>box.end.z: continue
		var start:=ground.to_local(spot+Vector3.UP*.4)
		var end:=ground.to_local(spot-Vector3.UP*.4)
		for index in ground.mesh.get_surface_count():
			var a:=ground.mesh.surface_get_arrays(index)
			var vertices: PackedVector3Array=a[Mesh.ARRAY_VERTEX]
			var ids: PackedInt32Array=a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
			var count:=ids.size() if not ids.is_empty() else vertices.size()
			for j in range(0,count,3):
				var ia:=j if ids.is_empty() else ids[j]
				var ib:=j+1 if ids.is_empty() else ids[j+1]
				var ic:=j+2 if ids.is_empty() else ids[j+2]
				var hit: Variant=Geometry3D.segment_intersects_triangle(start,end,vertices[ia],vertices[ib],vertices[ic])
				if hit is Vector3:
					var p:=ground.to_global(hit)
					if not best.is_finite() or p.y>best.y: best=p
	return best

func look(game: Node) -> void:
	if not is_interaction_enabled() or not is_instance_valid(game.player) or game.zone_root!=zone or game.current_zone_id!="wychwood": return
	if not body.is_visible_in_tree() or stone==null or game.player.global_position.distance_squared_to(global_position)>2.30: return
	if not game.input_router.is_gameplay_context() or game._story_has_active_combat() or game.hud._gameplay_surface_blocked() or game.get_tree().paused: return
	if game.story_action_in_progress or game.zone_transition_pending or game.zone_load_request_pending or not game.pending_player_restore.is_empty() or game._journey_load_pending() or game.player.transition_locked or game.player.health_component.dead: return
	var layer: Node=zone.get_node_or_null("StoryActivities/NovelScenes")
	if layer==null or not layer.pending.is_empty() or layer.has_node("CinematicDirection"): return
	var first: bool=state.get_flag(RECEIPT,false)!=true
	if first:
		if not _can_lay(): return
		# Use is the deliberate placement. Skip, an incoming threat and
		# loading a later save never have to finish a second transaction.
		state.set_flag(RECEIPT,true)
		game.story_save_pending=true
		game.call_deferred("_persist_story_action")
		refresh()
	if not stone.is_visible_in_tree(): return
	var settings: Node=game.input_router.settings_manager
	var reduced: bool=is_instance_valid(settings) and settings.settings.get("reduced_motion",false)
	var pose: Hand=Hand.prepare(game,stone) if first and not reduced else null
	var camera_mark:=get_node("RoadsideEye") as Marker3D
	var focus:=get_node("HeadAndStone") as Marker3D
	var outward: Vector3=(body.global_basis*outside).slide(Vector3.UP).normalized()
	var side:=outward.cross(Vector3.UP)
	if (game.player.global_position-global_position).dot(side)>0.: side=-side
	var view:=(outward*.56+side*.82).normalized()
	focus.global_position=(global_position+Vector3.UP*.035).lerp(body.to_global(temple),.45)
	var screen: Vector2=game.get_viewport().get_visible_rect().size
	var distance:=.72 if screen.x>=screen.y else .89
	camera_mark.global_position=focus.global_position+view*distance+Vector3.UP*.44
	var words:=WORDS if pose==null else "Kael lowers a flat stone beside Bram’s head. He opens his fingers and leaves it there."
	var shot:={"subject":"part:HeadAndStone","interior_eye":^"RoadsideEye","framing":"insert",
		"include_player":pose!=null,"target_height":0.,"seconds":3.35,"caption":Text.localize(words)}
	if Director.play_landmark_sequence(layer,game,KEY,0 if first else 1,self,[shot],Text.localize(TITLE)):
		var film:=layer.get_node("CinematicDirection") as Director
		running=weakref(film)
		if pose!=null: pose.start(film,film.get_node("CinematicStage") as Node3D)
	else:
		if pose!=null: pose.free()
		if first: game.hud.toast(Text.localize(WORDS),4.)
