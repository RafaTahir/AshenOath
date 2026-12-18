extends RefCounted

## The road builder owns the boards, including labels before journey tracking
## starts. Quest selection changes their lettering in place. Loose doors can
## still supply their own board without borrowing a neighbouring road.
static func letters(board:Node3D) -> Label3D:
	var label:=Label3D.new()
	label.name="Destination"
	label.position=Vector3(0.,1.64,-.082)
	label.rotation.y=PI
	label.font_size=40
	label.pixel_size=.003
	label.outline_size=2
	label.no_depth_test=false
	label.visibility_range_end=18.
	label.modulate=Color("dfcc9a")
	board.add_child(label)
	return label

static func paint(label:Label3D,title:String,chosen:bool) -> void:
	label.text=title.to_upper()+("\nON YOUR ROAD" if chosen else "")
	label.modulate=Color("ffd383") if chosen else Color("dfcc9a")
	label.pixel_size=minf(.0035,1.62/(maxf(11.,float(title.length()))*28.))

static func loose(sign:Node3D) -> void:
	var timber:=StandardMaterial3D.new()
	timber.albedo_texture=load("res://assets_external/textures/runtime/timber_albedo.jpg")
	timber.albedo_color=Color(.74,.58,.36)
	timber.roughness=.93
	for shape:Array in [[Vector3(.12,1.84,.13),Vector3(0,.92,0)],[Vector3(1.87,.44,.14),Vector3(0,1.64,0)],[Vector3(1.94,.052,.175),Vector3(0,1.88,0)]]:
		var mesh:=MeshInstance3D.new()
		var box:=BoxMesh.new()
		box.size=shape[0]
		mesh.mesh=box
		mesh.position=shape[1]
		mesh.material_override=timber
		mesh.visibility_range_end=24.
		sign.add_child(mesh)
	letters(sign)
