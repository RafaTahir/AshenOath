extends SceneTree
## Author from the native Greyfen lamp. The repair uses metres. The punched hole
## is at the origin, the grain face is +Z and the strap runs along local X.
const OUT := "res://assets/narrative_props/greyfen/neras_buckle_work.scn"
const LAMP := "res://assets/narrative_props/greyfen/mira_examination_lamp.res"
const POT := Vector3(.219,.001,-.121)
var tools: Dictionary = {}
var mats: Dictionary = {}

func _initialize() -> void:
	var place := Node3D.new()
	place.name = "BuckleByLamplight"
	_material("Chestnut hide",Color("#70472e"),.86)
	_material("Buff cut edge",Color("#a57b51"),.96)
	_material("Rough flesh side",Color("#846749"),.94)
	_material("Worn iron",Color("#625b50"),.48,.59)
	_material("Bright rim",Color("#938574"),.35,.67)
	_material("Waxed thread",Color("#dfbd83"),.83)
	_material("Needle steel",Color("#a4a6a1"),.29,.74)
	_leather()
	_frame()
	_stitches()
	_part(place,"Strap",_mesh())
	_tube("Needle steel",PackedVector3Array([Vector3(0,0,-.023),Vector3(0,0,-.017),Vector3(0,0,.0135)]),PackedFloat32Array([.00008,.00074,.00074]),8)
	var oval := PackedVector3Array()
	for i in 21:
		var a := TAU*i/20.
		oval.append(Vector3(sin(a)*.00102,0,.016+.0026*cos(a)))
	_wire("Needle steel",oval,.00034)
	_part(place,"Needle",_mesh())
	var lamp := load(LAMP) as ArrayMesh
	if lamp == null:
		push_error("The Greyfen oil lamp is required to bake the buckle work.")
		quit(1)
		return
	var pot := ArrayMesh.new()
	for i in lamp.get_surface_count():
		if lamp.surface_get_name(i) in ["Scrubbed ash","Trestle ash","End grain"]: continue
		var tool := SurfaceTool.new()
		tool.create_from(lamp,i)
		tool.index()
		tool.commit(pot)
		pot.surface_set_material(pot.get_surface_count()-1,lamp.surface_get_material(i))
	var bowl := _part(place,"Lamp",pot)
	bowl.position = -POT
	var flame := OmniLight3D.new()
	flame.name = "WickLight"
	flame.position = Vector3(.165,.078,-.115)
	flame.light_color = Color(1.,.72,.40)
	flame.light_energy = .67
	flame.omni_range = 2.25
	flame.light_specular = .32
	flame.shadow_enabled = false
	bowl.add_child(flame)
	flame.owner = place
	var scene := PackedScene.new()
	var err := scene.pack(place)
	if err == OK: err = ResourceSaver.save(scene,OUT,ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	place.free()
	if err == OK: print("Baked Nera's punched buckle strap, leather needle and Greyfen lamp.")
	quit(err)

func _part(root: Node3D, label: String, asset: Mesh) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = asset
	root.add_child(part)
	part.owner = root
	return part

func _material(label: String, tint: Color, rough: float, metal := 0.) -> void:
	var mat := StandardMaterial3D.new()
	mat.resource_name = label
	mat.albedo_color = tint
	mat.roughness = rough
	mat.metallic = metal
	mats[label] = mat

func _tri(label: String, a: Vector3, b: Vector3, c: Vector3) -> void:
	if not tools.has(label):
		var fresh := SurfaceTool.new()
		fresh.begin(Mesh.PRIMITIVE_TRIANGLES)
		fresh.set_material(mats[label])
		tools[label] = fresh
	var tool: SurfaceTool = tools[label]
	var normal := (b-a).cross(c-a).normalized()
	for p: Vector3 in [a,c,b]:
		tool.set_normal(normal)
		tool.add_vertex(p)

func _quad(label: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_tri(label,a,b,c)
	_tri(label,a,c,d)

func _mesh() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for label: String in tools:
		var tool: SurfaceTool = tools[label]
		tool.index()
		tool.commit(mesh)
		mesh.surface_set_name(mesh.get_surface_count()-1,label)
	tools.clear()
	return mesh

func _leather() -> void:
	# Four quadrants meet at a genuine oval puncture through both faces.
	# The outline follows the hole by angle, including all four rounded corners.
	var outer := PackedVector3Array()
	var inner := PackedVector3Array()
	var corners := [Vector2(.029,.009),Vector2(-.085,.009),Vector2(-.085,-.023),Vector2(.029,-.023)]
	for quadrant in 4:
		var last: Vector2 = corners[quadrant]
		var next: Vector2 = corners[(quadrant+1)%4]
		for i in 7:
			var xy := last.lerp(next, float(i)/7.)
			var dir := xy.normalized()
			var at := Vector3(xy.x,xy.y,-.0012*(xy.x/.085)*(xy.x/.085))
			outer.append(at)
			inner.append(Vector3(dir.x*.00135,dir.y*.00102,0))
	for i in outer.size():
		var j := (i+1)%outer.size()
		var under := Vector3.BACK*-.0042
		_quad("Chestnut hide",inner[i],outer[i],outer[j],inner[j])
		_quad("Rough flesh side",inner[j]+under,outer[j]+under,outer[i]+under,inner[i]+under)
		_quad("Buff cut edge",outer[j]+under,outer[j],outer[i],outer[i]+under)
		_quad("Rough flesh side",inner[i]+under,inner[i],inner[j],inner[j]+under)
	# Return of the folded tail around the heel bar.
	for i in 12:
		var angle := PI*i/12.
		var next := PI*(i+1)/12.
		var a := Vector3(.029+sin(angle)*.0041,-.023,-.004+.004*cos(angle))
		var b := Vector3(.029+sin(next)*.0041,-.023,-.004+.004*cos(next))
		_quad("Chestnut hide",a,b,b+Vector3.UP*.032,a+Vector3.UP*.032)
	_quad("Rough flesh side",Vector3(.029,-.023,-.008),Vector3(-.016,-.023,-.006),Vector3(-.016,.009,-.006),Vector3(.029,.009,-.008))

func _frame() -> void:
	var corners := [Vector2(.033,.015),Vector2(.072,.015),Vector2(.072,-.029),Vector2(.033,-.029)]
	var edges := PackedVector3Array()
	for i in 4:
		var a: Vector2 = corners[(i+3)%4]
		var b: Vector2 = corners[i]
		var c: Vector2 = corners[(i+1)%4]
		var u := b.move_toward(a,.005)
		var v := b.move_toward(c,.005)
		for j in 5:
			var t := j/4.
			var p := u.lerp(b,t).lerp(b.lerp(v,t),t)
			edges.append(Vector3(p.x,p.y,-.002))
	edges.append(edges[0])
	_wire("Worn iron",edges,.0026)
	_wire("Bright rim",PackedVector3Array([Vector3(.034,-.006,-.003),Vector3(.040,-.006,.0012),Vector3(.061,-.005,.0026),Vector3(.073,-.006,.0004)]),.0016)

func _stitches() -> void:
	for i in 5:
		var x := -.057 + i*.0102
		for y: float in [-.017,.0032]:
			_wire("Waxed thread",PackedVector3Array([Vector3(x,y,-.0005),Vector3(x+.002,y+.00065,.0007),Vector3(x+.0058,y+.0011,-.0002)]),.00055)

func _wire(label: String, path: PackedVector3Array, radius: float) -> void:
	var widths := PackedFloat32Array()
	widths.resize(path.size())
	widths.fill(radius)
	_tube(label,path,widths,7)

func _tube(label: String, path: PackedVector3Array, widths: PackedFloat32Array, sides: int) -> void:
	var prev := PackedVector3Array()
	for i in path.size():
		var tangent := path[maxi(0,i-1)].direction_to(path[mini(i+1,path.size()-1)])
		var axis := Vector3.UP if absf(tangent.y)<.85 else Vector3.RIGHT
		var side := tangent.cross(axis).normalized()
		var other := tangent.cross(side)
		var ring := PackedVector3Array()
		for k in sides:
			ring.append(path[i]+(side*cos(TAU*k/sides)+other*sin(TAU*k/sides))*widths[i])
		if i>0:
			for k in sides:
				var n := (k+1)%sides
				_quad(label,prev[k],prev[n],ring[n],ring[k])
		prev=ring
