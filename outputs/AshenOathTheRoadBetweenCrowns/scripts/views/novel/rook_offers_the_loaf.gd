extends RefCounted

const ASK := "rook_ask_about_north_loaf"
const TAKE := "rook_take_north_loaf"
const RECEIPT := "rook_north_loaf_taken"
const ART := "res://assets/narrative_props/greyfen/rook_offers_the_loaf.tscn"
const Direction := preload("res://scripts/views/novel/cinematic_direction.gd")
const DialogueActing := preload("res://scripts/story_performance.gd")
const CAST_ID := "C02_MotionFittedAssembly"
const RESULT := "The loaf is warm against Kael’s palm."
const AIM := "LoafChangingHands"

var model: Node3D
var rook_skin: Node3D
var axes := Transform3D.IDENTITY
var reduced := false
var masked: Dictionary = {}

static func offered(game: Node, rook: Node3D) -> bool:
	if not is_instance_valid(rook) or not is_instance_valid(game.player) or not is_instance_valid(game.zone_root): return false
	if game.current_zone_id!="greyfen" or rook.get("interaction_id")!="rook" or not game.zone_root.is_ancestor_of(rook): return false
	if not rook.is_visible_in_tree() or rook.is_queued_for_deletion() or not rook.is_interaction_enabled(): return false
	if not is_instance_valid(game.story_state) or not is_instance_valid(game.quests) or not game.quests.is_active("main_road_of_crows"): return false
	if game.story_state.get_flag("novel_edition",0)!=1 or game.story_state.get_flag(RECEIPT,false)==true: return false
	if game.zone_transition_pending or game.zone_load_request_pending or game._journey_load_pending() or not game.pending_player_restore.is_empty(): return false
	if game.player.health_component.dead or game._story_has_active_combat() or game.player.global_position.distance_to(rook.global_position)>3.6: return false
	if game.seamless_world!=null and game.seamless_world.discovered_sectors.get("wychwood",false)==true: return false
	if game.progression!=null and game.progression.visited_sectors.get("wychwood",false)==true: return false
	# Older journeys may carry the cart's discoveries without an atlas receipt.
	for id in ["bram","sella","oren","vargan_wire","drag_marks","evidence_ready","fight_ghoulkin"]:
		if game.quests.is_objective_done("main_road_of_crows",id): return false
	if game.quests.is_objective_done("main_road_of_crows","speak_anwen") or int(game.story_state.get_flag("novel_step_boots_and_supper",0))>=1: return true
	if not is_instance_valid(game.hud): return false
	for row: Dictionary in game.hud.text_history.entries:
		var source:=str(row.get("source_id",""))
		if source.begins_with("conversation_topic:rook_carters_sign:") and source.ends_with(":page:3"): return true
	return false

static func choose(game: Node, action: Dictionary) -> void:
	var source := int(action.get("source",0))
	var rook := instance_from_id(source) as Node3D if source>0 else null
	game._resume_game()
	if not offered(game,rook): return
	if str(action.type)==ASK:
		_open.call_deferred(game,rook)
	elif str(action.type)==TAKE:
		_accept.call_deferred(game,rook)

static func _open(game: Node, rook: Node3D) -> void:
	if not offered(game,rook) or not game.input_router.is_gameplay_context(): return
	var pages: Array[Dictionary]=[]
	var words := ["Nessa said you'd paid too much for the stew.", "She didn't.", "No. But I like to imagine a better world."]
	for i in words.size():
		var kael:=i==1
		pages.append({"speaker":"Kael" if kael else "Rook","speaker_id":"player" if kael else "rook",
			"read_only":true,"text":words[i],"text_id":"rook_north_road_loaf:page:"+str(i),"scene_id":"rook_north_road_loaf"})
	var content:={"name":"Bread for the north road","pages":pages,"actions":[
		{"type":TAKE,"label":"Take the warm loaf","source":rook.get_instance_id(),"record_in_history":false},
		{"type":"close","label":"Leave it for now","record_in_history":false}]}
	game._stage_dialogue_moment(rook)
	DialogueActing.begin(rook,game.player,content,game.story_state)
	game.get_tree().paused=true
	game.audio.set_game_paused(true)
	game.hud.show_dialogue(content)

static func _accept(game: Node, rook: Node3D) -> void:
	if not offered(game,rook) or not game.input_router.is_gameplay_context() or not game.player.can_control: return
	# This is a narrative loaf, freely offered. No item grants, meals or coins.
	game.story_state.set_flag(RECEIPT,true)
	game.story_save_pending=true
	game.call_deferred("_persist_story_action")
	var layer: Node = game.zone_root.get_node_or_null("StoryActivities/NovelScenes")
	var detail:=new()
	var shot:={"site_arrangement":detail,"subject":"node:"+AIM,"framing":"insert","target_height":0.,
		"include_player":false,"distance":.47,"elevation_degrees":19.,"seconds":3.35,
		"caption":"Rook lets the loaf go when Kael’s palm takes its weight. The crust is still warm."}
	if not Direction.play_arrangement(layer,game,"rook_north_road_loaf",rook,shot,"Bread for the north road"):
		game.hud.toast(RESULT)

func bind_site(game: Node, rook: Node3D, shot: Dictionary) -> bool:
	if game.current_zone_id!="greyfen" or rook.get("interaction_id")!="rook" or not rook.is_visible_in_tree() or game.story_state.get_flag(RECEIPT,false)!=true: return false
	var rook_body:=rook.find_child(CAST_ID,true,false) as MeshInstance3D
	if rook_body==null or rook_body.mesh==null or not rook_body.is_visible_in_tree() or rook_body.layers==0: return false
	var driver:=rook.find_child("CharacterAnimationDriver",true,false)
	rook_skin=driver.character_root if is_instance_valid(driver) else rook_body.get_parent()
	if not is_instance_valid(rook_skin) or (rook_skin!=rook and not rook.is_ancestor_of(rook_skin)): return false
	if not ResourceLoader.exists(ART,"PackedScene"): return false
	var scene:=load(ART) as PackedScene
	if scene==null: return false
	model=scene.instantiate() as Node3D
	if model==null: return false
	for id in ["RooksHand","KaelsHand","NessasLoaf"]:
		var item:=model.get_node_or_null(NodePath(id)) as MeshInstance3D
		if item==null or item.mesh==null:
			model.free()
			model=null
			return false
	var across: Vector3=(game.player.global_position-rook.global_position).slide(Vector3.UP).normalized()
	if across.is_zero_approx(): across=Vector3.RIGHT
	var toward:=across.cross(Vector3.UP).normalized()
	var center:=rook.global_position.lerp(game.player.global_position,.50)+Vector3.UP*1.025
	axes=Transform3D(Basis(across,Vector3.UP,toward),center)
	shot.axis=toward
	var screen: Vector2=game.get_viewport().get_visible_rect().size
	if screen.y>0.: shot.distance=minf(.47,.86/maxf(1.,screen.x/screen.y))
	var preferences: Node=game.input_router.settings_manager
	reduced=is_instance_valid(preferences) and bool(preferences.settings.get("reduced_motion",false))
	return true

func dress(stage: Node3D) -> void:
	stage.add_child(model)
	model.global_transform=axes
	var aim:=Marker3D.new()
	aim.name=AIM
	model.add_child(aim)
	aim.position=Vector3(.012,.043,0.)
	var giver:=model.get_node("RooksHand") as MeshInstance3D
	var receiver:=model.get_node("KaelsHand") as MeshInstance3D
	var loaf:=model.get_node("NessasLoaf") as MeshInstance3D
	# Only the framed native close-up substitutes for the far player's
	# usual hands. His actual character, items and interaction stay in place.
	for mesh: Node in rook_skin.find_children("*","GeometryInstance3D",true,false):
		var visual:=mesh as GeometryInstance3D
		if visual.layers==0: continue
		masked[weakref(visual)]=visual.layers
		visual.layers=0
	if rook_skin is GeometryInstance3D and rook_skin.layers!=0:
		masked[weakref(rook_skin)]=rook_skin.layers
		rook_skin.layers=0
	stage.tree_exiting.connect(_unmask,CONNECT_ONE_SHOT)
	if reduced:
		_transfer(.82,giver,receiver,loaf)
		return
	_transfer(0.,giver,receiver,loaf)
	stage.create_tween().tween_method(_transfer.bind(giver,receiver,loaf),0.,1.,3.14)

func _transfer(t: float, giver: MeshInstance3D, receiver: MeshInstance3D, loaf: MeshInstance3D) -> void:
	# First Rook's bare hand and the loaf arrive as one. Kael's open glove
	# comes up underneath; both sampled surfaces bear the bread together.
	var offer:=smoothstep(.025,.38,t)
	var catch_up:=smoothstep(.12,.46,t)
	var let_go:=smoothstep(.53,.81,t)
	var away:=smoothstep(.61,.95,t)
	var settle := smoothstep(.39,.54,t)*(1.-smoothstep(.61,.81,t))
	var gift:=Vector3(-.079*(1.-offer),-.009*(1.-offer)-.006*settle,0.)
	var taken:=Vector3(.082*away,.023*away,.012*away)
	giver.position=gift+Vector3(-.112,-.045,-.034)*let_go
	giver.set_blend_shape_value(0,let_go)
	receiver.position=gift+Vector3(.106,-.052,.053)*(1.-catch_up)+taken
	receiver.set_blend_shape_value(0,1.-catch_up)
	loaf.position=gift+taken

func _unmask() -> void:
	for ref: WeakRef in masked:
		var visual:=ref.get_ref() as GeometryInstance3D
		if is_instance_valid(visual) and visual.layers==0: visual.layers=int(masked[ref])
	masked.clear()
