extends SceneTree

## Let the red finger loop and its grey binding leave the wrapped token and
## rest on the wagon. Neither side of the original knot changes its winding.
const PARTS := ["res://assets/narrative_props/crow/SellaCord.res","res://assets/narrative_props/crow/BurialThread.res"]
const WRAP := "res://assets/narrative_props/crow/OldWrapping.res"
const OUT := "res://assets/narrative_props/prologue/sellas_gate_knot.res"
var samples := PackedVector3Array()
var deck := 0.

func _drape(v: Vector3, held: float) -> Vector3:
	# The near end stays threaded through the hidden token. The far end
	# stays on the plank through the gentle lift at the middle of the loop.
	var t := smoothstep(.026,.039,v.y)
	var section := clampf((v.y-.025)/.002,0.,float(samples.size()-1))
	var k := floori(section)
	var bottom := lerpf(samples[k].z,samples[mini(k+1,samples.size()-1)].z,section-k)
	var grip := smoothstep(.030,.039,v.y)*(1.-smoothstep(.046,.068,v.y))*held
	return v+Vector3(-.0012*grip,.0034*grip,t*(deck+.00025-bottom)+.0035*grip)

func _initialize() -> void:
	var parts: Array[ArrayMesh] = []
	var points := PackedVector3Array()
	deck = (load(WRAP) as ArrayMesh).get_aabb().position.z
	for path in PARTS:
		var source := load(path) as ArrayMesh
		parts.append(source)
		for s in source.get_surface_count():
			var a := source.surface_get_arrays(s)
			points.append_array(a[Mesh.ARRAY_VERTEX])
	for k in 35:
		var along := .025+.002*k
		var low := INF
		for v in points:
			if absf(v.y-along)<=.003: low=minf(low,v.z)
		if not is_finite(low): low=samples[-1].z if not samples.is_empty() else deck
		samples.append(Vector3(0.,along,low))
	var knot := ArrayMesh.new()
	knot.resource_name="Sella’s red cord beneath Anwen’s grey winding"
	knot.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_RELATIVE
	knot.add_blend_shape("UnderHerFingers")
	var bounds := AABB()
	var contacts := {}
	var weights := {"index":-INF,"thumb":-INF}
	for part_index in parts.size():
		var part := parts[part_index]
		for s in part.get_surface_count():
			var base := part.surface_get_arrays(s)
			var original: PackedVector3Array = base[Mesh.ARRAY_VERTEX]
			var n: PackedVector3Array = base[Mesh.ARRAY_NORMAL]
			var rest := PackedVector3Array()
			var pulled := PackedVector3Array()
			var rest_normals := PackedVector3Array()
			var moving_normals := PackedVector3Array()
			for i in original.size():
				var v := original[i]
				var at := _drape(v,0.)
				var end := _drape(v,1.)
				rest.append(at)
				pulled.append(end-at)
				bounds=bounds.expand(at).expand(end)
				var normal := _normal(v,n[i],0.)
				rest_normals.append(normal)
				moving_normals.append(_normal(v,n[i],1.)-normal)
				var digit := "index" if part_index==1 else "thumb"
				var along := .043 if part_index==1 else .036
				if absf(v.y-along)>.0016: continue
				var cross_section := Vector3(.70 if part_index==1 else -.77,0.,.68)
				var score := at.dot(cross_section)-absf(v.y-along)*.65
				if score>float(weights[digit]):
					weights[digit]=score
					contacts[digit]=at
					contacts[digit+"_lift"]=end
			base[Mesh.ARRAY_VERTEX]=rest
			base[Mesh.ARRAY_NORMAL]=rest_normals
			# The cord uses simple fibre materials without tangent-space maps.
			base[Mesh.ARRAY_TANGENT]=null
			var delta := []
			delta.resize(Mesh.ARRAY_MAX)
			delta[Mesh.ARRAY_VERTEX]=pulled
			delta[Mesh.ARRAY_NORMAL]=moving_normals
			knot.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,base,[delta])
			var slot := knot.get_surface_count()-1
			knot.surface_set_name(slot,part.surface_get_name(s))
			knot.surface_set_material(slot,part.surface_get_material(s))
	knot.custom_aabb=bounds.grow(.001)
	if contacts.size()!=4:
		push_error("The crossed turns were missing from the original cord.")
		quit(ERR_INVALID_DATA)
		return
	var pins := {}
	for id: String in contacts:
		var v: Vector3 = contacts[id]
		pins[id]=[v.x,v.y,v.z]
		knot.set_meta(id,v)
	pins["seat_height"]=-deck
	var receipt := FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	receipt.store_string(JSON.stringify(pins))
	receipt.close()
	var result := ResourceSaver.save(knot,OUT,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if result==OK: print("Cooked the two crossed threads and both pad contacts.")
	quit(result)

func _normal(v: Vector3, n: Vector3, held: float) -> Vector3:
	var line := (_drape(v+Vector3.UP*.0001,held)-_drape(v-Vector3.UP*.0001,held))/.0002
	return (Basis(Vector3.RIGHT,line,Vector3.BACK).inverse().transposed()*n).normalized()
