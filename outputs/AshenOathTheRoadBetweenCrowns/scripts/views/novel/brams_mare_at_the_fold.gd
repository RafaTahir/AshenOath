extends "res://scripts/interactable.gd"
## The mare Rook and Tor led south stays inside the north fence at Toma's fold.
const SCENE := "res://assets/narrative_props/greyfen/brams_cart_mare.tscn"
const ID := "brams_cart_mare"
const REST := &"FoldRest"
const FOLD := Vector3(12.23,0,-12.56)

var host: Node
var yard: Node3D
var mare: Node3D
var animation: AnimationPlayer
var muzzle: Node3D
var shoulder: Node3D
var leg: Node3D
var head_frame: Marker3D
var wrap: MeshInstance3D
var parted_hair: MeshInstance3D
var hair_focus: Marker3D
var quiet_time := 0.
var noticed := false
var still := false
var sample_in := 0.

static func install(context: ZoneBuildContext) -> void:
	if context.get_story_flag("novel_edition",0)!=1 or context.zone_root.has_node(ID): return
	var field := new()
	field.setup(ID,"story_activity","Visit Bram’s mare")
	field.display_name="Bram’s mare"
	field.state_label="Stand quietly beside the mare"
	field.position=FOLD
	field.rotation.y=deg_to_rad(-40.)
	field.host=context.construction_host().coordinator
	field.yard=context.zone_root
	field.build_collision(1.45)
	context.zone_root.add_child(field)
	field.set_interaction_enabled(false)
	context.construction_host()._connect_interactable(field)

func _physics_process(delta: float) -> void:
	sample_in-=delta
	if sample_in>0.: return
	var elapsed := .16-sample_in
	sample_in=.16
	if not is_instance_valid(host) or yard!=host.zone_root or not is_visible_in_tree() or not is_instance_valid(host.player): return
	var distance: float=host.player.global_position.distance_to(global_position)
	if mare==null:
		# The fold is off the opening road. Load its native figure as Kael
		# crosses the bridge instead of making Greyfen's first frame wait.
		if distance>16. or not _mount(): return
	_sync_motion_setting()
	_sync_foreleg()
	if distance>4.8:
		quiet_time=0.
		noticed=false
		return
	if noticed or still or host.get_tree().paused or not host.player.can_control or not is_instance_valid(host.input_router): return
	if distance>2.85 or host.player.get_real_velocity().length_squared()>.09 or not host.input_router.is_gameplay_context():
		quiet_time=0.
		return
	quiet_time+=minf(elapsed,.25)
	if quiet_time>=.85: _listen()

func _mount() -> bool:
	if host.runtime_packs != null and not host.runtime_packs.square_art_ready(): return false
	if not ResourceLoader.exists(SCENE,"PackedScene"): return false
	var packed := load(SCENE) as PackedScene
	if packed==null: return false
	mare=packed.instantiate() as Node3D
	add_child(mare)
	animation=mare.find_child("AnimationPlayer",true,false) as AnimationPlayer
	muzzle=mare.find_child("Muzzle",true,false) as Node3D
	shoulder=mare.find_child("NearShoulder",true,false) as Node3D
	leg=mare.find_child("DressedLeg",true,false) as Node3D
	wrap=mare.find_child("LegWrap",true,false) as MeshInstance3D
	parted_hair=mare.get_node_or_null("PartedForelegHair") as MeshInstance3D
	_fit_foreleg()
	_sync_foreleg()
	if muzzle!=null and shoulder!=null:
		head_frame=Marker3D.new()
		head_frame.name="HeadFrame"
		mare.add_child(head_frame)
	if is_instance_valid(shoulder):
		set_meta("interaction_anchor",to_local(shoulder.global_position))
	# Only the chest takes up space inside the paddock. The lane between
	# Toma, the sheepfold clue, and the feeding pan stays walkable.
	var chest := StaticBody3D.new()
	chest.name="MareChest"
	chest.collision_layer=1
	chest.collision_mask=0
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius=.30
	capsule.height=1.34
	shape.shape=capsule
	shape.position=Vector3(0,.94,0)
	shape.rotation.x=PI*.5
	chest.add_child(shape)
	add_child(chest)
	if animation!=null:
		animation.animation_finished.connect(_finished)
		_rest()
	set_interaction_enabled(is_instance_valid(muzzle) and is_instance_valid(shoulder))
	return true

func _fit_foreleg() -> void:
	if parted_hair==null or parted_hair.mesh==null or wrap==null or wrap.skin==null: return
	var rig := wrap.get_node_or_null(wrap.skeleton) as Skeleton3D
	if rig==null: return
	parted_hair.skin=wrap.skin
	parted_hair.skeleton=parted_hair.get_path_to(rig)
	parted_hair.custom_aabb=wrap.custom_aabb
	var bone := StringName(parted_hair.mesh.get_meta("nap_bone"))
	var target: Vector3 = parted_hair.mesh.get_meta("nap_centre")
	for i in wrap.skin.get_bind_count():
		if wrap.skin.get_bind_name(i)!=bone: continue
		var socket := BoneAttachment3D.new()
		socket.name="FormerLinenSeat"
		socket.bone_name=bone
		rig.add_child(socket)
		hair_focus=Marker3D.new()
		hair_focus.name="PartedBayHair"
		hair_focus.position=wrap.skin.get_bind_pose(i)*target
		socket.add_child(hair_focus)
		break

func _sync_foreleg() -> void:
	var dressed: bool=not host.quests.is_completed("main_road_of_crows")
	if wrap!=null: wrap.visible=dressed
	if parted_hair!=null: parted_hair.visible=not dressed and hair_focus!=null

func _sync_motion_setting() -> void:
	var settings: Node=host.input_router.settings_manager if is_instance_valid(host.input_router) else null
	var reduced: bool=settings!=null and bool(settings.settings.get("reduced_motion",false))
	if reduced!=still:
		still=reduced
		_rest()

func _rest() -> void:
	if animation==null or not animation.has_animation(REST): return
	animation.play(REST,.14 if not still else 0.)
	if still:
		animation.seek(0.,true)
		animation.pause()

func _finished(clip: StringName) -> void:
	if clip in [&"ListenLeft",&"ListenRight"]: _rest()

func _listen() -> void:
	noticed=true
	if still or animation==null: return
	var clip := &"ListenLeft" if to_local(host.player.global_position).x>=0. else &"ListenRight"
	if animation.has_animation(clip): animation.play(clip,.18)

func visit(game: Node) -> void:
	if game!=host or game.zone_root!=yard or not is_interaction_enabled() or not is_instance_valid(muzzle) or not is_instance_valid(shoulder): return
	if game.player.global_position.distance_to(global_position)>3.6: return
	var side := 1. if to_local(game.player.global_position).x>=0. else -1.
	var axis := global_basis*Vector3(side*.82,0,.57)
	# Compose across the muzzle and the working shoulder so a still player
	# can see both the white hairs under her lip and the ear that follows him.
	head_frame.global_position=muzzle.global_position.lerp(shoulder.global_position,.36)+Vector3.UP*.19
	var gaze := {"subject":"part:"+str(mare.get_path_to(head_frame)), "framing":"reaction","include_player":false,
		"target_height":0., "axis":axis, "distance":2.38, "seconds":3.6,
		"caption":"Bram’s mare stands with her nose toward the village. The short hairs under her lip have gone grey."}
	var shots: Array = [gaze]
	_sync_motion_setting()
	_sync_foreleg()
	if leg!=null and wrap!=null and wrap.visible:
		shots.append({"subject":"part:"+str(mare.get_path_to(leg)), "framing":"insert", "include_player":false,
			"target_height":.015,"axis":global_basis*Vector3(.82,0,.57),"distance":.81,
			"elevation_degrees":15.,"seconds":2.4, "caption":"The cloth around her lower leg has been tied clear of the hoof."})
	elif hair_focus!=null and parted_hair.is_visible_in_tree():
		var aftercare := {"subject":"part:"+str(mare.get_path_to(hair_focus)), "framing":"insert", "include_player":false,
			"target_height":0., "axis":global_basis*Vector3(.88,0,.48), "distance":.49,
			"elevation_degrees":12., "seconds":3.5, "history_index":2,
			"caption":"The linen is gone. A patch of bay hair lies flat on either side of the place it covered."}
		# On the return visit the changed foreleg can be read in one held
		# close-up, even on a small display with camera motion disabled.
		if still: shots=[aftercare]
		else: shots.append(aftercare)
	if preload("res://scripts/views/novel/cinematic_direction.gd").play_landmark_sequence(self,game,ID,0,mare,shots,"Bram’s mare"):
		if not noticed or (animation!=null and animation.current_animation==REST): _listen()
