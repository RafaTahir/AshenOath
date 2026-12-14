extends SceneTree

## Two films on Nera's original facial triangles. The healed lip keeps its
## own furrows and small raised ridge. Road clay is a separate removable film.
const SOURCE := "res://assets_external/characters_prepared/opening/bf1d22ef816048a229ef8e40.scn"
const TARGET := "res://assets/characters/nera_lower_lip_scar.res"
const SCAR_XY := Vector2(-.012,1.5778)
const SCAR_SIZE := Vector2(.0172,.0068)
const MUD_XY := Vector2(.046,1.619)
const MUD_SIZE := Vector2(.041,.028)
const MOUTH_LIFT := .000085
var anchor := {}

func _initialize() -> void:
	var actor := (load(SOURCE) as PackedScene).instantiate()
	var body := actor.find_child("C12_MotionFittedAssembly",true,false) as MeshInstance3D
	var original := body.mesh.surface_get_arrays(0)
	var scar := _cut(original,true)
	var clay := _cut(original,false)
	actor.free()
	if scar == null or clay == null or anchor.is_empty():
		push_error("Nera's lip and cheek need their original facial skin.")
		quit(1)
		return
	scar.set_meta("touch",anchor)
	scar.set_meta("arrival_clay",clay)
	var error := ResourceSaver.save(scar,TARGET,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if error == OK: print("Baked Nera's scar ",anchor.center," outward ",anchor.outward," and first-arrival clay.")
	else: push_error(error_string(error))
	quit(error)

func _cut(original: Array, lip: bool) -> ArrayMesh:
	var source: PackedVector3Array = original[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = original[Mesh.ARRAY_NORMAL]
	var triangles: PackedInt32Array = original[Mesh.ARRAY_INDEX]
	var src_slots: PackedInt32Array = original[Mesh.ARRAY_BONES]
	var src_weights: PackedFloat32Array = original[Mesh.ARRAY_WEIGHTS]
	var stride := src_slots.size()/source.size()
	var points := PackedVector3Array()
	var directions := PackedVector3Array()
	var uv := PackedVector2Array()
	var tangents := PackedFloat32Array()
	var slots := PackedInt32Array()
	var weights := PackedFloat32Array()
	var indices := PackedInt32Array()
	var remap := {}
	var box := SCAR_SIZE if lip else MUD_SIZE
	var mid := SCAR_XY if lip else MUD_XY
	var lift := MOUTH_LIFT if lip else .00014
	for face in range(0,triangles.size(),3):
		var ids := [triangles[face],triangles[face+1],triangles[face+2]]
		var a: Vector3 = source[ids[0]]
		var b: Vector3 = source[ids[1]]
		var c: Vector3 = source[ids[2]]
		var lo := a.min(b).min(c)
		var hi := a.max(b).max(c)
		if hi.x<mid.x-.5*box.x or lo.x>mid.x+.5*box.x or lo.y>mid.y+.5*box.y or hi.y<mid.y-.5*box.y: continue
		if hi.z < (.077 if lip else .050) or (normals[ids[0]]+normals[ids[1]]+normals[ids[2]]).z < .42: continue
		for slot: int in ids:
			if not remap.has(slot):
				var p := source[slot]
				var n := normals[slot]
				var t := Vector3.RIGHT.slide(n).normalized()
				remap[slot] = points.size()
				points.append(p+n*lift)
				directions.append(n)
				tangents.append_array(PackedFloat32Array([t.x,t.y,t.z,-1.]))
				uv.append(Vector2(.5+(p.x-mid.x)/box.x,.5-(p.y-mid.y)/box.y))
				for k in stride:
					slots.append(src_slots[slot*stride+k])
					weights.append(src_weights[slot*stride+k])
			indices.append(remap[slot])
		if not lip: continue
		var ab := Vector2(b.x-a.x,b.y-a.y)
		var ac := Vector2(c.x-a.x,c.y-a.y)
		var det := ab.cross(ac)
		if absf(det)<1e-10: continue
		var sample := SCAR_XY-Vector2(a.x,a.y)
		var v := sample.cross(ac)/det
		var w := ab.cross(sample)/det
		var bary := PackedFloat32Array([1.-v-w,v,w])
		if minf(bary[0],minf(v,w))<0: continue
		var center := a*bary[0]+b*v+c*w
		if anchor.is_empty() or center.z > (anchor.center as Vector3).z:
			_anchor(ids,bary,source,normals,src_slots,src_weights,stride)
	if indices.is_empty(): return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = directions
	arrays[Mesh.ARRAY_TANGENT] = tangents
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_BONES] = slots
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.resource_name = "Nera's healed lower lip" if lip else "One cheek at the relief cart"
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if stride==8 else 0)
	mesh.surface_set_name(0,mesh.resource_name)
	mesh.surface_set_material(0,_paint(lip))
	return mesh

func _anchor(ids: Array, bary: PackedFloat32Array, p: PackedVector3Array, n: PackedVector3Array, slots: PackedInt32Array, weights: PackedFloat32Array, stride: int) -> void:
	var points := PackedVector3Array()
	var dirs := PackedVector3Array()
	var joints := PackedInt32Array()
	var shares := PackedFloat32Array()
	var center := Vector3.ZERO
	var outward := Vector3.ZERO
	for i in 3:
		var id: int = ids[i]
		var point := p[id]+n[id]*MOUTH_LIFT
		center += point*bary[i]
		outward += n[id]*bary[i]
		for k in stride:
			var strength := weights[id*stride+k]*bary[i]
			if strength<.0000001: continue
			points.append(point)
			dirs.append(n[id])
			joints.append(slots[id*stride+k])
			shares.append(strength)
	anchor = {"point":points,"normal":dirs,"slot":joints,"weight":shares,"center":center,"outward":outward.normalized()}

func _paint(lip: bool) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.resource_name = "Mature pale seam in weathered lip" if lip else "Flecked roadside clay"
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.texture_repeat = false
	material.roughness = .59 if lip else .92
	material.metallic_specular = .22 if lip else .12
	var width := 160
	var height := 96
	var image := Image.create_empty(width,height,false,Image.FORMAT_RGBA8)
	var relief := Image.create_empty(width,height,false,Image.FORMAT_RGB8)
	var grit := FastNoiseLite.new()
	grit.seed = 6817 if lip else 6801
	grit.frequency = .11 if lip else .19
	for y in height:
		for x in width:
			var u := (x+.5)/width
			var v := (y+.5)/height
			var grain := grit.get_noise_2d(x,y)
			var coarse := grit.get_noise_2d(x*.22,y*.22)
			var color: Color
			var relief_height: float
			if lip:
				# An old oblique split dies away toward the mouth corner. One
				# edge retains a fine pale crest; vermilion still shows through.
				var seam := .50-.46*(u-.5)+.019*sin((u-.36)*10.)+.010*coarse
				var distance := v-seam
				var tip := smoothstep(.09,.29,u)*(1.-smoothstep(.73,.91,u))
				var spread := .048+.061*tip+.019*exp(-pow((u-.58)/.14,2.))
				var ridge := exp(-pow(distance/spread,2.))*tip
				var pale := exp(-pow((distance+.019)/(.63*spread),2.))*tip
				var notch := exp(-pow((distance-.62*spread)/(.25*spread),2.))*tip
				var furrows := .5+.5*cos((u*16.+v*.54)*TAU+.70*coarse)
				color = Color("#ad7e6e").lerp(Color("#d9b59f"),clampf(.3+.66*pale+.06*grain-.18*notch,0.,1.))
				color.a = clampf((.42*ridge+.48*pale+.09*notch)*(.95+.045*grain-.065*furrows),0.,.89)
				relief_height = .46*ridge+.34*pale-.20*notch-.05*furrows*ridge
			else:
				var xy := Vector2(u-.49,v-.48)
				var smear := exp(-pow((xy.y+xy.x*.45+.030*sin(9.*u))/.15,2.)-pow(xy.x/.32,2.))
				var second := exp(-Vector2((u-.31)/.18,(v-.64)/.12).length_squared())
				var islands := smoothstep(.19,.54,smear*.72+second*.26+.39*coarse+.19*grain)
				var edge := smoothstep(.05,.18,u)*(1.-smoothstep(.79,.96,u))*smoothstep(.06,.18,v)*(1.-smoothstep(.79,.96,v))
				var crumbs := smoothstep(.44,.69,grain+.27*coarse)*smear
				color = Color("#594235").lerp(Color("#907751"),clampf(.43+.40*coarse+.28*grain,0.,1.))
				color.a = clampf((islands*(.36+.29*smear)+crumbs*.41)*edge,0.,.84)
				relief_height = color.a*(.56+.24*grain)
			image.set_pixel(x,y,color)
			relief.set_pixel(x,y,Color.from_hsv(0,0,clampf(.24+.65*relief_height,0.,1.)))
	relief.bump_map_to_normal_map(1.9 if lip else 1.2)
	material.albedo_texture = _texture(image)
	material.normal_enabled = true
	material.normal_scale = .38 if lip else .33
	material.normal_texture = _texture(relief)
	return material

func _texture(img: Image) -> PortableCompressedTexture2D:
	img.generate_mipmaps()
	var result := PortableCompressedTexture2D.new()
	result.set_keep_compressed_buffer(true)
	result.create_from_image(img,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	return result
