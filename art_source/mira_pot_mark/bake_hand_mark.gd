extends SceneTree
## Kael notices a narrow cooking-pot burn across the back of one of Mira's
## hands. Fit the healed line to the right hand on C03's working skeleton.

const SOURCE := "mira_herbalist|res://assets_external/design_pack_v1/humans/C03_Mira_Fen.glb"
const OUTPUT := "res://assets/characters/mira_pot_mark.res"
const ALONG := 48
const ACROSS := 8

var input: Array
var faces: Array[Vector3i] = []
var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var coords := PackedVector2Array()
var bones := PackedInt32Array()
var weights := PackedFloat32Array()
var indices := PackedInt32Array()

func _initialize() -> void:
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var actor: Node = load(str(catalog[SOURCE].path)).instantiate()
	var body := actor.find_child("C03_MotionFittedAssembly", true, false) as MeshInstance3D
	for surface in body.mesh.get_surface_count():
		if body.mesh.surface_get_name(surface) == "Mira_Fen_MI_Peasant":
			input = body.mesh.surface_get_arrays(surface)
			break
	actor.free()
	if input.is_empty():
		push_error("Mira's fitted hand is missing.")
		quit(1)
		return
	var skin: PackedVector3Array = input[Mesh.ARRAY_VERTEX]
	var triangles: PackedInt32Array = input[Mesh.ARRAY_INDEX]
	for start in range(0,triangles.size(),3):
		var face := Vector3i(triangles[start],triangles[start+1],triangles[start+2])
		var a := skin[face.x]
		var b := skin[face.y]
		var c := skin[face.z]
		if minf(a.x,minf(b.x,c.x)) < -.646 and maxf(a.x,maxf(b.x,c.x)) > -.733:
			faces.append(face)
	for row in ALONG+1:
		var s := row/float(ALONG)
		var x := -.671-.033*s + .0022*sin(PI*1.35*s)+.00055*sin(PI*5.8*s)
		var z := lerpf(-.021,-.077,s)
		for j in ACROSS+1:
			var v := j/float(ACROSS)
			var spread := (v*2.0-1.0) * (.0013+.0037*pow(maxf(0,sin(PI*s)),.54))
			if not _fit(Vector2(x+spread*.86,z-spread*.505), Vector2(s,v)):
				push_error("Mira's hand mark has left the native palm.")
				quit(1)
				return
	for i in ALONG:
		for j in ACROSS:
			var a := i*(ACROSS+1)+j
			_face(a,a+1,a+ACROSS+2)
			_face(a,a+ACROSS+2,a+ACROSS+1)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = coords
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.resource_name = "Mira's healed pot mark"
	mesh.surface_set_name(0, "Old narrow burn across the back of the right hand")
	mesh.surface_set_material(0,_finish())
	var error := ResourceSaver.save(mesh,OUTPUT,ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	print("Baked Mira's pot mark: ",error_string(error))
	quit(error)

func _fit(at: Vector2, ink: Vector2) -> bool:
	var skin: PackedVector3Array = input[Mesh.ARRAY_VERTEX]
	var best := Vector3i(-1,-1,-1)
	var blend := Vector3.ZERO
	var height := -INF
	for face in faces:
		var a := skin[face.x]
		var b := skin[face.y]
		var c := skin[face.z]
		var ab := Vector2(b.x-a.x,b.z-a.z)
		var ac := Vector2(c.x-a.x,c.z-a.z)
		var det := ab.cross(ac)
		if absf(det) < .000000001: continue
		var q := at-Vector2(a.x,a.z)
		var u := q.cross(ac)/det
		var v := ab.cross(q)/det
		var w := 1.0-u-v
		if minf(u,minf(v,w)) < -.00001: continue
		var y := w*a.y+u*b.y+v*c.y
		if y > height:
			height = y
			best = face
			blend = Vector3(w,u,v)
	if best.x == -1: return false
	var source_normals: PackedVector3Array = input[Mesh.ARRAY_NORMAL]
	var source_bones: PackedInt32Array = input[Mesh.ARRAY_BONES]
	var source_weights: PackedFloat32Array = input[Mesh.ARRAY_WEIGHTS]
	var slots := source_weights.size()/skin.size()
	var influence := {}
	var normal := Vector3.ZERO
	for k in 3:
		normal += source_normals[best[k]]*blend[k]
		for n in slots:
			var idx := best[k]*slots+n
			var amount := source_weights[idx]*blend[k]
			if amount <= 0.0: continue
			var bone := source_bones[idx]
			influence[bone] = influence.get(bone,0.0)+amount
	normal = normal.normalized()
	vertices.append(Vector3(at.x,height,at.y)+.00032*normal)
	normals.append(normal)
	coords.append(ink)
	var ordered := influence.keys()
	ordered.sort_custom(func(a,b): return influence[a]>influence[b])
	var total := 0.0
	for i in mini(4,ordered.size()): total += float(influence[ordered[i]])
	for i in 4:
		bones.append(int(ordered[i]) if i<ordered.size() else 0)
		weights.append(float(influence[ordered[i]])/total if i<ordered.size() else 0.0)
	return true

func _face(a: int,b: int,c: int) -> void:
	var facing := (vertices[b]-vertices[a]).cross(vertices[c]-vertices[a])
	if facing.dot(normals[a]) > 0.0:
		indices.append_array(PackedInt32Array([a,c,b]))
	else:
		indices.append_array(PackedInt32Array([a,b,c]))

func _finish() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, fog_disabled;
void fragment() {
	float s = UV.x;
	float v = abs(2.0*UV.y-1.0 + .06*sin(s*21.0) + .045*cos(s*45.0));
	float end = smoothstep(0.0,.1,s)*(1.0-smoothstep(.87,1.0,s));
	float width = .55 + .10*sin(s*16.4) + .04*cos(s*38.0);
	float rim = (1.0-smoothstep(width,.98,v))*end;
	float healed = (1.0-smoothstep(.12,width,v))*rim;
	float fade = .77+.15*cos(17.0*s)+.08*sin(47.0*s);
	ALBEDO = vec3(1.0)-fade*(rim*vec3(.065,.14,.16)+healed*vec3(.07,.12,.105));
	ALPHA = 1.0;
}
"""
	var finish := ShaderMaterial.new()
	finish.resource_name = "Settled pot mark in Mira's own skin tone"
	finish.shader = shader
	return finish
