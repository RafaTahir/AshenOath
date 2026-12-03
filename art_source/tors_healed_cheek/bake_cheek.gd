extends SceneTree

const ID := "blacksmith_tor|res://assets_external/design_pack_v1/humans/C04_Blacksmith_Tor.glb"
const OUT := "res://assets/characters/tors_healed_cheek.res"
const DEPTHS := [-1.,-.78,-.39,-.11,.21,.62,1.]
const STEPS := 28
var faces := PackedInt32Array()
var p: PackedVector3Array
var normal: PackedVector3Array
var atlas: PackedVector2Array
var joints: PackedInt32Array
var weights: PackedFloat32Array
var stride := 0

func _initialize() -> void:
	var cast: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var actor := (load(cast[ID].path) as PackedScene).instantiate()
	var body := actor.find_child("C04_MotionFittedAssembly",true,false) as MeshInstance3D
	var eye := Vector3.INF
	for i in body.skin.get_bind_count():
		if body.skin.get_bind_name(i)==&"Face_Eye_L":
			eye = body.skin.get_bind_pose(i).affine_inverse().origin
			break
	# Face controls can be present on the skeleton without an iris bind in
	# this surface. The native skeleton then supplies the same rest landmark.
	if not eye.is_finite():
		var rig := body.get_node(body.skeleton) as Skeleton3D
		var socket := rig.find_bone(&"Face_Eye_L")
		if socket >= 0: eye = rig.get_bone_global_rest(socket).origin
	var a := body.mesh.surface_get_arrays(0)
	actor.free()
	if not eye.is_finite() or absf(eye.x)<.009: quit(1); return
	p = a[Mesh.ARRAY_VERTEX]
	normal = a[Mesh.ARRAY_NORMAL]
	atlas = a[Mesh.ARRAY_TEX_UV]
	joints = a[Mesh.ARRAY_BONES]
	weights = a[Mesh.ARRAY_WEIGHTS]
	stride = int(joints.size()/p.size())
	var side := signf(eye.x)
	var top := Vector2(eye.x+side*.007,eye.y-.022)
	var end := top+Vector2(side*.013,-.0128)
	var lo := top.min(end)-Vector2.ONE*.009
	var hi := top.max(end)+Vector2.ONE*.009
	var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for f in range(0,index.size(),3):
		var v := p[index[f]]
		var w := p[index[f+1]]
		var x := p[index[f+2]]
		if v.min(w).min(x).x>hi.x or v.max(w).max(x).x<lo.x: continue
		if v.min(w).min(x).y>hi.y or v.max(w).max(x).y<lo.y: continue
		if maxf(v.z,maxf(w.z,x.z))<.01: continue
		faces.append_array(index.slice(f,f+3))
	var strip := SurfaceTool.new()
	strip.begin(Mesh.PRIMITIVE_TRIANGLES)
	var across := (end-top).orthogonal().normalized()
	for k in range(STEPS+1):
		var t := float(k)/STEPS
		var envelope := pow(maxf(0.,sin(PI*t)),.57)
		var trace := top.lerp(end,t)+across*(.0008*sin(t*TAU*1.23)-.00043*sin(t*TAU*2.17))
		for j in DEPTHS.size():
			var q := float(DEPTHS[j])
			var width := .00016+.00185*envelope*(1.-.24*t)
			var xy := trace+across*width*q
			var s := _skin_at(xy)
			if s.is_empty():
				push_error("No left C04 cheek skin under the pen at "+str(xy)+" near "+str(eye)); quit(1); return
			var h := (.00012+.00055*exp(-pow((q+.34)/.44,2.))+.00016*exp(-pow((q-.59)/.21,2.)))*envelope
			strip.set_normal(s.normal)
			strip.set_uv(s.uv)
			strip.set_uv2(Vector2(q*.5+.5,t))
			strip.set_bones(s.bones)
			strip.set_weights(s.weights)
			strip.add_vertex(s.point+s.normal*(.00013+h))
			if k==0 or j==0: continue
			var next := k*DEPTHS.size()+j
			var behind := next-DEPTHS.size()
			var indices := [behind-1,behind,next-1,behind,next,next-1]
			if across.cross(end-top)>0.: indices = [behind-1,next-1,behind,behind,next-1,next]
			for n: int in indices: strip.add_index(n)
	var art := strip.commit()
	art.resource_name = "Tor's healed nick on the left cheekbone"
	var shader := Shader.new()
	shader.code = """shader_type spatial;
render_mode cull_back, depth_draw_never;
uniform sampler2D native_skin : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 native_tint : source_color = vec4(1.0);
uniform float skin_roughness = 0.8;
void fragment(){
	vec3 base = texture(native_skin,UV).rgb*native_tint.rgb;
	float x = UV2.x*2.-1.;
	float fade = smoothstep(0.0,.09,UV2.y)*(1.-smoothstep(.83,1.,UV2.y))*(1.-smoothstep(.59,1.,abs(x)));
	float old_ridge = exp(-pow((x+.30)/.43,2.));
	float seam = exp(-pow((x-.26)/.23,2.));
	ALBEDO = base*(.89+.41*old_ridge-.14*seam) + vec3(.020,.012,.006)*old_ridge;
	ALPHA = fade*.83;
	ROUGHNESS = clamp(skin_roughness-.16*old_ridge,.36,1.);
	SPECULAR = .34;
}"""
	var finish := ShaderMaterial.new()
	finish.shader = shader
	art.surface_set_material(0,finish)
	var err := ResourceSaver.save(art,OUT,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	print("Fitted C04 cheek from ",top," to ",end," on native left eye ",eye,"; ",FileAccess.get_size(OUT)," bytes. ",error_string(err))
	quit(err)

func _skin_at(xy: Vector2) -> Dictionary:
	var start := Vector3(xy.x,xy.y,.4)
	var best := -INF
	var result := {}
	for f in range(0,faces.size(),3):
		var ia := faces[f]
		var ib := faces[f+1]
		var ic := faces[f+2]
		var cut: Variant = Geometry3D.ray_intersects_triangle(start,Vector3.FORWARD,p[ia],p[ib],p[ic])
		if cut==null or cut.z<=best: continue
		var b := Geometry3D.get_triangle_barycentric_coords(cut,p[ia],p[ib],p[ic])
		var mix_normal := (normal[ia]*b.x+normal[ib]*b.y+normal[ic]*b.z).normalized()
		if not b.is_finite() or mix_normal.z<.12: continue
		var influences := {}
		for k in 3:
			var v := faces[f+k]*stride
			for j in stride:
				var w := b[k]*weights[v+j]
				if w>.00001: influences[joints[v+j]] = float(influences.get(joints[v+j],0.))+w
		var ranks := influences.keys()
		ranks.sort_custom(func(i,j): return influences[i]>influences[j])
		var ids := PackedInt32Array([0,0,0,0])
		var blend := PackedFloat32Array([0,0,0,0])
		var total := 0.
		for j in mini(4,ranks.size()):
			ids[j] = ranks[j]
			blend[j] = influences[ranks[j]]
			total += blend[j]
		if total<.001: continue
		for j in 4: blend[j] /= total
		best = cut.z
		result = {"point":cut,"normal":mix_normal,"uv":atlas[ia]*b.x+atlas[ib]*b.y+atlas[ic]*b.z,"bones":ids,"weights":blend}
	return result
