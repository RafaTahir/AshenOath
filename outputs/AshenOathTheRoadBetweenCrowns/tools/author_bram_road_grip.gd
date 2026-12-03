extends RefCounted
## Fit the brake and its leather to Bram before his native pose is baked.

const Hand = preload("res://scripts/views/character_arm_ik.gd")
const WOOD := Color("#75563a")
const HEARTWOOD := Color("#4c382b")
const LEATHER := Color("#593e30")
var palm := Vector3.ZERO
var shaft := Vector3.ZERO
var inward := Vector3.ZERO
var head := Vector3.ZERO

func fit(rig: Skeleton3D) -> void:
	var right := Hand.bind_gripping_hand(rig, "r", 1.0)
	var left := Hand.bind_gripping_hand(rig, "l", -1.0)
	# The upper hand is clear of the weight of the body. Keep the death
	# pose through its sleeves and wrist, changing only the fingers.
	var hand := right if Hand.world(rig, right.hand).y >= Hand.world(rig, left.hand).y else left
	var wrist := rig.global_transform * rig.get_bone_global_pose(hand.hand)
	var frame := wrist.basis.orthonormalized() * (hand.frame as Basis)
	shaft = frame.x.normalized()
	inward = frame.z.normalized() * float(hand.side)
	palm = wrist * Vector3(hand.palm) + inward * .014
	var thumb := palm + shaft*.022 - frame.y*.012 - inward*.010
	Hand.close_gripping_fingers(rig, hand, thumb, .88)
	rig.force_update_all_bone_transforms()
	head = Hand.world(rig, rig.find_bone("Head"))

func bake_into(body: ArrayMesh, origin: Vector3) -> void:
	var center := palm - origin
	body.set_meta("rein_grip",center)
	body.set_meta("carter_head",head-origin)
	# Extend the brake staff from the lower edge of the hand. The turned
	# pommel is polished where drivers have caught it over the years.
	var down := shaft if shaft.y <= 0.0 else -shaft
	var side := inward.cross(down).normalized()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var prev := PackedVector3Array()
	var prev_colour := PackedColorArray()
	var scale_length := 1.0
	if down.y < -.01:
		scale_length = clampf(((center.y-.018)/(-down.y)-.052)/(.278-.052),0.0,1.0)
	for pair: Vector2 in [Vector2(-.083,.0008),Vector2(-.081,.014),Vector2(-.075,.019),
			Vector2(-.065,.0185),Vector2(-.056,.014),Vector2(-.040,.0145),Vector2(.038,.014),
			Vector2(.052,.015),Vector2(.069,.016),Vector2(.095,.0157),Vector2(.18,.014),Vector2(.276,.012),
			Vector2(.278,.0008)]:
		var length_at := pair.x
		if pair.x > .052:
			# Preserve the full width inside the palm even near the soil.
			length_at = .052 + (pair.x-.052)*scale_length
		var at := center + down*length_at
		at.y = maxf(pair.y,at.y)
		var ring := PackedVector3Array()
		var colours := PackedColorArray()
		for j in 21:
			var theta := TAU*j/20.
			var ripple := .00035*cos(6.*theta+pair.x*4.) + .00025*sin(theta*3.)
			ring.append(at+(inward*cos(theta)+side*sin(theta))*(pair.y+ripple))
			var grain := .18+.19*pow(.5+.5*cos(9.*theta+3.4*pair.x+sin(3.*theta)),3.)
			colours.append(WOOD.lerp(HEARTWOOD,grain).lightened(.06 if absf(pair.x)<.055 else .0))
		if not prev.is_empty(): _join(tool,prev,ring,prev_colour,colours)
		prev=ring
		prev_colour=colours
	_finish(tool,body,"Bram — worn ash cart brake",.80)

	var neck := center+down*.060
	neck.y=maxf(.016,neck.y)
	var knot := neck+side*.019
	tool=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var loop := PackedVector3Array()
	for i in 41:
		var t := i/40.
		var angle := TAU*t*1.84
		loop.append(neck+down*(t-.5)*.020+(side*cos(angle)+inward*sin(angle))*.0185)
	_strip(tool,loop,down,.010,LEATHER,.0025)
	var laid := (side*.79 + down*.43).slide(Vector3.UP).normalized()
	if laid.is_zero_approx(): laid=Vector3.FORWARD
	var aside := Vector3.UP.cross(laid)
	# The free end slackens under its own weight, turns once in the mud,
	# and narrows to a frayed tip. Its centre groove follows the bends.
	var fall := PackedVector3Array()
	var first := loop[-1]
	var ground := first + laid*clampf(first.y*.43,.055,.18)
	ground.y=.004
	for i in 19:
		var t := i/18.
		var here := first.lerp(ground,t)
		here.y=lerpf(first.y,ground.y,sin(t*PI*.5))
		here+=aside*.011*sin(t*PI)
		fall.append(here)
	for i in range(1,39):
		var t := i/38.
		fall.append(ground+laid*t*.41+aside*(.054*sin(t*PI*1.7)+.019*sin(t*PI*3.2))+
				Vector3.UP*(.001+.003*sin(t*PI*3.)*sin(t*PI*3.)))
	_strip(tool,fall,aside,.0125,LEATHER,.0017)
	var tongue := PackedVector3Array([knot,knot+side*.023-down*.018,knot+side*.038-down*.026])
	_strip(tool,tongue,down,.011,LEATHER.lightened(.045),.0018)
	_finish(tool,body,"Bram — creased leather rein",.87)

func _strip(tool: SurfaceTool, path: PackedVector3Array, reference: Vector3, half_width: float, colour: Color, thickness: float) -> void:
	var prev := PackedVector3Array()
	var old_colours := PackedColorArray()
	var previous_axis := reference
	for i in path.size():
		var tangent := path[maxi(0,i-1)].direction_to(path[mini(path.size()-1,i+1)])
		var across := reference.slide(tangent).normalized()
		if across.is_zero_approx(): across=previous_axis.slide(tangent).normalized()
		if across.dot(previous_axis)<0.: across = -across
		previous_axis=across
		var normal := tangent.cross(across).normalized()
		var fraction := float(i)/float(path.size()-1)
		var width := half_width*(1.-.34*smoothstep(.85,1.,fraction))
		var row := PackedVector3Array()
		var colours := PackedColorArray()
		# Raised edges, creased centre, flat underside and a closed welt.
		for sample: Vector2 in [Vector2(-1,0),Vector2(-.91,.72),Vector2(-.57,1),Vector2(0,.55),
				Vector2(.67,.87),Vector2(.94,.73),Vector2(1,0),Vector2(.91,-.6),Vector2(-.91,-.6),Vector2(-1,0)]:
			row.append(path[i]+across*sample.x*width+normal*sample.y*thickness)
			var wear := .10*absf(sample.x)+.055*sin(9.*fraction+.45)*sin(9.*fraction+.45)
			colours.append(colour.lightened(wear).darkened(.10 if sample.y<0 else .0))
		if not prev.is_empty(): _join(tool,prev,row,old_colours,colours)
		prev=row
		old_colours=colours

func _join(tool: SurfaceTool, a: PackedVector3Array, b: PackedVector3Array, ca: PackedColorArray, cb: PackedColorArray) -> void:
	for j in a.size()-1:
		for vertex: Array in [[a[j],ca[j]],[b[j+1],cb[j+1]],[a[j+1],ca[j+1]],
				[a[j],ca[j]],[b[j],cb[j]],[b[j+1],cb[j+1]]]:
			tool.set_color(vertex[1])
			tool.add_vertex(vertex[0])

func _finish(tool: SurfaceTool, mesh: ArrayMesh, title: String, roughness: float) -> void:
	tool.generate_normals()
	tool.index()
	tool.commit(mesh)
	var material := StandardMaterial3D.new()
	material.resource_name=title
	material.vertex_color_use_as_albedo=true
	material.vertex_color_is_srgb=true
	material.roughness=roughness
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	var slot := mesh.get_surface_count()-1
	mesh.surface_set_name(slot,title)
	mesh.surface_set_material(slot,material)
