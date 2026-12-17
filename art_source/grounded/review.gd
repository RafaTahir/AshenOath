extends SceneTree
## Isolated contact sheets from the prepared scenes. Start through studio.py.
var base := OS.get_environment("AO_STUDIO") + "/"
var loader: ResourceFormatLoader
var index := {}
var viewport: SubViewport
var eye: Camera3D
var wardrobe
var rendering := ""
const PEOPLE := ["player_kael","anwen","rook","mira","tor","elna","toma","senn","edric","vale","merrow","nessa","nera"]
func _initialize() -> void:
	for file in DirAccess.get_files_at(base+"native"):
		if file.ends_with(".pck") and file != "index.pck":
			if not ProjectSettings.load_resource_pack(base+"native/"+file,false): push_error(file)
	var opts := OS.get_cmdline_user_args()
	rendering = opts[0]
	if rendering != "original" and FileAccess.file_exists(base+"studio.pck"):
		if not ProjectSettings.load_resource_pack(base+"studio.pck",true): push_error("studio overlay missing")
	loader = load("res://scripts/core/surface_texture_loader.gd").new()
	ResourceLoader.add_resource_format_loader(loader,true)
	call_deferred("inspect",opts)

func setup() -> void:
	viewport=SubViewport.new()
	viewport.size=Vector2i(340,440)
	viewport.own_world_3d=true
	viewport.msaa_3d=Viewport.MSAA_4X
	viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	eye=Camera3D.new()
	eye.projection=Camera3D.PROJECTION_ORTHOGONAL
	viewport.add_child(eye)
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("626363")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("e2e8ee")
	env.ambient_light_energy=0.48
	eye.environment=env
	var key:=DirectionalLight3D.new()
	key.light_color=Color("ffefdc")
	key.light_energy=1.3
	key.rotation_degrees=Vector3(-32,-35,0)
	viewport.add_child(key)
	var edge:=DirectionalLight3D.new()
	edge.light_color=Color("dfe8ff")
	edge.light_energy=1.0
	edge.rotation_degrees=Vector3(-30,137,0)
	viewport.add_child(edge)

func inspect(opts: PackedStringArray) -> void:
	setup()
	var rows:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	for r in rows.values():
		index[str(r.source).get_file().left(3)]=r
	wardrobe=load("res://scripts/story_wardrobe.gd")
	for j in range(1,opts.size()):
		var id:=str(opts[j])
		var role:=str(index[id].role)
		if not id.begins_with("M"):
			role=PEOPLE[0 if id=="P01" else int(id.right(2))]
		await shoot(id,role,index[id])
	viewport.free()
	ResourceLoader.remove_resource_format_loader(loader)
	quit()

func shoot(id:String, role:String, entry:Dictionary) -> void:
	var actor:Node3D=load(entry.path).instantiate()
	viewport.add_child(actor)
	var human:=not id.begins_with("M")
	if rendering != "original":
		var fitter:Script=load(OS.get_environment("AO_PROJECT")+"/scripts/views/grounded_fit.gd")
		fitter.attach(actor,entry.source)
	if human: wardrobe.attach(actor,role)
	var ext:=AABB()
	var start:=true
	for mesh in actor.find_children("*","MeshInstance3D",true,false):
		if mesh.mesh==null or not mesh.visible: continue
		var bounds:AABB=mesh.global_transform*mesh.get_aabb()
		ext=bounds if start else ext.merge(bounds)
		start=false
	var center:=ext.get_center()
	var h:=ext.size.y
	var frame:=maxf(h*1.13,maxf(ext.size.z,ext.size.x)*1.36)
	var img=Image.create(viewport.size.x*4,viewport.size.y*2,false,Image.FORMAT_RGB8)
	var rot=[0,0.66,1.49,PI,0,0.87,0.21,2.6]
	var actors:=actor.find_children("*","AnimationPlayer",true,false)
	var player:AnimationPlayer=actors[0] if actors.size() else null
	for i in 8:
		if i==6 and player:
			var clips=player.get_animation_list()
			for seek in ["walk","run","move","fly","swim","idle"]:
				for clip in clips:
					if str(clip).to_lower().ends_with(seek):
						player.play(clip)
						player.advance(0.0)
						player.pause()
						break
				if player.assigned_animation!="":break
		if i>=6 and player and player.assigned_animation!="":
			player.seek(player.get_animation(player.assigned_animation).length*(0.28 if i==6 else 0.78),true)
		actor.rotation.y=rot[i]
		var basis:=Basis(Vector3.UP,float(rot[i]))
		eye.size=frame
		eye.position=basis*center+Vector3(0,0,6.0+2*frame)
		if human:
			eye.size=0.452 if i<4 else 2.14
			eye.position=Vector3(0,ext.end.y-0.195 if i<4 else 0.88,4)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var shot=viewport.get_texture().get_image()
		shot.convert(Image.FORMAT_RGB8)
		img.blit_rect(shot,Rect2i(Vector2i.ZERO,viewport.size),Vector2i(i%4,i/4)*viewport.size)
	print(id," ",ext," ",player.assigned_animation if player else "No motion")
	img.save_png(base+"evidence/"+rendering+"-"+id+".png")
	actor.free()
