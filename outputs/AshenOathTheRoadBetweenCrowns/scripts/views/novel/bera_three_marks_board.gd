extends Node3D

## The cases hold the real counters throughout Bera's one sweep. No timeline
## is stored here. Setting progress to zero puts each bean back in its square.
const STARTS := [Vector3(.076,.0202,-.078), Vector3(.079,.0202,.001), Vector3(.076,.0202,.078)]
const SCALES := [Vector3(1.05,1.00,.97), Vector3(.94,.97,1.06), Vector3(.98,1.05,1.02)]
const TURNS := [-.38,.48,-.92]
const LANES := [-.017,0.0,.017]
const DROPS := [.590,.618,.644]
const LANDINGS := [.671,.699,.720]
# Offsets lie across Bera's cupped palm; its own marker uses +Y out of skin.
const IN_PALM := [Vector3(-.013,.0008,-.0075),Vector3(.009,.0012,-.0084),Vector3(.001,.0018,.0105)]
const IN_HAND_TURN := [-.53,.63,-.18]

func show_beans(value: bool) -> void:
	for i in STARTS.size():
		(get_node(NodePath("Bean%d" % (i + 1))) as MeshInstance3D).visible = value

func set_collection(progress: float, palm: Node3D = null) -> void:
	var live_palm := is_instance_valid(palm) and palm.is_inside_tree() and palm.is_visible_in_tree()
	var t := clampf(progress,0.0,1.0) if live_palm else 0.0
	# Play drives Bera's actual finger pads through these same three marks.
	var fingers_z := lerpf(-.101,.016,t/.32) if t <= .32 else lerpf(.016,.141,clampf((t-.32)/.32,0.,1.))
	for i in STARTS.size():
		var bean := get_node(NodePath("Bean%d" % (i+1))) as MeshInstance3D
		var start: Vector3 = STARTS[i]
		var pushed := maxf(0.0,fingers_z+.014-start.z)
		var spread := smoothstep(.001,.045,pushed)
		var roll := spread*(.12 if i==0 else (-.18 if i==1 else .23))
		var on_wood := Vector3(start.x+float(LANES[i])*spread, start.y, minf(.155,start.z+pushed))
		var upright := Basis(Vector3.UP,float(TURNS[i])+roll)
		var scale_: Vector3 = SCALES[i]
		if t<=float(DROPS[i]):
			bean.transform = Transform3D(upright * Basis.from_scale(scale_),on_wood)
			continue
		var fraction := smoothstep(float(DROPS[i]),float(LANDINGS[i]),t)
		var skin := to_local(palm.to_global(IN_PALM[i]))
		var local_frame := global_basis.orthonormalized().inverse()*palm.global_basis.orthonormalized()
		var landed := local_frame*Basis(Vector3.UP, float(IN_HAND_TURN[i]))
		if fraction>=1.0:
			bean.transform = Transform3D(landed * Basis.from_scale(scale_),skin)
			continue
		# They roll off the plank, cross the remaining 1 cm of tabletop
		# and drop over the real trestle rim into three different places.
		var lift_finger_z := .016 + .125*clampf((float(DROPS[i])-.32)/.32,0.,1.)
		var last_touch := Vector3(on_wood.x,on_wood.y,minf(.155,lift_finger_z+.014))
		var throat := Vector3(on_wood.x,.010,.160)
		var end := last_touch.lerp(throat,minf(1.0,fraction/.42))
		if fraction>.42: end=throat.lerp(skin,(fraction-.42)/.58)
		var rotation_at := upright.slerp(landed,fraction)*Basis(Vector3.RIGHT, .65*sin(PI*fraction))
		bean.transform = Transform3D(rotation_at * Basis.from_scale(scale_),end)
