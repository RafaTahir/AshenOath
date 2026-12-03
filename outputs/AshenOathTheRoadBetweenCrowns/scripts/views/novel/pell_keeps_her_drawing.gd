extends "res://scripts/views/novel/pell_kitchen_insert.gd"

const SCENE := "res://assets/narrative_props/greyfen/pell_keeps_her_drawing.tscn"
const LABEL := "Visit Pell after checking the rail"
const TITLE := "Pell keeps the drawing"
const CAPTION := "Pell slides the drawing under her pillow. She takes her fingers off the paper and looks up. One corner still shows."

var pallet: Node3D

static func after_rail(state: Node) -> bool:
	return state.get_flag("novel_done_pell_drawing", false) == true \
		and state.get_flag("black_dog_fate", "") != "killed" and state.get_flag("guardian_plan", "") != "killed"

static func shot() -> Dictionary:
	return {"site_arrangement":new(), "subject":"part:"+str(FOCUS), "interior_eye":EYE,
		"framing":"insert", "include_player":false, "target_height":0., "seconds":4.0,
		"caption":preload("res://scripts/source_text.gd").localize(CAPTION)}

func bind_site(game: Node, site: Node3D, _shot: Dictionary) -> bool:
	if game.current_zone_id != "greyfen" or not after_rail(game.story_state): return false
	kitchen = game.zone_root.get_node_or_null(HOUSE) as Node3D
	if kitchen == null or site.get_parent() != kitchen or not site.is_visible_in_tree(): return false
	var shell := kitchen.get_node_or_null("AuthoredHouse") as MeshInstance3D
	if shell == null or shell.mesh == null or not shell.is_visible_in_tree() or site.has_node(FOCUS) or site.has_node(EYE): return false
	if not ResourceLoader.exists(SCENE, "PackedScene"): return false
	var scene := load(SCENE) as PackedScene
	if scene == null: return false
	pallet = scene.instantiate() as Node3D
	if pallet == null: return false
	var girl := pallet.get_node_or_null("Pell") as MeshInstance3D
	if not pallet.has_node("HerDrawing") or girl == null or not _fit_to_pell(girl, pallet.get_meta("tuck",null) as Resource):
		pallet.free()
		pallet = null
		return false
	father = site
	var settings: Node = game.input_router.settings_manager
	still = is_instance_valid(settings) and bool(settings.settings.get("reduced_motion", false))
	var size: Vector2 = game.get_viewport().get_visible_rect().size
	portrait = size.x < size.y
	return true

func dress(stage: Node3D) -> void:
	var room := _kitchen_interior(stage)
	room.add_child(pallet)
	var child := pallet.get_node("Pell") as MeshInstance3D
	var bill := pallet.get_node("HerDrawing") as Node3D
	var art := pallet.get_meta("tuck") as Resource
	var edge: Transform3D = art.get_meta("edge")
	var tucked: Transform3D = art.get_meta("tucked")
	# From the exposed side of the seam, the ticking, hand and her eyes share
	# a frame. The near corner of the sheet extends past the original pillow.
	var center := Vector3(.09,.69,-.39)
	var lens := Vector3(.65,.96,.29) if not portrait else Vector3(.75,1.02,.45)
	aim = _mark(FOCUS,room.to_global(center))
	eye = _mark(EYE,room.to_global(lens))
	stage.tree_exiting.connect(_release_marks,CONNECT_ONE_SHOT)
	_skip_if_gone(kitchen,stage)
	_place(1.0 if still else 0.0,child,bill,edge,tucked)
	if not still:
		var move := stage.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_BOUND)
		move.tween_method(_place.bind(child,bill,edge,tucked),0.,1.,3.45)

func _place(t: float, girl: MeshInstance3D, bill: Node3D, edge: Transform3D, tucked: Transform3D) -> void:
	var slide := smoothstep(.15,.64,t)
	var release := smoothstep(.65,.88,t)
	girl.set_blend_shape_value(0,1.-slide)
	girl.set_blend_shape_value(1,slide-release)
	girl.set_blend_shape_value(2,release)
	girl.set_blend_shape_value(3,1.-smoothstep(.70,1.,t))
	bill.transform = edge.interpolate_with(tucked,slide)

func _fit_to_pell(child: MeshInstance3D, art: Resource) -> bool:
	if art == null or not child.mesh is ArrayMesh: return false
	var source := child.mesh as ArrayMesh
	var patches: Dictionary = art.get_meta("patches",{})
	var names: PackedStringArray = art.get_meta("poses",PackedStringArray())
	if names.size()!=3 or patches.is_empty(): return false
	var posed := ArrayMesh.new()
	posed.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
	for pose in names: posed.add_blend_shape(pose)
	posed.add_blend_shape("LookingAtHerDrawing")
	var neck: Vector3 = art.get_meta("neck")
	var turn := Basis(Vector3.UP,.37) * Basis(Vector3.RIGHT,.36)
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var role := source.surface_get_name(surface)
		var patch: Dictionary = patches.get(role,{})
		if not patch.is_empty() and int(patch.vertices)!=points.size(): return false
		var shapes: Array[Array] = []
		for k in names.size():
			var shape := _empty_shape(points.size())
			if not patch.is_empty(): _move_arm(shape,patch,k)
			shapes.append(shape)
		var look := _empty_shape(points.size())
		if role in ["Eyes","Brows","Hair","HairShade","Skin"]:
			var moved: PackedVector3Array = look[Mesh.ARRAY_VERTEX]
			var tilted: PackedVector3Array = look[Mesh.ARRAY_NORMAL]
			for j in points.size():
				# Skin also contains both hands. The original face is above
				# the collar. Ease the tilt across the nape into the shift.
				var weight := smoothstep(neck.y-.010,neck.y+.047,points[j].y) if role=="Skin" else 1.
				moved[j] = (turn*(points[j]-neck)+neck-points[j])*weight
				tilted[j] = (turn*normals[j]-normals[j])*weight
			look[Mesh.ARRAY_VERTEX] = moved
			look[Mesh.ARRAY_NORMAL] = tilted
		shapes.append(look)
		posed.add_surface_from_arrays(source.surface_get_primitive_type(surface),arrays,shapes)
		posed.surface_set_material(surface,source.surface_get_material(surface))
	posed.custom_aabb = source.get_aabb().grow(.15)
	child.mesh = posed
	return true

func _empty_shape(count: int) -> Array:
	var shape := []
	shape.resize(Mesh.ARRAY_MAX)
	var points := PackedVector3Array()
	points.resize(count)
	shape[Mesh.ARRAY_VERTEX] = points
	shape[Mesh.ARRAY_NORMAL] = points.duplicate()
	return shape

func _move_arm(shape: Array, patch: Dictionary, k: int) -> void:
	var ids: PackedInt32Array = patch.indices
	var packed_p: PackedByteArray = patch.positions
	var packed_n: PackedByteArray = patch.normals
	var points: PackedVector3Array = shape[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = shape[Mesh.ARRAY_NORMAL]
	for i in ids.size():
		var offset := 6*(k*ids.size()+i)
		points[ids[i]] = _vector(packed_p,offset)*.0001
		normals[ids[i]] = _vector(packed_n,offset)/127.
	shape[Mesh.ARRAY_VERTEX] = points
	shape[Mesh.ARRAY_NORMAL] = normals

func _vector(bytes: PackedByteArray, offset: int) -> Vector3:
	return Vector3(bytes.decode_s16(offset),bytes.decode_s16(offset+2),bytes.decode_s16(offset+4))
