extends SceneTree

## Bake one patch directly from Vale's facial triangles. Reusing the original
## vertices and their four bind weights keeps the stain with her speaking skin.
const SOURCE := "res://assets_external/characters_prepared/characters/ae95719dd448b9118c0d59d7.scn"
const OUT := "res://assets/characters/vale_archive_ink.res"
const CENTER := Vector3(.048,1.630,.06840)
const OUTWARD := Vector3(.489,-.069,.867)
const SIZE := Vector2(.048,.022)
const MARK_UV := Vector2(.43,.49)
const LIFT := .00012
var tangent := Vector3(.867,.080,-.489).slide(OUTWARD.normalized()).normalized()
var up := OUTWARD.normalized().cross(tangent).normalized()
var contact: Dictionary = {}

func _uv(p: Vector3) -> Vector2:
	var d := p-CENTER
	return Vector2(.5+d.dot(tangent)/SIZE.x, .5-d.dot(up)/SIZE.y)

func _initialize() -> void:
	var actor := (load(SOURCE) as PackedScene).instantiate()
	var body := actor.find_child("C09_MotionFittedAssembly",true,false) as MeshInstance3D
	var source := body.mesh.surface_get_arrays(0)
	var p: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = source[Mesh.ARRAY_NORMAL]
	var j: PackedInt32Array = source[Mesh.ARRAY_BONES]
	var w: PackedFloat32Array = source[Mesh.ARRAY_WEIGHTS]
	var tr: PackedInt32Array = source[Mesh.ARRAY_INDEX]
	var stride := j.size()/p.size()
	var points := PackedVector3Array()
	var directions := PackedVector3Array()
	var uv := PackedVector2Array()
	var slot := PackedInt32Array()
	var influence := PackedFloat32Array()
	var faces := PackedInt32Array()
	var remap := {}
	for i in range(0,tr.size(),3):
		var a := tr[i]
		var b := tr[i+1]
		var c := tr[i+2]
		var middle := (p[a]+p[b]+p[c])/3.
		if middle.x < .010 or middle.x > .085 or middle.z < .025 or absf(middle.y-CENTER.y)>.035: continue
		if (n[a]+n[b]+n[c]).normalized().dot(OUTWARD)<.54: continue
		var ua := _uv(p[a])
		var ub := _uv(p[b])
		var uc := _uv(p[c])
		var low := ua.min(ub).min(uc)
		var high := ua.max(ub).max(uc)
		if low.x>1. or low.y>1. or high.x<0. or high.y<0.: continue
		for source_id: int in [a,b,c]:
			if not remap.has(source_id):
				remap[source_id]=points.size()
				points.append(p[source_id]+n[source_id]*LIFT)
				directions.append(n[source_id])
				uv.append(_uv(p[source_id]))
				for column in stride:
					slot.append(j[source_id*stride+column])
					influence.append(w[source_id*stride+column])
			faces.append(int(remap[source_id]))
		var basis_det := (ub-ua).cross(uc-ua)
		if absf(basis_det)<.000001: continue
		var b1 := (MARK_UV-ua).cross(uc-ua)/basis_det
		var b2 := (ub-ua).cross(MARK_UV-ua)/basis_det
		if minf(1.-b1-b2,minf(b1,b2)) < -.00001: continue
		_keep_contact([a,b,c],PackedFloat32Array([1.-b1-b2,b1,b2]),p,n,j,w,stride)
	actor.free()
	if contact.is_empty() or faces.is_empty():
		push_error("Vale's left cheek is absent from the fitted anatomy.")
		quit(1)
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX]=points
	arr[Mesh.ARRAY_NORMAL]=directions
	arr[Mesh.ARRAY_TEX_UV]=uv
	arr[Mesh.ARRAY_BONES]=slot
	arr[Mesh.ARRAY_WEIGHTS]=influence
	arr[Mesh.ARRAY_INDEX]=faces
	var mat := StandardMaterial3D.new()
	mat.resource_name = "Blue ink transferred across the cheekbone"
	mat.albedo_texture = _make_ink()
	mat.texture_repeat = false
	mat.roughness = .86
	mat.metallic_specular = .18
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var ink := ArrayMesh.new()
	ink.resource_name = "Vale's archive ink on the left cheek"
	var flags := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if stride == 8 else 0
	ink.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr,[],{},flags)
	ink.surface_set_name(0,"Dried blue ink from the record room")
	ink.surface_set_material(0,mat)
	ink.set_meta("touch",contact)
	var err := ResourceSaver.save(ink,OUT,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if err == OK: print("Baked Vale archive ink. Mark ", contact.center, " outward ",contact.outward,", native triangles ",faces.size()/3)
	else: push_error(error_string(err))
	quit(err)

func _keep_contact(ids: Array, amount: PackedFloat32Array, p: PackedVector3Array, n: PackedVector3Array,
		slots: PackedInt32Array, weights: PackedFloat32Array, stride: int) -> void:
	var pp := PackedVector3Array()
	var nn := PackedVector3Array()
	var bs := PackedInt32Array()
	var ww := PackedFloat32Array()
	var center := Vector3.ZERO
	var outward := Vector3.ZERO
	for corner in 3:
		var id := int(ids[corner])
		var point := p[id]+n[id]*LIFT
		center += amount[corner]*point
		outward += amount[corner]*n[id]
		for c in stride:
			var weight := amount[corner]*weights[id*stride+c]
			if weight<=.000001: continue
			pp.append(point)
			nn.append(n[id])
			bs.append(slots[id*stride+c])
			ww.append(weight)
	contact={"point":pp,"normal":nn,"slot":bs,"weight":ww,"center":center,"outward":outward.normalized()}

func _make_ink() -> PortableCompressedTexture2D:
	var width := 256
	var height := 128
	var image := Image.create_empty(width,height,false,Image.FORMAT_RGBA8)
	var pores := FastNoiseLite.new()
	pores.seed = 5798
	pores.frequency = .245
	var fibers := FastNoiseLite.new()
	fibers.seed = 5799
	fibers.frequency = .057
	for y in height:
		for x in width:
			var u := (x+.5)/width
			var v := (y+.5)/height
			# A rounded first contact above the hollow of the cheek trails
			# into dry ridges. It is bluer and denser at the short loaded end.
			var path := .54-.15*(u-.36)+.065*sin(5.7*u+.38)
			var rough := pores.get_noise_2d(x,y)
			var coarse := fibers.get_noise_2d(x,y)
			var spread := .095+.065*exp(-pow((u-.34)/.18,2))-.05*smoothstep(.53,.87,u)
			var strip := (v-path+.009*coarse)/spread
			var pickup := smoothstep(.095,.26,u)*(1.-smoothstep(.48,.895,u))
			var core := exp(-strip*strip*1.2)*pickup
			var contact_ridge := .56+.44*smoothstep(-.5,.62,
				sin((v-path)*135.+18.*pow(u-.32,2)+1.45*coarse))
			var dry := smoothstep(-.44,.19,rough+.78*(.50-u)+.16*coarse)
			var print_alpha := core*(.20+.62*contact_ridge*dry)
			var streak := exp(-pow((v-path-.133-.020*cos(8.2*u))/.018,2)) * smoothstep(.22,.34,u)*(1.-smoothstep(.48,.68,u))
			var residue := exp(-pow((v-path+.10+.026*sin(7*u))/.013,2))*smoothstep(.48,.62,u)*(1.-smoothstep(.67,.82,u))
			var spot := exp(-Vector2((u-.198)/.024,(v-.67)/.038).length_squared())
			var alpha := clampf(print_alpha+.25*streak*(.4+.6*dry)+.17*residue*dry+.33*spot,0.,.76)
			var wash := smoothstep(.08,.53,core)*(.54+.18*coarse+.19*contact_ridge)
			var pigment := Color("#4a6681").lerp(Color("#263e5e"),wash)
			pigment.a=alpha
			image.set_pixel(x,y,pigment)
	image.generate_mipmaps()
	var tex := PortableCompressedTexture2D.new()
	tex.set_keep_compressed_buffer(true)
	tex.create_from_image(image,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	return tex
