extends MeshInstance3D

const ART := "res://assets/characters/vale_torn_cuff.res"
const GARMENT := ^"ValeArchiveSleeve"
const MARK := ^"ValeTornCuff"
static var _hidden: ShaderMaterial

var original: MeshInstance3D
var rig: Skeleton3D
var contact: Marker3D
var game: Node
var stage := -1
var bones := PackedInt32Array()
var positions := PackedVector3Array()
var normals := PackedVector3Array()
var weights := PackedFloat32Array()

static func attach(owner: Node3D) -> void:
	var body := owner.find_child("C09_MotionFittedAssembly", true, false) as MeshInstance3D
	if body == null or body.skin == null or body.has_node(GARMENT): return
	var skeleton_node := body.get_node_or_null(body.skeleton) as Skeleton3D
	if skeleton_node == null or not ResourceLoader.exists(ART, "ArrayMesh"): return
	var fitted := load(ART) as ArrayMesh
	if fitted == null: return
	var cloth := new()
	cloth.name = GARMENT.get_name(0)
	cloth.mesh = fitted
	cloth.skin = body.skin
	cloth.original = body
	cloth.rig = skeleton_node
	cloth.layers = body.layers
	cloth.cast_shadow = body.cast_shadow
	cloth.lod_bias = body.lod_bias
	cloth.visibility_range_begin = body.visibility_range_begin
	cloth.visibility_range_end = body.visibility_range_end
	cloth.visibility_range_begin_margin = body.visibility_range_begin_margin
	cloth.visibility_range_end_margin = body.visibility_range_end_margin
	cloth.visibility_range_fade_mode = body.visibility_range_fade_mode
	cloth.custom_aabb = body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	cloth.contact = Marker3D.new()
	cloth.contact.name = MARK.get_name(0)
	cloth.add_child(cloth.contact)
	cloth.hide()
	body.add_child(cloth)
	cloth.skeleton = cloth.get_path_to(skeleton_node)
	skeleton_node.skeleton_updated.connect(cloth._follow)

func _ready() -> void:
	var parent := get_parent()
	while parent != null and not parent.has_method("_handle_interaction"):
		parent = parent.get_parent()
	if parent == null or not is_instance_valid(parent.get("story_state")): return
	game = parent
	game.story_state.changed.connect(_refresh)
	if is_instance_valid(game.quests): game.quests.changed.connect(_refresh)
	_refresh()

func _refresh() -> void:
	_select(game.story_state)

static func project(owner: Node3D, state: Node) -> Marker3D:
	if not is_instance_valid(owner) or state == null: return null
	attach(owner)
	var cloth = owner.find_child(str(GARMENT), true, false)
	if cloth != null: cloth._select(state)
	return marker(owner)

static func marker(owner: Node3D) -> Marker3D:
	if not is_instance_valid(owner): return null
	var cloth = owner.find_child(str(GARMENT), true, false)
	if cloth == null or not cloth.is_visible_in_tree() or cloth.bones.is_empty() or cloth.original.layers == 0: return null
	cloth._follow()
	return cloth.contact

func _select(state: Node) -> void:
	var next := 0
	if state.get_flag("novel_edition",0) == 1 and not state.get_flag("final_choice_completed",false) and state.get_flag("novel_season","") != "spring":
		var result := str(state.get_flag("novel_vale_splinter",""))
		if result in ["light","asked"]:
			next = 2
		elif is_instance_valid(game) and game.current_zone_id == "record_hall" and is_instance_valid(game.quests):
			if game.quests.is_active("main_blood_under_stone") or game.quests.is_completed("main_blood_under_stone"):
				next = 1
	if next == stage: return
	stage = next
	visible = stage > 0
	if not visible: return
	var surface_name := "SplitSeam" if stage == 1 else "TurnedCuff"
	for index in mesh.get_surface_count():
		var show_part := (mesh as ArrayMesh).surface_get_name(index) == surface_name
		set_surface_override_material(index, mesh.surface_get_material(index) if show_part else _invisible())
	var sample: Dictionary = mesh.get_meta("split" if stage == 1 else "fold")
	bones.clear()
	positions.clear()
	normals.clear()
	weights.clear()
	for i in sample.binds.size():
		var slot: int = sample.binds[i]
		var bone := rig.find_bone(skin.get_bind_name(slot))
		if bone < 0: bone = skin.get_bind_bone(slot)
		if bone < 0: continue
		var transform_to_joint := skin.get_bind_pose(slot)
		bones.append(bone)
		positions.append(transform_to_joint * Vector3(sample.point))
		normals.append(transform_to_joint.basis.inverse().transposed() * Vector3(sample.normal))
		weights.append(float(sample.weights[i]))
	_follow()

func _follow() -> void:
	if not is_inside_tree() or not is_visible_in_tree() or bones.is_empty(): return
	var point := Vector3.ZERO
	var normal := Vector3.ZERO
	for i in bones.size():
		var pose := rig.get_bone_global_pose(bones[i])
		point += (pose * positions[i]) * weights[i]
		normal += (pose.basis.inverse().transposed() * normals[i]) * weights[i]
	normal = (rig.global_basis.inverse().transposed() * normal).normalized()
	if normal.is_zero_approx(): return
	var up := Vector3.UP if absf(normal.y) < .96 else Vector3.FORWARD
	contact.global_transform = Transform3D(Basis.looking_at(-normal, up), rig.to_global(point))

static func _invisible() -> Material:
	if _hidden == null:
		var shader := Shader.new()
		# A constant discard loses its fragment output on WebGL. Keep the covered surface invisible.
		shader.code = "shader_type spatial; render_mode unshaded, depth_draw_never; uniform bool covered = true; void fragment() { if (covered) { discard; } }"
		_hidden = ShaderMaterial.new()
		_hidden.shader = shader
	return _hidden
