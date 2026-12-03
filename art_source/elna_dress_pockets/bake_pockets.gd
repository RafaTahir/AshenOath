extends SceneTree
## Two bound openings cut to the live C05 skirt's own contours. The old packet
## below her right hip remains part of the donor, including its flap and strap.
const ACTOR := "widow_elna|res://assets_external/design_pack_v1/humans/C05_Widow_Elna.glb"
const OUTPUT := "res://assets/characters/elna_dress_pockets.res"
const SECTIONS := 36
# Across the seam in metres. From the far fold, down the opening, around the
# projecting rolled lip, and out into uninterrupted wool on the opposite side.
const WIDTH := [-.020,-.012,-.008,-.0055,-.0035,-.0015,.001,.0035,.0036,.0065,.011,.021]
const LIFT := [.0008,.0018,.0030,.0042,.0015,.0015,.0020,.0042,.0098,.0103,.0057,.00085]
var faces: Array[Dictionary] = []
var points := PackedVector3Array()
var normals := PackedVector3Array()
var colours := PackedColorArray()
var texcoords := PackedVector2Array()
var binds := PackedInt32Array()
var blend := PackedFloat32Array()
var indices := PackedInt32Array()
var failed := false

func _initialize() -> void:
	var roster: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var actor := (load(roster[ACTOR].path) as PackedScene).instantiate()
	var body := actor.find_child("C05_MotionFittedAssembly",true,false) as MeshInstance3D
	if body == null:
		actor.free()
		quit(1)
		return
	_collect(body)
	actor.free()
	for side: int in [-1,1]:
		_cut(side)
	if failed or indices.is_empty():
		push_error("Elna's pocket pattern did not meet the actual native skirt")
		quit(1)
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_TEX_UV] = texcoords
	arrays[Mesh.ARRAY_BONES] = binds
	arrays[Mesh.ARRAY_WEIGHTS] = blend
	arrays[Mesh.ARRAY_INDEX] = indices
	var material := StandardMaterial3D.new()
	material.resource_name = "Brushed dress wool, worn linen facing and holding stitches"
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.albedo_texture = _weave()
	material.roughness = .94
	material.metallic_specular = .19
	var mesh := ArrayMesh.new()
	mesh.resource_name = "Two pockets in Elna’s dress"
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,material)
	mesh.surface_set_name(0,"Slant openings, turned lips and bar tacks")
	var result := ResourceSaver.save(mesh,OUTPUT,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if result != OK: push_error(error_string(result))
	else: print("Baked ",OUTPUT," from ",faces.size()," native C05 skirt triangles")
	quit(result)

func _collect(body: MeshInstance3D) -> void:
	for slot: int in [2,3]:
		var ar := body.mesh.surface_get_arrays(slot)
		var p: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
		var normal: PackedVector3Array = ar[Mesh.ARRAY_NORMAL]
		var uv: PackedVector2Array = ar[Mesh.ARRAY_TEX_UV]
		var bones: PackedInt32Array = ar[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = ar[Mesh.ARRAY_WEIGHTS]
		var ix: PackedInt32Array = ar[Mesh.ARRAY_INDEX]
		var influences := int(weights.size()/p.size())
		var donor := body.mesh.surface_get_material(slot) as BaseMaterial3D
		var image: Image = donor.albedo_texture.get_image() if donor != null and donor.albedo_texture != null else null
		if image != null and image.is_compressed() and image.decompress() != OK: image=null
		for i in range(0,ix.size(),3):
			var a := p[ix[i]]
			var b := p[ix[i+1]]
			var c := p[ix[i+2]]
			if minf(minf(a.y,b.y),c.y) > .99 or maxf(maxf(a.y,b.y),c.y) < .78: continue
			var samples: Array = []
			for v: int in [ix[i],ix[i+1],ix[i+2]]:
				var skin := {}
				for k in influences:
					var row := v*influences+k
					if weights[row] > 0.: skin[bones[row]] = weights[row]
				samples.append({"n":normal[v],"uv":uv[v],"skin":skin})
			faces.append({"a":a,"b":b,"c":c,"samples":samples,"image":image,"tint":donor.albedo_color if donor != null else Color.WHITE})

func _surface_point(side: int,t: float,w: float) -> Dictionary:
	var arch := sin(PI*t)
	var angle := .46+.76*t + w*5.2
	var out := Vector3(float(side)*sin(angle),0,cos(angle))
	var height := .821+.130*t-.008*arch-w*.60 + (.006 if side < 0 else 0.)
	var start := Vector3(0.,height,-.029)
	var distance := -INF
	var chosen: Dictionary
	var position := Vector3.ZERO
	for tri: Dictionary in faces:
		var hit: Variant = Geometry3D.ray_intersects_triangle(start+out*.32,-out,tri.a,tri.b,tri.c)
		if hit == null: continue
		var radial := ((hit as Vector3)-start).dot(out)
		if radial > distance:
			distance = radial
			chosen = tri
			position = hit
	if chosen.is_empty():
		failed = true
		return {"p":Vector3.ZERO,"n":out,"w":[1.,0.,0.,0.],"j":[0,0,0,0],"base":Color("#705261")}
	var bc := Geometry3D.get_triangle_barycentric_coords(position,chosen.a,chosen.b,chosen.c)
	var influence := {}
	var normal := Vector3.ZERO
	var uv := Vector2.ZERO
	for i in 3:
		var item: Dictionary = chosen.samples[i]
		normal += (item.n as Vector3)*bc[i]
		uv += (item.uv as Vector2)*bc[i]
		for key: int in item.skin:
			influence[key] = float(influence.get(key,0.))+float(item.skin[key])*maxf(bc[i],0.)
	normal = normal.normalized()
	if normal.dot(out)<.2: normal=out
	var ids := influence.keys()
	ids.sort_custom(func(a,b): return influence[a] > influence[b])
	ids.resize(mini(4,ids.size()))
	var weights := []
	var total := 0.
	for key: int in ids:
		weights.append(influence[key])
		total += float(influence[key])
	for i in weights.size(): weights[i] = float(weights[i])/maxf(total,.00001)
	while ids.size()<4:
		ids.append(0)
		weights.append(0.)
	var base := Color("#705261")
	var image := chosen.image as Image
	if image != null and not image.is_empty():
		base = image.get_pixel(clampi(int(fposmod(uv.x,1.)*image.get_width()),0,image.get_width()-1),
			clampi(int(fposmod(uv.y,1.)*image.get_height()),0,image.get_height()-1))*(chosen.tint as Color)
	return {"p":position,"n":normal,"j":ids,"w":weights,"base":base}

func _cut(side: int) -> void:
	var grid: Array[PackedInt32Array] = []
	for i in SECTIONS+1:
		var t := float(i)/SECTIONS
		var bell := maxf(0.,sin(PI*t))
		var opening := pow(bell,.62)
		var scale_width := lerpf(.19,1.,opening)
		var row := PackedInt32Array()
		for k in WIDTH.size():
			var w := float(WIDTH[k])*scale_width
			var s := _surface_point(side,t,w)
			var rag := sin(t*28+side)*.00038 + sin(t*53+.4)*.00017
			var wear := (.72+.28*t) if side<0 else (.92-.20*t)
			var lift := .0009+(float(LIFT[k])-.0007)*opening*wear
			if k in [3,8,9]: lift += rag*opening
			var tint: Color = s.base
			var edge := tint.lerp(Color("#a58d92"),.37)
			var lining := Color("#ac9e82").lerp(tint,.21)
			match k:
				1,2: tint = tint.lerp(edge,.31)
				3: tint = edge
				4: tint = tint.darkened(.32)
				5: tint = tint.darkened(.52)
				6: tint = tint.darkened(.46)
				7: tint = lining.darkened(.12)
				8: tint = lining
				9: tint = edge
				10: tint = tint.lerp(edge,.25)
			tint = (s.base as Color).lerp(tint,opening)
			row.append(_vertex(s,lift,tint,Vector2(t*10,w*58)))
		grid.append(row)
		if i>0:
			for k in WIDTH.size()-1: _quad(grid[i-1][k],row[k],row[k+1],grid[i-1][k+1])
	# Let the returned cloth face the pocket interior and let the lip face light;
	# the borders retain their donor normals where they disappear into the dress.
	for k in range(1,WIDTH.size()-1):
		for i in range(1,SECTIONS):
			var vertex := grid[i][k]
			var lengthwise := points[grid[i+1][k]] - points[grid[i-1][k]]
			var crosswise := points[grid[i][k+1]] - points[grid[i][k-1]]
			var facing := lengthwise.cross(crosswise).normalized()
			if facing.dot(normals[vertex]) < 0.: facing = -facing
			if not facing.is_zero_approx(): normals[vertex] = normals[vertex].slerp(facing,.78).normalized()
	# Mostly buried matching thread; a little more of it survives at the ends.
	for i in 18:
		var t := .035+float(i)*.054 + sin(float(i)*1.6+side)*.002
		_stitch(side,t,.015+.003*cos(i*.85),.012, .00085,false)
	for end in [0.025,.95]:
		for i in 4:
			_stitch(side,float(end)+i*.006,.010,-.0005,.00115,true)

func _stitch(side: int,t: float,length: float,w: float,radius: float,bar: bool) -> void:
	var grid: Array[PackedInt32Array] = []
	for step in 5:
		var pos := float(step)/4.
		var wave := sin(PI*pos)
		var u := t+pos*length
		var v := (w+pos*.0065) if bar else (w+sin(PI*pos)*.00038)
		var open := pow(maxf(0.,sin(u*PI)),.62)
		var mouth_width := lerpf(.19,1.,open)
		var s := _surface_point(side,u,v*mouth_width)
		var row := PackedInt32Array()
		var fill: Color = (s.base as Color).lerp(Color("#ab9792"),.53 if bar else .35)
		var base_height := (.0078*open+.0013) if bar else (.0047*open+.0015)
		for lane in [-1,0,1]:
			var width := float(lane)*radius*(.22+.78*wave)
			var skin := _surface_point(side,u,v*mouth_width+width)
			row.append(_vertex(skin,base_height+radius*wave*(1.-.82*absf(lane)),fill,Vector2(u*10,w*58)))
		grid.append(row)
		if step>0:
			for k in 2: _quad(grid[step-1][k],row[k],row[k+1],grid[step-1][k+1])

func _vertex(s: Dictionary,lift: float,tint: Color,uv: Vector2) -> int:
	var n: Vector3 = s.n
	points.append((s.p as Vector3)+n*lift)
	normals.append(n)
	colours.append(Color(tint.r,tint.g,tint.b,1.))
	texcoords.append(uv)
	for i in 4:
		binds.append(s.j[i])
		blend.append(s.w[i])
	return points.size()-1

func _quad(a: int,b: int,c: int,d: int) -> void:
	if (points[b]-points[a]).cross(points[c]-points[a]).dot(normals[a])>0:
		indices.append_array(PackedInt32Array([a,c,b,a,d,c]))
	else:
		indices.append_array(PackedInt32Array([a,b,c,a,c,d]))

func _weave() -> PortableCompressedTexture2D:
	var img := Image.create_empty(40,40,false,Image.FORMAT_RGB8)
	for y in 40:
		for x in 40:
			var warp := .5+.5*cos(TAU*x/4.)
			var weft := .5+.5*cos(TAU*y/4.)
			var thread := lerpf(warp,weft,.2 if posmod(floori(x/4.)-floori(y/4.),2)==0 else .8)
			var grey := .885+.115*thread
			img.set_pixel(x,y,Color(grey,grey,grey))
	img.generate_mipmaps()
	var texture := PortableCompressedTexture2D.new()
	texture.set_keep_compressed_buffer(true)
	texture.create_from_image(img,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	return texture
