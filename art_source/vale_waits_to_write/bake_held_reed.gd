extends SceneTree
## Take the cut, inked reed from Vale's own roll, retaining its cut profile,
## hollow nib and colours. Its fitted three-point writing grip is in C09 bind space.
const ROLL := "res://assets/characters/vales_three_pens.res"
const OUTPUT := "res://assets/characters/vale_waits_to_write.res"

func vector(a: Array) -> Vector3:
	return Vector3(a[0],a[1],a[2])

func root_of(parents: PackedInt32Array,i: int) -> int:
	while parents[i] != i: i = parents[i]
	return i

func _initialize() -> void:
	var roll := load(ROLL) as ArrayMesh
	var a := roll.surface_get_arrays(0)
	var p: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var tri: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var parent := PackedInt32Array()
	parent.resize(p.size())
	var tip := 0
	for i in p.size():
		parent[i] = i
		if p[i].y > p[tip].y: tip = i
	for i in range(0,tri.size(),3):
		var common := root_of(parent,tri[i])
		parent[root_of(parent,tri[i+1])] = common
		parent[root_of(parent,tri[i+2])] = common
	var component := root_of(parent,tip)
	var kept := PackedInt32Array()
	var lookup := {}
	for i in p.size():
		if root_of(parent,i) != component: continue
		lookup[i] = kept.size()
		kept.append(i)
	var indices := PackedInt32Array()
	for v in tri:
		if lookup.has(v): indices.append(lookup[v])
	var original_axis := Vector3(-.032,-.216,-.013).normalized()
	var nib_source := p[tip]
	for id in kept:
		if p[id].dot(original_axis) < nib_source.dot(original_axis): nib_source = p[id]
	# Center the shaft on its actual circular section, 32 mm from the cut.
	var base := Vector3.ZERO
	for j in 12: base += p[kept[j]] / 12.
	var axis_origin := base + original_axis * ((nib_source-base).dot(original_axis)+.032)
	var fit: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	var along := vector(fit.axis)
	var turn := Basis(Quaternion(original_axis,along))
	var center := vector(fit.center)
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	for id in kept:
		verts.append(center+turn*(p[id]-axis_origin))
		normals.append(turn*n[id])
		colors.append(c[id])
	# The butt was enclosed in leather. Finish its open tube when in the hand.
	var foot := center+turn*(base-axis_origin)
	var inner := PackedInt32Array()
	for j in 12:
		var radial := verts[j]-foot
		inner.append(verts.size())
		verts.append(foot + radial*.76 - along*.00025)
		normals.append(along)
		colors.append(Color("#ba9767").srgb_to_linear())
	var dark := verts.size()
	verts.append(foot-along*.005)
	normals.append(along)
	colors.append(Color("#594838").srgb_to_linear())
	for j in 12:
		var k := (j+1)%12
		indices.append_array(PackedInt32Array([j,k,inner[k],j,inner[k],inner[j],inner[j],inner[k],dark]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.resource_name = "Vale's working reed at Nera's account"
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	# The held reed is independently available in actor_c09 without loading
	# or binding any pelvis geometry on the user's current Vale instance.
	mesh.surface_set_material(0,roll.surface_get_material(0).duplicate())
	mesh.set_meta("nib",center+turn*(nib_source-axis_origin))
	mesh.set_meta("grip",center)
	mesh.set_meta("turns",fit.turns)
	var result := ResourceSaver.save(mesh,OUTPUT,ResourceSaver.FLAG_COMPRESS)
	quit(result)
