extends SceneTree

## Copy the exposed cheek triangles of Tor's own prepared head. UV remains his
## original complexion; UV2 locates the short-lived warp and weft impression.
const OUT := "res://assets/narrative_props/field/tor_sack_cheek.res"
const KEY := "blacksmith_tor|res://assets_external/design_pack_v1/humans/C04_Blacksmith_Tor.glb"
const WIDTH := .047
const HEIGHT := .029
const LEVEL := 1.6765
const N := Vector3(-.7633,0.,.6460)
const U := Vector3(.6460,0.,.7633)

func _initialize() -> void:
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var figure: Node = (load(catalog[KEY].path) as PackedScene).instantiate()
	var head := figure.find_child("C04_MotionFittedAssembly",true,false) as MeshInstance3D
	var mesh := head.mesh as ArrayMesh
	var index := mesh.surface_find_by_name("Blacksmith_Tor_C04_PrivateAnatomyAtlas")
	if index < 0:
		push_error("Tor's facial surface is required for the sack impression.")
		figure.free()
		quit(1)
		return
	var data := mesh.surface_get_arrays(index)
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var faces: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var ray := Vector3(0.,LEVEL,-.019)
	var center := Vector3.INF
	var distance := .0
	for i in range(0,faces.size(),3):
		var a := points[faces[i]]
		var b := points[faces[i+1]]
		var c := points[faces[i+2]]
		if maxf(a.y,maxf(b.y,c.y)) < LEVEL or minf(a.y,minf(b.y,c.y)) > LEVEL: continue
		var hit = Geometry3D.ray_intersects_triangle(ray,N,a,b,c)
		if hit is Vector3 and ray.distance_to(hit) > distance:
			center = hit
			distance = ray.distance_to(hit)
	if not center.is_finite():
		push_error("Tor's upper cheek must furnish the contact.")
		figure.free()
		quit(1)
		return
	var crescent := _skin(data,center)
	figure.free()
	if crescent == null:
		push_error("The sack impression needs the C04 face and its original skin.")
		quit(1)
		return
	crescent.resource_name = "A few crossed strands pressed into Tor's cheek"
	crescent.surface_set_material(0,_relief())
	crescent.set_meta("cheek",center)
	var error := ResourceSaver.save(crescent,OUT,ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if error == OK: print("Fitted Tor's right cheek at ",center,", native bytes ",FileAccess.get_file_as_bytes(OUT).size())
	else: push_error(error_string(error))
	quit(error)

func _skin(data: Array, center: Vector3) -> ArrayMesh:
	var p: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var face: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var original_uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	var source_weights: PackedFloat32Array = data[Mesh.ARRAY_WEIGHTS]
	var source_bones: PackedInt32Array = data[Mesh.ARRAY_BONES]
	var stride := source_bones.size()/p.size()
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var indices := PackedInt32Array()
	var joints := PackedInt32Array()
	var blend := PackedFloat32Array()
	var uv := PackedVector2Array()
	var cloth := PackedVector2Array()
	var tangents := PackedFloat32Array()
	var mapped := {}
	for i in range(0,face.size(),3):
		var ids := [face[i],face[i+1],face[i+2]]
		var lo := Vector2(INF,INF)
		var hi := -lo
		var outward := Vector3.ZERO
		for v: int in ids:
			var offset := p[v]-center
			var xy := Vector2(offset.dot(U),offset.y)
			lo = lo.min(xy)
			hi = hi.max(xy)
			outward += n[v]
		if hi.x < -.5*WIDTH or lo.x > .5*WIDTH or hi.y < -.5*HEIGHT or lo.y > .5*HEIGHT or outward.dot(N)<1.0: continue
		for v: int in ids:
			if not mapped.has(v):
				mapped[v]=verts.size()
				var offset := p[v]-center
				var tangent := U.slide(n[v]).normalized()
				verts.append(p[v]+.00027*n[v])
				norms.append(n[v])
				uv.append(original_uv[v])
				cloth.append(Vector2(.50+offset.dot(U)/WIDTH,.50-offset.y/HEIGHT))
				tangents.append_array(PackedFloat32Array([tangent.x,tangent.y,tangent.z,-1.]))
				for j in stride:
					joints.append(source_bones[v*stride+j])
					blend.append(source_weights[v*stride+j])
			indices.append(mapped[v])
	if indices.is_empty(): return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=verts
	arrays[Mesh.ARRAY_NORMAL]=norms
	arrays[Mesh.ARRAY_TANGENT]=tangents
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_TEX_UV2]=cloth
	arrays[Mesh.ARRAY_BONES]=joints
	arrays[Mesh.ARRAY_WEIGHTS]=blend
	arrays[Mesh.ARRAY_INDEX]=indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if stride == 8 else 0)
	return mesh

func _thread(distance: float, radius: float) -> float:
	return exp(-pow(distance/radius,2.))

func _pressure(x: float, y: float) -> Vector2:
	# Physical coordinates are mm on skin. Loosely spun weft crosses a finer warp.
	# Alternating pressure and a pulled strand prevent an evenly stamped checkerboard.
	var a := .910*x+.415*y+.40*sin(y*.235)
	var b := -.415*x+.910*y+.52*sin(x*.147+.43)
	var wa := a/5.05 + .042*sin(b*.47)
	var we := b/3.82 + .048*cos(a*.33+.55)
	var warp := (wa-roundf(wa))*5.05
	var weft := (we-roundf(we))*3.82
	var warp_top := .5+.5*cos(PI*roundf(wa))*cos(PI*we)
	var weft_top := .5-.5*cos(PI*roundf(we))*cos(PI*wa)
	var catch := 1.-.55*_thread(a+4.5,4.7)*_thread(b-4.2,2.3)
	var crown := (.59+.41*warp_top)*_thread(warp,.83)*catch
	var laid := (.62+.38*weft_top)*_thread(weft,1.08)
	var sink := maxf(crown,laid)
	var rim := .15*_thread(absf(warp)-1.18,.43)*(.53+.47*warp_top)
	rim += .14*_thread(absf(weft)-1.50,.51)*(.53+.47*weft_top)
	var oval := pow((x+1.45)/20.,2.) + pow((y+.105*x+.42*sin(x*.31))/11.1,2.)
	var field := (1.-smoothstep(.45,1.0,oval))*(.77+.23*sin(.10*x-.13*y+1.0))
	return Vector2((rim-.37*sink)*field,field)

func _relief() -> ShaderMaterial:
	var image := Image.create_empty(192,128,false,Image.FORMAT_RGBA8)
	for y in image.get_height():
		for x in image.get_width():
			var dx := ((x+.5)/image.get_width()-.5)*WIDTH*1000.
			var dy := (.5-(y+.5)/image.get_height())*HEIGHT*1000.
			var impression := _pressure(dx,dy)
			var gx := (_pressure(dx+.19,dy).x-_pressure(dx-.19,dy).x)/.38
			var gy := (_pressure(dx,dy+.19).x-_pressure(dx,dy-.19).x)/.38
			var normal := Vector3(-gx,-gy,1.).normalized()
			image.set_pixel(x,y,Color(.5+.5*normal.x,.5+.5*normal.y,clampf(.5+impression.x,0.,1.),impression.y))
	image.generate_mipmaps()
	var texture := PortableCompressedTexture2D.new()
	texture.keep_compressed_buffer = true
	texture.create_from_image(image, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	var shader := Shader.new()
	shader.code = """shader_type spatial;
render_mode cull_back, depth_draw_never;
uniform sampler2D face : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D weave : filter_linear_mipmap, repeat_disable;
uniform vec4 skin_tint : source_color = vec4(1.0);
uniform float roughness = 0.82;
uniform float sheen = 0.32;
void fragment() {
	vec4 relief = texture(weave,UV2);
	if (relief.a < .015) { discard; }
	vec3 native_tone = texture(face,UV).rgb * skin_tint.rgb;
	float pressure = max(0.0,.5-relief.b);
	float crest = max(0.0,relief.b-.5);
	ALBEDO = native_tone*(1.0 + vec3(.12,-.32,-.34)*pressure + .22*crest);
	vec2 slope = relief.rg*2.0-1.0;
	NORMAL_MAP = vec3(slope,sqrt(max(.01,1.0-dot(slope,slope))))*.5+.5;
	NORMAL_MAP_DEPTH = .78;
	ALPHA = relief.a*.86;
	ROUGHNESS = roughness;
	SPECULAR = sheen;
}"""
	var material := ShaderMaterial.new()
	material.shader=shader
	material.set_shader_parameter("weave",texture)
	return material
