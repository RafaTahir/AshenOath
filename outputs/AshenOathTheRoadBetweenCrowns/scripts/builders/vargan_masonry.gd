extends RefCounted

## Detail follows the dimensions of the shipped masonry. No secondary gates,
## teleport volumes or independent story state here.
const Finish = preload("res://scripts/builders/weathered_frame.gd")
const Wings = preload("res://assets_external/environment/village/Vargan_curtain_Authored.res")
const SEAM := 8.6
const COURT_WEST := Vector3(-15.6,0.,10.)
const COURT_KEEP := Vector3(-2.,0.,-36.)
const THROUGH := 2.11
const COLOUR := Color("c7bfb5")

static func approach(context: ZoneBuildContext) -> void:
	# Keep the west return from Greyfen (z=0) and the diagonal from Senn's
	# road (z=16) independently open, including both camera sightlines.
	for side: float in [-1.,1.]:
		var x:=SEAM*side
		_run(context,x,-12.28,-7.33)
		_run(context,x,-7.33,-THROUGH)
		_arch(context,Vector3(x,0,0))
		_run(context,x,THROUGH,5.16)
		_arch(context,Vector3(x,0,7.27))
		_run(context,x,9.38,11.68)
		for z: float in [-8.5,3.47]:
			var course:=Vector3(side*10.8,0,z)
			var return_wall:=MeshInstance3D.new()
			return_wall.name="WingReturn"
			return_wall.mesh=Wings
			return_wall.position=course
			return_wall.scale=Vector3(3.61/11.6,.51,.38)
			finish(context,return_wall)
			context.add_node(return_wall)
			context.make_collision_box("WingReturn",course+Vector3.UP*1.79,Vector3(3.58,3.58,.53))

static func _run(context: ZoneBuildContext,x:float,a:float,b:float) -> void:
	var centre:=Vector3(x,0,(a+b)*.5)
	var section:=MeshInstance3D.new()
	section.name="ApproachCurtainWall"
	section.mesh=Wings
	section.scale=Vector3((b-a)/11.6,.72,1.42)
	section.rotation.y=PI*.5
	finish(context,section)
	context.add_node(section)
	context.make_collision_box("CurtainCourse",centre+Vector3.UP*2.124,Vector3(1.79,4.248,b-a))
	section.position=centre

static func _arch(context: ZoneBuildContext,point:Vector3) -> void:
	var arch:=context.dress_structure(context.zone_root,"sally_port",point)
	if arch==null:return
	arch.rotation.y=PI*.5
	# The structural walls own the jambs. Only a camera or a high projectile
	# can hit the head of the arch from a clear lane.
	context.make_collision_box("SallyHead",point+Vector3.UP*4.21,Vector3(2.03,.602,4.32))

static func towers(context: ZoneBuildContext) -> void:
	var caps:Array[Transform3D]=[]
	var roofs:Array[Transform3D]=[]
	var outer:=context.zone_id=="vargan_approach"
	for side:float in [-1.,1.]:
		if outer:
			var main:=Transform3D(Basis.from_scale(Vector3(1.,1.25,1.)),Vector3(8.5*side,0,-13.5))
			caps.append(main)
			roofs.append(main)
		else:
			for z:float in [-10.,10.]:
				var main:=Transform3D(Basis.IDENTITY,COURT_WEST if side<0. and z>0. else Vector3(9.*side,0,z))
				caps.append(main)
				if z<0.:roofs.append(main)
		var keep:=Vector3(-13.,0,-29.) if outer else COURT_KEEP
		var point:=keep+Vector3.RIGHT*5.6*side
		var flank:=Transform3D(Basis.from_scale(Vector3(.9,1.2,.9)),point)
		caps.append(flank)
		roofs.append(flank)
	_batch(context,"watch_crown",caps)
	_batch(context,"watch_louvre",roofs)

static func _batch(context: ZoneBuildContext,id:String,poses:Array[Transform3D]) -> void:
	Finish.batch(context.zone_root,context.construction_host().world_materials,context.quality_preset(),id,poses,{"medieval_brick":COLOUR})

static func finish(context:ZoneBuildContext,node:MeshInstance3D) -> void:
	# All ashlar uses the same finish. Preserve the colour channels of the
	# original shutters, joists and window wells and supply micro-roughness.
	var cache:Dictionary=context.scope.road_materials
	if not cache.has("ashlar"):
		var stone:=context.make_world_material("medieval_brick",COLOUR).duplicate() as StandardMaterial3D
		stone.vertex_color_use_as_albedo=true
		stone.roughness=.94
		stone.metallic_specular=.19
		var timber:=context.make_world_material("timber",Color(.70,.635,.52)).duplicate() as StandardMaterial3D
		timber.vertex_color_use_as_albedo=true
		timber.roughness=.88
		timber.metallic_specular=.15
		cache["ashlar"]=stone
		cache["shutters"]=timber
	var scale:=node.scale
	var stone_key:="ashlar/"+str(scale)
	if not cache.has(stone_key):
		# The supplied tower is one metre high before fitting. Its original
		# UVs were projected in model metres, so compensate at each height.
		var fitted:=cache.ashlar.duplicate(false) as StandardMaterial3D
		fitted.uv1_scale*=Vector3(scale.x,scale.y,1.)
		cache[stone_key]=fitted
	node.set_surface_override_material(0,cache[stone_key])
	if node.mesh.get_surface_count()>1:node.set_surface_override_material(1,cache.shutters)
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func banner(context:ZoneBuildContext,point:Vector3,dye:Color) -> void:
	var offset:=point
	match context.zone_id:
		"vargan_approach":offset.z=-11.989
		"vargan_court":offset.x=signf(point.x)*19.86
		"record_hall":
			for side:float in [-1.,1.]:
				context.make_visual_box("BannerSuspension",point+Vector3(side*.924,2.861,-.254),Vector3(.036,2.137,.036),Color("69573e"))
	var cloth:=context.dress_structure(context.zone_root,"ash_standard",offset,{"standard":Color.WHITE.lerp(dye,.16)})
	if cloth==null:return
	cloth.name="WornVarganBanner"
	if context.zone_id=="vargan_court":cloth.rotation.y=-signf(offset.x)*PI*.5

static func arcade(context:ZoneBuildContext,archive:bool) -> void:
	var poses:Array[Transform3D]=[]
	var width:=15.66 if archive else 13.273
	var first:=-15. if archive else -12.
	for i in 5:
		var z:=first+6.*i
		poses.append(Transform3D(Basis.IDENTITY,Vector3(0.,0.,z)))
		for side:float in [-1.,1.]:
			var foot:=Vector3(width*side,1.711,z)
			context.make_collision_box("VaultSpringer",foot,Vector3(.618 if archive else .821,3.422,.74 if archive else .961))
	_batch(context,"lamp_rib" if archive else "tomb_rib",poses)
	if not archive:return
	context.dress_structure(context.zone_root,"archives")
	# The former unbroken visual wall at the undercroft door and the open
	# back of the archive now share a wall plan with the playable exits.
	for side:float in [-1.,1.]:
		var z:=18.*side
		var aisle:=-6.*side
		var a:=aisle-2.
		var b:=aisle+2.
		context.make_collision_box("ReadingWall",Vector3(.5*(-16.+a),2.7,z),Vector3(16.+a,5.4,.245))
		context.make_collision_box("ReadingWall",Vector3(.5*(16.+b),2.7,z),Vector3(16.-b,5.4,.245))
		context.make_collision_box("ReadingArch",Vector3(aisle,5.1,z),Vector3(4.,1.2,.245))
		context.make_collision_box("StackWall",Vector3(side*16.,2.7,0),Vector3(.13,5.4,35.9))
	for side:float in [-1.,1.]:
		for z:float in [-12.,-6.,0.,6.,12.]:
			context.make_collision_box("ArchiveSeat",Vector3(side*15.59,.51,z),Vector3(.638,1.02,3.569))

static func doorway(context:ZoneBuildContext,point:Vector3,with_reveals:bool) -> void:
	for side:float in [-1.,1.]:
		context.make_collision_box("FittedJamb",point+Vector3(1.04*side,1.325,0.),Vector3(.398,2.65,.24))
	context.make_collision_box("FittedLintel",point+Vector3(0.,2.85,0.),Vector3(2.51,.483,.277))
	if not with_reveals:return
	# Fill the space between the small wooden door and the masonry passage.
	# Bodies leave the same opening on the exterior and interior faces.
	var holder:=Node3D.new()
	holder.name="DoorReveals"
	holder.position=point
	context.add_node(holder)
	var masonry:=context.make_world_material("medieval_brick",Color("b6afa2"))
	for s:float in [-1.,1.]:
		_slab(context,holder,masonry,Vector3(s*1.842,2.236,0),Vector3(1.185,4.472,.48))
	_slab(context,holder,masonry,Vector3(0.,3.74,0),Vector3(2.5,1.48,.42))

static func _slab(context:ZoneBuildContext,parent:Node3D,material:Material,at:Vector3,size:Vector3) -> void:
	var piece:=MeshInstance3D.new()
	piece.mesh=preload("res://scripts/world_material_library.gd").make_tiled_box(size,at)
	piece.position=at
	piece.material_override=material
	parent.add_child(piece)
	context.make_collision_box("DoorShoulder",parent.position+at,size)
