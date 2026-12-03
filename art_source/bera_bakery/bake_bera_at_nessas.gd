extends SceneTree
## Chapter one, the street sweeper explains the loose sole to Nessa.
const KEY := "villager_female_human|res://assets_external/design_pack_v1/humans/C05_Widow_Elna.glb"
const HEADSQUARE := "res://assets/characters/bera_pale_headcloth.res"
const BREAD := "res://assets/narrative_props/greyfen/bera_bread_bundle.res"
const BROOM := "res://assets/narrative_props/greyfen/bera_street_broom.res"
const OUT := "res://assets/narrative_props/greyfen/bera_at_nessas.res"
const SkinPose = preload("res://tools/skin_surface_at_pose.gd")
const WorkedHands = preload("res://tools/bera_worked_hands.gd")
const Joints = preload("res://scripts/views/character_arm_ik.gd")
const Fusion = preload("res://scripts/character_animation_fusion.gd")
var body: MeshInstance3D
var rig: Skeleton3D
var origin := Vector3.ZERO
var base: Array[Array] = []
var foot_surface := -1
var footprint := PackedVector2Array()
var toe := Vector3.ZERO
var heel := Vector3.ZERO
var toe_axis := Vector3.RIGHT
var shell := ArrayMesh.new()
var images := {}
var facing := Basis.IDENTITY
# Re-express the original C05 neck, head and facial weights in the posed
# breakfast mesh. The lower rig stays baked, including the two prop grips.
const FACE_BONES := ["Fixed", "neck_01", "Head", "Face_Eye_L", "Face_Eye_R", "Face_Brow_L", "Face_Brow_R", "Face_Jaw",
	"Face_LidUpper_L", "Face_LidUpper_R", "Face_LidLower_L", "Face_LidLower_R"]
var slot_map := PackedInt32Array()

func _initialize() -> void:
	call_deferred("_bake")

func _bake() -> void:
	var cast: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var person := (load(cast[KEY].path) as PackedScene).instantiate() as Node3D
	root.add_child(person)
	body = person.find_child("C05_MotionFittedAssembly",true,false) as MeshInstance3D
	rig = body.get_node(body.skeleton) as Skeleton3D
	var animation := Fusion.attach_shared_library(person)
	animation.play("Idle")
	animation.seek(animation.get_animation("Idle").length*.43,true)
	rig.force_update_all_bone_transforms()
	var stance := (joint("foot_l")+joint("foot_r"))*.5
	origin=Vector3(stance.x,INF,stance.z)
	var rest: Array[Array] = []
	var shown: Array[Array] = []
	for i in body.mesh.get_surface_count():
		var surface := body.mesh.surface_get_arrays(i)
		WorkedHands.shape(body, i, surface)
		base.append(surface)
		var current := SkinPose.capture(body,rig,surface)
		rest.append(current)
		var bind_positions: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
		var points: PackedVector3Array = current[Mesh.ARRAY_VERTEX]
		var sole_vertices := 0
		for j in points.size():
			origin.y = minf(origin.y,points[j].y)
			if bind_positions[j].x < -.03 and bind_positions[j].y < .055:
				sole_vertices+=1
		if sole_vertices>20: foot_surface=i
	if foot_surface<0:
		push_error("The prepared donor is missing Bera's boot surface.")
		quit(1)
		return
	origin.y-=.007
	_pattern_sole(base[foot_surface],rest[foot_surface])
	if footprint.size()<4:
		push_error("The sole needs the swept outline of Bera's existing boot.")
		quit(1)
		return
	var cloth := load(HEADSQUARE) as ArrayMesh
	var still_head := rig.global_transform*rig.get_bone_global_pose(rig.find_bone("Head"))
	var face := (joint("Face_Eye_L")+joint("Face_Eye_R"))*.5
	var front := (still_head.basis*rig.get_bone_global_rest(rig.find_bone("Head")).basis.inverse()*Vector3.BACK).slide(Vector3.UP).normalized()
	facing=Basis(Vector3.UP,-atan2(front.x,front.z))
	var centers := PackedVector3Array([Vector3.ZERO])
	for i in range(1, FACE_BONES.size()):
		centers.append(joint(FACE_BONES[i]) - origin)
	shell.set_meta("breakfast_face_bones", PackedStringArray(FACE_BONES))
	shell.set_meta("breakfast_face_centers", centers)
	for bind in body.skin.get_bind_count():
		var bone := rig.find_bone(body.skin.get_bind_name(bind))
		if bone < 0: bone = body.skin.get_bind_bone(bind)
		var driving := 0
		while bone >= 0:
			var named := FACE_BONES.find(String(rig.get_bone_name(bone)))
			if named >= 1:
				driving = named
				break
			bone = rig.get_bone_parent(bone)
		slot_map.append(driving)
	var idle_pose: Array[Transform3D] = []
	for i in rig.get_bone_count(): idle_pose.append(rig.get_bone_pose(i))
	_raise_heel()
	var tipped_head := rig.global_transform*rig.get_bone_global_pose(rig.find_bone("Head"))
	for source in base: shown.append(SkinPose.capture(body,rig,source))
	var collecting: Array[Array] = []
	var leaving: Array[Array] = []
	for final: bool in [false,true]:
		for i in idle_pose.size(): rig.set_bone_pose(i,idle_pose[i])
		rig.force_update_all_bone_transforms()
		var letter := "_held" if final else "_waiting"
		shell.set_meta("broom"+letter,_take_broom(final))
		shell.set_meta("bread"+letter,_take_bread(final))
		var surfaces := leaving if final else collecting
		for source in base: surfaces.append(SkinPose.capture(body,rig,source))
	shell.resource_name="Bera showing Nessa her boot"
	shell.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_RELATIVE
	shell.add_blend_shape("Ventilation")
	shell.add_blend_shape("TakeTheBreadAndBroom")
	shell.add_blend_shape("ReadyForTheRoad")
	for i in base.size():
		_add_pose(rest[i],shown[i],body.mesh.surface_get_name(i),_fabric(body.get_active_material(i)),collecting[i],leaving[i],base[i])
	for i in cloth.get_surface_count():
		var square := cloth.surface_get_arrays(i)
		_add_pose(_placed(square,still_head),_placed(square,tipped_head),"Bera's knotted linen",cloth.surface_get_material(i),[],[],[],true)
	_outsole()
	shell.set_meta("eyes",face-origin)
	shell.set_meta("forward",front)
	shell.set_meta("loose_heel",heel-origin+Vector3.UP*.05)
	shell.set_meta("toe",toe-origin)
	var result := ResourceSaver.save(shell,OUT,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if result == OK: result = preload("res://tools/share_character_portrait_maps.gd").share("bera")
	print("Baked Bera at Nessa's: ",error_string(result)," heel=",heel-origin," broom=",shell.get_meta("broom_waiting").origin," parcel=",shell.get_meta("bread_waiting").origin)
	person.free()
	quit(result)

func joint(bone: String) -> Vector3:
	return Joints.world(rig,rig.find_bone(bone))

func _take_broom(final: bool) -> Transform3D:
	var shoulder := facing*(joint("upperarm_r")-origin)
	var across := (facing*(joint("upperarm_r")-joint("upperarm_l"))).slide(Vector3.UP).normalized()
	var near_hand := shoulder+across*(.23 if not final else .15)+Vector3.BACK*(.18 if not final else .21)
	var brush := Transform3D(Basis.from_euler(Vector3(.10,-.30,-.15*signf(across.x))),near_hand)
	if final:
		brush.basis=Basis.from_euler(Vector3(.025,-.22,-.035*signf(across.x)))
		brush.origin.y=.912
	else:
		# Plant the lowest splayed twig on the bakery floor at this lean.
		var wood := load(BROOM) as ArrayMesh
		var floor_at := INF
		for i in wood.get_surface_count():
			var points: PackedVector3Array=wood.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
			for p in points: floor_at=minf(floor_at,(brush.basis*p).y)
		brush.origin.y=-floor_at
	var arm := Joints.bind_gripping_hand(rig,"r",1.)
	var axis := facing.inverse()*brush.basis.y
	var goal := origin+facing.inverse()*(brush*Vector3.UP*.15)
	var gripped := Joints.wrap_hand(rig,arm,goal,axis,facing.inverse()*across,facing.inverse()*Vector3.BACK,.0145,.91)
	# Preserve skin-to-wood contact even if the upper arm reaches full length.
	if gripped.is_finite():
		var palm := facing*(gripped-origin)
		var grip_height := .15 if final else (palm.y-brush.origin.y)/brush.basis.y.y
		brush.origin=palm-brush.basis.y*grip_height
	return brush

func _take_bread(final: bool) -> Transform3D:
	var shoulder := facing*(joint("upperarm_l")-origin)
	var across := (facing*(joint("upperarm_l")-joint("upperarm_r"))).slide(Vector3.UP).normalized()
	var pos := shoulder+across*(.11 if not final else .035)+Vector3.BACK*(.26 if not final else .23)
	pos.y=.85 if not final else .99
	var parcel := Transform3D(Basis(Vector3.UP,-.26),pos)
	if final: parcel.basis=Basis.from_euler(Vector3(-.065,-.19,-.055))
	var arm := Joints.bind_gripping_hand(rig,"l",-1.)
	var under := (facing.inverse()*parcel.basis.y).normalized()
	var fingers := facing.inverse()*parcel.basis*Vector3(-.42,0,.91).normalized()
	var z := -under
	var radial := fingers.cross(z).normalized()
	var wrist := Basis(radial,fingers,z)*(arm.frame as Basis).inverse()
	var scale_at_wrist := (rig.global_basis*rig.get_bone_global_pose(int(arm.hand)).basis).get_scale().abs()
	# The palm seat is the bottom of Nessa's wrapped bundle. The thumb
	# comes up over the edge of the cloth, clear of the exposed roll.
	var goal := origin+facing.inverse()*pos-under*.009-wrist*(scale_at_wrist*Vector3(arm.palm))
	var solved := Joints.solve(rig,arm,goal,facing.inverse()*Vector3.LEFT,wrist,facing.inverse()*Vector3(.43,-.72,-.35),1.)
	var seat := solved+wrist*(scale_at_wrist*Vector3(arm.palm))+under*.009
	var bread := load(BREAD) as ArrayMesh
	var cloth_edge: Vector3=bread.get_meta("right_side_contact")
	Joints.close_gripping_fingers(rig,arm,seat+facing.inverse()*parcel.basis*cloth_edge,.25)
	rig.force_update_all_bone_transforms()
	parcel.origin=facing*(seat-origin)
	return parcel

func _pattern_sole(bind: Array, idle: Array) -> void:
	var original: PackedVector3Array = bind[Mesh.ARRAY_VERTEX]
	var surface: PackedVector3Array = idle[Mesh.ARRAY_VERTEX]
	var flat := PackedVector2Array()
	var floor_at := INF
	var forward := (joint("ball_r")-joint("foot_r")).slide(Vector3.UP).normalized()
	toe_axis=Vector3.UP.cross(forward).normalized()
	for i in original.size():
		if original[i].x>=-.03 or original[i].y>.035: continue
		flat.append(Vector2(surface[i].x,surface[i].z))
		floor_at=minf(floor_at,surface[i].y)
	if flat.size()<4: return
	footprint=Geometry2D.convex_hull(flat)
	footprint.remove_at(footprint.size()-1)
	var frontmost := -INF
	var backmost := INF
	for corner in footprint:
		var point := Vector3(corner.x,floor_at,corner.y)
		var z := point.dot(forward)
		if z>frontmost:
			frontmost=z
			toe=point
		if z<backmost:
			backmost=z
			heel=point

func _raise_heel() -> void:
	var leg := {"upper":rig.find_bone("thigh_r"),"lower":rig.find_bone("calf_r"),"hand":rig.find_bone("foot_r"),"side":1.0}
	var turned := Basis(toe_axis,.40)
	var ankle := joint("foot_r")
	var knee := joint("calf_r")
	var wrist := (rig.global_transform*rig.get_bone_global_pose(leg.hand)).basis.orthonormalized()
	var foot_goal := toe+turned*(ankle-toe)
	var hips := joint("thigh_r")
	var pole := (knee-hips).slide((ankle-hips).normalized())
	if pole.length()<.03: pole=(joint("ball_r")-ankle).slide(Vector3.UP)
	Joints.solve(rig,leg,foot_goal,toe_axis,turned*wrist,pole.normalized(),1.)
	# Her glance follows Nessa's down to the opened seam, with the nape
	# and the existing tied linen turned on the very same joint.
	var head := rig.find_bone("Head")
	var parent := (rig.global_basis*rig.get_bone_global_pose(rig.get_bone_parent(head)).basis).orthonormalized()
	var tilt := Basis(toe_axis,.105)*Basis(Vector3.UP,-.035)
	rig.set_bone_pose_rotation(head,(parent.inverse()*tilt*parent).get_rotation_quaternion()*rig.get_bone_pose_rotation(head))
	var brow := rig.find_bone("Face_Brow_R")
	if brow>=0:
		var frame := rig.global_basis*rig.get_bone_global_pose(rig.get_bone_parent(brow)).basis
		rig.set_bone_pose_position(brow,rig.get_bone_pose_position(brow)+frame.inverse()*(Vector3.UP*.0017))
	rig.force_update_all_bone_transforms()

func _placed(surface: Array, at: Transform3D) -> Array:
	var out := surface.duplicate()
	var p: PackedVector3Array = surface[Mesh.ARRAY_VERTEX].duplicate()
	var n: PackedVector3Array = surface[Mesh.ARRAY_NORMAL].duplicate()
	for i in p.size():
		p[i]=at*p[i]
		n[i]=(at.basis.inverse().transposed()*n[i]).normalized()
	out[Mesh.ARRAY_VERTEX]=p
	out[Mesh.ARRAY_NORMAL]=n
	out[Mesh.ARRAY_TANGENT]=null
	return out

func _add_pose(source: Array, target: Array, title: String, material: Material, reach: Array=[], leave: Array=[], donor: Array=[], headcloth := false) -> void:
	var main := source.duplicate()
	var p: PackedVector3Array = source[Mesh.ARRAY_VERTEX].duplicate()
	for i in p.size():
		p[i]-=origin
	main[Mesh.ARRAY_VERTEX]=p
	main[Mesh.ARRAY_TANGENT]=null
	_face_weights(main, donor, headcloth)
	var shapes: Array[Array] = []
	for pose: Array in [target,source if reach.is_empty() else reach,source if leave.is_empty() else leave]:
		var q: PackedVector3Array=pose[Mesh.ARRAY_VERTEX].duplicate()
		var bent: PackedVector3Array=pose[Mesh.ARRAY_NORMAL].duplicate()
		var original_points: PackedVector3Array=source[Mesh.ARRAY_VERTEX]
		var original_normals: PackedVector3Array=source[Mesh.ARRAY_NORMAL]
		for i in q.size():
			q[i]-=original_points[i]
			bent[i]-=original_normals[i]
		var shape := []
		shape.resize(Mesh.ARRAY_MAX)
		shape[Mesh.ARRAY_VERTEX]=q
		shape[Mesh.ARRAY_NORMAL]=bent
		shapes.append(shape)
	shell.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,main,shapes)
	var id := shell.get_surface_count()-1
	shell.surface_set_name(id,title)
	shell.surface_set_material(id,material)

func _face_weights(main: Array, donor: Array, headcloth: bool) -> void:
	var vertices: PackedVector3Array = main[Mesh.ARRAY_VERTEX]
	var ids := PackedInt32Array()
	var weights := PackedFloat32Array()
	ids.resize(vertices.size() * 4)
	weights.resize(ids.size())
	if donor.is_empty():
		for i in vertices.size():
			ids[i * 4] = 2 if headcloth else 0
			weights[i * 4] = 1.0
	else:
		var native_ids: PackedInt32Array = donor[Mesh.ARRAY_BONES]
		var native_weights: PackedFloat32Array = donor[Mesh.ARRAY_WEIGHTS]
		var stride := native_ids.size() / vertices.size()
		for i in vertices.size():
			var total := 0.0
			var influences := {}
			for j in stride:
				var index := i * stride + j
				var amount := native_weights[index]
				if amount <= 0.0: continue
				var slot := slot_map[native_ids[index]]
				influences[slot] = float(influences.get(slot, 0.0)) + amount
			var keys := influences.keys()
			keys.sort_custom(func(a, b): return influences[a] > influences[b])
			for j in mini(keys.size(), 4):
				var amount := float(influences[keys[j]])
				ids[i * 4 + j] = int(keys[j])
				weights[i * 4 + j] = amount
				total += amount
			if total > 0.0:
				for j in mini(keys.size(), 4): weights[i * 4 + j] /= total
			else:
				weights[i * 4] = 1.0
	main[Mesh.ARRAY_BONES] = ids
	main[Mesh.ARRAY_WEIGHTS] = weights

func _fabric(source: StandardMaterial3D) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color=source.albedo_color
	mat.roughness=source.roughness
	mat.metallic=source.metallic
	mat.cull_mode=source.cull_mode
	mat.vertex_color_use_as_albedo=source.vertex_color_use_as_albedo
	mat.vertex_color_is_srgb=source.vertex_color_is_srgb
	var original := source.albedo_texture
	if original!=null:
		var id := original.get_instance_id()
		if not images.has(id):
			var image := original.get_image()
			if image.is_compressed(): image.decompress()
			var scale_factor := minf(1.,768./maxf(image.get_width(),image.get_height()))
			if scale_factor<1: image.resize(maxi(1,roundi(image.get_width()*scale_factor)),maxi(1,roundi(image.get_height()*scale_factor)),Image.INTERPOLATE_LANCZOS)
			image.generate_mipmaps()
			var texture := PortableCompressedTexture2D.new()
			texture.set_keep_compressed_buffer(true)
			texture.create_from_image(image,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY,false,.88)
			images[id]=texture
		mat.albedo_texture=images[id]
	return mat

func _outsole() -> void:
	var quiet := SurfaceTool.new()
	var lifted := SurfaceTool.new()
	quiet.begin(Mesh.PRIMITIVE_TRIANGLES)
	lifted.begin(Mesh.PRIMITIVE_TRIANGLES)
	var center := Vector2.ZERO
	for p in footprint: center+=p
	center/=footprint.size()
	var bottom := Vector3(center.x,toe.y-.006,center.y)
	var top := bottom+Vector3.UP*.007
	for i in footprint.size():
		var a := footprint[i].lerp(center,.014)
		var b := footprint[(i+1)%footprint.size()].lerp(center,.014)
		var aa := Vector3(a.x,bottom.y,a.y)
		var bb := Vector3(b.x,bottom.y,b.y)
		var ha := aa+Vector3.UP*.007
		var hb := bb+Vector3.UP*.007
		_leather(quiet,lifted,ha,top,hb,Color("#79644a"))
		_leather(quiet,lifted,aa,bb,bottom,Color("#433a32"))
		_leather(quiet,lifted,aa,ha,hb,Color("#5a4735"))
		_leather(quiet,lifted,aa,hb,bb,Color("#63513f"))
	# Two ends of old waxed thread remain on the outside of the split welt.
	# One follows the upper when she raises her heel, the other the sole.
	_loose_threads(quiet,lifted)
	quiet.generate_normals()
	lifted.generate_normals()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo=true
	material.vertex_color_is_srgb=true
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	material.roughness=.91
	_add_pose(quiet.commit_to_arrays(),lifted.commit_to_arrays(),"Loose black heel and the exposed welt",material)

func _loose_threads(quiet: SurfaceTool, lifted: SurfaceTool) -> void:
	var back := (heel-toe).slide(Vector3.UP)
	var outward := toe_axis if toe_axis.dot(heel-origin)>0. else -toe_axis
	for distance_along: float in [.72,.84]:
		var furthest := -INF
		var edge := Vector3.ZERO
		for i in footprint.size():
			var p := footprint[i]
			var q := footprint[(i+1)%footprint.size()]
			var a := Vector3(p.x,toe.y,p.y)
			var b := Vector3(q.x,toe.y,q.y)
			var da := (a-toe).dot(back)/back.length_squared()
			var db := (b-toe).dot(back)/back.length_squared()
			if is_equal_approx(da,db) or distance_along<minf(da,db) or distance_along>maxf(da,db): continue
			var hit := a.lerp(b,(distance_along-da)/(db-da))
			if hit.dot(outward)>furthest:
				furthest=hit.dot(outward)
				edge=hit
		if furthest==-INF: continue
		var upper := distance_along<.8
		edge+=outward*.0007+Vector3.UP*(.0065 if upper else .002)
		var strand := PackedVector3Array([edge,edge+outward*.0035+back.normalized()*.002+Vector3.UP*.002,
			edge+outward*.004+back.normalized()*.006,edge+outward*.003+back.normalized()*.010-Vector3.UP*.001])
		var pitch := .40 if upper else .40*(1.-.64*smoothstep(.32,.96,distance_along))
		var turn := Basis(toe_axis,pitch)
		for j in strand.size()-1:
			var line := strand[j+1]-strand[j]
			var side := line.normalized().cross(Vector3.UP).normalized()
			var up := side.cross(line.normalized())
			for k in 5:
				var a := side*cos(TAU*k/5.)+up*sin(TAU*k/5.)
				var b := side*cos(TAU*(k+1)/5.)+up*sin(TAU*(k+1)/5.)
				var radius := .00092-.00018*j
				var pa := strand[j]+a*radius
				var pb := strand[j]+b*radius
				var qa := strand[j+1]+a*(radius-.00018)
				var qb := strand[j+1]+b*(radius-.00018)
				for v: Vector3 in [pa,qa,qb,pa,qb,pb]:
					var wax := Color("#a78d62") if k%2==0 else Color("#897752")
					quiet.set_color(wax)
					quiet.add_vertex(v)
					lifted.set_color(wax)
					lifted.add_vertex(toe+turn*(v-toe))

func _leather(a: SurfaceTool,b: SurfaceTool,p: Vector3,q: Vector3,s: Vector3,col: Color) -> void:
	var back := (heel-toe).slide(Vector3.UP)
	for vertex: Vector3 in [p,q,s]:
		var t := clampf((vertex-toe).dot(back)/back.length_squared(),0.,1.)
		var pitch := .40*(1.-.64*smoothstep(.32,.96,t))
		a.set_color(col)
		a.add_vertex(vertex)
		b.set_color(col)
		b.add_vertex(toe+Basis(toe_axis,pitch)*(vertex-toe))
