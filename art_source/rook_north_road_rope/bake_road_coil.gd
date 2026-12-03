extends SceneTree

## Offline native artwork. The available palms are the same two skinned cuts
## used for the loaf; their actual surface triangles determine the support.
const HANDS := "res://assets/narrative_props/greyfen/rook_loaf_handoff.scn"
const DEST := "res://assets/narrative_props/greyfen/rooks_short_road_coil.res"
const RADIUS := .0047
const SIDES := 15
var centers := PackedVector3Array()
var lengths := PackedFloat32Array()

func _initialize() -> void:
	var native := load(HANDS) as PackedScene
	if native == null:
		quit(1)
		return
	var hands := native.instantiate()
	_wind()
	var mesh := _laid_hemp()
	for name_: String in ["RooksHand", "KaelsHand"]:
		var hand := hands.get_node(name_) as MeshInstance3D
		var fit := _fit_hand(hand, -1. if name_ == "RooksHand" else 1.)
		if fit.is_empty():
			push_error("No native palm support on " + name_)
			hands.free()
			quit(1)
			return
		var who := "rook" if name_ == "RooksHand" else "kael"
		mesh.set_meta(who + "_offset", fit.offset)
		mesh.set_meta(who + "_contact", fit.point)
	mesh.set_meta("carry_grip", centers[26])
	mesh.set_meta("carry_axis", (centers[27]-centers[25]).normalized())
	mesh.resource_name = "Rook’s short coil of three-laid road hemp"
	var error := ResourceSaver.save(mesh, DEST, ResourceSaver.FLAG_COMPRESS)
	print("Rook’s road coil: ", error_string(error), " • bytes ", FileAccess.get_size(DEST), " • native contacts ", mesh.get_meta("rook_contact"), " / ", mesh.get_meta("kael_contact"))
	hands.free()
	quit(error)

func _wind() -> void:
	var loop := PackedVector3Array()
	for i in 482:
		var turn := 3.24 * float(i) / 481.
		var angle := turn * TAU - .63
		var draw := 1. + .029 * sin(angle * 3. + turn * .6)
		loop.append(Vector3(.116 * draw * cos(angle) + .002*sin(turn*2.2),
			.008 + .0098*turn + .0019*cos(angle*2.+.5) + .0015*sin(angle),
			.085 * draw * sin(angle) + .005*cos(angle*2.-.8)))
	var first := loop[0]
	var tangent := (loop[1]-first).normalized()
	for i in 16:
		var d := (1.-float(i)/16.)*.079
		centers.append(first - tangent*d + Vector3(-.022, .031, -.022)*pow(d/.079, 2.))
	centers.append_array(loop)
	var last := loop[-1]
	var ahead := (last-loop[-2]).normalized()
	for i in range(1,35):
		var f := float(i)/34.
		centers.append(last + ahead*f*.118 + Vector3(.052,-.023,.016)*f*f)
	var length_ := 0.
	for i in centers.size():
		if i>0: length_ += centers[i].distance_to(centers[i-1])
		lengths.append(length_)

func _laid_hemp() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var colors := [Color("#89724f"), Color("#a18a61"), Color("#786344")]
	for i in centers.size():
		var tangent := (centers[mini(i+1, centers.size()-1)] - centers[maxi(i-1,0)]).normalized()
		var across := tangent.cross(Vector3.UP).normalized()
		var upper := across.cross(tangent)
		var d := lengths[i]
		var end := minf(d, lengths[-1]-d)
		for k in SIDES:
			var angle := TAU * float(k)/SIDES
			var twist := angle - d*TAU/.028
			var ridge := .5+.5*cos(twist*3.)
			var radius := RADIUS*(.83+.17*ridge)
			var fiber: Color = colors[posmod(roundi(twist*3./TAU),3)]
			var relief := .30 * sin(twist*3.)
			if end < .013 and end > .002:
				# Fine whipping contains each cut end. The long free tail stays soft.
				radius = RADIUS*(.93+.042*cos(end*TAU/.0024))
				fiber = Color("#776145")
				relief = 0.
			var radial := upper*cos(angle)+across*sin(angle)
			var around := -upper*sin(angle)+across*cos(angle)
			surface.set_normal((radial+around*relief).normalized())
			surface.set_color(fiber.darkened(.14*(1.-ridge)))
			surface.add_vertex(centers[i]+radial*radius)
			if i>0:
				var a := (i-1)*SIDES+k
				var b := (i-1)*SIDES+(k+1)%SIDES
				for idx: int in [a,a+SIDES,b,b,a+SIDES,b+SIDES]:
					surface.add_index(idx)
	for side in 2:
		var row := 0 if side == 0 else (centers.size()-1)*SIDES
		for k in range(1,SIDES-1):
			for index: int in ([row,row+k,row+k+1] if side == 0 else [row,row+k+1,row+k]):
				surface.add_index(index)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = .96
	surface.set_material(mat)
	return surface.commit(null, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)

func _fit_hand(hand: MeshInstance3D, side: float) -> Dictionary:
	var supported := hand.get_node("SupportingSkin") as Marker3D
	var delta := Vector3(side*.026, 0., side*.084) - supported.position
	delta.y = 0.
	var best := -INF
	var contact := Vector3.ZERO
	var tree := {}
	# Bucket the winding so this offline pass can sample each skin triangle,
	# including broad glove facets between exported vertices, in local space.
	for c: Vector3 in centers:
		var cell := Vector2i(floori(c.x/.014), floori(c.z/.014))
		for x in range(-1,2):
			for z in range(-1,2):
				var key := cell+Vector2i(x,z)
				if not tree.has(key): tree[key]=PackedVector3Array()
				tree[key].append(c)
	for s in hand.mesh.get_surface_count():
		var arrays := hand.mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var ids: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for i in range(0,ids.size(),3):
			var a := v[ids[i]]+delta
			var b := v[ids[i+1]]+delta
			var c := v[ids[i+2]]+delta
			for p: Vector3 in [a, (a+b)*.5, (a+c)*.5, (a+b+c)/3.]:
				var cell := Vector2i(floori(p.x/.014),floori(p.z/.014))
				for q: Vector3 in tree.get(cell,[]):
					var gap := Vector2(p.x-q.x,p.z-q.z).length_squared()
					if gap >= RADIUS*RADIUS: continue
					var intrusion := p.y-q.y+sqrt(RADIUS*RADIUS-gap)
					if intrusion > best:
						best = intrusion
						contact = p
	if not is_finite(best): return {}
	delta.y = -best
	return {"offset":delta, "point":contact+Vector3.UP*delta.y}
