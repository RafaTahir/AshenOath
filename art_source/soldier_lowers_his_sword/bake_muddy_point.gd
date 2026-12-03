extends SceneTree

## Crop only the two faces and edges of the retainer's own blade. Keep the
## local right-hand bind so the spot of earth can travel with the real point.
const RETAINER := "res://assets/characters/roadbound_retainer.res"
const RIG := "res://assets_external/characters_prepared/monsters/5da1537a47b82ffbd14adf0d.scn"
const ART := "res://assets/characters/roadbound_blade_point.res"

func _initialize() -> void:
	var shape := load(RETAINER) as ArrayMesh
	var figure := (load(RIG) as PackedScene).instantiate()
	var body := figure.find_child("M04_FittedArmourAssembly",true,false) as MeshInstance3D
	var e := ERR_INVALID_DATA
	if body != null and body.skin != null and shape != null: e = _make(shape,body.skin)
	figure.free()
	quit(e)


func _make(mesh: ArrayMesh, skin: Skin) -> int:
	var slot := mesh.get_surface_count()-1
	if mesh.surface_get_name(slot) != "NativeHandEquipment": return ERR_INVALID_DATA
	var a := mesh.surface_get_arrays(slot)
	var vertices: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var best := -INF
	var base := INF
	for i in index:
		best = maxf(best,vertices[i].z)
		base = minf(base,vertices[i].z)
	var tip := Vector3.ZERO
	var hits := 0
	var hand := -1
	for i in vertices.size():
		if absf(vertices[i].z-best)>.0008: continue
		hand = bones[i*4]
		if skin.get_bind_name(hand) != &"hand_r" or weights[i*4] < .999: return ERR_INVALID_DATA
		tip += vertices[i]
		hits += 1
	if hits == 0 or best-base < .65: return ERR_INVALID_DATA
	tip /= float(hits)
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 0
	for i in range(0,index.size(),3):
		var poly: Array[Dictionary] = []
		for k in 3:
			var j := index[i+k]
			poly.append({"p":vertices[j],"n":normals[j]})
		# An asymmetric tide line on the flats, fading into broken spots at
		# the edge just above the point. Mirror neither face.
		var clipped: Array[Dictionary] = []
		for k in 3:
			var u := poly[k]
			var v := poly[(k+1)%3]
			var h := _depth(u.p,tip)
			var g := _depth(v.p,tip)
			if h >= 0.: clipped.append(u)
			if (h>=0.) != (g>=0.):
				var t := h/(h-g)
				clipped.append({"p": Vector3(u.p).lerp(v.p,t), "n":Vector3(u.n).lerp(v.n,t).normalized()})
		for j in range(1,clipped.size()-1):
			for k: int in [0,j,j+1]:
				var dot_: Dictionary = clipped[k]
				var p: Vector3 = dot_.p
				var n: Vector3 = dot_.n
				var depth := clampf(_depth(p,tip)/.034,0.,1.)
				var grit := sin((p.y-tip.y)*644.+p.z*832.)*.5+.5
				var earth := Color("#48422f").lerp(Color("#79674e"),.24+.42*grit+.20*(1.-depth))
				earth = earth.srgb_to_linear()
				earth.a = .87 if depth > .01 else .31
				s.set_normal(n)
				s.set_color(earth)
				s.set_bones(PackedInt32Array([hand,0,0,0]))
				s.set_weights(PackedFloat32Array([1.,0.,0.,0.]))
				s.add_vertex(p+n*(.00068+.00038*depth))
			count += 1
	if count == 0: return ERR_INVALID_DATA
	s.index()
	var stain := StandardMaterial3D.new()
	stain.resource_name = "A little damp road earth on the end of the blade"
	stain.roughness = .64
	stain.vertex_color_use_as_albedo = true
	stain.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	stain.cull_mode = BaseMaterial3D.CULL_DISABLED
	s.set_material(stain)
	var out := s.commit()
	out.resource_name = "The checkpoint soldier's actual sword point"
	var socket := skin.get_bind_pose(hand)
	out.set_meta(&"hand_tip", socket*tip)
	out.set_meta(&"hand_flat", (socket.basis*Vector3.RIGHT).normalized())
	out.set_meta(&"hand_bind",hand)
	out.set_meta(&"equipment_vertices",vertices.size())
	var e := ResourceSaver.save(out,ART,ResourceSaver.FLAG_COMPRESS)
	if e == OK:
		var file := FileAccess.open(ART,FileAccess.READ)
		print("Cooked %s: %d bytes; %d fitted facets, sword point %s in original M04 mesh space; %s in hand_r." % [ART,file.get_length(),count,tip,socket*tip])
	return e


func _depth(p: Vector3,tip: Vector3) -> float:
	var across := p.y-tip.y
	var side := tanh((p.x-tip.x)*350.)
	var height := .034 + across*.38 + side*.003 + .0035*sin(across*205.)
	return height+p.z-tip.z
