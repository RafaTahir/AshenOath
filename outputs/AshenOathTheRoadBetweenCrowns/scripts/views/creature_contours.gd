extends RefCounted
## Rest-space costume and carapace fittings. One surface per type, no texture
## downloads. Socket motion stays with the original animation and skeleton.
static var _forms: Dictionary = {}
static var _surface: StandardMaterial3D
var tool: SurfaceTool

static func clear() -> void:
	_forms.clear()
	_surface = null

func dress(root: Node3D, source: String) -> void:
	var family := source.get_file().left(3)
	var bones := root.find_children("*","Skeleton3D",true,false)
	if not family.begins_with("M") or int(family.substr(1)) not in range(1,21) or bones.is_empty(): return
	var rig := bones[0] as Skeleton3D
	if rig.has_node("FieldContour"): return
	var anchor := "spine_03" if family in ["M01","M03","M05","M19","M20"] else "Head" if family in ["M02","M04","M06","M07","M08","M09","M11","M12","M13","M14","M15","M18"] else "Body"
	var bone := rig.find_bone(anchor)
	if bone < 0: return
	if not _forms.has(family):
		var form: ArrayMesh = build(family)
		if form == null: return
		_forms[family] = form
	var rest := rig.get_bone_global_rest(bone)
	var ancestor: Node = rig
	while ancestor != root and ancestor is Node3D:
		rest = (ancestor as Node3D).transform * rest
		ancestor = ancestor.get_parent()
	if not rest.basis.is_finite() or absf(rest.basis.determinant()) < 0.0000000001: return
	var socket := BoneAttachment3D.new()
	socket.name = "FieldContour"
	rig.add_child(socket)
	socket.bone_name = anchor
	var fitting := MeshInstance3D.new()
	fitting.name = "Mantle"
	fitting.mesh = _forms[family]
	# Authoring measurements use the prepared display height and -Z facing.
	fitting.basis = (Basis(Vector3.UP,PI).scaled(root.scale.abs()) * rest.basis).inverse()
	for part: MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
		if part.skin != null:
			fitting.layers = part.layers
			fitting.visibility_range_end = part.visibility_range_end
			break
	fitting.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	socket.add_child(fitting)

func _point(p: Vector3, tint: Color) -> void:
	tool.set_color(tint)
	tool.add_vertex(p)

# Follow curved paths of changing elliptical cross section. Fixed seams
# preserve the grain of a horn, fin or folded hem around the curve.
func _sweep(path: Array, radius: Array, tint: Color, width: float = 1., depth: float = 1., sides: int = 7) -> void:
	var last := PackedVector3Array()
	var last_color := tint
	var along: Vector3 = (path[-1]-path[0]).normalized()
	var reference := Vector3.FORWARD if not along.is_zero_approx() and absf(along.z)<.90 else Vector3.UP
	for j in path.size():
		var tangent: Vector3 = (path[mini(j+1,path.size()-1)]-path[maxi(j-1,0)]).normalized()
		if along.is_zero_approx() and j in [0,path.size()-1]: tangent = (path[1]-path[-2]).normalized()
		var axis := tangent.cross(reference).normalized()
		var other := tangent.cross(axis)
		var ring := PackedVector3Array()
		var shade := tint.lightened(.13*j/(path.size()-1))
		for k in sides:
			var a := TAU*k/sides
			ring.append(path[j]+(axis*cos(a)*width+other*sin(a)*depth)*radius[j])
		if j > 0:
			for k in sides:
				var n := (k+1)%sides
				_point(last[k],last_color)
				_point(ring[k],shade)
				_point(last[n],last_color)
				_point(last[n],last_color)
				_point(ring[k],shade)
				_point(ring[n],shade)
		last = ring
		last_color = shade

func _collar(size: float, low: Color, trim: Color, fringe: float) -> void:
	for i in 2:
		var ring: Array = []
		var widths: Array = []
		for j in 17:
			var a := TAU*j/16
			var x := sin(a)
			var z := cos(a)
			ring.append(Vector3(x*(.164+.012*i),.218-.068*absf(x)-.115*pow(maxf(-z,0.),3.0)-.034*i,.041+z*(.134+.016*i))*size)
			widths.append((.043 if i==0 else .014)*size)
		_sweep(ring,widths,low if i==0 else trim,1.,1.,6)
	if fringe<=0: return
	for j in range(-4,5):
		var t := j*.28
		var p := Vector3(.169*sin(t),.188-.06*absf(sin(t)),.041+.139*cos(t))*size
		var length := fringe*(.81+cos(j*3.)*.17)
		_sweep([p,p+Vector3(.021*sin(t),-length*.52,.055),p+Vector3(.048*sin(t),-length,.066)],[.042,.039,.002],low.lightened(.035*(j%3)),1.,.43)

func build(id: String) -> ArrayMesh:
	tool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	match id:
		"M01": _collar(1.04,Color("584735"),Color("96785a"),.24)
		"M03": _collar(1.02,Color("344132"),Color("8e8850"),.37)
		"M05": _collar(1.47,Color("513329"),Color("a47d42"),.32)
		"M19": _collar(.98,Color("253e49"),Color("846748"),.192)
		"M20": _collar(1.34,Color("383032"),Color("88573a"),.39)
	for s: float in [-1.,1.]:
		match id:
			"M01","M03","M20":
				var size := 1.32 if id=="M20" else 1.
				for i in 3:
					var start := Vector3(s*(.106+.036*i),.147-.02*i,.095)*size
					var tip := Vector3(s*(.15+.078*i),.30-.056*i,.245+.025*i)*size
					if id=="M03": tip.y += (.128 if s>0 else .053) - .03*i
					if id=="M20": tip.y -= .035
					_sweep([start,start.lerp(tip,.52)+Vector3(0,.02,-.023),tip],[.047*size,.031*size,.001],Color("656639") if id=="M03" else Color("866d51") if id=="M01" else Color("544e48"),.78 if id=="M03" else 1.,1.)
			"M02":
				for i in 3:
					_sweep([Vector3(.09*s,.08,.06),Vector3((.15+i*.035)*s,.14-i*.045,.2),Vector3((.16+i*.05)*s,.19-i*.071,.41)],[.054,.036,.002],Color("39594e"),.62)
			"M04":
				_sweep([Vector3(.06*s,.07,.01),Vector3(.117*s,.14,.035),Vector3(.13*s,.222,.096),Vector3(.108*s,.263,.128)],[.033,.041,.018,.002],Color("806a49"),.57)
			"M05":
				_sweep([Vector3(.145*s,.19,0),Vector3(.225*s,.31,.06),Vector3(.19*s,.425,.143),Vector3(.118*s,.474,.15)],[.052,.043,.032,.007],Color("765630"))
			"M06":
				var bend := Vector3(.42*s,.41,.23)
				_sweep([Vector3(.055*s,.01,.22),bend,Vector3(.69*s,.53,.33),Vector3(.77*s,.78,.38)],[.19,.111,.062,.01],Color("584b32"))
				_sweep([bend,Vector3(.41*s,.69,.18),Vector3(.56*s,.92,.28)],[.089,.048,.002],Color("69593c"))
			"M07":
				_sweep([Vector3(.07*s,.043,.03),Vector3(.133*s,.129,.14),Vector3(.17*s,.189,.31),Vector3(.153*s,.24,.438)],[.072,.055,.03,.003],Color("513930"))
			"M08":
				for i in 3:
					_sweep([Vector3(.046*s,-.06,.06),Vector3((.104+.022*i)*s,-.184,.086*i),Vector3(.086*s,-.375,.077*i)],[.066,.064,.002],Color("c5bfa6"),.7)
			"M09":
				_sweep([Vector3(.25*s,.04,0),Vector3(.535*s,.065,.084),Vector3(.71*s,.029,.325)],[.09,.058,.003],Color("425f59"),.38)
			"M10":
				for i in 3:
					_sweep([Vector3(.47*s,.09,.23*i),Vector3(.67*s,.27,.26*i),Vector3(.81*s,.36,.39*i)],[.124,.091,.004],Color("465456"),.6)
			"M11":
				_sweep([Vector3(.033*s,.035,-.035),Vector3(.108*s,.16,-.076),Vector3(.195*s,.22,-.108)],[.012,.014,.001],Color("a27b42"))
			"M12":
				for i in 3:
					_sweep([Vector3(.105*s,.05*i,-.09),Vector3(.26*s,.106*i-.09,-.045),Vector3(.31*s,.134*i-.115,.127)],[.048,.032,.002],Color("783b55"),.53)
			"M13":
				_sweep([Vector3(.12*s,.042,.13),Vector3(.205*s,.121,.256),Vector3(.251*s,.151,.32)],[.058,.042,.003],Color("91532c"))
			"M14":
				_sweep([Vector3(.138*s,.094,0),Vector3(.246*s,.195,-.1),Vector3(.26*s,.27,-.19)],[.062,.04,.001],Color("483229"))
			"M15":
				_sweep([Vector3(.084*s,.07,.012),Vector3(.126*s,.17,.057),Vector3(.169*s,.195,.14)],[.04,.038,.001],Color("758039"))
			"M16":
				for i in 3:
					_sweep([Vector3(s*.143,.059,-.13+.115*i),Vector3(s*.22,.17,-.075+.113*i),Vector3(s*.23,.34-.04*i,.07+.124*i)],[.073,.056,.001],Color("293541"),.35)
			"M17":
				_sweep([Vector3(.29*s,.54,.1),Vector3(.46*s,.87,.26),Vector3(.36*s,1.18,.36)],[.152,.11,.008],Color("66694a"))
			"M18":
				_sweep([Vector3(.157*s,0,0),Vector3(.353*s,.097,.226),Vector3(.569*s,.161,.516)],[.066,.072,.001],Color("457975"),.38)
	if id=="M19":
		_sweep([Vector3(.09,.135,.066),Vector3(.218,.145,.074),Vector3(.29,.085,.06),Vector3(.327,.028,.056)],[.084,.105,.092,.006],Color("61432d"),.78,1.38,10)
	tool.generate_normals()
	if _surface == null:
		_surface = StandardMaterial3D.new()
		_surface.vertex_color_use_as_albedo = true
		_surface.vertex_color_is_srgb = true
		_surface.roughness = .82
		_surface.cull_mode = BaseMaterial3D.CULL_DISABLED
	tool.set_material(_surface)
	return tool.commit()
