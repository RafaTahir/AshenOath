extends SceneTree
## One coat of rain on six portions of the actual M08 rack, plus a pendant
## drop. All points below are working coordinates on the production Stag skin.
const SOURCE := "res://assets_external/characters_prepared/monsters/882b182b58b1daeaf7c8846b.scn"
const OUT := "res://assets/characters/white_hart_rain.res"

var wet_positions := PackedVector3Array()
var wet_normals := PackedVector3Array()
var wet_uv := PackedVector2Array()
var wet_uv2 := PackedVector2Array()
var colors := PackedColorArray()
var bones := PackedInt32Array()
var weights := PackedFloat32Array()
var indices := PackedInt32Array()


func _initialize() -> void:
	var actor := (load(SOURCE) as PackedScene).instantiate()
	var rack := actor.find_child("Stag_Horns",true,false) as MeshInstance3D
	var deer := actor.find_child("Stag",true,false) as MeshInstance3D
	if rack==null or deer==null or rack.skin==null or deer.skin==null:
		push_error("The native witness stag, antlers and both Head bindings are required.")
		actor.free()
		quit(1)
		return
	var a := rack.mesh.surface_get_arrays(0)
	# The drop hangs from the lower forward facet of the nearer brow tine.
	var tine := _contact(rack,a,Vector3(.3744,2.952,1.3270),Vector3(.29,-.65,.70))
	var muzzle := _contact(deer,deer.mesh.surface_get_arrays(0),Vector3(.0160,2.503,1.330),Vector3(.46,-.19,.87))
	if tine.is_empty() or muzzle.is_empty():
		push_error("Could not find the actual left brow tine and dark muzzle on M08.")
		actor.free()
		quit(1)
		return
	var finish := rack.get_active_material(0) as BaseMaterial3D
	var pigment := finish.albedo_texture.get_image()
	if pigment.is_compressed(): pigment.decompress()
	# Near tine underside, damp saddle behind it, and the little water trail
	# down its burr. Across the rack only the front lip and two forks catch rain.
	var patches := [
		[tine.point,tine.normal,Vector3(.55,.58,.47),.039,.009,1.0],
		[Vector3(.2599,2.888,1.2342),Vector3(-.68,.69,-.25),Vector3(.31,.52,.80),.043,.011,.85],
		[Vector3(.1715,2.8635,.950),Vector3(.98,-.17,.11),Vector3(-.02,-.95,.27),.062,.008,.60],
		[Vector3(-.4218,2.929,1.2705),Vector3(.31,-.29,.91),Vector3(-.64,.59,.22),.052,.010,.69],
		[Vector3(-.2911,2.9159,.8093),Vector3(-.69,-.69,.20),Vector3(.32,-.65,.57),.060,.010,.68],
		[Vector3(.5385,3.0907,.4918),Vector3(.26,.62,.74),Vector3(.66,.67,-.64),.041,.012,.62]
	]
	for i in patches.size():
		var row: Array = patches[i]
		var touch := _contact(rack,a,row[0],row[1])
		if not touch.is_empty(): _patch(a,pigment,touch,row[2],row[3],row[4],row[5],i)
	actor.free()
	if indices.is_empty(): quit(1); return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=wet_positions
	arrays[Mesh.ARRAY_NORMAL]=wet_normals
	arrays[Mesh.ARRAY_COLOR]=colors
	arrays[Mesh.ARRAY_TEX_UV]=wet_uv
	arrays[Mesh.ARRAY_TEX_UV2]=wet_uv2
	arrays[Mesh.ARRAY_BONES]=bones
	arrays[Mesh.ARRAY_WEIGHTS]=weights
	arrays[Mesh.ARRAY_INDEX]=indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if bones.size()==8*wet_positions.size() else 0)
	mesh.surface_set_name(0,"RainCaughtInTheRack")
	mesh.surface_set_material(0,_water_film())
	mesh.resource_name = "The glade Hart, rain on the native antler forks"
	mesh.set_meta("Tine",tine)
	mesh.set_meta("Muzzle",muzzle)
	mesh.set_meta("bead",_bead())
	var err := ResourceSaver.save(mesh,OUT,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if err==OK: print("Cooked the witness's rain. Tine ",tine.point," outward ",tine.normal,". Muzzle ",muzzle.point," outward ",muzzle.normal,".")
	else: push_error(error_string(err))
	quit(err)


func _closest(a: Vector3,b: Vector3,c: Vector3, point: Vector3) -> Vector3:
	var normal := (b-a).cross(c-a).normalized()
	if normal.is_zero_approx(): return a
	var projected := point-normal*(point-a).dot(normal)
	var bary := Geometry3D.get_triangle_barycentric_coords(projected,a,b,c)
	if bary.is_finite() and minf(bary.x,minf(bary.y,bary.z))>=0.: return projected
	var best := Geometry3D.get_closest_point_to_segment(point,a,b)
	for edge in [[b,c],[c,a]]:
		var candidate := Geometry3D.get_closest_point_to_segment(point,edge[0],edge[1])
		if candidate.distance_squared_to(point)<best.distance_squared_to(point): best = candidate
	return best


func _contact(body: MeshInstance3D,data: Array,seed: Vector3, outward: Vector3) -> Dictionary:
	var pts: PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array=data[Mesh.ARRAY_NORMAL]
	var ix: PackedInt32Array=data[Mesh.ARRAY_INDEX]
	var joints: PackedInt32Array=data[Mesh.ARRAY_BONES]
	var ws: PackedFloat32Array=data[Mesh.ARRAY_WEIGHTS]
	var rig:=body.get_node(body.skeleton) as Skeleton3D
	var stride := joints.size()/pts.size()
	var best := .046*.046
	var chosen := {}
	for i in range(0,ix.size(),3):
		var ids := [ix[i],ix[i+1],ix[i+2]]
		var a:=pts[ids[0]]
		var b:=pts[ids[1]]
		var c:=pts[ids[2]]
		var at:=_closest(a,b,c,seed)
		var distance:=at.distance_squared_to(seed)
		if distance>best: continue
		var mix:=Geometry3D.get_triangle_barycentric_coords(at,a,b,c)
		if not mix.is_finite() or mix.length_squared()<.01: continue
		var n:Vector3=(ns[ids[0]]*mix.x+ns[ids[1]]*mix.y+ns[ids[2]]*mix.z).normalized()
		var alignment:=n.dot(outward.normalized())
		if alignment<.55: continue
		var cost:=distance+.00019*pow(1.-alignment,2.)
		if cost>=best: continue
		var bindings:= {}
		for k in 3:
			for j in stride:
				var slot:int=ids[k]*stride+j
				if ws[slot]*mix[k]<.00001: continue
				var index:=joints[slot]
				var name_on_rig:=body.skin.get_bind_name(index)
				if name_on_rig==&"": name_on_rig=rig.get_bone_name(body.skin.get_bind_bone(index))
				bindings[name_on_rig]=index
		if bindings.size()!=1 or not bindings.has(&"Head"):continue
		var inverse:=body.skin.get_bind_pose(bindings[&"Head"])
		chosen={"point":at,"normal":n,"bone":&"Head","bone_point":inverse*at,"bone_normal":inverse.basis.inverse().transposed()*n}
		best=cost
	return chosen


func _patch(data:Array, atlas:Image, touch:Dictionary, grain:Vector3, length:float, width:float, strength:float, seed:int) -> void:
	var center:Vector3=touch.point
	var n:Vector3=touch.normal
	var along:=grain.slide(n).normalized()
	var across:=n.cross(along).normalized()
	var src:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var ns:PackedVector3Array=data[Mesh.ARRAY_NORMAL]
	var uv:PackedVector2Array=data[Mesh.ARRAY_TEX_UV]
	var slots:PackedInt32Array=data[Mesh.ARRAY_BONES]
	var ws:PackedFloat32Array=data[Mesh.ARRAY_WEIGHTS]
	var ix:PackedInt32Array=data[Mesh.ARRAY_INDEX]
	var stride:=slots.size()/src.size()
	var remap:={}
	for face in range(0,ix.size(),3):
		var tri:=[ix[face],ix[face+1],ix[face+2]]
		var point:=_closest(src[tri[0]],src[tri[1]],src[tri[2]],center)
		if point.distance_squared_to(center)>pow(length+width,2.): continue
		if (ns[tri[0]]+ns[tri[1]]+ns[tri[2]]).normalized().dot(n)<.42:continue
		for k:int in tri:
			if not remap.has(k):
				var delta:=src[k]-center
				remap[k]=wet_positions.size()
				wet_positions.append(src[k]+ns[k]*.00023)
				wet_normals.append(ns[k])
				wet_uv.append(Vector2(delta.dot(across)/width,delta.dot(along)/length))
				wet_uv2.append(Vector2(strength,float(seed)))
				var pos:=uv[k].posmod(1.)*Vector2(atlas.get_size())
				colors.append(atlas.get_pixel(clampi(int(pos.x),0,atlas.get_width()-1),clampi(int(pos.y),0,atlas.get_height()-1)))
				for j in stride: bones.append(slots[k*stride+j]); weights.append(ws[k*stride+j])
			indices.append(remap[k])


func _water_film() -> ShaderMaterial:
	var shader:=Shader.new()
	shader.code="""shader_type spatial;
render_mode cull_back,depth_draw_never;
void fragment(){
	float t = UV.y;
	float seed = UV2.y;
	float axis = .19*sin(t*3.9+seed) + .09*sin(t*7.3-seed*.41);
	float width = .72 + .11*cos(t*6.2+seed*1.34)-.15*t;
	float distance_to_edge = length(vec2((UV.x-axis)/width,t));
	if (distance_to_edge>=1.) { discard; }
	float wet = (1.-smoothstep(.57,1.,distance_to_edge))*UV2.x;
	// Original horn colour darkens only in each narrow film; incident light
	// gives the wet bone its sheen. Neither term is emissive.
	vec3 horn=COLOR.rgb*vec3(.85,.88,.87);
	ALBEDO=OUTPUT_IS_SRGB ? horn : mix(horn/12.92,pow((horn+.055)/1.055,vec3(2.4)),step(vec3(.04045),horn));
	ROUGHNESS=.31-.17*wet+.022*sin(t*6.4+seed);
	METALLIC=0.;
	SPECULAR=.56;
	CLEARCOAT=.36*wet;
	CLEARCOAT_ROUGHNESS=.16;
	ALPHA=.73*wet;
}"""
	var material:=ShaderMaterial.new()
	material.resource_name="Rain gathered on a tine"
	material.shader=shader
	return material


func _bead() -> ArrayMesh:
	# The upper collar meets the tine. The belly hangs under it and rounds
	# to a blunt toe; the world clock lets it round further on release.
	var sections:=[Vector2(.00068,0.),Vector2(.00105,-.00065),Vector2(.00166,-.00160),
		Vector2(.00247,-.00263),Vector2(.00302,-.00382),Vector2(.00317,-.00494),
		Vector2(.00295,-.00603),Vector2(.00232,-.00696),Vector2(.00141,-.00768),Vector2(.00011,-.00803)]
	var surface:=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SIDES:=18
	for j in sections.size():
		var here:Vector2=sections[j]
		var chord:Vector2=sections[mini(j+1,sections.size()-1)]-sections[maxi(j-1,0)]
		for i in SIDES:
			var angle:=TAU*i/SIDES
			var ray:=Vector3(cos(angle),0.,sin(angle))
			var radius:=here.x*(1.+.033*cos(angle+.6)*sin(PI*float(j)/(sections.size()-1)))
			surface.set_normal((ray*(-chord.y)+Vector3.UP*chord.x).normalized())
			surface.add_vertex(ray*radius+Vector3.UP*here.y)
			if j==0:continue
			var a:=(j-1)*SIDES+i
			var b:=(j-1)*SIDES+(i+1)%SIDES
			var c:=a+SIDES
			var d:=b+SIDES
			for k:int in [a,c,b,b,c,d]: surface.add_index(k)
	var material:=StandardMaterial3D.new()
	material.resource_name="Clear glade water"
	material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color=Color(.72,.78,.79,.46)
	material.roughness=.075
	material.metallic_specular=.60
	material.clearcoat_enabled=true
	material.clearcoat=.67
	material.clearcoat_roughness=.11
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	surface.set_material(material)
	var mesh:=surface.commit()
	mesh.resource_name="One pendant drop"
	return mesh
