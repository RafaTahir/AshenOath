extends SceneTree
## One C01 groom. Keep her original crown, part, swept bands, three low
## loops and skin bindings; redress them for the keeper seen in Greyfen.
const CAST := "anwen|res://assets_external/design_pack_v1/humans/C01_Anwen.glb"
const OUTPUT := "res://assets_external/characters_prepared/opening/anwen_keeper_groom.res"
const ROOT := Color("#372e2a")
const WALNUT := Color("#5a493e")
const ASH := Color("#8c8273")
const PALE := Color("#aa9d88")
var strand := SurfaceTool.new()
var face_triangles: Array[PackedVector3Array] = []
var hair_triangles: Array[PackedVector3Array] = []
var head := -1
var failed := false

func _initialize() -> void:
	var index: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var prepared := load(str(index[CAST].path)) as PackedScene
	var actor := prepared.instantiate()
	var hair := actor.find_child("Anwen_Review_hair",true,false) as MeshInstance3D
	var face := actor.find_child("Anwen_Review_face",true,false) as MeshInstance3D
	if hair == null or face == null or hair.skin == null or not hair.mesh is ArrayMesh:
		actor.free()
		push_error("Anwen's prepared face and bound groom are required")
		quit(1)
		return
	var rig := hair.get_node_or_null(hair.skeleton) as Skeleton3D
	for i in hair.skin.get_bind_count():
		if hair.skin.get_bind_name(i) == &"Head" or (hair.skin.get_bind_name(i) == &"" and rig != null and hair.skin.get_bind_bone(i) == rig.find_bone("Head")):
			head = i
			break
	if head < 0:
		actor.free()
		push_error("Anwen's original hair has no head binding")
		quit(1)
		return
	for surface in face.mesh.get_surface_count():
		_gather(face_triangles,face.mesh.surface_get_arrays(surface))
	var groom := ArrayMesh.new()
	var fibres := _fine_grain()
	var source := hair.mesh as ArrayMesh
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		_gather(hair_triangles,arrays)
		_dress_original(arrays)
		# Keep the imported reduction chain for the original masses.
		var imported: Dictionary = RenderingServer.mesh_get_surface(source.get_rid(),surface)
		var levels := {}
		var lods: Variant = imported.get("lods",[])
		if lods is Array:
			for level: Dictionary in lods:
				var indices: PackedByteArray = level.get("index_data",PackedByteArray())
				if indices.is_empty(): continue
				var converted := PackedInt32Array()
				var width := 2 if (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() <= 65536 else 4
				for at in range(0,indices.size(),width):
					converted.append(indices.decode_u16(at) if width == 2 else indices.decode_u32(at))
				levels[float(level.edge_length)] = converted
		groom.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],levels,
			source.surface_get_format(surface) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		groom.surface_set_name(surface,source.surface_get_name(surface))
		var material := (hair.get_active_material(surface) as StandardMaterial3D).duplicate(false) as StandardMaterial3D
		# The shipped hair atlas has an almost constant diffuse colour over
		# these islands. Keep its combed normals and packed roughness beneath
		# the spatially placed root, grey temple and coil colours.
		material.albedo_texture = fibres
		material.albedo_color = Color.WHITE
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		material.resource_name = "Anwen — dark swept hair and weathered grey"
		groom.surface_set_material(surface,material)
	strand.begin(Mesh.PRIMITIVE_TRIANGLES)
	_temples()
	_nape()
	if failed:
		actor.free()
		push_error("The keeper's temple locks require her actual facial surface")
		quit(1)
		return
	strand.index()
	strand.commit(groom)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.albedo_texture = fibres
	material.roughness = .84
	material.resource_name = "Anwen — escaped lengths"
	var last := groom.get_surface_count()-1
	groom.surface_set_name(last,"Temple and nape ends")
	groom.surface_set_material(last,material)
	groom.resource_name = "Sister Anwen's keeper groom"
	var result := ResourceSaver.save(groom,OUTPUT,ResourceSaver.FLAG_COMPRESS)
	actor.free()
	if result == OK: print("Built ",OUTPUT)
	else: push_error(error_string(result))
	quit(result)

func _fine_grain() -> Texture2D:
	# Fine longitudinal filaments break the flat diffuse beneath the older
	# comb normal. The same swatch follows each turned end down its own UV.
	var image := Image.create_empty(128,128,false,Image.FORMAT_RGB8)
	for y in 128:
		for x in 128:
			var phase := TAU*y/128.
			var strand_x := TAU*x/128.+.016*sin(phase*2.)+.011*cos(phase)
			var fibre := .52*cos(strand_x*17.)+.31*cos(strand_x*37.-.43*sin(phase))+.17*cos(strand_x*53.)
			var tone := .955+.034*fibre
			image.set_pixel(x,y,Color(tone,tone*.997,tone*.991))
	image.generate_mipmaps()
	var texture := PortableCompressedTexture2D.new()
	texture.set_keep_compressed_buffer(true)
	texture.create_from_image(image,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	texture.resource_name = "Combed crown and loose-end filaments"
	return texture

func _gather(triangles: Array[PackedVector3Array], arrays: Array) -> void:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for j in range(0,indices.size(),3):
		var a := points[indices[j]]
		var b := points[indices[j+1]]
		var c := points[indices[j+2]]
		if minf(a.y,minf(b.y,c.y)) > 1.781 or maxf(a.y,maxf(b.y,c.y)) < 1.590: continue
		triangles.append(PackedVector3Array([a,b-a,c-a]))

func _bend(p: Vector3) -> Vector3:
	# The bottom turn pulls a little farther down one side. Keep the upper
	# join against the head so the three existing loops still form one coil.
	var coil := smoothstep(.074,.106,-p.z)*(1.-smoothstep(1.664,1.711,p.y))
	var q := p+Vector3(-.0105,-.0071-.0021*cos(p.x*64.),-.0033)*coil
	# Her left sweep clears the ear; the right one has slack just aft of it.
	var swept := exp(-pow((p.y-1.696)/.034,2.)-pow((p.z-.009)/.05,2.))*smoothstep(.057,.081,absf(p.x))
	q += Vector3(.0008,-.0022,-.0025)*swept if p.x<0. else Vector3(.0009,.0032,-.0045)*swept
	return q

func _tone(p: Vector3) -> Color:
	var temple := exp(-pow((absf(p.x)-.078)/.021,2.)-pow((p.y-1.701)/.054,2.)-pow((p.z-.004)/.067,2.))
	var sweep := atan2(p.z+.009,p.y-1.675)
	var line := p.x/(1.+.29*sin(sweep)) + .0045*sin(1.8*sweep+12.*p.x)
	var grain := .5+.5*cos(line*785.+.52*sin(3.1*sweep))
	var bundles := .5+.5*cos(line*196.+.45*sin(2.4*sweep))
	var base := ROOT.lerp(WALNUT,.25+.39*bundles+.17*grain)
	var silver := (.15+.73*temple)*(.09+.76*pow(grain,3.)+.10*bundles)
	# The outermost turn has grey strands from the temples carried into it.
	var low := smoothstep(.081,.101,-p.z)*(1.-smoothstep(1.686,1.713,p.y))
	var winding := atan2(p.y-1.657,p.x+.008)
	silver += low*(.06+.23*pow(.5+.5*cos(4.*winding+absf(p.x)*92.),4.))
	return base.lerp(ASH,clampf(silver,.0,.83))

func _dress_original(arrays: Array) -> void:
	var p: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT] if arrays[Mesh.ARRAY_TANGENT] != null else PackedFloat32Array()
	var colors := PackedColorArray()
	var delta := .0002
	for i in p.size():
		var v := p[i]
		var x := (_bend(v+Vector3.RIGHT*delta)-_bend(v-Vector3.RIGHT*delta))/(2.*delta)
		var y := (_bend(v+Vector3.UP*delta)-_bend(v-Vector3.UP*delta))/(2.*delta)
		var z := (_bend(v+Vector3.BACK*delta)-_bend(v-Vector3.BACK*delta))/(2.*delta)
		var deformation := Basis(x,y,z)
		p[i] = _bend(v)
		n[i] = (deformation.inverse().transposed()*n[i]).normalized()
		if not tangents.is_empty():
			var t := deformation*Vector3(tangents[i*4],tangents[i*4+1],tangents[i*4+2])
			t = t.slide(n[i]).normalized()
			tangents[i*4] = t.x
			tangents[i*4+1] = t.y
			tangents[i*4+2] = t.z
		colors.append(_tone(v))
	arrays[Mesh.ARRAY_VERTEX] = p
	arrays[Mesh.ARRAY_NORMAL] = n
	if not tangents.is_empty(): arrays[Mesh.ARRAY_TANGENT] = tangents
	arrays[Mesh.ARRAY_COLOR] = colors

func _depth(triangles: Array[PackedVector3Array], origin: Vector3, ray: Vector3) -> float:
	var nearest := INF
	for tri in triangles:
		var cross := ray.cross(tri[2])
		var det := tri[1].dot(cross)
		if absf(det) < 0.0000000001: continue
		var rel := origin-tri[0]
		var u := rel.dot(cross)/det
		if u < -.000001 or u > 1.000001: continue
		var side := rel.cross(tri[1])
		var v := ray.dot(side)/det
		if v < -.000001 or u+v > 1.000001: continue
		var d := tri[2].dot(side)/det
		if d >= 0. and d < nearest: nearest=d
	return nearest

func _temples() -> void:
	# Each loose wisp emerges from its existing swept ribbon. The longest
	# one turns beside the cheekbone, leaving both eyebrows and lids exposed.
	_side(-1.,[Vector2(1.752,.064),Vector2(1.735,.065),Vector2(1.719,.064),
		Vector2(1.704,.061),Vector2(1.692,.065),Vector2(1.676,.066),Vector2(1.662,.057)],.00345,.52,.0047)
	_side(-1.,[Vector2(1.738,.056),Vector2(1.720,.052),Vector2(1.707,.050),
		Vector2(1.697,.054),Vector2(1.683,.057)],.00145,.78,.0025)
	_side(1.,[Vector2(1.744,.061),Vector2(1.730,.050),Vector2(1.716,.039),
		Vector2(1.700,.029),Vector2(1.688,.019),Vector2(1.677,.014)],.0029,.46,.0021)
	_side(1.,[Vector2(1.719,.039),Vector2(1.707,.037),Vector2(1.696,.032),
		Vector2(1.684,.027),Vector2(1.673,.033)],.00135,.69,.0026)

func _side(side: float, guide: Array[Vector2], width: float, grey: float, lift: float) -> void:
	var path := PackedVector3Array()
	for i in 33:
		var t := i/32.
		var clock := t*(guide.size()-1)
		var k := mini(floori(clock),guide.size()-2)
		var yz := guide[k].cubic_interpolate(guide[k+1],guide[maxi(k-1,0)],guide[mini(k+2,guide.size()-1)],clock-k)
		var start := Vector3(.155*side,yz.x,yz.y)
		var ray := Vector3.LEFT*side
		var distance := minf(_depth(face_triangles,start,ray),_depth(hair_triangles,start,ray))
		if not is_finite(distance):
			failed = true
			return
		var point := _bend(start+ray*distance)
		# Raised, broken-away middle; roots and fine tips return to the skin.
		point.x += side*(.00045+lift*pow(sin(PI*t),1.3))
		path.append(point)
	_fibre(path,Vector3.RIGHT*side,width,grey)

func _nape() -> void:
	# The folded ends come from the existing three-loop knot. These few
	# loose fibres stop above the shawl, with an uneven natural turn.
	for k in 3:
		var x := [-.017,-.028,.020]
		var y := [1.661,1.655,1.669]
		var start := Vector3(x[k],y[k],-.17)
		var distance := _depth(hair_triangles,start,Vector3.BACK)
		if not is_finite(distance):
			failed = true
			return
		var root := _bend(start+Vector3.BACK*distance)
		var s := -1. if k!=2 else 1.
		var length := [.050,.036,.027]
		var path := PackedVector3Array()
		for i in 27:
			var t := i/26.
			path.append(root+Vector3(s*(.006*t+.009*sin(1.58*PI*t+k*.37)*t),-length[k]*t,
				-.0034*sin(PI*t)+.014*t*t))
		_fibre(path,Vector3.FORWARD,.00255 if k==0 else .00165,.27 if k==0 else .41)

func _fibre(path: PackedVector3Array, radial: Vector3, width: float, grey: float) -> void:
	var rows: Array[PackedVector3Array] = []
	var normals: Array[PackedVector3Array] = []
	var tones: Array[PackedColorArray] = []
	for i in path.size():
		var t := float(i)/float(path.size()-1)
		var tangent := path[maxi(i-1,0)].direction_to(path[mini(i+1,path.size()-1)])
		var normal := radial.slide(tangent).normalized()
		var across := tangent.cross(normal).normalized()
		var feather := .035+.965*pow(sin(PI*t),.70)*(1.-.45*t)
		var w := width*feather
		var row := PackedVector3Array()
		var n := PackedVector3Array()
		var c := PackedColorArray()
		for panel in 9:
			var a := TAU*panel/8.
			var wave := .5+.5*cos(a+.52*t)
			row.append(path[i]+(normal*cos(a)*.49+across*sin(a))*w)
			n.append((normal*cos(a)/.49+across*sin(a)).normalized())
			var tint := ROOT.lerp(WALNUT,.31+.52*wave).lerp(ASH,grey*(.23+.64*wave))
			c.append(tint.lerp(PALE,grey*.18*pow(wave,5.)*sin(PI*t)))
		rows.append(row)
		normals.append(n)
		tones.append(c)
	for i in rows.size()-1:
		for j in 8:
			for ij: Vector2i in [Vector2i(i,j),Vector2i(i+1,j),Vector2i(i+1,j+1),
					Vector2i(i,j),Vector2i(i+1,j+1),Vector2i(i,j+1)]:
				strand.set_bones(PackedInt32Array([head,0,0,0]))
				strand.set_weights(PackedFloat32Array([1.,0.,0.,0.]))
				strand.set_normal(normals[ij.x][ij.y])
				strand.set_color(tones[ij.x][ij.y])
				strand.set_uv(Vector2(ij.y/8.,ij.x/float(rows.size()-1)))
				strand.add_vertex(rows[ij.x][ij.y])
