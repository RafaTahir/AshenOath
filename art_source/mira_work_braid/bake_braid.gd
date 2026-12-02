extends SceneTree
## Dress Mira's original three head-bound locks with a plait and a pinned
## twist. Measurements are in the fitted C03 mesh's native bind space.

const ACTOR := "mira_herbalist|res://assets_external/design_pack_v1/humans/C03_Mira_Fen.glb"
const OUTPUT := "res://assets/characters/mira_work_braid.res"
const SIDES := 12

var head := -1
var points := PackedVector3Array()
var normals := PackedVector3Array()
var colours := PackedColorArray()
var uv := PackedVector2Array()
var bones := PackedInt32Array()
var weights := PackedFloat32Array()
var faces := PackedInt32Array()
var distant := PackedInt32Array()
var mesh := ArrayMesh.new()

func _initialize() -> void:
	var actors: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var actor: Node = load(str(actors[ACTOR].path)).instantiate()
	var body := actor.find_child("C03_MotionFittedAssembly", true, false) as MeshInstance3D
	for i in body.skin.get_bind_count():
		if body.skin.get_bind_name(i) == &"Head": head = i
	actor.free()
	if head < 0:
		push_error("Mira's plait needs her native head binding.")
		quit(1)
		return
	for strand in 3:
		_plait(strand)
		_gather(strand)
	_surface("Gathered dark plait", .78)
	_pin()
	_surface("Rubbed wooden hairpin", .59)
	mesh.resource_name = "Mira Fen's pinned work braid"
	var error := ResourceSaver.save(mesh, OUTPUT, ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	print("Baked Mira's work braid: ", error_string(error))
	quit(error)

func _plait(strand: int) -> void:
	var path := PackedVector3Array()
	var radii := PackedVector2Array()
	for i in 97:
		var t := i / 96.0
		var phase := TAU*(3.22*t + strand/3.0)
		var taper := lerpf(1.0, .66, t) * (1.0 - .75*smoothstep(.94, 1.0, t))
		var x := lerpf(.036, .025, smoothstep(.0, .66, t))
		# Each strand crosses over, then under the next. The old cord sits
		# in the middle along x=.025..036, z=-.105.
		path.append(Vector3(x+.019*taper*sin(phase), lerpf(1.678,1.327,t),
				-.106+.0115*taper*sin(2.0*phase)))
		radii.append(Vector2(.0140, .0085)*taper)
	_tube(path, radii, [Color("#302926"),Color("#39302b"),Color("#332b28")][strand], 5.0)

func _gather(strand: int) -> void:
	var path := PackedVector3Array()
	var radii := PackedVector2Array()
	for i in 73:
		var t := i/72.0
		var phase := TAU*(.07+.99*t)
		var fold := TAU*(2.12*t + strand/3.0)
		var bundle := sin(PI*t)
		var rx := .043 + .007*cos(fold)
		var ry := .032 + .006*cos(fold)
		path.append(Vector3(.011+rx*cos(phase), 1.663+ry*sin(phase),
				-.119-.014*bundle+.007*sin(fold)))
		radii.append(Vector2(.011, .0078) * (.65+.35*bundle))
	_tube(path, radii, [Color("#392f2b"),Color("#302926"),Color("#3c332e")][strand], 4.0)

func _pin() -> void:
	var path := PackedVector3Array()
	var radii := PackedVector2Array()
	for i in 33:
		var t := i / 32.0
		# Slight bend in a smooth darkwood pin, one slender tip and a blunt
		# flattened head. The middle disappears beneath the gathered hair.
		path.append(Vector3(lerpf(-.058,.084,t), 1.648+.041*t+.004*sin(t*PI),
				-.133+.014*sin(PI*t)-.003*t))
		var shaft := (.0012+.0025*smoothstep(0,.25,t))
		var grip := smoothstep(.71,.91,t)*(1.0-.80*smoothstep(.95,1,t))
		radii.append(Vector2(shaft+.0046*grip, shaft*.87+.0013*grip))
	_tube(path, radii, Color("#967455"), 2.8)

func _tube(path: PackedVector3Array, radius: PackedVector2Array, tone: Color, length_uv: float) -> void:
	var start := points.size()
	for row in path.size():
		var t := float(row)/(path.size()-1)
		var along := (path[mini(row+1,path.size()-1)]-path[maxi(0,row-1)]).normalized()
		var front := Vector3.FORWARD.slide(along).normalized()
		var across := along.cross(front).normalized()
		for j in SIDES+1:
			var u := float(j)/SIDES
			var a := TAU*u
			var crest := 1.0+.038*cos(3.0*a+.46*sin(t*TAU))
			var wide := radius[row].x
			var high := radius[row].y
			points.append(path[row]+crest*(across*wide*cos(a)+front*high*sin(a)))
			normals.append((across*cos(a)/wide+front*sin(a)/high).normalized())
			var light := .21+.11*cos(a*2.0+.5*sin(t*TAU))
			colours.append(tone.lerp(tone.lightened(.15),light))
			uv.append(Vector2(u, t*length_uv))
			bones.append_array(PackedInt32Array([head,0,0,0]))
			weights.append_array(PackedFloat32Array([1,0,0,0]))
	_indices(faces, start, path.size(), 1, 1)
	_indices(distant, start, path.size(), 2, 2)
	for end in [0, path.size()-1]:
		var center := points.size()
		var ring_start := start + int(end)*(SIDES+1)
		var neighbour := 1 if end == 0 else path.size()-2
		points.append(path[end])
		normals.append((path[end]-path[neighbour]).normalized())
		uv.append(Vector2(.5,.5))
		colours.append(tone)
		bones.append_array(PackedInt32Array([head,0,0,0]))
		weights.append_array(PackedFloat32Array([1,0,0,0]))
		for j in SIDES:
			var corner := ring_start+j
			if end == 0:
				faces.append_array(PackedInt32Array([center,corner+1,corner]))
				if j%2 == 0: distant.append_array(PackedInt32Array([center,corner+2,corner]))
			else:
				faces.append_array(PackedInt32Array([center,corner,corner+1]))
				if j%2 == 0: distant.append_array(PackedInt32Array([center,corner,corner+2]))

func _indices(target: PackedInt32Array, start: int, count: int, rows: int, cols: int) -> void:
	for i in range(0, count-1, rows):
		var a := start+i*(SIDES+1)
		var b := start+mini(i+rows,count-1)*(SIDES+1)
		for j in range(0, SIDES, cols):
			target.append_array(PackedInt32Array([a+j,a+j+cols,b+j,a+j+cols,b+j+cols,b+j]))

func _surface(label: String, roughness: float) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = faces
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {.022:distant})
	var surface := mesh.get_surface_count()-1
	mesh.surface_set_name(surface, label)
	var grain := Image.create_empty(96,96,false,Image.FORMAT_RGB8)
	for y in 96:
		for x in 96:
			var u := x/96.0
			var v := y/96.0
			var strand := cos(TAU*(u*15.0+.25*sin(TAU*(v+u))))
			var fine := cos(TAU*(u*28.0+.14*sin(TAU*(2.0*v-u))))
			var value := .87+.071*strand+.054*fine
			grain.set_pixel(x,y,Color(value,value,value))
	grain.generate_mipmaps()
	var texture := PortableCompressedTexture2D.new()
	texture.set_keep_compressed_buffer(true)
	texture.create_from_image(grain, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	var material := StandardMaterial3D.new()
	material.resource_name = label
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.albedo_texture = texture
	material.roughness = roughness
	mesh.surface_set_material(surface, material)
	points.clear()
	normals.clear()
	colours.clear()
	uv.clear()
	bones.clear()
	weights.clear()
	faces.clear()
	distant.clear()
