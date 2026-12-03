extends SceneTree
## Draw the shallow relief in Vale's anatomical forehead coordinates, then bake
## it into a cropped second UV chart on the original speaking skin triangles.
const ACTOR := "res://assets_external/characters_prepared/characters/ae95719dd448b9118c0d59d7.scn"
const OUTPUT := "res://assets/characters/vales_reading_brow.res"
const CHART := Rect2(.772,.042,.054,.047)
const RESOLUTION := Vector2i(304,218)
const SAMPLE := .00015
var pigment := Image.create_empty(RESOLUTION.x,RESOLUTION.y,false,Image.FORMAT_RGBA8)
var relief := Image.create_empty(RESOLUTION.x,RESOLUTION.y,false,Image.FORMAT_RGB8)
var painted := 0

func _initialize() -> void:
	var actor := (load(ACTOR) as PackedScene).instantiate()
	var body := actor.find_child("C09_MotionFittedAssembly",true,false) as MeshInstance3D
	var source := body.mesh.surface_get_arrays(0)
	var p: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = source[Mesh.ARRAY_NORMAL]
	var tan: PackedFloat32Array = source[Mesh.ARRAY_TANGENT]
	var uv: PackedVector2Array = source[Mesh.ARRAY_TEX_UV]
	var bones: PackedInt32Array = source[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = source[Mesh.ARRAY_WEIGHTS]
	var ix: PackedInt32Array = source[Mesh.ARRAY_INDEX]
	var stride := int(bones.size()/p.size())
	var positions := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var atlas := PackedVector2Array()
	var crop := PackedVector2Array()
	var binds := PackedInt32Array()
	var skin := PackedFloat32Array()
	var indices := PackedInt32Array()
	var keep := {}
	pigment.fill(Color(1.,1.,1.,0.))
	relief.fill(Color(.5,.5,1.))
	for i in range(0,ix.size(),3):
		var a := ix[i]
		var b := ix[i+1]
		var c := ix[i+2]
		var mid := (p[a]+p[b]+p[c])/3.
		if absf(mid.x)>.077 or mid.y < 1.668 or mid.y > 1.735 or mid.z < .024: continue
		if (n[a]+n[b]+n[c]).normalized().z < .33: continue
		var ua := (uv[a]-CHART.position)/CHART.size
		var ub := (uv[b]-CHART.position)/CHART.size
		var uc := (uv[c]-CHART.position)/CHART.size
		var lo := ua.min(ub).min(uc)
		var hi := ua.max(ub).max(uc)
		if lo.x>1. or lo.y>1. or hi.x<0. or hi.y<0.: continue
		_paint_triangle(p[a],p[b],p[c], n[a],n[b],n[c], ua,ub,uc)
		for original: int in [a,b,c]:
			if not keep.has(original):
				keep[original] = positions.size()
				positions.append(p[original]+n[original]*.00017)
				normals.append(n[original])
				atlas.append(uv[original])
				crop.append((uv[original]-CHART.position)/CHART.size)
				if tan.size() == p.size()*4:
					tangents.append_array(tan.slice(original*4,original*4+4))
				for j in stride:
					binds.append(bones[original*stride+j])
					skin.append(weights[original*stride+j])
			indices.append(int(keep[original]))
	actor.free()
	if painted == 0 or indices.is_empty() or tangents.is_empty():
		push_error("The forehead's skinned and tangent-mapped chart is unavailable.")
		quit(1)
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=positions
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_TANGENT]=tangents
	arrays[Mesh.ARRAY_TEX_UV]=atlas
	arrays[Mesh.ARRAY_TEX_UV2]=crop
	arrays[Mesh.ARRAY_BONES]=binds
	arrays[Mesh.ARRAY_WEIGHTS]=skin
	arrays[Mesh.ARRAY_INDEX]=indices
	var drawing := StandardMaterial3D.new()
	drawing.resource_name = "Shallow forehead furrows and the folds between Vale's brows"
	drawing.detail_enabled = true
	drawing.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2
	drawing.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	drawing.detail_albedo = _texture(pigment)
	drawing.detail_normal = _texture(relief)
	var mesh := ArrayMesh.new()
	mesh.resource_name = "Vale's reading brow on her speaking skin"
	var flags := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if stride == 8 else 0
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},flags)
	mesh.surface_set_name(0,"Anatomical brow and forehead")
	mesh.surface_set_material(0,drawing)
	var result := ResourceSaver.save(mesh,OUTPUT,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if result != OK: push_error(error_string(result))
	else: print("Baked ",OUTPUT," from ",indices.size()/3," facial triangles")
	quit(result)

func _paint_triangle(a: Vector3,b: Vector3,c: Vector3,na: Vector3,nb: Vector3,nc: Vector3,ua: Vector2,ub: Vector2,uc: Vector2) -> void:
	var ab := ub-ua
	var ac := uc-ua
	var det := ab.cross(ac)
	if absf(det)<.00000001: return
	var du := ((b-a)*ac.y-(c-a)*ab.y)/det
	var dv := ((c-a)*ab.x-(b-a)*ac.x)/det
	var size := Vector2(RESOLUTION)
	var first := Vector2i((ua.min(ub).min(uc)*size).floor()).max(Vector2i.ZERO)
	var last := Vector2i((ua.max(ub).max(uc)*size).ceil()).min(RESOLUTION)
	for y in range(first.y,last.y):
		for x in range(first.x,last.x):
			var from_a := (Vector2(x+.5,y+.5)/size)-ua
			var wb := from_a.cross(ac)/det
			var wc := ab.cross(from_a)/det
			var wa := 1.-wb-wc
			if minf(wa,minf(wb,wc))<-.00005: continue
			var p := a*wa + b*wb + c*wc
			var shape := _folds(p.x,p.y)
			if absf(shape)<.000002: continue
			var gx := (_folds(p.x+SAMPLE,p.y)-_folds(p.x-SAMPLE,p.y))/(SAMPLE*2.)
			var gy := (_folds(p.x,p.y+SAMPLE)-_folds(p.x,p.y-SAMPLE))/(SAMPLE*2.)
			var normal := (na*wa+nb*wb+nc*wc).normalized()
			var along := du.slide(normal).normalized()
			var across := dv.slide(normal).slide(along).normalized()
			var grade := Vector3(gx,gy,0.)
			var fine := Vector3(-grade.dot(along),grade.dot(across),1.).normalized()
			relief.set_pixel(x,y,Color(.5+fine.x*.5,.5+fine.y*.5,.5+fine.z*.5))
			var shade := clampf(1.+shape*126.,.86,1.)
			var opacity := smoothstep(.000002,.000030,absf(shape))
			pigment.set_pixel(x,y,Color(shade,shade-.009*(1.-shade),shade-.014*(1.-shade),opacity))
			painted += 1

func _folds(x: float,y: float) -> float:
	# Three differently pitched, interrupted folds; they narrow near the
	# temples and gather to either side of the nose rather than crossing it.
	var broad := 0.
	for row in 3:
		var stretch: float = [.064,.057,.047][row]
		var center: float = [.001,-.006,.008][row]
		var half := (x-center)/stretch
		var edge := 1.-smoothstep(.57,1.,absf(half))
		if edge <= 0.: continue
		var arch := .0017*sin(half*3.8+row*.68)+.00043*cos(half*9.8-row*.5)
		var center_y: float = [1.6925,1.701,1.7106][row]
		center_y += arch + .0024*(1.-half*half) - .0012*half
		var split := 1.-.75*exp(-pow((x-[.009,-.021,.027][row])/.0034,2.))
		var width := lerpf(.00072,.00125,edge)*(.97+.12*cos(half*3.4))
		var d := (y-center_y)/width
		var depth: float = [.00076,.00072,.00046][row]
		broad += edge*split*depth*(-exp(-d*d)+.45*exp(-pow((d-1.65)/1.12,2.))+.18*exp(-pow((d+1.8)/1.35,2.)))
	# Short glabellar returns, oblique to the transverse folds. The genuine
	# eyebrow and lid textures stay exposed beneath them.
	for side: int in [-1,1]:
		var length := (y-1.685)/(.0074 if side<0 else .0057)
		var edge := 1.-smoothstep(.25,1.,absf(length))
		var position := side*(.0068+.0014*length+.0012*length*length)
		var d := (x-position)/.00095
		broad += edge*.00054*(-exp(-d*d)+.39*exp(-pow((d-side*1.6)/1.18,2.)))
	return broad

func _texture(img: Image) -> PortableCompressedTexture2D:
	img.generate_mipmaps()
	var texture := PortableCompressedTexture2D.new()
	texture.set_keep_compressed_buffer(true)
	texture.create_from_image(img,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	return texture
