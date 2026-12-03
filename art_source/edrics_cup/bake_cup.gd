extends SceneTree
## A wheel-thrown drinking cup, open from the rolled lip to the inner foot.
## The unit is a metre; local +Y is vertical. Camera landmark in the glaze.

const SIDES := 88
const SEAM := -2.10
const HEIGHTS := [.0,.006,.014,.027,.045,.067,.089,.102,.107]
const RADII := [.024,.029,.028,.0325,.0375,.0408,.042,.0426,.0432]

func _radius(h: float) -> float:
	for i in range(1, HEIGHTS.size()):
		if h <= float(HEIGHTS[i]):
			return lerpf(RADII[i-1], RADII[i], inverse_lerp(HEIGHTS[i-1], HEIGHTS[i], h))
	return RADII[-1]

func _clay(r: float, h: float, a: float, throwing: float) -> Vector3:
	var spiral := TAU * h / .0046 + a
	var worn_band := exp(-pow((h-.0938)/.00076, 2.)) + .76*exp(-pow((h-.0970)/.00069, 2.))
	var radius := maxf(0., r + throwing*(.00013*sin(spiral) - .00032*worn_band))
	var oval := 1. + .0045*cos(2.*a-.4) + .0035*sin(3.*a+.8)
	var height := h + .00032*sin(3.*a+.8)*smoothstep(.080,.106,h)
	return Vector3(radius*oval*sin(a), height, radius*oval*cos(a))

func _finish(name_: String, glaze: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.resource_name = name_
	mat.roughness = .49 if glaze else .85
	mat.metallic_specular = .34 if glaze else .16
	var picture := Image.create_empty(256,128,false,Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 246474
	var dark := Color("#5b5442") if glaze else Color("#825f4b")
	var light := Color("#aa906a") if glaze else Color("#af8d6e")
	for y in 128:
		for x in 256:
			var a := TAU*x/256.
			var h := .108*(1.-y/127.)
			var cloud := .38+.10*cos(3.*a-8.*h)+.066*sin(12.*a+39.*h)+.044*cos(47.*a-84.*h)
			var ring := .030*sin(TAU*h/.0038+a)+.035*cos(TAU*h/.0076+.42*cos(6.*a))
			var wear := exp(-pow(angle_difference(a,SEAM+.65*(h-.09))/.073,2.0)-pow((h-.095)/.008,2.0))
			var dip := smoothstep(.013,.017,h+.0018*sin(a*4.)+.0015*cos(a*7.))
			var tone := clampf(cloud+ring+rng.randf_range(-.049,.049)+.44*wear,0.,1.)
			var color := dark.lerp(light, tone)
			if glaze:
				color = Color("#9d7c61").lerp(color,dip)
				color = color.lerp(Color("#bdab84"),.21*smoothstep(.103,.107,h))
			if rng.randf()<.016: color = color.darkened(.10)
			picture.set_pixel(x,y,color)
	picture.generate_mipmaps()
	var tex := PortableCompressedTexture2D.new()
	tex.set_keep_compressed_buffer(true)
	tex.create_from_image(picture,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY,false,.91)
	mat.albedo_texture = tex
	return mat

func _shell(mesh: ArrayMesh, profile: Array[Vector3], material: Material, label: String) -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for j in profile.size():
		var here := profile[j]
		var lo := profile[maxi(0,j-1)]
		var hi := profile[mini(profile.size()-1,j+1)]
		for i in range(SIDES+1):
			var a := TAU*i/SIDES
			v.append(_clay(here.x,here.y,a,here.z))
			var along := Vector3(cos(a),0.,-sin(a))
			var slope := _clay(hi.x,hi.y,a,hi.z)-_clay(lo.x,lo.y,a,lo.z)
			n.append(along.cross(slope).normalized())
			uv.append(Vector2(float(i)/SIDES,1.-here.y/.108))
			if i>0 and j>0:
				var k := j*(SIDES+1)+i
				idx.append_array(PackedInt32Array([k-SIDES-2,k-1,k-SIDES-1,k-SIDES-1,k-1,k]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = idx
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var slot := mesh.get_surface_count()-1
	mesh.surface_set_name(slot,label)
	mesh.surface_set_material(slot,material)

func _initialize() -> void:
	var cup := ArrayMesh.new()
	cup.resource_name = "Lord Edric's drinking cup"
	var body: Array[Vector3] = [Vector3(0,.002,0),Vector3(.018,.002,0),Vector3(.022,.0006,0),Vector3(.024,0,0)]
	for i in range(1, 109):
		var h := i*.1067/108.
		body.append(Vector3(_radius(h),h,1.))
	body.append_array([Vector3(.0437,.1071,.3),Vector3(.0434,.1078,0),Vector3(.0423,.1081,0),Vector3(.0405,.1079,0),Vector3(.0394,.1072,0)])
	var inside: Array[Vector3] = [body[-1]]
	for i in range(1,32):
		var h := lerpf(.1072,.012,i/31.)
		inside.append(Vector3(_radius(h)-.0035,h,.45))
	inside.append_array([Vector3(.020,.0092,0),Vector3(.014,.0084,0),Vector3(.003,.0079,0),Vector3(0,.0079,0)])
	_shell(cup,body,_finish("Ash-olive slip over fired stoneware",true),"Thrown wall, foot and rubbed rim")
	_shell(cup,inside,_finish("Glaze worn through in the cup well",false),"Inner wall and well")
	var source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://grasp.json"))
	cup.set_meta("bind_base",_point(source.base))
	var grasp := {}
	for digit: String in source.fingers:
		var f: Dictionary = source.fingers[digit]
		var held: Array[Basis] = []
		var tight: Array[Basis] = []
		for i in 3:
			held.append(_basis(f.hold[i]))
			tight.append(_basis(f.tight[i]))
		grasp[digit] = {"joints":f.joints, "hold":held, "tight":tight, "point":_point(f.point), "binds":f.binds}
	cup.set_meta("grasp",grasp)
	cup.set_meta("CupSeam",_clay(_radius(.095),.095,SEAM,1.))
	cup.set_meta("CupRim",_clay(.0423,.1081,SEAM,0.))
	cup.set_meta("FingerContact",_point(source.pins.index_hold))
	cup.set_meta("ThumbContact",_point(source.pins.thumb_hold))
	var result := ResourceSaver.save(cup,OS.get_cmdline_user_args()[0],ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	print("Baked Edric's cup: ",error_string(result),". Glaze ",cup.get_meta("CupSeam"),", held finger ",cup.get_meta("FingerContact"),", thumb ",cup.get_meta("ThumbContact"))
	quit(result)

func _point(a: Array) -> Vector3:
	return Vector3(a[0],a[1],a[2])

func _basis(a: Array) -> Basis:
	return Basis(_point(a[0]),_point(a[1]),_point(a[2]))
