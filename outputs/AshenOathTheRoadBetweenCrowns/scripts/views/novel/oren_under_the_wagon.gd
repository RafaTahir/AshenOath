extends Node3D
## Card one owns one token, brush and working hand across both compositions.
## The camera cuts once; neither the card cursor nor gameplay time advances.

signal subject_changed

const BASE := "res://assets/narrative_props/prologue/"
const SCENE := BASE + "oren_at_the_paintboard.tscn"
const CAPTION := "Sella puts out her hand. Oren looks up, black paint on his nose. “It’s a crow.” “I can see it’s a crow,” she says. He smiles."
const OPENING := 1.15
const EXPRESSION := 1.86
const CrowEye = preload("res://scripts/views/novel/crow_eye_composition.gd")

@onready var boy: MeshInstance3D = $Boy
@onready var sella: MeshInstance3D = $SellaBesideTheBoard
@onready var camera: Camera3D = $Shot
var viewport: SubViewport
var crow: Node3D
var sun: DirectionalLight3D
var macro_shadow := .75
var portrait := false
var still := false
var opening := -1.0
var gesture := -1.0
var look := -1
var smile := -1


static func available() -> bool:
	return ResourceLoader.exists(BASE+"oren_under_the_wagon.res","ArrayMesh") and ResourceLoader.exists(BASE+"bram_breakfast_yard.res","ArrayMesh") and ResourceLoader.exists(SCENE,"PackedScene")


func begin(screen: SubViewport, painted: Node3D, light: DirectionalLight3D, reduced: bool, hold_crow: bool, automatic: bool) -> void:
	viewport = screen
	crow = painted
	sun = light
	macro_shadow = sun.directional_shadow_max_distance
	_extend_dust()
	look = boy.find_blend_shape_by_name("LookUp")
	smile = boy.find_blend_shape_by_name("Smile")
	var sight := _mark(&"eyes_look").direction_to(_mark(&"sella_eye"))
	var across := Vector3.UP.cross(sight.rotated(Vector3.UP,-.20)).normalized()
	var outward := across.cross(Vector3.UP).normalized()
	var hand_frame := Basis(across,Vector3.UP,outward)
	# She waits with her palm below his line of sight. Her cuff enters the
	# edge of his portrait from the same quarter as his mother's eyes.
	var waiting := _mark(&"eyes_look")+across*.144-Vector3.UP*.093+outward*.106
	sella.global_transform = Transform3D(hand_frame,waiting-hand_frame*Vector3(sella.mesh.get_meta(&"offered_palm")))
	still = reduced
	portrait = still and not hold_crow
	opening = 0. if automatic and not hold_crow and not still else -1.
	_apply_view()
	if portrait: _pose(1.,1.)
	set_process(opening >= 0.)


func hold_view() -> void:
	# A press already under the player's pointer must keep its original verb
	# until release, even if the automatic cut falls inside the press.
	opening = -1.
	set_process(gesture >= 0.)


func set_portrait(show_boy: bool) -> void:
	hold_view()
	if portrait == show_boy: return
	portrait = show_boy
	gesture = 0. if portrait and not still else -1.
	_apply_view()
	if portrait: _pose(1. if still else 0.,1. if still else 0.)
	set_process(gesture >= 0.)
	subject_changed.emit()


func prefer_still(reduced: bool) -> void:
	if still == reduced: return
	still = reduced
	if not still: return
	if opening >= 0.:
		set_portrait(true)
	elif portrait:
		gesture = -1.
		_pose(1.,1.)
		reframe()
		set_process(false)


func _process(delta: float) -> void:
	if opening >= 0.:
		opening += delta
		if opening >= OPENING: set_portrait(true)
		return
	if gesture < 0.: return
	gesture = minf(EXPRESSION,gesture+delta)
	# Give the brush stroke a beat before he glances up; his tongue
	# withdraws behind the same lips as the smile reaches their corners.
	var glance := smoothstep(.22,.83,gesture)
	var pleased := smoothstep(.92,1.22,gesture)*(1.-.35*smoothstep(1.42,EXPRESSION,gesture))
	_pose(glance,pleased)
	if gesture >= EXPRESSION:
		gesture = -1.
		set_process(false)


func _pose(raised: float, pleased: float) -> void:
	# The hand opens before the boy smiles. He keeps hold of his brush.
	sella.set_blend_shape_value(0,smoothstep(0.,.71,raised))
	if look >= 0: boy.set_blend_shape_value(look,raised*(1.-pleased))
	if smile >= 0: boy.set_blend_shape_value(smile,raised*pleased)
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _apply_view() -> void:
	boy.visible = portrait
	sella.visible = portrait
	$FreightYard.visible = portrait
	$Dust.visible = portrait
	sun.directional_shadow_max_distance = 3.2 if portrait else macro_shadow
	reframe()


func _extend_dust() -> void:
	# The original 80 cm macro pad stops under his forearm. Continue its
	# own top UVs and dirt finish at the boy's prone ground plane. His hips
	# and boots now meet the same textured dust as his free elbow.
	var original := ($Scenery as MeshInstance3D).mesh as ArrayMesh
	var slot := original.surface_find_by_name("earth")
	if slot < 0: return
	var source := original.surface_get_arrays(slot)
	var verts: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = source[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = source[Mesh.ARRAY_TEX_UV]
	for i in verts.size():
		var v := verts[i]
		if normals[i].y < .99 or absf(v.y+.0235) > .00012 or absf(v.x) < .30: continue
		var out := SurfaceTool.new()
		out.begin(Mesh.PRIMITIVE_TRIANGLES)
		out.set_material(original.surface_get_material(slot))
		for xz: Vector2 in [Vector2(-2.8,-2.8),Vector2(3.7,-2.8),Vector2(3.7,2.3),Vector2(-2.8,-2.8),Vector2(3.7,2.3),Vector2(-2.8,2.3)]:
			out.set_color(Color.WHITE)
			out.set_normal(Vector3.UP)
			out.set_uv(uvs[i]+Vector2((xz.x-v.x)*3.,(xz.y-v.z)*9.))
			out.add_vertex(Vector3(xz.x,v.y-.00045,xz.y))
		($Dust as MeshInstance3D).mesh = out.commit()
		return


func _mark(key: StringName) -> Vector3:
	return boy.to_global(boy.mesh.get_meta(key))


func reframe() -> void:
	if not is_instance_valid(viewport) or not is_instance_valid(crow): return
	if not portrait:
		camera.near = .006
		camera.far = 3.
		CrowEye.frame(camera,crow.global_transform)
	else:
		var eyes := _mark(&"eyes_look")
		var paint := _mark(&"nose_smile")
		var mouth := _mark(&"mouth_smile")
		var pin := crow.global_transform * Vector3(0.,.006,.002)
		var toward := eyes.direction_to(_mark(&"sella_eye"))
		# Look from within Sella's open quarter, slightly to one side of her
		# eye line for the silhouette of his nose and upturned mouth.
		var lens := toward.rotated(Vector3.UP,-.20)
		lens.y = clampf(lens.y,.18,.37)
		lens = lens.normalized()
		var focus := eyes.lerp(paint,.45).lerp(mouth,.25)
		var points: Array[Vector3] = [eyes+Vector3.UP*.096, mouth-Vector3.UP*.047, _mark(&"eyes_rest"), paint]
		var palm := sella.to_global(sella.mesh.get_meta(&"offered_palm"))
		points.append(palm)
		focus = focus.lerp(palm,.14)
		if still:
			focus = focus.lerp(pin,.43)
			points.append(pin)
			points.append(_mark(&"brush_grip"))
		_frame(focus,lens,points)
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _frame(focus: Vector3, lens: Vector3, points: Array[Vector3]) -> void:
	var size := viewport.get_visible_rect().size
	if size.x < 1. or size.y < 1.: return
	var aspect := size.x/size.y
	camera.keep_aspect = Camera3D.KEEP_WIDTH if aspect < 1. else Camera3D.KEEP_HEIGHT
	camera.near = .018
	camera.far = 8.
	camera.fov = 35.
	var span := tan(deg_to_rad(camera.fov*.5))
	var right := Vector3.UP.cross(lens).normalized()
	var up := lens.cross(right).normalized()
	var distance := .54
	for point in points:
		var delta := point-focus
		var width := (absf(delta.dot(right))+.050)/(span*maxf(1.,aspect))
		var height := (absf(delta.dot(up))+.030)/(span/minf(1.,aspect))
		distance=maxf(distance,delta.dot(lens)+maxf(width,height))
	camera.look_at_from_position(focus+lens*distance,focus,Vector3.UP)
