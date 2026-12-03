extends RefCounted

const LOOK := [&"LookDownRoad",&"LookDownLeft",&"LookDownRight"]
const HAND := [&"LooseRight",&"MissRight"]

var driver: MeshInstance3D
var attention: AnimationPlayer
var eyes := Vector3.ZERO
var shapes := PackedInt32Array()
var wheel := -1
var was_active := true
var previous_glance := 0.
var watching := false

static func at_cart(person: MeshInstance3D):
	if not is_instance_valid(person) or not person.is_visible_in_tree() or person.mesh == null or not person.mesh.has_meta("rut_eyes"): return null
	var view := new()
	view.driver = person
	view.attention = person.get_node_or_null("Attention") as AnimationPlayer
	view.wheel = person.find_blend_shape_by_name(&"WatchTheWheel")
	if view.attention == null or view.wheel < 0: return null
	for capture: StringName in LOOK + HAND:
		var index := person.find_blend_shape_by_name(capture)
		if index < 0: return null
		view.shapes.append(index)
	view.eyes = person.mesh.get_meta("rut_eyes")
	return view

func follow(cabbage: Vector3, progress: float) -> void:
	if not is_instance_valid(driver) or not driver.is_visible_in_tree(): return
	if not watching:
		previous_glance = driver.get_blend_shape_value(wheel)
		was_active = attention.active
		attention.active = false
		watching = true
	var target := driver.to_local(cabbage)-eyes
	var turn := clampf(atan2(target.x,target.z)/.83,-1.,1.)
	var down := atan2(-target.y,Vector2(target.x,target.z).length())
	var attention_weight := smoothstep(.35,.47,progress)*(1.-smoothstep(.87,1.,progress))
	var nod := lerpf(.46,1.,smoothstep(.28,.92,down))*attention_weight
	driver.set_blend_shape_value(wheel,previous_glance*(1.-attention_weight))
	driver.set_blend_shape_value(shapes[0],nod*(1.-absf(turn)))
	driver.set_blend_shape_value(shapes[1],nod*maxf(0.,turn))
	driver.set_blend_shape_value(shapes[2],nod*maxf(0.,-turn))
	# His right hand leaves the shaft beside the dropping basket. His
	# left keeps the load steady as his eyes follow either route to Kael.
	var released := smoothstep(.39,.49,progress) * (1.-smoothstep(.82,.95,progress))
	var extended := smoothstep(.48,.63,progress) * (1.-smoothstep(.72,.86,progress))
	driver.set_blend_shape_value(shapes[3],released*(1.-extended))
	driver.set_blend_shape_value(shapes[4],released*extended)

func release() -> void:
	if not watching or not is_instance_valid(driver): return
	watching = false
	for index in shapes: driver.set_blend_shape_value(index,0.)
	driver.set_blend_shape_value(wheel,previous_glance)
	if is_instance_valid(attention): attention.active = was_active
