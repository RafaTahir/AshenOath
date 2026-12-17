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
			if not ProjectSettings.load_resource_pack(base+"native/"+file,false): push_error(file)
	if label=="original" and FileAccess.file_exists(base+"missing.pck"):
		if not ProjectSettings.load_resource_pack(base+"missing.pck",true): push_error("No restored textures")
	if label!="original":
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
	game.player.global_position=pos
	game.player.velocity=Vector3.ZERO
	game.player.reset_physics_interpolation()
	game.camera_rig.yaw=yaw
	game.camera_rig.pitch=pitch
	await frames(24)

func run() -> void:
	root.size=Vector2i(960,540)
	var scene:PackedScene=load("res://scenes/main.tscn")
	game=scene.instantiate()
	root.add_child(game)
	await frames(3)
	note("Scene created")
	game.settings.set_quality_preset("balanced")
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
	var zone:Node=game.zone_root
	for n in zone.find_children("*","Node3D",true,false):
		if str(n.name).to_lower() in ["anwen","tor","mira","rook","toma","nessa","shrine_pilgrim"] or n.has_meta("prepared_actor_source") or "House_" in str(n.name):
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
		game.camera_rig.frame_dialogue_target(speaker)
		await frames(16)
		await shot("keeper")
		game.camera_rig.release_dialogue_frame()
	game.day_night.set_time(1102.)
	await stage(Vector3(0,.23,7.8))
	await shot("dusk")
	await finish()

func finish() -> void:
	note("Done")
	ledger.close()
	paused=false
	game.queue_free()
	await frames(5)
	ResourceLoader.remove_resource_format_loader(loader)
	quit()
