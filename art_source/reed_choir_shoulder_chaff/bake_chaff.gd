extends SceneTree
## Dry culm fragments caught where the M15 forelegs emerge from the wet body.
## Run with Godot --headless --path PROJECT --script this file. All contacts
## and bone weights come from the original prepared skin in its neutral pose.

const SOURCE := "res://assets_external/characters_prepared/opening/8d80b59eddd1733dc24b9d1f.scn"
const OUT := "res://assets/characters/reed_choir_shoulder_chaff.res"

var vertices: PackedVector3Array
var normals: PackedVector3Array
var joints: PackedInt32Array
var weights: PackedFloat32Array
var stride := 4
var shoulders: Array[Vector3i] = []
var rind := SurfaceTool.new()
var pith := SurfaceTool.new()
var triangles := 0


func _initialize() -> void:
	var actor := (load(SOURCE) as PackedScene).instantiate()
	var body := actor.find_child("M15_RuntimeAssembly",true,false) as MeshInstance3D
	var src := body.mesh.surface_get_arrays(0)
	vertices = src[Mesh.ARRAY_VERTEX]
	normals = src[Mesh.ARRAY_NORMAL]
	joints = src[Mesh.ARRAY_BONES]
	weights = src[Mesh.ARRAY_WEIGHTS]
	stride = int(joints.size()/vertices.size())
	var faces: PackedInt32Array = src[Mesh.ARRAY_INDEX]
	if faces.is_empty(): faces = PackedInt32Array(range(vertices.size()))
	for i in range(0,faces.size(),3):
		var face := Vector3i(faces[i],faces[i+1],faces[i+2])
		var a := vertices[face.x]
		var b := vertices[face.y]
		var c := vertices[face.z]
		var low := a.min(b).min(c)
		var high := a.max(b).max(c)
		if high.y < .28 or low.z > .29 or high.z < .085: continue
		if low.x > .475 or high.x < -.475 or (low.x > -.255 and high.x < .255): continue
		shoulders.append(face)
	actor.free()
	_begin(rind,"Weathered ochre culm and marsh-dark rind",.77,.23)
	_begin(pith,"Dry fibrous reed interior",.95,.12)
	# The larger reed rests against the bottom of the near groove. One short
	# internode is split lengthwise, leaving a dark hollow and unequal teeth.
	_stalk(Vector2(-.307,.224),Vector2(-.410,.156),.0052,Color("#ad894b"),.14)
	_stalk(Vector2(-.374,.184),Vector2(-.431,.134),.0038,Color("#8f7041"),1.92)
	_blade(Vector2(-.326,.224),Vector2(-.388,.205),.0073,Color("#c7aa70"),.65)
	_blade(Vector2(-.403,.147),Vector2(-.438,.143),.0042,Color("#907447"),-.28)
	# One shorter, wind-split piece and a sliver remain on the other shoulder.
	_stalk(Vector2(.339,.209),Vector2(.407,.158),.0044,Color("#b99c62"),3.20)
	_blade(Vector2(.371,.186),Vector2(.411,.180),.0040,Color("#a48b57"),-.45)
	var mesh := ArrayMesh.new()
	for surface: SurfaceTool in [rind,pith]:
		surface.index()
		surface.commit(mesh)
	mesh.resource_name = "Dry marsh fragments in the Reed Choir's shoulder folds"
	var error := ResourceSaver.save(mesh,OUT,ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if error != OK: push_error(error_string(error))
	else:
		var file := FileAccess.open(OUT,FileAccess.READ)
		print("Cooked native M15 chaff: ",triangles," triangles, 2 materials, ",file.get_length()," bytes.")
	quit(error)


func _begin(surface: SurfaceTool, label: String, roughness: float, specular: float) -> void:
	var material := StandardMaterial3D.new()
	material.resource_name = label
	material.roughness = roughness
	material.metallic_specular = specular
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)


func _under(spot: Vector2) -> Dictionary:
	var top := -INF
	var hit := Vector3i(-1,-1,-1)
	var mix := Vector3.ZERO
	for face: Vector3i in shoulders:
		var a := vertices[face.x]
		var b := vertices[face.y]
		var c := vertices[face.z]
		var first := Vector2(b.x-a.x,b.z-a.z)
		var second := Vector2(c.x-a.x,c.z-a.z)
		var offset := spot-Vector2(a.x,a.z)
		var det := first.cross(second)
		if absf(det) < .000000001: continue
		var u := offset.cross(second)/det
		var v := first.cross(offset)/det
		var w := 1.-u-v
		var height := a.y*w+b.y*u+c.y*v
		if minf(w,minf(u,v)) < -.000001 or height <= top: continue
		top = height
		hit = face
		mix = Vector3(w,u,v)
	if hit.x < 0:
		push_error("No supporting shoulder skin at "+str(spot))
		quit(ERR_INVALID_DATA)
		return {}
	var amounts := {}
	var normal := Vector3.ZERO
	for i in 3:
		var vertex := hit[i]
		normal += normals[vertex]*mix[i]
		for k in stride:
			var index := vertex*stride+k
			var amount := weights[index]*mix[i]
			if amount > .000001:
				var slot := joints[index]
				amounts[slot] = float(amounts.get(slot,0.))+amount
	var order := amounts.keys()
	order.sort_custom(func(a,b): return amounts[a] > amounts[b])
	var bones := PackedInt32Array([0,0,0,0])
	var skin := PackedFloat32Array([0.,0.,0.,0.])
	var total := 0.
	for k in mini(4,order.size()):
		bones[k] = order[k]
		skin[k] = amounts[order[k]]
		total += skin[k]
	for k in 4: skin[k] /= total
	return {"point":Vector3(spot.x,top,spot.y),"normal":normal.normalized(),"bones":bones,"weights":skin}


func _sections(a: Vector2, b: Vector2, ts: Array) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for t: float in ts: rows.append(_under(a.lerp(b,t)))
	for i in rows.size():
		var before: Vector3 = rows[maxi(i-1,0)].point
		var after: Vector3 = rows[mini(i+1,rows.size()-1)].point
		var up: Vector3 = rows[i].normal
		rows[i].axis = before.direction_to(after).slide(up).normalized()
		rows[i].side = up.cross(rows[i].axis).normalized()
	return rows


func _vertex(point: Vector3, normal: Vector3, color: Color, row: Dictionary) -> Dictionary:
	return {"p":point,"n":normal,"color":color,"bones":row.bones,"w":row.weights}


func _tri(surface: SurfaceTool, a: Dictionary, b: Dictionary, c: Dictionary) -> void:
	# Godot front faces are clockwise. Consistent winding also preserves the
	# shading on the narrow inward-facing torn walls of the split stems.
	var reverse := Vector3(b.p-a.p).cross(Vector3(c.p-a.p)).dot(Vector3(a.n+b.n+c.n)) > 0.
	for v: Dictionary in ([a,c,b] if reverse else [a,b,c]):
		surface.set_normal(v.n)
		surface.set_bones(v.bones)
		surface.set_weights(v.w)
		surface.set_color(v.color)
		surface.add_vertex(v.p)
	triangles += 1


func _stalk(a: Vector2, b: Vector2, radius: float, straw: Color, phase: float) -> void:
	# Five facets around a little open C rather than a sealed drinking straw.
	# Light can pick up the outer skin and the narrow pale wall at the fracture.
	var ts := [0.,.14,.54,1.]
	var rows := _sections(a,b,ts)
	var sections: Array = []
	var inner_ends: Array = []
	for i in rows.size():
		var row := rows[i]
		var up: Vector3 = row.normal
		var side: Vector3 = row.side
		var along: Vector3 = row.axis
		var radius_here := radius*float([.96,1.13,.95,.84][i])
		var center: Vector3 = row.point+up*(radius_here*.78+.0018*float(i==3))
		var loop: Array = []
		var hollow: Array = []
		for j in 6:
			var angle := lerpf(.44,TAU-.64,float(j)/5.) + .12*sin(phase+.71*i)
			var radial := (up*cos(angle)+side*sin(angle)).normalized()
			var jag := .0042*sin(j*5.7+phase)+.003*sin(j*1.8) if i==3 else (-.0025*cos(j*2.1+phase) if i==0 else 0.)
			var wall: Vector3 = center+along*jag
			var shade := straw.darkened(.075+.085*(1.+sin(phase+1.9*j)) + (.065 if i==1 else 0.))
			loop.append(_vertex(wall+radial*radius_here,radial,shade,row))
			var inside := Color("#8e7048").lerp(Color("#d1b888"),.22+.42*absf(sin(j+phase)))
			hollow.append(_vertex(wall+radial*(radius_here*.73),-radial,inside,row))
		sections.append(loop)
		inner_ends.append(hollow)
	for i in range(1,rows.size()):
		for j in 5:
			_tri(rind,sections[i-1][j],sections[i][j],sections[i-1][j+1])
			_tri(rind,sections[i][j],sections[i][j+1],sections[i-1][j+1])
		# Lighter longitudinal splinter on the open edge.
		for j in [0,5]:
			_tri(pith,sections[i-1][j],inner_ends[i-1][j],sections[i][j])
			_tri(pith,inner_ends[i-1][j],inner_ends[i][j],sections[i][j])
	for end: int in [0,3]:
		for j in 5:
			_tri(pith,sections[end][j],inner_ends[end][j],sections[end][j+1])
			_tri(pith,inner_ends[end][j],inner_ends[end][j+1],sections[end][j+1])
	# A short glimpse into the near end, lined with darker pith.
	for j in 5:
		_tri(pith,inner_ends[0][j],inner_ends[1][j],inner_ends[0][j+1])
		_tri(pith,inner_ends[1][j],inner_ends[1][j+1],inner_ends[0][j+1])


func _blade(a: Vector2, b: Vector2, width: float, straw: Color, curl: float) -> void:
	var ts := [0.,.29,.69,1.]
	var rows := _sections(a,b,ts)
	var previous: Array = []
	for i in rows.size():
		var row := rows[i]
		var t: float = ts[i]
		var up: Vector3 = row.normal
		var side: Vector3 = Vector3(row.side).rotated(row.axis,curl*t*t)
		var half_width := width*(.32+.68*sin(PI*(.16+.75*t)))
		var free: Vector3 = row.point+up*(.0012+absf(curl)*.007*t*t)
		var current := []
		for j in 3:
			var across := float(j-1)
			var ridge := up*half_width*(.33 if j==1 else 0.)
			var split := Vector3(row.axis)*(-.006 if (j==1 and i==3) else 0.)
			var color := straw.lightened(.13) if j==1 else straw.darkened(.17*absf(across))
			current.append(_vertex(free+across*half_width*side+ridge+split,(up+side*across*.31).normalized(),color,row))
		if not previous.is_empty():
			for j in 2:
				_tri(pith,previous[j],current[j],previous[j+1])
				_tri(pith,current[j],current[j+1],previous[j+1])
		previous = current
