extends SceneTree
## Cut opaque, tapered locks from Kael's actual fitted scalp. His old hair
## supplies the undercoat between locks and his repaired face stays intact.

const ACTOR := "player_kael|res://assets_external/design_pack_v1/humans/P01_Kael.glb"
const OUT := "res://assets/characters/kael_hunter_hair.res"
const ORIGIN := Vector3(0.0, 1.704, -0.016)
const CROWN := Vector3(-0.16, 0.938, -0.31)
const ROWS := 11
const WIDTHS := [-1.0, -.68, -.26, .02, .37, .72, 1.0, .06]
const HEIGHTS := [-.20, .43, .83, 1.0, .71, .32, -.20, -.58]

var cap: Array[PackedVector3Array] = []
var edge := PackedFloat32Array()
var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var rain_offsets := PackedVector3Array()
var rain_normals := PackedVector3Array()
var turn_offsets := PackedVector3Array()
var turn_normals := PackedVector3Array()
var colors := PackedColorArray()
var texcoords := PackedVector2Array()
var bones := PackedInt32Array()
var weights := PackedFloat32Array()
var fine := PackedInt32Array()
var middle := PackedInt32Array()
var far := PackedInt32Array()
var head := -1

func _initialize() -> void:
	var actors: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var actor: Node = load(str(actors[ACTOR].path)).instantiate()
	var body := actor.find_child("P01_MotionFittedAssembly", true, false) as MeshInstance3D
	if body != null:
		for i in body.skin.get_bind_count():
			if body.skin.get_bind_name(i) == &"Head": head = i
		for surface in body.mesh.get_surface_count():
			if body.mesh.surface_get_name(surface) == "Kael_P01_AuthoredClothesAtlas":
				_read_cap(body.mesh.surface_get_arrays(surface))
	actor.free()
	if cap.is_empty() or head < 0:
		push_error("Kael's native hair cap and head bind are required.")
		quit(1)
		return
	_trace_hairline()
	# Roots of the crown strokes share a spiral, then fan toward the temple
	# and nape. Vary the lengths through each rank so there is no straight
	# band of tips around the head.
	_rank(0, 7, 0.038, 0.36, 0.014, 0.90)
	_rank(1, 13, 0.21, 0.64, 0.020, 0.58)
	_rank(2, 17, 0.40, 0.85, 0.020, 0.36)
	_rank(3, 22, 0.57, 1.01, 0.0165, 0.22)
	_rank(4, 17, 0.73, 1.055, 0.014, 0.13)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = texcoords
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = fine
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
	mesh.add_blend_shape(&"RainOnTheRoad")
	mesh.add_blend_shape(&"TurnAtTheNape")
	var rain := []
	rain.resize(Mesh.ARRAY_MAX)
	rain[Mesh.ARRAY_VERTEX] = rain_offsets
	rain[Mesh.ARRAY_NORMAL] = rain_normals
	var follow := []
	follow.resize(Mesh.ARRAY_MAX)
	follow[Mesh.ARRAY_VERTEX] = turn_offsets
	follow[Mesh.ARRAY_NORMAL] = turn_normals
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [rain,follow], {0.009:middle, 0.030:far})
	mesh.surface_set_material(0, _fibre())
	mesh.surface_set_name(0, "KaelsCrownAndNape")
	mesh.resource_name = "Kael's short, tousled road hair"
	quit(0 if ResourceSaver.save(mesh, OUT, ResourceSaver.FLAG_COMPRESS) == OK else 1)

func _read_cap(arrays: Array) -> void:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var faces: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var neighbours := {}
	var top := Vector3(0,-INF,0)
	for i in range(0,faces.size(),3):
		var a := points[faces[i]].snappedf(.00002)
		var b := points[faces[i+1]].snappedf(.00002)
		var c := points[faces[i+2]].snappedf(.00002)
		if minf(a.y,minf(b.y,c.y)) < 1.64: continue
		for v in [a,b,c]:
			if v.y > top.y: top = v
			if not neighbours.has(v): neighbours[v] = []
		neighbours[a].append(b)
		neighbours[b].append(c)
		neighbours[c].append(a)
	var connected := {}
	var stack: Array[Vector3] = [top]
	while not stack.is_empty():
		var at: Vector3 = stack.pop_back()
		if connected.has(at): continue
		connected[at] = true
		for next: Vector3 in neighbours.get(at, []):
			if not connected.has(next): stack.append(next)
	for i in range(0,faces.size(),3):
		if connected.has(points[faces[i]].snappedf(.00002)):
			cap.append(PackedVector3Array([points[faces[i]],points[faces[i+1]],points[faces[i+2]]]))

func _direction(theta: float, tilt: float) -> Vector3:
	var crown := CROWN.normalized()
	var right := Vector3.RIGHT.slide(crown).normalized()
	var front := right.cross(crown)
	return crown*cos(tilt) + (right*sin(theta) + front*cos(theta))*sin(tilt)

func _hit(theta: float, tilt: float) -> Vector3:
	var dir := _direction(theta,tilt)
	var distance := 0.0
	for tri in cap:
		var point: Variant = Geometry3D.ray_intersects_triangle(ORIGIN,dir,tri[0],tri[1],tri[2])
		if point != null: distance = maxf(distance,(Vector3(point)-ORIGIN).dot(dir))
	return ORIGIN + dir*distance if distance > 0.0 else Vector3.INF

func _trace_hairline() -> void:
	for i in 96:
		var theta := TAU*float(i)/96.0
		var inside := .62
		var outside := 2.65
		for j in 11:
			var tilt := (inside+outside)*.5
			if _hit(theta,tilt).is_finite(): inside = tilt
			else: outside = tilt
		edge.append(inside)

func _edge(theta: float) -> float:
	var index := fposmod(theta,TAU)*edge.size()/TAU
	return lerpf(edge[floori(index)%edge.size()],edge[(floori(index)+1)%edge.size()],fmod(index,1.0))

func _at(theta: float, fraction: float) -> Vector3:
	var border := _edge(theta)
	var angle := fraction * border
	var point := _hit(theta,angle)
	if point.is_finite(): return point
	# Cropped nape and temple tips may overhang by a centimetre. Continue
	# tangentially from two points on his hair instead of raycasting his ear.
	var t := minf(angle, border) - .027
	var root_point := _hit(theta,t)
	var previous := _hit(theta,t-.067)
	if root_point.is_finite() and previous.is_finite():
		return root_point + (root_point-previous)*((angle-t)/.067)
	var dir := _direction(theta,angle)
	var radius := 1.0 / (dir/Vector3(.095,.114,.103)).length()
	return ORIGIN + dir*radius

func _rank(rank: int, count: int, start: float, stop: float, width: float, turn: float) -> void:
	for i in count:
		var phase := TAU*(float(i)+.31*rank+.14*sin(i*2.7+rank))/count
		var begin := start + .023*sin(2.6*i+.7*rank)
		var end := stop + .040*cos(1.8*i-.4*rank)
		if rank==4 and cos(phase)>.40: end = minf(end, .99)
		var arc := turn*(1.0 + .19*sin(i*1.62+rank))
		_lock(rank, i, phase, begin, end, width*(1.0+.16*cos(i*2.3-rank)), arc)

func _lock(rank: int, id: int, theta: float, start: float, end: float, width: float, turn: float) -> void:
	var points := PackedVector3Array()
	var damp_points := PackedVector3Array()
	var side_a := PackedVector3Array()
	var side_b := PackedVector3Array()
	for j in ROWS:
		var t := float(j)/(ROWS-1)
		var rake := turn*(1.0-pow(1.0-t,1.48)) + .054*sin(PI*t)*sin(theta*2.0+rank)
		var angle := theta + rake
		var fraction := lerpf(start,end,t)
		points.append(_at(angle, fraction))
		# Water brings neighbouring ends into little groups. Each root stays
		# where it grew, and the groups follow the surface of his own scalp.
		var ends := smoothstep(.10, 1.0, t)
		# Let the free length of each cut respond to a turn. The nape has the
		# longest ends; keep the short hair over his ears against the scalp.
		var nape := .5 - .5*cos(angle)
		var sweep := (.018 + .112*nape*nape)*smoothstep(.14,.99,t)*clampf((fraction-.28)/.68,0.,1.)
		side_a.append(_at(angle+sweep,fraction))
		side_b.append(_at(angle-sweep,fraction))
		var gather := -.105 * sin(7.0 * angle + .36 * sin(angle * 3.0))
		var lower := .020 if rank >= 3 else .008
		if rank == 4 and cos(angle) > .40:
			lower = minf(lower, maxf(0.0, .996 - fraction))
		damp_points.append(_at(angle + gather * ends, fraction + lower * ends))
	var first := vertices.size()
	var seed := .5+.5*sin(id*1.91+rank*2.3)
	var tone := Color("#493d32").lerp(Color("#655545"),seed*.67)
	if rank>=3 and absf(sin(theta))>.78: tone = tone.lerp(Color("#766d60"), .12+.09*seed)
	for j in ROWS:
		var t := float(j)/(ROWS-1)
		var direction := (points[mini(j+1,ROWS-1)]-points[maxi(j-1,0)]).normalized()
		var outward := (points[j]-ORIGIN).slide(direction).normalized()
		var across := direction.cross(outward).normalized()
		var damp_direction := (damp_points[mini(j+1,ROWS-1)]-damp_points[maxi(j-1,0)]).normalized()
		var damp_out := (damp_points[j]-ORIGIN).slide(damp_direction).normalized()
		var damp_across := damp_direction.cross(damp_out).normalized()
		var direction_a := (side_a[mini(j+1,ROWS-1)]-side_a[maxi(j-1,0)]).normalized()
		var direction_b := (side_b[mini(j+1,ROWS-1)]-side_b[maxi(j-1,0)]).normalized()
		var out_a := (side_a[j]-ORIGIN).slide(direction_a).normalized()
		var out_b := (side_b[j]-ORIGIN).slide(direction_b).normalized()
		var across_a := direction_a.cross(out_a).normalized()
		var across_b := direction_b.cross(out_b).normalized()
		var soaked := smoothstep(.05, .86, t)
		var spread := maxf(.025, pow(maxf(0,sin(PI*pow(t,.80))),.68))
		var high := (.0048 + seed*.0025 + (.0015 if rank>2 else 0.0))*spread
		for k in WIDTHS.size():
			var w := float(WIDTHS[k])
			var h := float(HEIGHTS[k])
			var normal := (outward + across*w*1.12).normalized() if k!=7 else -outward
			var curl := .0027 * smoothstep(.70,.94,t) * (1.0-.70*smoothstep(.95,1.0,t))
			var embed := lerpf(-.0016, .0008, smoothstep(0,.23,t))
			var dry_point := points[j] + across*(w*width*spread) + outward*(embed+h*high+curl - .0017*w*w*spread)
			var damp_width := w * width * spread * lerpf(1.0, .56 + .12*seed, soaked)
			var damp_lift := embed + h*high*lerpf(1.0,.44,soaked) + curl*(1.0-soaked) - .0017*w*w*spread
			var damp_point := damp_points[j] + damp_across*damp_width + damp_out*damp_lift
			var damp_normal := (damp_out + damp_across*w*lerpf(1.12,.81,soaked)).normalized() if k!=7 else -damp_out
			vertices.append(dry_point)
			normals.append(normal)
			rain_offsets.append(damp_point - dry_point)
			rain_normals.append(damp_normal - normal)
			var width_at := w*width*spread
			var depth_at := embed+h*high+curl-.0017*w*w*spread
			turn_offsets.append(.5*(side_a[j]-side_b[j]+(across_a-across_b)*width_at+(out_a-out_b)*depth_at))
			var n_a := (out_a+across_a*w*1.12).normalized() if k!=7 else -out_a
			var n_b := (out_b+across_b*w*1.12).normalized() if k!=7 else -out_b
			turn_normals.append(.5*(n_a-n_b))
			var color := tone.lerp(Color("#302a26"), 0.42 if k in [0,6,7] else 0.05)
			color = color.lerp(Color("#796c5b"), (0.19 if k==3 else 0.04)*spread)
			colors.append(color)
			texcoords.append(Vector2(.5+.5*w + .075*seed,t*.96+.022*seed))
			bones.append_array(PackedInt32Array([head,0,0,0]))
			weights.append_array(PackedFloat32Array([1,0,0,0]))
	_indices(fine, first, [0,1,2,3,4,5,6,7,0], 1)
	_indices(middle, first, [0,2,3,5,6,7,0], 2)
	if rank >= 2 or id%2 == 0:
		_indices(far, first, [0,3,6,7,0], 5)

func _indices(target: PackedInt32Array, first: int, columns: Array, step: int) -> void:
	for row in range(0,ROWS-1,step):
		var stride := WIDTHS.size()
		var a := first + row*stride
		var b := first + mini(row+step,ROWS-1)*stride
		for k in columns.size()-1:
			var lo := int(columns[k])
			var hi := int(columns[k+1])
			target.append_array(PackedInt32Array([a+lo,a+hi,b+lo,a+hi,b+hi,b+lo]))

func _fibre() -> StandardMaterial3D:
	var image := Image.create_empty(128,128,false,Image.FORMAT_RGB8)
	for y in 128:
		for x in 128:
			var u := x/128.0
			var v := y/128.0
			var comb := .5+.5*cos(TAU*(u*13.0 + .14*sin(TAU*(u+v)) + .08*sin(TAU*(2.0*v-u))))
			var fine_strand := .5+.5*cos(TAU*(u*31.0-.13*sin(TAU*v)))
			var value := .78+.14*comb+.07*fine_strand
			image.set_pixel(x,y,Color(value,value,value))
	image.generate_mipmaps()
	var textile := PortableCompressedTexture2D.new()
	textile.set_keep_compressed_buffer(true)
	textile.create_from_image(image,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	var mat := StandardMaterial3D.new()
	mat.resource_name = "Kael's dark umber hair, ash-brown ends"
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.albedo_texture = textile
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = .76
	return mat
