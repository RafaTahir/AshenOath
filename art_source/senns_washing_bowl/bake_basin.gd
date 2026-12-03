extends SceneTree

## Senn's portable washbowl. The lip is physically broken through a short arc.
## The inside and broken edge share the remaining wall's actual section.
const SIDES := 128
const CHIP := -.57

func _point(radius: float, height: float, a: float) -> Vector3:
	var gap := absf(angle_difference(CHIP, a))
	var breakage := (1.0 - smoothstep(.026, .118, gap)) * (.0106 + .0018 * sin(a*57.0))
	var rim := smoothstep(.063, .085, height)
	var r := radius - rim * breakage * .32
	r *= 1.0 + .011*cos(a*2.0-.4) + .004*sin(a*3.0+1.2)
	var y := height - breakage * rim + rim * .0011*sin(a*3.0+.2)
	return Vector3(r*sin(a), y, r*cos(a))

func _material(name_: String, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.resource_name = name_
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = roughness
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material

func _surface(mesh: ArrayMesh, profile: Array[Vector2], part: String, inner: bool) -> void:
	var sheet := SurfaceTool.new()
	sheet.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(profile.size()-1):
		for j in SIDES:
			for offsets: Vector2i in [Vector2i(0,0),Vector2i(0,1),Vector2i(1,0), Vector2i(1,0),Vector2i(0,1),Vector2i(1,1)]:
				var row := i+offsets.y
				var a := TAU*(j+offsets.x)/float(SIDES)
				var p := profile[row]
				var shade := .52 + .16*cos(a*3.0+p.y*12.) + .075*sin(a*11.0+24.*p.y) + .055*sin(a*2.0+p.y*850.0)
				var color := Color("#5d7067").lerp(Color("#a4ad94"), shade)
				if inner: color = color.lerp(Color("#bcbb9d"), .23)
				var gap := absf(angle_difference(CHIP, a))
				var exposed := smoothstep(.071,.085,p.y) * (1.0 - smoothstep(.04,.128,gap))
				if p.y < .019: color = Color("#8b684e").lerp(color,smoothstep(.013,.019,p.y))
				color = color.lerp(Color("#b18763"), exposed)
				sheet.set_color(color)
				sheet.set_uv(Vector2(a/TAU, p.y/.086))
				sheet.add_vertex(_point(p.x,p.y,a))
	sheet.generate_normals()
	sheet.index()
	sheet.commit(mesh)
	var slot := mesh.get_surface_count()-1
	mesh.surface_set_name(slot, part)
	mesh.surface_set_material(slot, _material(part, .49 if inner else .66))

func _initialize() -> void:
	var basin := ArrayMesh.new()
	basin.resource_name = "The captain’s chipped washing bowl"
	var outer: Array[Vector2] = [Vector2(.0003,.002),Vector2(.044,.002),Vector2(.047,0),Vector2(.054,0),
		Vector2(.056,.005),Vector2(.054,.012),Vector2(.069,.017),Vector2(.084,.026),Vector2(.105,.043),
		Vector2(.121,.059),Vector2(.131,.073),Vector2(.135,.080),Vector2(.137,.083),
		Vector2(.137,.0855),Vector2(.135,.0865),Vector2(.133,.086)]
	var inner: Array[Vector2] = [outer[-1],Vector2(.130,.083),Vector2(.129,.078),Vector2(.125,.072),Vector2(.116,.058),
		Vector2(.100,.042),Vector2(.080,.028),Vector2(.064,.022),Vector2(.046,.019),Vector2(.025,.018),Vector2(.0003,.018)]
	_surface(basin,outer,"Travel-worn salt glaze",false)
	_surface(basin,inner,"Lighter glaze inside the basin",true)
	var water := SurfaceTool.new()
	water.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in SIDES:
		for p: Vector3 in [Vector3(0,.043,0), _point(.0978,.043,TAU*(i+1)/SIDES), _point(.0978,.043,TAU*i/SIDES)]:
			water.set_normal(Vector3.UP)
			water.add_vertex(p)
	water.commit(basin)
	var film := StandardMaterial3D.new()
	film.resource_name = "Still wash water"
	film.albedo_color = Color(.31,.40,.38,.49)
	film.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	film.roughness = .22
	film.cull_mode = BaseMaterial3D.CULL_DISABLED
	basin.surface_set_material(2,film)
	basin.surface_set_name(2,"Wash water")
	basin.set_meta("chip", _point(.135,.086,CHIP))
	var result := ResourceSaver.save(basin, OS.get_cmdline_user_args()[0], ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	print("Baked Senn’s chipped washing bowl: ", error_string(result))
	quit(result)
