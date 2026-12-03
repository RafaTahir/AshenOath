extends SceneTree

## Dry flour on the retained C02 crown and its original cap-flattened locks.
## Everything is cut in their shared native mesh space. No new hair is added.
const ACTOR := "rook|res://assets_external/design_pack_v1/humans/C02_Rook.glb"
const CURLS := "res://assets/characters/rook_travel_curls.res"
const TARGET := "res://assets/characters/rook_bakehouse_flour.res"
const CROWN := Vector3(.0448, 1.7977, .0473)
const TEMPLE := Vector3(.0730, 1.7678, .0368)
const RUB := Vector3(.0354, 1.8084, .0357)
const EDGES_PER_LOCK := 40 # ten actual rings, each with four sides
const COARSE := Color("#a99a82")
const FLOUR := Color("#ded1bb")

var patch := SurfaceTool.new()
var noise := FastNoiseLite.new()
var grain := RandomNumberGenerator.new()
var head := -1
var strongest := -1.
var pin := Vector3.ZERO
var pin_out := Vector3.ZERO
var seeded_locks := 0
var crumbs := 0

func _initialize() -> void:
	var actors: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var actor: Node = load(str(actors[ACTOR].path)).instantiate()
	var body := actor.find_child("C02_MotionFittedAssembly", true, false) as MeshInstance3D
	var atlas := body.mesh as ArrayMesh
	var slot := atlas.surface_find_by_name("Rook_C02_AuthoredClothesAtlas")
	for i in body.skin.get_bind_count():
		if body.skin.get_bind_name(i) == &"Head": head = i
	if head < 0 or slot < 0:
		push_error("C02 retained crown and Head skin binding required")
		actor.free()
		quit(1)
		return
	var source := atlas.surface_get_arrays(slot)
	actor.free()
	var curls := load(CURLS) as ArrayMesh
	if curls == null:
		push_error("Cook Rook's travel curls before their bakehouse flour")
		quit(1)
		return
	noise.seed = 74106
	noise.frequency = 1.
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	grain.seed = 1102753
	patch.begin(Mesh.PRIMITIVE_TRIANGLES)
	_dust_between_locks(source)
	_dust_actual_locks(curls.surface_get_arrays(0))
	if strongest < 0.:
		push_error("No flour fitted to an outward face of the actual groom")
		quit(1)
		return
	var material := StandardMaterial3D.new()
	material.resource_name = "Dry pale flour caught in the dark nap"
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = .99
	material.metallic_specular = .11
	patch.set_material(material)
	patch.index()
	var mesh := patch.commit()
	mesh.resource_name = "Rook after carrying flour for Nessa"
	mesh.surface_set_name(0, "FlourOnTravelCurls")
	mesh.set_meta(&"flour_mark", {"point": pin, "normal": pin_out, "bone": &"Head", "bind": head})
	var error := ResourceSaver.save(mesh, TARGET, ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	print("Flour retained on ", seeded_locks, " original locks with ", crumbs, " small deposits. Head pin ", pin, " outward ", pin_out, ". ", error_string(error))
	quit(error)

func _halo(p: Vector3, center: Vector3, radii: Vector3) -> float:
	return 1. - smoothstep(.25, 1., ((p - center) / radii).length())

func _flour_area(p: Vector3) -> float:
	var rubbed := _halo(p, CROWN, Vector3(.034, .023, .028))
	var temple := _halo(p, TEMPLE, Vector3(.021, .024, .022))
	var crown := _halo(p, RUB, Vector3(.020, .015, .017))
	var wind := noise.get_noise_3dv(p * 137.) * .23 + noise.get_noise_3dv(p * 423.) * .10
	return clampf(maxf(maxf(rubbed, temple * .83), crown * .64) * (1. + wind) + wind * .16, 0., 1.)

func _dust_between_locks(source: Array) -> void:
	# The base clothing atlas includes the eyebrows. Walk only the welded
	# component at the apex, matching the groom maker's own source boundary.
	var v: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = source[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = source[Mesh.ARRAY_INDEX]
	var apex := 0
	var faces_at := {}
	for i in range(0, idx.size(), 3):
		for j in 3:
			var index := idx[i + j]
			if v[index].y > v[apex].y: apex = index
			if v[index].y < 1.63: continue
			var key := v[index].snappedf(.00004)
			if not faces_at.has(key): faces_at[key] = []
			faces_at[key].append(i)
	var fringe: Array = faces_at.get(v[apex].snappedf(.00004), []).duplicate()
	var seen := {}
	while not fringe.is_empty():
		var i: int = fringe.pop_back()
		if seen.has(i): continue
		seen[i] = true
		var a := idx[i]
		var b := idx[i + 1]
		var c := idx[i + 2]
		_shell_triangle(v[a], v[b], v[c], n[a], n[b], n[c])
		for index: int in [a,b,c]:
			var key := v[index].snappedf(.00004)
			if faces_at.has(key):
				fringe.append_array(faces_at[key])
				faces_at.erase(key)

func _shell_triangle(a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3) -> void:
	var middle := (a+b+c)/3.
	var longest := maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a)))
	if minf(middle.distance_to(CROWN), minf(middle.distance_to(TEMPLE), middle.distance_to(RUB))) > .041 + longest: return
	if longest > .0024:
		var ab := (a+b)*.5
		var bc := (b+c)*.5
		var ca := (c+a)*.5
		var nab := (na+nb).normalized()
		var nbc := (nb+nc).normalized()
		var nca := (nc+na).normalized()
		_shell_triangle(a, ab, ca, na, nab, nca)
		_shell_triangle(ab, b, bc, nab, nb, nbc)
		_shell_triangle(ca, bc, c, nca, nbc, nc)
		_shell_triangle(ab, bc, ca, nab, nbc, nca)
		return
	var opacity := Vector3(_ground_powder(a), _ground_powder(b), _ground_powder(c))
	if maxf(opacity.x, maxf(opacity.y, opacity.z)) < .035: return
	_vertex(a, na, opacity.x, .24)
	_vertex(b, nb, opacity.y, .24)
	_vertex(c, nc, opacity.z, .24)

func _ground_powder(p: Vector3) -> float:
	# Narrow interruptions follow a downward pass of the hand, with more dark
	# groom showing through than on the curl edges above it.
	var comb := .5 + .5 * sin(1380. * (p.z + .31 * p.y) + 3. * noise.get_noise_3dv(p * 167.))
	var grit := noise.get_noise_3dv(p * 580.)
	return smoothstep(.10, .92, _flour_area(p)) * clampf(.20 + .29 * comb + .33 * grit, .04, .64)

func _dust_actual_locks(source: Array) -> void:
	var v: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = source[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = source[Mesh.ARRAY_INDEX]
	var values := PackedFloat32Array()
	values.resize(v.size())
	var tints := PackedFloat32Array()
	tints.resize(v.size())
	var deposits: Array[Dictionary] = []
	for base in range(0, v.size(), EDGES_PER_LOCK):
		var center := Vector3.ZERO
		for j in EDGES_PER_LOCK: center += v[base+j] / float(EDGES_PER_LOCK)
		var field := _flour_area(center)
		if field < .055: continue
		seeded_locks += 1
		var outward := (center - Vector3(0,1.717,-.011)).normalized()
		var pickup := grain.randf_range(.54, .97)
		var crest := grain.randf_range(.22, .79)
		var best := -1.
		var deposit := {}
		for j in EDGES_PER_LOCK:
			var at := base+j
			var p := v[at]
			var normal := n[at]
			var row := float(floori(float(j)/4.))/9.
			var shelter := smoothstep(-.63,.43,normal.dot(outward))
			var ridge := 1.-smoothstep(.10,.46,absf(row-crest))
			var ash := _flour_area(p)*pickup*(.17 + shelter*(.26+.62*ridge))
			ash += noise.get_noise_3dv(p*497.) * .12 * field
			values[at] = clampf(ash,0.,.93)
			tints[at] = clampf(.40 + .41*ridge + noise.get_noise_3dv(p*224.)*.2,0.,1.)
			var score := values[at] * maxf(0.,normal.dot(outward)) * (.62 + .38 * maxf(0., normal.z))
			if score > strongest and score > .28:
				strongest = score
				pin = p + normal*.00018
				pin_out = outward.slerp(normal, .47).normalized()
			if score > best and normal.y > .10 and row > .18 and row < .9:
				best = score
				deposit = {"p": p, "n": normal}
		if best > .19 and grain.randf() < clampf(.22+field, .25,.96):
			deposits.append(deposit)
	for i in range(0, idx.size(), 3):
		var a := idx[i]
		var b := idx[i+1]
		var c := idx[i+2]
		if maxf(values[a],maxf(values[b],values[c])) < .045: continue
		for j: int in [a,b,c]:
			_vertex(v[j], n[j], values[j], tints[j])
	for spot in deposits:
		_clot(spot.p,spot.n)

func _vertex(p: Vector3, n: Vector3, opacity: float, tint: float) -> void:
	var shade := COARSE.lerp(FLOUR, tint)
	shade.a = opacity
	patch.set_color(shade)
	patch.set_normal(n)
	patch.set_bones(PackedInt32Array([head,0,0,0]))
	patch.set_weights(PackedFloat32Array([1.,0.,0.,0.]))
	patch.add_vertex(p+n*.00017)

func _clot(p: Vector3, n: Vector3) -> void:
	var along := n.cross(Vector3.FORWARD).normalized()
	if along.length_squared() < .1: along = n.cross(Vector3.RIGHT).normalized()
	var across := n.cross(along)
	var radius := grain.randf_range(.00070,.00135)
	var width := grain.randf_range(.48,.77)
	var top := p + along*radius*.18 + n*radius*.40
	var angles := PackedVector3Array()
	for j in 7:
		var angle := TAU*j/7. + grain.randf_range(-.12,.12)
		angles.append((along*cos(angle)+across*sin(angle)*width)*radius*grain.randf_range(.76,1.07))
	for j in 7:
		var a := angles[j]
		var b := angles[(j+1)%7]
		_vertex(top, n, .95, .92)
		_vertex(p+b, (n+b.normalized()*.29).normalized(), .42, .63)
		_vertex(p+a, (n+a.normalized()*.29).normalized(), .42, .63)
	crumbs += 1
