extends SceneTree
## Fit a child's folded wool cap through the existing right front of C06's belt.
## His buckle occupies centre front and his grain packet sits on the other hip.

const ACTOR := "saga_odran|res://assets_external/design_pack_v1/humans/C06_Farmer_Toma.glb"
const OUT := "res://assets/characters/toma_pells_knit_cap.res"
const COLS := 65
const ROWS := 29
const WAIST_Z := -.026
var garment: Array[Array] = []
var patches: Array[Vector4i] = []
var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var uv := PackedVector2Array()
var colours := PackedColorArray()
var binds := PackedInt32Array()
var weights := PackedFloat32Array()
var triangles := PackedInt32Array()
var distant := PackedInt32Array()

func _initialize() -> void:
	var actors: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var person: Node = load(str(actors[ACTOR].path)).instantiate()
	var body := person.find_child("C06_MotionFittedAssembly",true,false) as MeshInstance3D
	for surface in [1,2]:
		var arr := body.mesh.surface_get_arrays(surface)
		var p: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var index: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		for i in range(0,index.size(),3):
			var a := p[index[i]]
			var b := p[index[i+1]]
			var c := p[index[i+2]]
			var high := a.max(b).max(c)
			var low := a.min(b).min(c)
			if high.y >= .901 and low.y <= 1.098 and low.x < -.014 and high.z > WAIST_Z:
				patches.append(Vector4i(garment.size(),index[i],index[i+1],index[i+2]))
		garment.append(arr)
	for row in ROWS:
		var t := float(row)/(ROWS-1)
		for col in COLS:
			var a := TAU * col/(COLS-1)
			var point := _stitch(a,t,0)
			if point.is_empty():
				push_error("C06's belt and tunic do not support this cap fold.")
				person.free()
				quit(1)
				return
			_vertex(point,Vector2(float(col)/(COLS-1)*5.0,t*4.3),Color("#a3957d"))
	_connect(0,ROWS,1)
	# A turned-up ribbed brim encircles the fabric. Its top doubles back onto
	# the crown, and the lower edge rolls under to an actual hollow opening.
	var cuff_start := vertices.size()
	var rings := [[.991,.0002],[.996,.0028],[.983,.0064],[.946,.0081],
		[.898,.0087],[.850,.0089],[.80,.0086],[.771,.0064],[.764,.0030],[.776,.0011]]
	for row in rings.size():
		var t := float(rings[row][0])
		for col in COLS:
			var a := TAU*col/(COLS-1)
			var rib := (.0010+.00075*cos(a*32.0))*sin(PI*row/(rings.size()-1))
			var point := _stitch(a,t,float(rings[row][1])+rib)
			var yarn := Color("#aaa08b") if row in [3,4] else Color("#978d78")
			_vertex(point,Vector2(float(col)/(COLS-1)*5.0,t*4.3),yarn)
	_connect(cuff_start,rings.size(),1,true)
	# The inner lip is a separate inward return below the folded opening. It
	# leaves a dark narrow channel between the front and back of the brim.
	var inside_start := vertices.size()
	for row in 3:
		for col in COLS:
			var a := TAU*col/(COLS-1)
			var point := _stitch(a,1.-row*.018,-.0005)
			point.at -= Vector3(sin(point.angle),0,cos(point.angle))*.0012
			_vertex(point,Vector2(float(col)/(COLS-1)*5.0,4.32+row*.018),Color("#5e574b"))
	_connect(inside_start,3,1,true)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_BONES] = binds
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = triangles
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{.017:distant})
	mesh.surface_set_material(0,_wool())
	mesh.surface_set_name(0,"FoldedCapAndTurnedBrim")
	mesh.resource_name = "Pell's little knitted cap, tucked through Toma's belt"
	var rest := _stitch(.03,.873,.0102)
	mesh.set_meta("touch_point",rest.at)
	mesh.set_meta("touch_indices",rest.bones)
	mesh.set_meta("touch_weights",rest.weights)
	var result := ResourceSaver.save(mesh,OUT,ResourceSaver.FLAG_COMPRESS)
	person.free()
	if result == OK: print("Built ",OUT)
	else: push_error(error_string(result))
	quit(result)

func _stitch(a: float, t: float, cuff: float) -> Dictionary:
	var u := sin(a)
	var front := (1.+cos(a))*.5
	var fullness := smoothstep(.11,.75,t)
	var angle := -.685-.119*t + (.153+.285*fullness)*u
	var y := 1.084-.164*t-.013*u*t + .007*u*u*fullness
	var d := Vector3(sin(angle),0,cos(angle))
	var side := Vector3(cos(angle),0,-sin(angle))
	var o := Vector3(0,y,WAIST_Z)
	var contact := _support(o,d,side)
	if contact.is_empty(): return {}
	# Leave the peak inside the lower lap of his belt. Its corner and the
	# shallow central crease emerge under it before the wider cuff opens.
	var exposed := smoothstep(.18,.34,t)
	var furrow := .0042*exp(-pow((u+.19-.29*t)/.16,2)) + .0024*exp(-pow((u-.55)/.17,2))
	var thickness := (.006+.019*fullness-furrow)*front
	var surface := -.009*(1.-exposed) + exposed*(.002+thickness)
	var facing := (d*cos(a)+side*u*.48).normalized()
	contact.at = Vector3(contact.at) + d*surface + facing*cuff
	contact.normal = (facing + Vector3.UP*(.10-.18*t)).normalized()
	contact.angle = angle
	return contact

func _support(o: Vector3,d: Vector3,side: Vector3) -> Dictionary:
	var best := 0.0
	var chosen := Vector4i(-1,0,0,0)
	var bary := Vector3.ZERO
	for patch in patches:
		var p: PackedVector3Array = garment[patch.x][Mesh.ARRAY_VERTEX]
		var a := p[patch.y]
		var ab := p[patch.z]-a
		var ac := p[patch.w]-a
		if o.y < minf(a.y,minf(a.y+ab.y,a.y+ac.y)) or o.y > maxf(a.y,maxf(a.y+ab.y,a.y+ac.y)): continue
		var x := side.dot(ab)
		var z := side.dot(ac)
		var det := x*ac.y-z*ab.y
		if absf(det)<1.e-10: continue
		var s := side.dot(o-a)
		var h := o.y-a.y
		var u := (s*ac.y-z*h)/det
		var v := (x*h-s*ab.y)/det
		if u<0 or v<0 or u+v>1: continue
		var depth := d.dot(a+ab*u+ac*v-o)
		if depth>best:
			best=depth
			chosen=patch
			bary=Vector3(1.-u-v,u,v)
	if chosen.x < 0: return {}
	var source: Array = garment[chosen.x]
	var bi: PackedInt32Array = source[Mesh.ARRAY_BONES]
	var bw: PackedFloat32Array = source[Mesh.ARRAY_WEIGHTS]
	var count := bi.size()/(source[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var blend := {}
	for corner in 3:
		for slot in count:
			var at := chosen[corner+1]*count+slot
			var w := bw[at]*bary[corner]
			if w > .00001: blend[bi[at]] = float(blend.get(bi[at],0.0))+w
	var order := blend.keys()
	order.sort_custom(func(a,b): return blend[a]>blend[b])
	var ids := PackedInt32Array([0,0,0,0])
	var amounts := PackedFloat32Array([0,0,0,0])
	var total := 0.
	for i in mini(order.size(),4):
		ids[i]=order[i]
		amounts[i]=blend[ids[i]]
		total+=amounts[i]
	if total < .01: return {}
	for i in 4: amounts[i]/=total
	return {"at":o+d*best,"bones":ids,"weights":amounts}

func _vertex(p: Dictionary, coord: Vector2, colour: Color) -> void:
	vertices.append(p.at)
	normals.append(p.normal)
	uv.append(coord)
	colours.append(colour)
	binds.append_array(p.bones)
	weights.append_array(p.weights)

func _connect(start: int, rows: int, step: int, reverse: bool = false) -> void:
	for lod in [false,true]:
		var stride := 2 if lod else step
		var output := distant if lod else triangles
		for row in range(0,rows-1,stride):
			for col in range(0,COLS-1,stride):
				var a := start+row*COLS+col
				var b := start+mini(row+stride,rows-1)*COLS+col
				var w := mini(COLS-1-col,stride)
				if reverse: output.append_array(PackedInt32Array([a,b,a+w,a+w,b,b+w]))
				else: output.append_array(PackedInt32Array([a,a+w,b,a+w,b+w,b]))

func _strand(p: Vector2, a: Vector2,b: Vector2) -> float:
	var line := b-a
	var gap := p-a-line*clampf((p-a).dot(line)/line.length_squared(),0,1)
	return exp(-gap.length_squared()/.014)

func _wool() -> StandardMaterial3D:
	var image := Image.create_empty(128,128,false,Image.FORMAT_RGB8)
	for y in 128:
		for x in 128:
			var cell := Vector2(fposmod(x/16.0+.08*sin(TAU*y/64.0),1.0),fposmod(y/16.0,1.0))
			var knit := maxf(_strand(cell,Vector2(.47,.13),Vector2(.15,.88)),
				_strand(cell,Vector2(.53,.13),Vector2(.83,.88)))
			var fibre := .026*sin(TAU*(x+y)/3.2)+.017*cos(TAU*(x-y)/5.12)
			var level := .75+.20*knit+fibre
			image.set_pixel(x,y,Color(level,level,level))
	image.generate_mipmaps()
	var texture := PortableCompressedTexture2D.new()
	texture.set_keep_compressed_buffer(true)
	texture.create_from_image(image,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	var mat := StandardMaterial3D.new()
	mat.resource_name="Soft undyed heather wool"
	mat.albedo_texture=texture
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.roughness=.96
	mat.metallic_specular=.14
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	return mat
