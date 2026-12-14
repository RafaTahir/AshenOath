extends SceneTree

## Work on the companion's actual underside, clear of the projecting jaw horn.
## The existing atlas's skin island is (0,1); the horn is the adjacent (1,1).
const SOURCE := "res://assets_external/characters_prepared/companions/bracken.scn"
const DEST := "res://assets/companions/bracken_jaw_hollow.res"
const CENTER := Vector2(.041,.695)
const SIZE := Vector2(.110,.057)
const CONTACTS := [Vector2(.044,.683),Vector2(.052,.707)]
const OFFSET := .0001
const FINISH := """shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, diffuse_burley, specular_schlick_ggx;
uniform sampler2D coat : source_color,filter_linear_mipmap,repeat_enable;
uniform sampler2D skin_grain : filter_linear_mipmap,repeat_disable;
uniform sampler2D tiny_folds : hint_normal,filter_linear_mipmap,repeat_disable;
uniform vec4 coat_tint : source_color = vec4(1.);
uniform float coat_roughness=0.91;
uniform float gular_tension=0.;
float flank(vec2 p){
	// Leave the centre of the two physical fingertip contacts planted.
	float side=abs(p.x-.55);
	return smoothstep(.08,.20,side)*(1.-smoothstep(.26,.48,side))*
		smoothstep(.06,.33,p.y)*(1.-smoothstep(.69,.94,p.y));
}
void vertex(){
	VERTEX+=NORMAL*(.0032*gular_tension*flank(UV2));
}
void fragment(){
	vec4 grain=texture(skin_grain,UV2);
	if(grain.a<.008){discard;}
	vec3 old=texture(coat,UV).rgb*coat_tint.rgb;
	// The broader scales of his original coat soften at the fold. Under
	// the jaw the nap catches only a small warm reflection above the creases.
	ALBEDO=old*(.86+.25*grain.r)+vec3(.018,.010,.004)*grain.g;
	ROUGHNESS=clamp(coat_roughness+.065,0.,1.);
	SPECULAR=.16;
	vec2 fold_uv=UV2;
	fold_uv.y+=.012*gular_tension*flank(UV2);
	NORMAL_MAP=texture(tiny_folds,fold_uv).rgb;
	NORMAL_MAP_DEPTH=.54;
	ALPHA=grain.a;
}
"""

var pins := {}
var lowest := [INF,INF]

func _initialize() -> void:
	var actor := (load(SOURCE) as PackedScene).instantiate()
	var body := actor.find_child("M13_CompiledPrivateBody",true,false) as MeshInstance3D
	var args := OS.get_cmdline_user_args()
	if args.size() != 2:
		push_error("Build the fitted eye and jaw together with art_source/bracken_jaw_hollow/fit_lids.py.")
		actor.free()
		quit(1)
		return
	var ocular: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	var head_id := rig.find_bone("Head")
	var head_slot := -1
	for i in body.skin.get_bind_count():
		if body.skin.get_bind_name(i)==&"Head" or body.skin.get_bind_bone(i)==head_id:
			head_slot=i
			break
	if head_id<0 or head_slot<0:
		push_error("Bracken's native eye no longer has its declared Head bind.")
		actor.free()
		quit(1)
		return
	var lid_mesh := _fit_lids(ocular,head_slot)
	var eye_point: Vector3 = _vec3s(ocular.eye.point)[0]
	var eye_normal: Vector3 = _vec3s(ocular.eye.normal)[0]
	var arrays := body.mesh.surface_get_arrays(0)
	var p: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
	var tr: PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
	var uv: PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
	var slots: PackedInt32Array=arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array=arrays[Mesh.ARRAY_WEIGHTS]
	var stride := slots.size()/p.size()
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangent := PackedFloat32Array()
	var original_uv := PackedVector2Array()
	var patch_uv := PackedVector2Array()
	var ids := PackedInt32Array()
	var remap := {}
	var bones := PackedInt32Array()
	var shares := PackedFloat32Array()
	for k in range(0,tr.size(),3):
		var t := tr.slice(k,k+3)
		var a := p[t[0]]
		var b := p[t[1]]
		var c := p[t[2]]
		var lo := a.min(b).min(c)
		var hi := a.max(b).max(c)
		if lo.x>CENTER.x+.5*SIZE.x or hi.x<CENTER.x-.5*SIZE.x or lo.z>CENTER.y+.5*SIZE.y or hi.z<CENTER.y-.5*SIZE.y: continue
		var skin_facet := true
		for j in t:
			if uv[j].x>=.25 or uv[j].x<0. or uv[j].y<.5: skin_facet=false
		# Cast upwards from below against every intersected component. An
		# anchor is eligible only when the very first surface is bare skin.
		var ab := Vector2(b.x-a.x,b.z-a.z)
		var ac := Vector2(c.x-a.x,c.z-a.z)
		var area := ab.cross(ac)
		if absf(area)>1.e-10:
			for i in CONTACTS.size():
				var q: Vector2=CONTACTS[i]-Vector2(a.x,a.z)
				var bv := q.cross(ac)/area
				var cv := ab.cross(q)/area
				var av := 1.-bv-cv
				if minf(av,minf(bv,cv))<-.000001: continue
				var y := a.y*av+b.y*bv+c.y*cv
				if y>=float(lowest[i]): continue
				lowest[i]=y
				if not skin_facet:
					pins.erase(i)
					continue
				pins[i]=_contact(t,PackedFloat32Array([av,bv,cv]),p,n,slots,weights,stride)
		if not skin_facet or (n[t[0]]+n[t[1]]+n[t[2]]).y>-.90: continue
		for j in t:
			if not remap.has(j):
				remap[j]=points.size()
				points.append(p[j]+n[j]*OFFSET)
				normals.append(n[j])
				var axis := Vector3.RIGHT.slide(n[j]).normalized()
				tangent.append_array(PackedFloat32Array([axis.x,axis.y,axis.z,1.]))
				original_uv.append(uv[j])
				patch_uv.append(Vector2(.5+(p[j].x-CENTER.x)/SIZE.x,.5+(p[j].z-CENTER.y)/SIZE.y))
				for h in stride:
					bones.append(slots[j*stride+h])
					shares.append(weights[j*stride+h])
			ids.append(int(remap[j]))
	actor.free()
	if pins.size()!=2 or ids.is_empty():
		push_error("The touch needs two exposed soft-skin contacts on Bracken's original jaw.")
		quit(1)
		return
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX]=points
	out[Mesh.ARRAY_NORMAL]=normals
	out[Mesh.ARRAY_TANGENT]=tangent
	out[Mesh.ARRAY_TEX_UV]=original_uv
	out[Mesh.ARRAY_TEX_UV2]=patch_uv
	out[Mesh.ARRAY_BONES]=bones
	out[Mesh.ARRAY_WEIGHTS]=shares
	out[Mesh.ARRAY_INDEX]=ids
	var mesh := ArrayMesh.new()
	mesh.resource_name="Bare skin in the hollow of Bracken's jaw"
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,out,[],{},Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if stride==8 else 0)
	mesh.surface_set_material(0,_finish())
	mesh.surface_set_name(0,"Gular folds between the chin plates")
	mesh.set_meta("contacts",[pins[0],pins[1],{"point":PackedVector3Array([eye_point]),"normal":PackedVector3Array([eye_normal]),"joints":PackedInt32Array([head_slot]),"weights":PackedFloat32Array([1.])}])
	mesh.set_meta("lids",lid_mesh)
	var note := AudioStreamWAV.new()
	note.resource_name="Bracken resting against Kael"
	note.format=AudioStreamWAV.FORMAT_16_BITS
	note.mix_rate=22050
	note.data=FileAccess.get_file_as_bytes(args[1])
	if note.data.is_empty():
		quit(ERR_FILE_CANT_READ)
		return
	mesh.set_meta("hearth_voice",note)
	var err := ResourceSaver.save(mesh,DEST,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if err==OK: print("Baked Bracken's unplated jaw: ",pins[0].center," / ",pins[0].outward," to ",pins[1].center," / ",pins[1].outward,". Pupil ",eye_point," / ",eye_normal,". Native jaw triangles ",ids.size()/3)
	else: push_error(error_string(err))
	quit(err)

func _contact(t: PackedInt32Array,bary: PackedFloat32Array,p: PackedVector3Array,n: PackedVector3Array,slots: PackedInt32Array,w: PackedFloat32Array,stride: int) -> Dictionary:
	var point := PackedVector3Array()
	var normal := PackedVector3Array()
	var joints := PackedInt32Array()
	var share := PackedFloat32Array()
	var center := Vector3.ZERO
	var outward := Vector3.ZERO
	for i in 3:
		var j := t[i]
		center += p[j]*bary[i]
		outward += n[j]*bary[i]
		for k in stride:
			var strength := w[j*stride+k]*bary[i]
			if strength<=.0000001: continue
			point.append(p[j])
			normal.append(n[j])
			joints.append(slots[j*stride+k])
			share.append(strength)
	return {"point":point,"normal":normal,"joints":joints,"weights":share,"center":center,"outward":outward.normalized()}

func _finish() -> ShaderMaterial:
	var paint := Image.create_empty(192,112,false,Image.FORMAT_RGBA8)
	var height := Image.create_empty(192,112,false,Image.FORMAT_RGB8)
	var noise := FastNoiseLite.new()
	noise.seed=4543
	noise.frequency=.088
	for y in 112:
		for x in 192:
			var u := (x+.5)/192.
			var v := (y+.5)/112.
			var irregular := noise.get_noise_2d(x,y)
			var wobble := noise.get_noise_2d(x*.31,y*.31)
			var row := (v+.005*irregular)*18.
			var column := (u+.004*wobble)*25.+.5*posmod(floori(row),2)
			var dx := 2.*fposmod(column,1.)-1.
			var dy := 2.*fposmod(row,1.)-1.
			var bead := pow(maxf(0.,1.-.73*dx*dx-.74*dy*dy),1.6)
			var fold := 0.
			var lip := 0.
			for level: float in [.24,.45,.65]:
				var line := v-level-.105*pow(2.*u-.86,2.)+.023*sin(5.*u+level*12.)+.007*wobble
				var ends := smoothstep(.06,.36,u)*(1.-smoothstep(.64,.96,u))
				fold+=exp(-pow(line/.019,2.))*ends
				lip+=exp(-pow((line-.024)/.024,2.))*ends
			var oval := Vector2((u-.49)/.49,(v-.50)/.48).length()
			var fade := (1.-smoothstep(.57,1.,oval+.025*wobble))*.74
			paint.set_pixel(x,y,Color(clampf(.55+.13*bead-.39*fold+.18*lip+.055*irregular,0.,1.),.40+.28*bead,0.,fade))
			var value := clampf(.43+.17*bead-.23*fold+.17*lip+.026*irregular,0.,1.)
			height.set_pixel(x,y,Color(value,value,value))
	height.bump_map_to_normal_map(2.1)
	var shader := Shader.new()
	shader.code=FINISH
	var mat := ShaderMaterial.new()
	mat.shader=shader
	mat.resource_name="Bracken, fine throat skin in the existing coat"
	mat.render_priority=1
	mat.set_shader_parameter("skin_grain",_texture(paint))
	mat.set_shader_parameter("tiny_folds",_texture(height))
	return mat

func _texture(img: Image) -> PortableCompressedTexture2D:
	img.generate_mipmaps()
	var tex := PortableCompressedTexture2D.new()
	tex.set_keep_compressed_buffer(true)
	tex.create_from_image(img,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	return tex

func _fit_lids(document: Dictionary,head_slot: int) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	mesh.resource_name="Bracken's resting upper lids"
	mesh.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_NORMALIZED
	for i in range(1,5): mesh.add_blend_shape("AtRest%02d" % (i*25))
	var uv := PackedVector2Array()
	for i in range(0,document.uv.size(),2): uv.append(Vector2(document.uv[i],document.uv[i+1]))
	var binds := PackedInt32Array()
	var shares := PackedFloat32Array()
	for i in uv.size():
		binds.append_array(PackedInt32Array([head_slot,0,0,0]))
		shares.append_array(PackedFloat32Array([1.,0.,0.,0.]))
	var base := []
	base.resize(Mesh.ARRAY_MAX)
	base[Mesh.ARRAY_VERTEX]=_vec3s(document.p[0])
	base[Mesh.ARRAY_NORMAL]=_vec3s(document.n[0])
	base[Mesh.ARRAY_TEX_UV]=uv
	base[Mesh.ARRAY_INDEX]=PackedInt32Array(document.tri)
	base[Mesh.ARRAY_BONES]=binds
	base[Mesh.ARRAY_WEIGHTS]=shares
	var shapes: Array[Array]=[]
	for i in range(1,5):
		var shape := []
		shape.resize(Mesh.ARRAY_MAX)
		shape[Mesh.ARRAY_VERTEX]=_vec3s(document.p[i])
		shape[Mesh.ARRAY_NORMAL]=_vec3s(document.n[i])
		shapes.append(shape)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,base,shapes)
	mesh.surface_set_name(0,"Soft inner fold of both upper lids")
	return mesh

func _vec3s(raw: Array) -> PackedVector3Array:
	var points := PackedVector3Array()
	for i in range(0,raw.size(),3): points.append(Vector3(raw[i],raw[i+1],raw[i+2]))
	return points
