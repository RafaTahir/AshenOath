extends SceneTree
## Local visual review only. This boots an isolated world and uses its own
## live actors, transitions and camera in the packaged Compatibility renderer.
var base := OS.get_environment("AO_STUDIO") + "/"
var loader: ResourceFormatLoader
var game
var label:String
var ledger:FileAccess
var recording
var options:=OS.get_cmdline_user_args()
func _initialize() -> void:
	label=options[0]
	if not ProjectSettings.globalize_path("user://").replace("\\","/").to_lower().begins_with(base.to_lower()+"profile/"):
		push_error("Art inspection requires an isolated profile.")
		quit(1)
		return
	ledger=FileAccess.open(base+"logs/"+label+"-district.txt",FileAccess.WRITE)
	for file in DirAccess.get_files_at(base+"native"):
		if file.ends_with(".pck") and file!="index.pck":
			if "without-joinery" in options and file=="masonry.pck":continue
			var directory:="gate/" if "without-joinery" in options and file=="opening.pck" else "native/"
			if not ProjectSettings.load_resource_pack(base+directory+file,false): push_error(file)
	if (label=="original" or "prior" in options) and FileAccess.file_exists(base+"missing.pck"):
		if not ProjectSettings.load_resource_pack(base+"missing.pck",true): push_error("No restored textures")
	if "prior" in options:
		if not ProjectSettings.load_resource_pack(base+"prior.pck",true): push_error("Missing baseline repairs")
	if label!="original" and "prior" not in options and "delivered" not in options:
		if not ProjectSettings.load_resource_pack(base+"studio.pck",true): push_error("No studio.pck")
	loader=load("res://scripts/core/surface_texture_loader.gd").new()
	ResourceLoader.add_resource_format_loader(loader,true)
	call_deferred("run")

func note(value:Variant) -> void:
	ledger.store_line(str(value))
	ledger.flush()

func frames(n:int) -> void:
	for i in n:await process_frame

func shot(name:String) -> void:
	if "heights" in options:return
	await RenderingServer.frame_post_draw
	if recording!=null:recording.sample(name)
	var image:=root.get_texture().get_image()
	if image==null or image.is_empty():
		push_error("No art frame "+name)
		return
	var path:=base+"evidence/"+label+"-"+name+".png"
	image.save_png(path)
	var camera:=root.get_camera_3d()
	note([name,image.get_size(),game.player.global_position,camera.global_position,camera.global_rotation_degrees])
	if name in ["keeper","word","smith_pair","blacksmith"]:
		note(["shot",name,game.camera_rig._dialogue_frame_key,game.camera_rig._dialogue_focus,camera.fov])

func stage(pos:Vector3,yaw:float=0.,pitch:float=-.16) -> void:
	if "tour" in options:
		# The tour takes the stationary player through active combat sites.
		# Each angle starts with the original full health, in this viewer only.
		var vitality:Node=game.player.health_component
		if not vitality.dead and vitality.health<vitality.max_health:
			note(["between angles",vitality.health])
			vitality.heal(vitality.max_health)
	game.player.global_position=pos
	game.player.velocity=Vector3.ZERO
	game.player.reset_physics_interpolation()
	game.camera_rig.yaw=yaw
	game.camera_rig.pitch=pitch
	await frames(24)
	if paused and "tour" in options:
		note(["Interrupted",game.current_zone_id,game.player.health_component.save_state(),game.hud.visible,game.get("game_state"),game.get("current_dialogue"),game.hud.active_menu,game.input_router.get_context(),game.get("paused_by_menu"),game.zone_transition_pending])
		push_error("Stage is paused. Inspect the active story or combat before further photography.")

func run() -> void:
	root.size=Vector2i(960,540)
	var scene:PackedScene=load("res://scenes/main.tscn")
	game=scene.instantiate()
	root.add_child(game)
	await frames(3)
	note("Scene created")
	game.settings.set_quality_preset("quality" if "quality" in options else "balanced")
	# A hidden Windows render may lose application focus between captures.
	# Only this isolated studio profile can disable the menu on that event.
	game.settings.settings["pause_on_focus_loss"]=false
	game.call("_new_game")
	var until:=Time.get_ticks_msec()+245000
	while not game.game_started or game.zone_transition_pending or game.zone_root==null or not is_instance_valid(game.player):
		await process_frame
		if game.has_method("get_system") and game.get("opening_preparation_state")=="failed":
			note("Opening dependencies did not complete")
			push_error("Cannot inspect incomplete region")
			await finish()
			return
		if Time.get_ticks_msec()>until:
			note("World did not publish. "+str(game.opening_startup_metrics))
			push_error("Failed to reach the level viewer")
			await finish()
			return
	note(["Published",game.zone_root.name,game.player.global_position])
	await frames(14)
	await shot("beginning")
	if game.hud!=null:game.hud.visible=false
	game.day_night.set_time(765.)
	await frames(22)
	await shot("arrival")
	if "tour" in options:
		var trip := load(get_script().resource_path.get_base_dir()+"/tour.gd")
		if trip != null and trip.can_instantiate():
			await trip.new().run(self)
		else: push_error("Tour script failed to load")
		await finish()
		return
	if "poses" in options:
		var recorder = load(get_script().resource_path.get_base_dir()+"/kit_pose.gd")
		if recorder == null or not recorder.can_instantiate():
			push_error("Kit study failed to load")
			await finish()
			return
		recording=recorder.new()
		recording.begin(self)
	if "kit" in options:
		var outfitter=load(get_script().resource_path.get_base_dir()+"/road_kit.gd")
		await outfitter.new().study(self)
		if "sparks" not in options and "steps" not in options:
			await finish()
			return
	if "sparks" in options:
		await study_strikes()
		await finish()
		return
	if "steps" in options:
		await movement_study()
		await finish()
		return
	var zone:Node=game.zone_root
	if "terrain" in options:
		trace_paving(zone)
		for c in game.player.find_children("*","MeshInstance3D",true,false):
			if c.name=="GroundedFit" or c.has_meta("prepared_actor_source"):note(["player",c.name,c.global_position])
	for label_name in ["GreyfenShrineStoneArch","GreyfenAuthoredOathstone","VillageAdjoiningLandscape","Causeway","MiraRaisedDryingRack"]:
		var xray=zone.find_child(label_name,true,false)
		if xray is Node3D:note([label_name,xray.global_position, xray.global_transform*xray.get_aabb() if xray is MeshInstance3D else "node"])
	for n in zone.find_children("*","Node3D",true,false):
		if str(n.name) in ["mira_apothecary","MiraRaisedDryingRack","Player","GroundedFit","AnwenCareTable"] or str(n.name).to_lower() in ["anwen","tor","mira","rook","toma","nessa","shrine_pilgrim"] or n.has_meta("prepared_actor_source") or "House_" in str(n.name):
			note([n.name,n.global_position,n.get_meta("prepared_actor_source","")])
	await stage(Vector3(0,0.23,7.8))
	await shot("bridge")
	await stage(Vector3(.3,.21,1.7),.76)
	await shot("west")
	await stage(Vector3(5.25,.21,1.43),-.81)
	await shot("forge")
	await stage(Vector3(3.0,.21,-3.56),-.53)
	await shot("shrine")
	# The director owns the pair's turn and suspension of active work.
	# Calling only the camera leaves Tor facing the anvil. A beat on the
	# same frame would also fall within the deliberate 900 ms shot hold.
	var director = load("res://scripts/dialogue_runtime_coordinator.gd").new()
	var speaker=zone.find_child("sister_anwen",true,false)
	if speaker is Node3D:
		await stage(speaker.global_position+Vector3(-.2,.23,1.55))
		paused=true
		game._set_interactable_label_visible(speaker,false)
		director.stage(speaker,game.player,game.camera_rig,Callable())
		await create_timer(1.07,true).timeout
		await shot("keeper")
		director.refresh_page(game.player,game.camera_rig,{"speaker_id":"anwen","performance":{"framing":"authored_close"}},game.settings)
		await create_timer(.94,true).timeout
		await shot("word")
		if "terrain" in options:
			var cam:=root.get_camera_3d()
			var state:=cam.global_transform
			var before_fov:=cam.fov
			var point:Vector3=speaker.global_position+Vector3(.03,1.24,0)
			cam.global_position=point+Vector3(1.18,.33,1.03)
			cam.look_at(point)
			cam.fov=34.
			await frames(3)
			await shot("hand")
			cam.global_transform=state
			cam.fov=before_fov
		director.release(game.player)
		paused=false
	var house=zone.find_child("DressedVillageHouse_WestLane",true,false) as Node3D
	if house!=null:
		await stage(house.to_global(Vector3(0,.18,-3.1)),3.27,-.08)
		await shot("westdoor")
		await stage(house.to_global(Vector3(.42,.16,-.68)),3.27,-.08)
		await shot("room")
	await stage(Vector3(10.6,.18,-3.7),PI,-.08)
	await shot("works")
	if "terrain" in options:
		var smith:=zone.find_child("blacksmith_tor",true,false) as Node3D
		if is_instance_valid(smith):
			await stage(smith.global_position+Vector3(.36,.2,1.8))
			paused=true
			game._set_interactable_label_visible(smith,false)
			director.stage(smith,game.player,game.camera_rig,Callable())
			await create_timer(1.07,true).timeout
			await shot("smith_pair")
			director.refresh_page(game.player,game.camera_rig,{"speaker_id":"tor","performance":{"framing":"authored_close"}},game.settings)
			await create_timer(.94,true).timeout
			await shot("blacksmith")
			director.release(game.player)
			paused=false
	game.day_night.set_time(1154.)
	await stage(Vector3(0,.23,7.8))
	await shot("dusk")
	await finish()

func movement_study() -> void:
	var player = game.player
	var driver = player.animation_driver
	var router = player.input_source
	var rig:Skeleton3D = driver.get_skeleton()
	var base_pos:Vector3 = player.global_position
	note(["Control",player.can_control,router.is_gameplay_context(),driver.animation_graph.strides,driver.animation_graph.profile.scale,driver.animation_graph.profile.clips.keys()])
	driver.locomotion_step.connect(func(side:StringName):note(["plant",driver.current_state,side,snappedf(driver.animation_graph.gait_phase,0.001),player.locomotion_velocity]))
	player.blade_contact_requested.connect(func(data:Dictionary):note(["blade",data.attack_id,data.heavy,data.contact_phase,data.base,data.tip,data.base.distance_to(data.tip)]))
	game.camera_rig.distance = 4.32
	router.activate_touch()
	for entry in [
		["soft",Vector2(0,-0.29),39,""],["jog",Vector2.UP * 0.76,34,""],["sprint",Vector2.UP,34,"run"],
		["pivot",Vector2.DOWN,6,""],["return",Vector2.DOWN,28,""],["planted",Vector2.ZERO,16,""],
		["lateral",Vector2.LEFT * 0.48,25,"block"],["reverse",Vector2.DOWN * 0.65,29,"block"],["rest",Vector2.ZERO,20,""],
		["hop",Vector2.UP,14,"jump"],["landing",Vector2.ZERO,52,""],["evade",Vector2.RIGHT * 0.58,6,"dodge"],["footing",Vector2.ZERO,20,""],
		["sword",Vector2.ZERO,35,"weapon_sword"],["light",Vector2.ZERO,7,"light_attack"],["recover",Vector2.ZERO,36,""],
		["heavy",Vector2.ZERO,13,"heavy_attack"],["sheathe",Vector2.ZERO,44,""],
		["bow",Vector2.ZERO,42,"weapon_bow"],["aim",Vector2.RIGHT * 0.5,29,"aim_bow"],["relax",Vector2.ZERO,20,""]]:
		var start:Vector3 = player.global_position
		var start_pose:Vector3 = (rig.global_transform * rig.get_bone_global_pose(rig.find_bone("foot_l"))).origin - start
		var peak_landing := 0.0
		var key:String = entry[3]
		if key!="":router.set_virtual_action(key,true)
		for beat in entry[2]:
			router.set_virtual_axes(entry[1],Vector2.ZERO)
			await physics_frame
			peak_landing = maxf(peak_landing,player.landing_compression)
			if beat==2 and key not in ["", "run","block","aim_bow"]:router.set_virtual_action(key,false)
		var end_pose:Vector3 = (rig.global_transform * rig.get_bone_global_pose(rig.find_bone("foot_l"))).origin - player.global_position
		note([entry[0],start.distance_to(player.global_position),player.locomotion_velocity,player.rotation_degrees.y,driver.current_state,driver.animation_graph.active_state,driver.animation_graph.gait_rate,start_pose.distance_to(end_pose),peak_landing,player.weapon_mode])
		await shot(entry[0])
		if key!="":router.set_virtual_action(key,false)
	router.clear_virtual_input()
	note(["motion complete",base_pos])

func study_strikes() -> void:
	var player=game.player
	var router=player.input_source
	var props=load("res://scripts/combat_feedback.gd")
	var combat=game.combat_vfx_coordinator
	router.activate_touch()
	game.camera_rig.distance=4.18
	await stage(Vector3(0,.19,7.8),.19)
	note(["control",paused,player.can_control,game.hud.get("current_screen"),player.weapon_mode])
	if paused:
		push_error("Combat review interrupted before drawing the sword")
		return
	await physics_frame
	if player.weapon_mode!="sword" or player.sword_sheathed:
		router.set_virtual_action("weapon_sword",true)
		for i in 3:await physics_frame
		router.set_virtual_action("weapon_sword",false)
	for i in 120:
		await physics_frame
		if player.is_blade_ready() and not player.equipment_loadout.is_transitioning():break
	note(["blade",player.weapon_mode,player.sword_sheathed,player.is_blade_ready(),router.is_gameplay_context()])
	if not player.is_blade_ready():
		push_error("No blade ready for review")
		return
	# Single-step the sampled attack in the viewer. At low render rates the
	# engine can run several more sword poses between a sample and a photo.
	var steps:=Engine.max_physics_steps_per_frame
	Engine.max_physics_steps_per_frame=1
	var sweep:Dictionary={}
	var observe:=func(data:Dictionary) -> void:
		note(["before",data.contact_phase,data.tip,player.get_blade_world_segment(),player.blade_tip_marker.global_position])
		if data.contact_phase>=.29: # use the last subsample of a multi-sample physics tick
			sweep.merge(data,true)
			paused=true
	player.blade_contact_requested.connect(observe)
	# Feed the edge before the router snapshots this physics frame, well
	# outside any drawing transition. Do not carry input across a pause.
	await physics_frame
	var attack_id:int=player.attack_sequence_id
	router.set_virtual_action("light_attack",true)
	for i in 49:
		await physics_frame
		if i==2 or not sweep.is_empty():router.set_virtual_action("light_attack",false)
		if i<3 or i==11:
			note(["phase",i,attack_id,player.attack_sequence_id,player.attack_anim_time,player.is_blade_ready(),player.can_control,player.equipment_pending_attack,router._action_snapshot.get("light_attack",{})])
		if not sweep.is_empty():break
	player.blade_contact_requested.disconnect(observe)
	note(["attack",paused,player.can_control,game.hud.get("current_screen"),player.weapon_mode])
	note(["contact",sweep.keys()])
	if not sweep.is_empty():
		var end:Vector3=sweep.tip
		var hilt:Vector3=sweep.base
		var edge:Vector3=end.lerp(hilt,.13)
		props.weapon_contact(game.zone_root,hilt,end,edge,false,Color(.98,.74,.35),sweep.get("previous_base",hilt),sweep.get("previous_tip",end))
		combat.surface_contact(game.zone_root,{"point":edge,"direction":Vector3.FORWARD,"normal":Vector3.BACK,"surface":"metal"},false,false)
		props.impact_burst(game.zone_root,edge,false)
		await shot("contact")
		note(["sample",sweep.contact_phase,hilt,end,player.blade_base_marker.global_position,player.blade_tip_marker.global_position,player.get_blade_world_segment(),player.animation_driver.current_state])
		paused=false
		for i in 6:
			await physics_frame
			await RenderingServer.frame_post_draw
			var v:Dictionary=player.get_blade_world_segment()
			note(["published",i,v.tip.distance_to(player.blade_tip_marker.global_position),v.base.distance_to(player.blade_base_marker.global_position)])
	else:push_error("No measured sword contact")
	Engine.max_physics_steps_per_frame=steps
	for i in 61:await physics_frame
	router.set_virtual_action("oathfire_beam",true)
	for i in 154:
		await physics_frame
		if player.beam_charge_time>=.92:break
	note(["cast",player.beam_charge_time,player.beam_cast_state])
	await shot("charge")
	router.set_virtual_action("oathfire_beam",false)
	for i in 67:
		if combat.active_beam_count()>0:break
		await physics_frame
	if combat.active_beam_count()>0:
		await frames(1)
		note(["release",game.get_meta("last_oathfire_cast",{}),player.beam_release_emitted])
		await shot("cast")
	else:push_error("No beam from controller")
	router.clear_virtual_input()
	for i in 85:await physics_frame
	var test_origin:Vector3=player.global_position+Vector3(.34,1.26,-.46)
	for preset:String in ["quiet","economy","bright"]:
		combat.make_oathfire_beam(game.zone_root,test_origin,test_origin+Vector3(4.72,.16,-4.12),.66,preset!="economy",preset=="quiet")
		await create_timer(.129).timeout
		await shot(preset)
		await create_timer(.56).timeout
		note(["released",preset,combat.active_beam_count()])
		if combat.active_beam_count()!=0:push_error("Effect retained: "+preset)
	note(["recovered",player.beam_cast_state,player.weapon_mode,player.can_control])
	if "warning" in options:
		router.clear_virtual_input()
		game.camera_rig.distance=6.8
		await stage(Vector3(0,.18,-10.43))
		await shot("bells")
		await stage(Vector3(0,.18,-14.11))
		await shot("frames")
	if player.beam_charging or not player.can_control:push_error("No control after cast")

func finish() -> void:
	if recording!=null:
		recording.finish()
		recording=null
	paused=false
	if is_instance_valid(game) and game.has_method("prepare_resource_shutdown"):
		var session=load("res://scripts/core/session_handoff.gd")
		var clean:bool=await session.retire(game)
		note(["session retired",clean,game.pending_zone_retirements])
		if not clean:push_error("Region resources did not drain during exit")
	note("Done")
	ledger.close()
	game.queue_free()
	paused=false
	await frames(5)
	ResourceLoader.remove_resource_format_loader(loader)
	quit()

func trace_paving(zone:Node) -> void:
	for piece:MeshInstance3D in zone.find_children("*","MeshInstance3D",true,false):
		if not is_instance_valid(piece.mesh) or not piece.is_visible_in_tree():continue
		var bounds:=piece.global_transform*piece.get_aabb()
		if bounds.position.y>.08 or bounds.end.y<.013 or bounds.position.x>.4 or bounds.end.x<-.35 or bounds.position.z>0. or bounds.end.z< -11.:continue
		note(["possible",zone.get_path_to(piece),piece.mesh.resource_path,bounds])
		for i in piece.mesh.get_surface_count():
			var a:=piece.mesh.surface_get_arrays(i)
			if a.size()<1 or a[0]==null or a[0].size()>45000:continue
			var hits:=0
			var example:Array=[]
			for j in a[0].size():
				var point:Vector3=piece.global_transform*a[0][j]
				if point.y>.085 or point.y<.013 or absf(point.x)>.81 or point.z< -11. or point.z>0.:continue
				hits+=1
				if hits<4:example.append([point, a[3][j] if a[3]!=null else ""])
			if hits>0:
				var mat:=piece.get_active_material(i)
				note([piece.name,piece.mesh.surface_get_name(i),i,hits,mat.albedo_color if mat is StandardMaterial3D else mat,example])
