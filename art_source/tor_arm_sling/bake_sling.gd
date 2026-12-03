extends SceneTree
## Cut one piece of working linen around C04 in his actual injury pose,
## then inverse-skin that cut into the same bind palette his apron uses.
const ACTOR := "blacksmith_tor|res://assets_external/design_pack_v1/humans/C04_Blacksmith_Tor.glb"
const APRON := "res://assets_external/characters_prepared/opening/tor_forge_apron.res"
const SPLINT := "res://assets/narrative_props/brace/tor_left_wrist_brace.res"
const OUTPUT := "res://assets/narrative_props/brace/tors_shoulder_sling.res"
const IK = preload("res://scripts/views/character_arm_ik.gd")
const FLAX := Color("#bcb19b")
const EDGE := Color("#b2a288")
const SHOULDER := {"clavicle_r":.60, "spine_03":.40}
const CHEST := {"spine_03":.82, "spine_02":.18}
const ELBOW := {"lowerarm_l":1.}
var slots := {}
var transforms: Array[Transform3D] = []
var rig: Skeleton3D
var skin: Skin
var torso := TriangleMesh.new()
var sleeve := TriangleMesh.new()
var tool := SurfaceTool.new()
var elbow: Vector3
var wrist: Vector3
var arm_axis: Vector3
var bottom: Vector3
var fore: Vector3

func _initialize() -> void:
	build.call_deferred()

func build() -> void:
	var actors: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var figure := (load(actors[ACTOR].path) as PackedScene).instantiate()
	root.add_child(figure)
	var body := figure.find_child("C04_MotionFittedAssembly", true, false) as MeshInstance3D
	skin = body.skin
	rig = body.get_node(body.skeleton)
	var hand := IK.bind_gripping_hand(rig,"l",-1.)
	var across := joint("upperarm_r") - joint("upperarm_l")
	var span := across.length()
	across /= span
	var goal := joint("spine_03") + Vector3.BACK * span * .45 + across * span * .06 - Vector3.UP * span * .25
	IK.solve(rig,hand,rig.global_transform * goal,rig.global_basis * across,null,rig.global_basis * (-across*.48-Vector3.UP),1.)
	elbow=joint("lowerarm_l")
	wrist=joint("hand_l")
	arm_axis=elbow.direction_to(wrist)
	bottom=Vector3.DOWN.slide(arm_axis).normalized()
	fore=arm_axis.cross(bottom).normalized()
	if fore.z<0.: fore=-fore
	for i in skin.get_bind_count():
		var key := skin.get_bind_name(i)
		slots[str(key)]=i
		transforms.append(rig.get_bone_global_pose(rig.find_bone(key))*skin.get_bind_pose(i))
	make_forms(load(APRON) as ArrayMesh, load(SPLINT) as ArrayMesh)
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_material(linen())
	cut()
	tool.index()
	var mesh := tool.commit()
	mesh.resource_name="Mira's unbleached linen sling, tied at Tor's right shoulder"
	mesh.surface_set_name(0,"Folded linen, doubled selvages and shoulder knot")
	var err := ResourceSaver.save(mesh,OUTPUT,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if err==OK: print("Saved ",OUTPUT," — ",mesh.surface_get_array_len(0)," dressed vertices; ",FileAccess.get_file_as_bytes(OUTPUT).size()," bytes.")
	figure.free()
	quit(err)

func joint(key: String) -> Vector3:
	return rig.get_bone_global_pose(rig.find_bone(key)).origin

func make_forms(apron: ArrayMesh, wrap: ArrayMesh) -> void:
	var trunk := PackedVector3Array()
	var cuff := PackedVector3Array()
	for s in apron.get_surface_count():
		var a := apron.surface_get_arrays(s)
		var p: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var joints: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var stride := int(joints.size()/p.size())
		var posed := PackedVector3Array()
		posed.resize(p.size())
		for i in p.size():
			var point := Vector3.ZERO
			for j in stride:
				var k := i*stride+j
				if weights[k]>0.: point += (transforms[joints[k]] * p[i])*weights[k]
			posed[i]=point
		for i in range(0,ix.size(),3):
			var c := (p[ix[i]]+p[ix[i+1]]+p[ix[i+2]])/3.
			if c.y<1.04 or c.y>1.60: continue
			var tri := PackedVector3Array([posed[ix[i]],posed[ix[i+1]],posed[ix[i+2]]])
			if absf(c.x)<.229: trunk.append_array(tri)
			if c.x>.28 and c.x<.715: cuff.append_array(tri)
	var frame := rig.get_bone_global_pose(rig.find_bone("lowerarm_l"))
	for point: Vector3 in wrap.get_faces(): cuff.append(frame*point)
	torso.create_from_faces(trunk)
	sleeve.create_from_faces(cuff)

func contact(form: TriangleMesh, point: Vector3, out: Vector3) -> Vector3:
	var hit := form.intersect_ray(point + .32*out,-out)
	if hit.is_empty(): return point
	return hit.position as Vector3

func cradle(u: float, v: float) -> Dictionary:
	var axis_at := elbow.lerp(wrist,lerpf(.075,.79,u))
	var theta := lerpf(-1.38,1.69,v) + .045*sin(PI*u)
	var n := (bottom*cos(theta)+fore*sin(theta)).normalized()
	var hit := contact(sleeve,axis_at,n)
	var r := (hit-axis_at).dot(n)
	if r<.024 or r>.114: r=lerpf(.066,.050,u)
	var wave := sin(PI*u)
	var gather := .0023*cos(TAU*(3.3*v+.18*u))*(.3+.7*wave)
	var hem := .0018*(exp(-pow(v/.053,2))+exp(-pow((1.-v)/.053,2)))
	var at := axis_at+n*(r+.0038+gather+hem+.006*wave*maxf(0.,n.dot(bottom)))
	return vertex(at,n,ELBOW,u*.20,v*.20,hem/.0018)

func pin(pos:Vector3,normal:Vector3,across:Vector3,half:float,weights:Dictionary,fit:float=1.) -> Dictionary:
	return {"p":pos,"n":normal.normalized(),"a":across.normalized(),"w":weights,"half":half,"fit":fit}

func cut() -> void:
	var pocket: Array = []
	for i in 23:
		var row: Array = []
		for j in 21: row.append(cradle(i/22.,j/20.))
		pocket.append(row)
	grid(pocket)
	var top:=contact(torso,Vector3(-.128,1.49,-.027),Vector3.UP)
	var front:=Vector3.BACK
	var back:=Vector3.FORWARD
	var shoulder_back:=top+back*.059
	var shoulder_front:=top+front*.052
	# Ends feed into the same broad sling on opposite corners of the cradle.
	# The mouth stops short of the wrist, exposing Mira's splints and fingers.
	var first:=cradle(.99,.87)
	var last:=cradle(.035,.22)
	var a: Array = [
		pin(first.p,first.n,arm_axis,.014,ELBOW,0.),
		pin((first.p as Vector3)+Vector3(-.016,.037,.005),front,Vector3.RIGHT,.019,{"lowerarm_l":.78,"spine_03":.22},0.),
		torso_pin(Vector3(-.059,top.y-.225,.165),front,Vector3(.96,.28,0),.024,{"lowerarm_l":.22,"spine_03":.78}),
		torso_pin(Vector3(-.091,top.y-.128,.15),front,Vector3(.96,.28,0),.026,CHEST),
		torso_pin(Vector3(-.116,top.y-.061,.11),Vector3(0,.44,.90),Vector3.RIGHT,.024,SHOULDER),
		torso_pin(shoulder_front,Vector3(0,.92,.38),Vector3.RIGHT,.019,SHOULDER),
		pin(top+Vector3.UP*.003,Vector3.UP,Vector3.RIGHT,.015,SHOULDER),
		torso_pin(shoulder_back,Vector3(0,.88,-.47),Vector3.RIGHT,.018,SHOULDER),
		torso_pin(Vector3(-.102,top.y-.071,-.105),Vector3(0,.32,-.95),Vector3(.94,-.18,0),.024,SHOULDER),
		torso_pin(Vector3(-.048,top.y-.15,-.16),back,Vector3(.83,.55,0),.027,CHEST),
		torso_pin(Vector3(.080,top.y-.257,-.14),back,Vector3(.72,.69,0),.031,{"spine_02":.70,"spine_03":.30}),
		torso_pin(Vector3(.165,top.y-.31,-.073),Vector3(.8,0,-.6),Vector3(.27,.94,.31),.036,{"spine_02":.64,"upperarm_l":.36}),
		pin((last.p as Vector3)+Vector3(.012,.019,-.051),Vector3.RIGHT,Vector3(0,.98,.18),.035,{"lowerarm_l":.72,"upperarm_l":.28},0.),
		pin(last.p,last.n,arm_axis,.016,ELBOW,0.)]
	ribbon(a)
	knot(top+Vector3.UP*.008)
	# Two short cut corners emerge from the turn of the knot, lying over the
	# descending strap and shoulder; neither reaches into Tor's beard.
	var loose: Array = [pin(top+Vector3(-.003,.013,.004),Vector3.UP,Vector3.RIGHT,.009,SHOULDER),
		torso_pin(top+Vector3(-.020,0,.029),Vector3(0,.94,.34),Vector3.RIGHT,.011,SHOULDER),
		torso_pin(top+Vector3(-.044,-.016,.054),Vector3(-.15,.8,.46),Vector3.RIGHT,.012,SHOULDER),
		torso_pin(top+Vector3(-.052,-.033,.066),Vector3(-.18,.65,.7),Vector3.RIGHT,.006,SHOULDER)]
	ribbon(loose)

func torso_pin(p:Vector3,n:Vector3,a:Vector3,w:float,weights:Dictionary) -> Dictionary:
	n=n.normalized()
	var hit:=contact(torso,p,n)
	if absf((hit-p).dot(n))<.13: p=hit
	return pin(p+n*.0035,n,a,w,weights)

func ribbon(points:Array) -> void:
	var rows:Array=[]
	var span:=0.
	var prev:Vector3=points[0].p
	for k in range(points.size()-1):
		for j in range(5 if k==points.size()-2 else 4):
			var t:=j/4.
			var a:Dictionary=points[k]
			var b:Dictionary=points[k+1]
			var p:Vector3=a.p.cubic_interpolate(b.p,points[maxi(0,k-1)].p,points[mini(k+2,points.size()-1)].p,t)
			span+=p.distance_to(prev)
			prev=p
			var n:Vector3=a.n.slerp(b.n,t).normalized()
			var crosswise:Vector3=a.a.lerp(b.a,t).slide(n).normalized()
			var w:=mix_weights(a.w,b.w,t)
			var row:Array=[]
			for m in 11:
				var v:=m/10.
				var edge:=float(m==0 or m==10)
				var point:=p+crosswise*((2.*v-1.)*lerpf(a.half,b.half,t))
				var fit:=lerpf(a.fit,b.fit,t)
				if fit>.01:
					var hit:=contact(torso,point,n)
					var height:float=(hit-point).dot(n)
					if height>0. and height<.09: point+=n*height*fit
				var fold:=.0026*cos(TAU*(2.15*v+.35*sin(span*12.)))*sin(PI*v)
				row.append(vertex(point+n*(.0033+fold+.0011*edge),n,w,span,v*lerpf(a.half,b.half,t)*2.,edge))
			rows.append(row)
	grid(rows)

func knot(center:Vector3) -> void:
	# An oblique doubled roll compresses the two shoulder ends. The depressed
	# turn in its middle reads even with the several-metre dialogue framing.
	var rows:Array=[]
	for i in 17:
		var t:=i/16.
		var angle:=TAU*t
		var row:Array=[]
		for j in 9:
			var u:=j/8.
			var x:=(u-.5)*.051
			var r:=.0115+.0045*sin(PI*u)-.0032*exp(-pow((u-.53)/.10,2))
			var n:=Vector3(0.,cos(angle),sin(angle))
			var p:=center+Vector3(x,.002*cos(u*PI),x*.45)+n*(r+.0015*sin(angle*2.+u*TAU))
			row.append(vertex(p,n,SHOULDER,t*.085,u*.051,float(j==0 or j==8)))
		rows.append(row)
	grid(rows)

func mix_weights(a:Dictionary,b:Dictionary,t:float) -> Dictionary:
	var result:Dictionary={}
	for key:String in a: result[key]=float(a[key])*(1.-t)
	for key:String in b: result[key]=float(result.get(key,0.))+float(b[key])*t
	return result

func vertex(p:Vector3,n:Vector3,w:Dictionary,u:float,v:float,hem:float) -> Dictionary:
	return {"p":p,"n":n,"w":w,"uv":Vector2(u,v)*48.,"color":FLAX.lerp(EDGE,.52*hem+.075*(1.+sin(105.*u+12.*v)))}

func grid(rows:Array) -> void:
	var ny:=rows.size()
	var nx:int=rows[0].size()
	var cut:Array=[]
	for y in ny:
		var row:Array=[]
		for x in nx:
			var a:Dictionary=rows[y][x]
			var along:Vector3=rows[mini(y+1,ny-1)][x].p-rows[maxi(0,y-1)][x].p
			var across:Vector3=rows[y][mini(x+1,nx-1)].p-rows[y][maxi(0,x-1)].p
			var n:=along.cross(across).normalized()
			if n.dot(a.n)<0.: n=-n
			var bones:=PackedInt32Array([0,0,0,0])
			var weights:=PackedFloat32Array([0.,0.,0.,0.])
			var basis:=Basis(Vector3.ZERO,Vector3.ZERO,Vector3.ZERO)
			var origin:=Vector3.ZERO
			var i:=0
			for key:String in a.w:
				var w:=float(a.w[key])
				if w<.00001: continue
				bones[i]=slots[key]
				weights[i]=w
				var tf:=transforms[bones[i]]
				basis=Basis(basis.x+tf.basis.x*w,basis.y+tf.basis.y*w,basis.z+tf.basis.z*w)
				origin+=tf.origin*w
				i+=1
			row.append({"p":basis.inverse()*((a.p as Vector3)-origin),"n":(basis.transposed()*n).normalized(),"bones":bones,"w":weights,"uv":a.uv,"c":a.color})
		cut.append(row)
	for y in range(ny-1):
		for x in range(nx-1):
			var dir:Vector3=(rows[y+1][x].p-rows[y][x].p).cross(rows[y][x+1].p-rows[y][x].p)
			var cells: Array=[cut[y][x],cut[y][x+1],cut[y+1][x],cut[y+1][x],cut[y][x+1],cut[y+1][x+1]]
			if dir.dot(rows[y][x].n)<0.: cells.reverse()
			for q:Dictionary in cells:
				tool.set_bones(q.bones)
				tool.set_weights(q.w)
				tool.set_normal(q.n)
				tool.set_uv(q.uv)
				tool.set_color(q.c)
				tool.add_vertex(q.p)

func linen() -> StandardMaterial3D:
	var swatch:=Image.create(64,64,false,Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			var warp:=sin(TAU*x/8.)
			var weft:=sin(TAU*y/8.)
			var over:=float((int(x/8)+int(y/8))%2)
			var shade:=.88+.045*lerpf(warp,weft,over)+.019*lerpf(weft,warp,over)+.013*cos(TAU*(x+2*y)/64.)
			swatch.set_pixel(x,y,Color(shade,shade,shade))
	swatch.generate_mipmaps()
	var weave:=PortableCompressedTexture2D.new()
	weave.set_keep_compressed_buffer(true)
	weave.create_from_image(swatch,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	var mat:=StandardMaterial3D.new()
	mat.resource_name="Unbleached linen warp and folded weft"
	mat.albedo_texture=weave
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.roughness=.97
	mat.metallic_specular=.18
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	return mat
