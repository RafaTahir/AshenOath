extends SceneTree
## Fit a single ecological thread to the retained M14 and sculpt its two landings.
const BODY := "res://assets_external/characters_prepared/monsters/2933affd98209470461dfb24.scn"
const OUT := "res://assets/characters/gallows_weaver/old_frame_and_root.res"
const TOE := &"Leg1_0_1"
const ROOT_SEAT := Vector3(-.56,.067,.017)
const POST_SEAT := Vector3(.57,.159,-.025)
var timber := SurfaceTool.new()
var bark := SurfaceTool.new()

func _initialize() -> void: call_deferred("_cook")

func _cook() -> void:
	var original := (load(BODY) as PackedScene).instantiate() as Node3D
	root.add_child(original)
	var body := original.find_child("M14_RuntimeAssembly",true,false) as MeshInstance3D
	if body==null or body.skin==null: quit(1); return
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	var joint := rig.find_bone(TOE)
	var skin := body.skin
	var arrays := body.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var w: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var stride := int(bones.size()/points.size())
	var bind := -1
	if bind<0:
		for slot in skin.get_bind_count():
			if skin.get_bind_name(slot)==TOE or (skin.get_bind_name(slot)==&"" and skin.get_bind_bone(slot)==joint): bind=slot; break
	if joint<0 or bind<0: quit(1); return
	var elbow := skin.get_bind_pose(bind).affine_inverse().origin
	# Centre of the distal cap's actual outer triangle; bare bone origins
	# on this two-link leg stop at the knee.
	var best := -1.
	var face := PackedInt32Array()
	for j in range(0,indices.size(),3):
		var tri := indices.slice(j,j+3)
		var distance := 0.
		for v in tri:
			var strength := 0.
			for k in stride:
				if bones[v*stride+k]==bind: strength+=w[v*stride+k]
			if strength<.55: distance=-1.; break
			distance+=points[v].distance_to(elbow)
		if distance>best: face=tri; best=distance
	if best<=0.: quit(1); return
	var weights := {}
	var pins := {}
	var tip := Vector3.ZERO
	for v in face:
		tip+=points[v]/3.
		for k in stride:
			var slot:=bones[v*stride+k]
			var fraction:=w[v*stride+k]/3.
			if fraction<.00001: continue
			var bone:=skin.get_bind_name(slot)
			if bone==&"": bone=rig.get_bone_name(skin.get_bind_bone(slot))
			weights[bone]=float(weights.get(bone,0.))+fraction
			pins[bone]=Vector3(pins.get(bone,Vector3.ZERO))+(skin.get_bind_pose(slot)*points[v])*fraction
	for bone: StringName in pins: pins[bone]=Vector3(pins[bone])/float(weights[bone])
	timber.begin(Mesh.PRIMITIVE_TRIANGLES)
	bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	_frame()
	_root()
	var mesh:=ArrayMesh.new()
	for pair: Array in [[timber,"Grey heartwood"],[bark,"Bark and rubbed root"]]:
		var st:=pair[0] as SurfaceTool
		var mat:=StandardMaterial3D.new()
		mat.resource_name=pair[1]
		mat.vertex_color_use_as_albedo=true
		mat.roughness=.91
		mat.cull_mode=BaseMaterial3D.CULL_DISABLED
		st.set_material(mat)
		st.generate_normals()
		st.index()
		st.commit(mesh)
		mesh.surface_set_name(mesh.get_surface_count()-1,pair[1])
	mesh.resource_name="Abandoned frame joint and living root for the Weaver"
	mesh.set_meta("root_seat",ROOT_SEAT)
	mesh.set_meta("post_seat",POST_SEAT)
	mesh.set_meta("toe_binds",pins)
	mesh.set_meta("toe_weights",weights)
	mesh.set_meta("toe_native",tip)
	var error:=ResourceSaver.save(mesh,OUT,ResourceSaver.FLAG_COMPRESS)
	if error==OK: print("Cooked ",OUT," ",FileAccess.get_size(OUT)," bytes, native M14 foreleg tip ",tip," ",weights)
	else: push_error(error_string(error))
	original.free()
	quit(error)

func _frame() -> void:
	# A remnant of the once joined frame: square slivers of end grain, one
	# upright with its blind peg, a short diagonal and a tilted second foot.
	_wood(Vector3(.636,-.04,-.024),Vector3(.636,.89,-.024),.132,.137,.017)
	_wood(Vector3(.663,-.04,.655),Vector3(.637,.71,.620),.114,.12,.046)
	_wood(Vector3(.637,.68,-.175),Vector3(.635,.68,.693),.142,.112,.010)
	_wood(Vector3(.635,.39,.04),Vector3(.634,.66,.36),.083,.075,.028)
	# Long, dark checks and a worn foot lip are cut on the same section.
	_fibre(timber,[Vector3(.567,.052,-.052),Vector3(.569,.17,-.050),Vector3(.573,.37,-.036)], [.0025,.0017,.0001],Color("#474237"),6)
	_fibre(timber,[Vector3(.566,.59,-.024),Vector3(.579,.59,-.024)], [.011,.010],Color("#79664c"),9)
	_fibre(timber,[POST_SEAT+Vector3(.009,-.006,-.005),POST_SEAT,POST_SEAT+Vector3(.007,.006,.005)],[.004,.005,.003],Color("#a49476"),7)

func _wood(a: Vector3,b: Vector3,w: float,h: float,twist: float) -> void:
	var along:=a.direction_to(b)
	var x:=Vector3.RIGHT.slide(along).normalized()
	var y:=along.cross(x).normalized()
	var profile: Array[Vector2]=[Vector2(-.43,-.50),Vector2(.40,-.50),Vector2(.50,-.36),Vector2(.50,.39),Vector2(.34,.5),Vector2(-.41,.5),Vector2(-.5,.36),Vector2(-.5,-.35)]
	var old:=PackedVector3Array()
	for row in 8:
		var f:=row/7.
		var section:=PackedVector3Array()
		for i in profile.size():
			var q:=profile[i]
			var drift:=.002*sin(f*4.8+i*1.03)
			var end:=.012*sin(i*3.74+.19) if row==7 else 0.
			section.append(a.lerp(b,f)+along*end+(x*(q.x*w+drift)+y*q.y*h).rotated(along,twist*f))
		if row>0:
			for i in profile.size():
				var j:=(i+1)%profile.size()
				var c:=Color("#584d40").lerp(Color("#9a8d70"),.21+.37*absf(sin(i*4.12+f*.8)))
				_quad(timber,old[i],old[j],section[j],section[i],c)
		if row in [0,7]:
			for i in range(1,profile.size()-1):
				_tri(timber,section[0],section[i],section[i+1],Color("#806d50"))
		old=section

func _root() -> void:
	# The root enters and leaves the earth. It forks below the lifted skin
	# at the notch. Keep the pegged timber and the live bark visually distinct.
	var fork: Array=[Vector3(-1.12,-.045,.56),Vector3(-.92,.047,.45),Vector3(-.77,.099,.26),Vector3(-.635,.096,.12),ROOT_SEAT-Vector3.UP*.023,Vector3(-.446,.018,-.107),Vector3(-.40,-.024,-.29)]
	_fibre(bark,fork,[.108,.096,.080,.057,.029,.024,.011],Color("#5c5042"),14)
	_fibre(bark,[fork[2],Vector3(-.86,.051,.057),Vector3(-.972,.024,-.11),Vector3(-.983,-.026,-.26)],[.045,.036,.023,.009],Color("#645543"),10)
	_fibre(bark,[fork[3],Vector3(-.604,.075,.065),ROOT_SEAT,Vector3(-.524,.045,-.044)],[.013,.010,.007,.002],Color("#8b7959"),8)
	_fibre(bark,[fork[1]+Vector3(.048,.041,0),fork[2]+Vector3(.043,.057,.003),fork[3]+Vector3(.024,.041,0)],[.010,.008,.004],Color("#71674c"),7)

func _fibre(st: SurfaceTool,path: Array,radii: Array,color: Color,sides: int) -> void:
	var prev:=PackedVector3Array()
	for k in path.size():
		var along: Vector3=Vector3(path[maxi(0,k-1)]).direction_to(path[mini(path.size()-1,k+1)])
		var x:=along.cross(Vector3.UP).normalized()
		if x.is_zero_approx(): x=Vector3.RIGHT
		var y:=along.cross(x)
		var ring:=PackedVector3Array()
		for i in sides:
			var a:=TAU*i/sides
			var r:=float(radii[k])*(.97+.08*cos(a*3.+k*.31))
			ring.append(Vector3(path[k])+(x*cos(a)+y*sin(a))*r)
		if k>0:
			for i in sides:
				var j:=(i+1)%sides
				_quad(st,prev[i],prev[j],ring[j],ring[i],color.lightened(.08*(.5+.5*sin(i*1.92))))
		prev=ring

func _quad(st: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,d: Vector3,color: Color) -> void:
	_tri(st,a,c,b,color)
	_tri(st,a,d,c,color)
func _tri(st: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,color: Color) -> void:
	st.set_smooth_group(-1)
	for p in [a,b,c]:
		st.set_color(color.srgb_to_linear())
		st.add_vertex(p)
