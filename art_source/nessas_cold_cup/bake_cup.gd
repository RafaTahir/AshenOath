extends SceneTree

const SIDES := 48
var mesh := ArrayMesh.new()

func _v(raw: Array) -> Vector3:
	return Vector3(raw[0], raw[1], raw[2])

func _point(r: float, h: float, a: float, clay: bool) -> Vector3:
	if clay:
		var hand := smoothstep(.01,.069,h)
		r *= 1.0 + hand*(.014*cos(2.0*a-.6) + .006*sin(3.0*a+1.3))
		h += .0007*sin(3.0*a+.7)*smoothstep(.076,.089,h)
	return Vector3(r*sin(a),h,r*cos(a))

func _lathe(profile: Array, name_: String, clay: bool) -> void:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for j in profile.size():
		var row: Array = profile[j]
		for i in range(SIDES+1):
			var a := float(i)*TAU/SIDES
			var p := _point(row[0],row[1],a,clay)
			points.append(p)
			var lo: Array = profile[maxi(0,j-1)]
			var hi: Array = profile[mini(profile.size()-1,j+1)]
			var along := Vector3(cos(a),0,-sin(a))
			var slope := _point(hi[0],hi[1],a,clay)-_point(lo[0],lo[1],a,clay)
			normals.append(along.cross(slope).normalized())
			if clay:
				var firing := .45+.13*sin(2.0*a+row[1]*10.0)+.09*cos(3.0*a-1.2)
				var turned := .03*sin(280.0*row[1]+a) + .025*cos(713.0*row[1]-a)
				var c := Color("#825948").lerp(Color("#be8d67"),clampf(firing+turned,0.,1.))
				if row[2] == 1: c = c.lerp(Color("#cfaa85"),.48)
				if row[2] == 2: c = c.lerp(Color("#654638"),.37)
				colors.append(c)
			else:
				colors.append(Color("#8f7047").lerp(Color("#b3905b"),.18+.24*float(row[2])))
			if i>0 and j>0:
				var k := j*(SIDES+1)+i
				indices.append_array(PackedInt32Array([k-SIDES-2,k-1,k-SIDES-1,k-SIDES-1,k-1,k]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var material := StandardMaterial3D.new()
	material.resource_name = name_
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = .76 if clay else .24
	material.metallic_specular = .22 if clay else .47
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var id := mesh.get_surface_count()-1
	mesh.surface_set_name(id,name_)
	mesh.surface_set_material(id,material)

func _initialize() -> void:
	var fitting: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://hand.json"))
	mesh.resource_name = "Nessa’s folded-lip cup, with cold watered beer"
	var clay: Array = [[.00001,.002,2],[.015,.002,2],[.017,.0001,2],[.022,.0001,2]]
	for row: Array in fitting.profile:
		if row[0] > 0 and row[0] <= .080: clay.append([row[1],row[0],0])
	# The outward fold returns underneath itself, leaving a narrow dark line
	# above the shoulder and a rubbed pale edge where lips meet fired clay.
	clay.append_array([[.0376,.081,2],[.0391,.0813,2],[.0402,.0833,0],[.0407,.0862,0],
		[.0401,.0886,1],[.0385,.0900,1],[.0365,.0899,1],[.0351,.0883,0],
		[.0347,.0850,0],[.0340,.0792,0],[.0327,.065,0],[.0306,.046,0],
		[.0265,.025,0],[.0198,.0098,0],[.014,.0078,2],[.00001,.0075,2]])
	_lathe(clay,"Thumb-smoothed fired clay and folded rim",true)
	# A shallow raised meniscus is enough for the cold drink to read in
	# daylight. The surface stays level as Nessa presents it.
	_lathe([[.0337,.0779,0],[.0329,.0769,1],[.0280,.0766,0],
		[.014,.0766,0],[.00001,.0766,0]], "Watered beer below the rim",false)
	mesh.set_meta("bind_base",_v(fitting.bind_base))
	var grip := {}
	for digit: String in fitting.grip:
		var raw: Dictionary = fitting.grip[digit]
		var turns: Array[Basis] = []
		for m: Array in raw.turn: turns.append(Basis(_v(m[0]),_v(m[1]),_v(m[2])))
		grip[digit] = {"joints":raw.joints,"turn":turns,"contact":_v(raw.contact)}
	mesh.set_meta("grip",grip)
	mesh.set_meta("rim",Vector3(0,.089,.036))
	var result := ResourceSaver.save(mesh, OS.get_cmdline_user_args()[0], ResourceSaver.FLAG_BUNDLE_RESOURCES | ResourceSaver.FLAG_COMPRESS)
	print("Nessa’s cup: ",error_string(result))
	quit(result)
