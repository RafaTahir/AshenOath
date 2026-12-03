extends MeshInstance3D

## The same little parcel rests beside Bracken and under the wheel-rut blanket.
## x is its long axis and the rag's overlapping selvage faces the viewer (+Z).
const STATION := "novel_bracken_brick_0"
const PHASES := 6
static var _mesh: ArrayMesh
var _reduced := false

static func dress(area: Node3D) -> Node3D:
	var work := place(area)
	work.name = "Workpiece"
	work.rotation.y = -.18
	work.set_wrapped(0.)
	return work

static func begin(layer: Node, area: Node3D):
	if area.get("interaction_id")!=STATION or not layer.work_is_current(area): return null
	var work = area.get_node_or_null("Workpiece")
	if work==null or not work.has_method("set_wrapped"): return null
	var settings: Node = layer.game.input_router.settings_manager
	work._reduced=is_instance_valid(settings) and bool(settings.settings.get("reduced_motion",false))
	work.advance(0.)
	return work

func advance(fraction: float) -> void:
	set_wrapped(1. if _reduced else smoothstep(.045,.94,fraction))

func cancel_work() -> void:
	set_wrapped(0.)

func set_wrapped(fraction: float) -> void:
	var phase:=clampf(fraction,0.,1.)*PHASES
	for i in PHASES: set_blend_shape_value(i,maxf(0.,1.-absf(phase-i)))

static func place(parent: Node3D) -> MeshInstance3D:
	if _mesh == null: _mesh = _make()
	var parcel := new()
	parcel.name = "BrickWrappedInLinen"
	parcel.mesh = _mesh
	parent.add_child(parcel)
	return parcel

static func _make() -> ArrayMesh:
	var brick := SurfaceTool.new()
	brick.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ends: Array[PackedVector3Array] = []
	var outline := PackedVector2Array([Vector2(-.097,-.049),Vector2(-.087,-.063),Vector2(.088,-.061),Vector2(.101,-.048),Vector2(.100,.047),Vector2(.092,.06),Vector2(-.088,.061),Vector2(-.100,.051)])
	for row in 4:
		var ring := PackedVector3Array()
		var y := float([.001,.006,.059,.065][row])
		for i in outline.size():
			var base := outline[i] * (.953 if row in [0,3] else 1.)
			var nick := .004 if row == 3 and i == 5 else 0.
			ring.append(Vector3(base.x,y+.0012*sin(3.*i+.63*row)-nick,base.y))
		ends.append(ring)
	var clay := Color("#a25c43")
	for i in outline.size():
		var j := (i+1)%outline.size()
		for row in 3:
			var shade := clay.darkened(.035*(i%3)+.045*(2-row))
			_quad(brick,ends[row][i],ends[row][j],ends[row+1][j],ends[row+1][i],shade)
		_tri(brick,Vector3(0.,.065,0.),ends[3][i],ends[3][j],clay.lightened(.024*(i%3)))
		_tri(brick,Vector3(0.,.001,0.),ends[0][j],ends[0][i],clay)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = .94
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	brick.set_material(material)
	brick.generate_normals()
	var joined := ArrayMesh.new()
	joined.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_NORMALIZED
	for i in PHASES: joined.add_blend_shape("Fold%02d" % i)
	var clay_arrays:=brick.commit_to_arrays()
	var unchanged: Array[Array]=[]
	for i in PHASES: unchanged.append(_morph(clay_arrays))
	joined.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,clay_arrays,unchanged)
	joined.surface_set_material(0,material)
	joined.surface_set_name(0,"Pitted fired clay")

	# Both cut edges run across the corners of the masonry, leaving part of
	# its two ends exposed. The overlap folds back down the near broad side.
	var folded:=_cloth_arrays(1.)
	var poses: Array[Array]=[]
	for i in PHASES: poses.append(_morph(_cloth_arrays(float(i)/PHASES)))
	joined.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,folded,poses)
	joined.surface_set_material(1,material)
	joined.surface_set_name(1,"Wrapped linen and turned selvage")
	return joined

static func _morph(source: Array) -> Array:
	var result: Array=[]
	result.resize(Mesh.ARRAY_MAX)
	result[Mesh.ARRAY_VERTEX]=source[Mesh.ARRAY_VERTEX]
	result[Mesh.ARRAY_NORMAL]=source[Mesh.ARRAY_NORMAL]
	return result

static func _cloth_arrays(fraction: float) -> Array:
	var cloth:=SurfaceTool.new()
	cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	var profile := PackedVector2Array([Vector2(.063,.004),Vector2(-.058,.002),Vector2(-.066,.010),Vector2(-.066,.055),Vector2(-.060,.068),Vector2(-.041,.070),Vector2(.004,.070),Vector2(.048,.070),Vector2(.060,.069),Vector2(.066,.061),Vector2(.068,.044),Vector2(.071,.034),Vector2(.074,.038)])
	var bent:=profile.duplicate()
	for k in range(2,profile.size()):
		var segment:=profile[k]-profile[k-1]
		var angle:=atan2(segment.y,-segment.x)
		if angle<0.: angle+=TAU
		var start:=.041*(k-2)
		var lift:=smoothstep(start,start+.51,fraction)
		bent[k]=bent[k-1]+Vector2(-cos(angle*lift),sin(angle*lift))*segment.length()
	var flax := Color("#c3b394")
	for i in 38:
		var u := float(i)/38.
		var v := float(i+1)/38.
		for j in profile.size()-1:
			var tint := flax.darkened(.014*((i+j*3)%4) + (.24 if i==2 or i==35 else 0.))
			if j==profile.size()-2: tint = tint.lightened(.07)
			_quad(cloth,_linen(bent,j,u),_linen(bent,j,v),_linen(bent,j+1,v),_linen(bent,j+1,u),tint)
	cloth.generate_normals()
	return cloth.commit_to_arrays()

static func _linen(profile: PackedVector2Array, j: int, u: float) -> Vector3:
	var p := profile[j]
	var cross := sin(float(j)*.31)
	var x := lerpf(-.084,.056,u) + .014*cross + .0017*sin(j*.85+u*2.)
	var seam := .0017*sin(5.*PI*u + .41*j) + .0009*cos(13.*PI*u + .22*j)
	var up := smoothstep(.040,.068,p.y)
	var edge := .007*sin(PI*u) if j >= profile.size()-2 else 0.
	return Vector3(x,maxf(.001,p.y+seam*up-edge),p.x+seam*signf(p.x)*(1.-.8*up))

static func _quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	_tri(tool,a,b,c,color)
	_tri(tool,a,c,d,color)

static func _tri(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	for p: Vector3 in [a,b,c]:
		tool.set_color(color)
		tool.add_vertex(p)
