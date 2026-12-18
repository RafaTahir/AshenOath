extends SceneTree
## Local visual review only. This boots an isolated world and uses its own
## live actors, transitions and camera in the packaged Compatibility renderer.
var base := OS.get_environment("AO_STUDIO") + "/"
var loader: ResourceFormatLoader
var game
var label:String
var ledger:FileAccess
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
	if label!="original" and "prior" not in options:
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
	var image:=root.get_texture().get_image()
	if image==null or image.is_empty():
		push_error("No art frame "+name)
		return
	var path:=base+"evidence/"+label+"-"+name+".png"
	image.save_png(path)
	var camera:=root.get_camera_3d()
	note([name,image.get_size(),game.player.global_position,camera.global_position,camera.global_rotation_degrees])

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
		note(["Interrupted",game.current_zone_id,game.player.health_component.save_state(),game.hud.visible,game.get("game_state"),game.get("current_dialogue"),game.hud.get("current_screen")])
		push_error("Stage is paused. Inspect the active story or combat before further photography.")

func run() -> void:
	root.size=Vector2i(960,540)
	var scene:PackedScene=load("res://scenes/main.tscn")
	game=scene.instantiate()
	root.add_child(game)
	await frames(3)
	note("Scene created")
	game.settings.set_quality_preset("quality" if "quality" in options else "balanced")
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
	var speaker=zone.find_child("sister_anwen_human",true,false)
	if speaker is Node3D:
		await stage(speaker.global_position+Vector3(-.2,.23,1.55))
		paused=true
		game.camera_rig.frame_dialogue_target(speaker)
		await create_timer(.77,true).timeout
		await shot("keeper")
		game.camera_rig.frame_dialogue_beat(speaker,"anwen","authored_close")
		await create_timer(.94,true).timeout
		await shot("word")
		if "terrain" in options:
			var cam:=root.get_camera_3d()
			var state:=cam.global_transform
			var point:Vector3=speaker.global_position+Vector3(.03,1.24,0)
			cam.global_position=point+Vector3(1.18,.33,1.03)
			cam.look_at(point)
			cam.fov=34.
			await frames(3)
			await shot("hand")
			cam.global_transform=state
			cam.fov=51.
		game.camera_rig.release_dialogue_frame()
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
			game.camera_rig.frame_dialogue_target(smith)
			game.camera_rig.frame_dialogue_beat(smith,"tor","authored_close")
			await create_timer(1.01,true).timeout
			await shot("blacksmith")
			game.camera_rig.release_dialogue_frame()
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

func finish() -> void:
	note("Done")
	ledger.close()
	paused=false
	game.queue_free()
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
