extends SceneTree
## Isolated contact sheets from the prepared scenes. Start through studio.py.
var base := OS.get_environment("AO_STUDIO") + "/"
var loader: ResourceFormatLoader
var index := {}
var viewport: SubViewport
var eye: Camera3D
var portrait_bounds:AABB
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
		if rendering.begins_with("motion"):
			var inspector = load(get_script().resource_path.get_base_dir()+"/performance.gd")
			if not inspector or not inspector.can_instantiate(): quit(1);return
			await inspector.new().inspect(self,id,role,index[id])
		else:
			await shoot(id,role,index[id])
	load("res://scripts/views/monster_material_view.gd").clear_material_cache()
	load("res://scripts/views/creature_contours.gd").clear()
	viewport.free()
	ResourceLoader.remove_resource_format_loader(loader)
	quit()

func shoot(id:String, role:String, entry:Dictionary) -> void:
	var actor:Node3D=load(entry.path).instantiate()
	viewport.add_child(actor)
	var human:=not id.begins_with("M")
	if not human:
		var pigment:Script=load("res://scripts/views/monster_material_view.gd")
		if not pigment.prepare(actor,entry.source):
			push_error(entry.source)
		if rendering=="original":
			load("res://scripts/views/creature_contours.gd").new().dress(actor,entry.source)
	if rendering != "original":
		var fitter:Script=load(OS.get_environment("AO_PROJECT")+"/scripts/views/grounded_fit.gd")
		fitter.attach(actor,entry.source)
	if human: wardrobe.attach(actor,role)
	portrait_bounds=AABB()
	var ext:=AABB()
	var start:=true
	for mesh in actor.find_children("*","MeshInstance3D",true,false):
		if mesh.mesh==null or not mesh.visible: continue
		var bounds:AABB=mesh.global_transform*mesh.get_aabb() if human else framed(mesh)
		if not human and mesh.skin:print(id," ",mesh.name," geometry ",mesh.global_transform*mesh.get_aabb()," pose ",bounds)
		ext=bounds if start else ext.merge(bounds)
		start=false
	var center:=Basis(Vector3.UP,-actor.rotation.y)*ext.get_center()
	print("Corrected ",id," centre ",center," yaw ",actor.rotation.y)
	var focus:=Basis(Vector3.UP,-actor.rotation.y)*portrait_bounds.get_center()
	var span:=maxf(ext.size.y*.30,portrait_bounds.get_longest_axis_size()*1.62)
	if not portrait_bounds.has_volume():
		focus=center
		span=ext.size.y*1.18
	var h:=ext.size.y
	var frame:=maxf(h*1.18,maxf(ext.size.z,ext.size.x)*1.58)
	if not human:
		var path:=base+"out/camera-"+id+".json"
		if rendering=="original":
			var evidence:=FileAccess.open(path,FileAccess.WRITE)
			evidence.store_string(JSON.stringify([center.x,center.y,center.z,frame,focus.x,focus.y,focus.z,span]))
			evidence.close()
		elif FileAccess.file_exists(path):
			var pose:Array=JSON.parse_string(FileAccess.get_file_as_string(path))
			center=Vector3(pose[0],pose[1],pose[2])
			frame=float(pose[3])
			if pose.size()>7:
				focus=Vector3(pose[4],pose[5],pose[6])
				span=pose[7]
	# Several creature rigs offset their root to centre a long tail.
	# Orbit around the actor pivot and keep that translation in world space.
	var pivot:=actor.position
	var offset:=Basis(Vector3.UP,-actor.rotation.y)*pivot
	center-=offset
	focus-=offset
	var img=Image.create(viewport.size.x*4,viewport.size.y*2,false,Image.FORMAT_RGB8)
	var rot=[0,0.66,1.49,PI,0,0.87,0.21,2.6]
	var actors:=actor.find_children("*","AnimationPlayer",true,false)
	var player:AnimationPlayer=actors[0] if actors.size() else null
	for i in 8:
		if i==6 and player:
			var clips=player.get_animation_list()
			for seek in ["walking","walk","running","run","move","fly","swim","idle"]:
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
		eye.position=pivot+basis*center+Vector3(0,0,6.0+2*frame)
		if not human and (i==4 or i==5):
			eye.size=span
			eye.position=pivot+basis*focus+Vector3(0,0,6.0+2*frame)
		eye.rotation.x=0.
		if id=="M18" and i in [1,6]:
			eye.rotation.x=-.93
			eye.position=pivot+basis*center+eye.basis.z*(6.0+2*frame)
			eye.size=frame*.86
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

# Support assets whose original Bone rest export uses a scaled armature.
# Do not combine Node3D bounds and skin matrices twice.
func framed(mesh: MeshInstance3D) -> AABB:
	var rig=mesh.get_node_or_null(mesh.skeleton) as Skeleton3D
	if rig==null or not mesh.skin:
		return mesh.global_transform*mesh.get_aabb()
	var skin:Skin=mesh.skin
	var palette:Array[Transform3D]=[]
	var skull:=PackedInt32Array()
	for i in skin.get_bind_count():
		var k:=rig.find_bone(skin.get_bind_name(i))
		if k<0:k=skin.get_bind_bone(i)
		assert(k>=0)
		if rig.get_bone_name(k) in [&"Head",&"Jaw",&"Jaw1",&"Jaw2"] and mesh.name!=&"Stag_Horns":
			skull.append(i)
		palette.append(rig.global_transform*rig.get_bone_global_pose(k)*skin.get_bind_pose(i))
	var result:=AABB()
	var fresh:=true
	for s in mesh.mesh.get_surface_count():
		var a:Array=mesh.mesh.surface_get_arrays(s)
		var xyz:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		if a[Mesh.ARRAY_BONES]==null:
			continue
		var joints:PackedInt32Array=a[Mesh.ARRAY_BONES]
		var weights:PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS]
		var step:=int(joints.size()/xyz.size())
		for i in range(0,xyz.size(),maxi(1,int(xyz.size()/2500))):
			var v:=Vector3.ZERO
			for q in step:
				var t:=i*step+q
				if weights[t]>.00001:
					v+=weights[t]*(palette[joints[t]]*xyz[i])
			if s==0 and skull.has(joints[i*step]) and weights[i*step]>.52 and mesh.name!=&"GroundedFit":
				portrait_bounds=AABB(v,Vector3.ONE*.00001) if not portrait_bounds.has_volume() else portrait_bounds.expand(v)
			result=AABB(v,Vector3.ZERO) if fresh else result.expand(v)
			fresh=false
	return result if not fresh else mesh.global_transform*mesh.get_aabb()
