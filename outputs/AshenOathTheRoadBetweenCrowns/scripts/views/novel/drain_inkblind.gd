extends Node3D

## A visual resident of this one cupboard. It has no encounter or interaction owner.
const SOURCE := "res://assets_external/design_pack_v1/creatures/M16_Inkblind.glb"
const DEPART := 0.82
const SHELTER := 3.14
const DUST := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;
varying float dust_up;
varying vec3 shell;
void vertex() { dust_up = NORMAL.y; shell = VERTEX; }
void fragment() {
	float grain = sin(shell.x * 83.0 + sin(shell.z * 41.0)) * cos(shell.z * 59.0 + shell.y * 25.0);
	ALBEDO = vec3(0.65, 0.59, 0.46);
	ROUGHNESS = 0.92;
	ALPHA = smoothstep(-0.22, 0.66, dust_up) * (0.57 + 0.17 * grain);
}
"""

var game: Node
var mouth: Marker3D
var shade: Marker3D
var body: Node3D
var rig: Skeleton3D
var animator: AnimationPlayer
var clips := {}
var head := -1
var cleared := false
var performing := false
var _path := ""
var _pack := ""
var _attempted := false
var _requests: RefCounted

func prepare(host: Node, paste_exit: Marker3D, cupboard: Marker3D) -> void:
	game = host
	mouth = paste_exit
	shade = cupboard
	set_process(false)
	var packs: Node = game.runtime_packs
	if is_instance_valid(packs):
		packs.pack_ready.connect(_pack_ready)
	_request.call_deferred()

func _request() -> void:
	if _attempted or not is_inside_tree() or not is_instance_valid(game.asset_helper): return
	var path: String = game.asset_helper.role_resource_path("inkblind", true)
	if path.is_empty(): return
	if not ResourceLoader.exists(path):
		var packs: Node = game.runtime_packs
		if _pack.is_empty() and is_instance_valid(packs):
			_pack = packs.actor_pack("inkblind")
			if not _pack.is_empty() and not packs.get_pack(_pack).is_empty():
				packs.request_pack(_pack, 20)
		return
	_attempted = true
	_requests = game.asset_helper.resource_requests
	if _requests.request(path, self) != OK: return
	_path = path
	set_process(true)

func _pack_ready(id: String) -> void:
	if id == _pack and is_inside_tree(): _request.call_deferred()

func _process(_delta: float) -> void:
	var status: int = _requests.status(_path)
	if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS: return
	set_process(false)
	# Retain the ready resource while the normal role factory binds its authored materials.
	var asset: Resource = _requests.take(_path, self)
	var path := _path
	_path = ""
	if status != ResourceLoader.THREAD_LOAD_LOADED or not asset is PackedScene: return
	if not is_instance_valid(game.zone_root) or not game.zone_root.is_ancestor_of(self): return
	var native := game.asset_helper.spawn_visual_role("inkblind", "enemies") as Node3D
	if native == null: return
	var mesh := native.find_child("M16_RuntimeAssembly", true, false) as MeshInstance3D
	var skeletons := native.find_children("*", "Skeleton3D", true, false)
	var players := native.find_children("*", "AnimationPlayer", true, false)
	if str(native.get_meta("prepared_actor_source", path)) != SOURCE or mesh == null or skeletons.is_empty() or players.is_empty():
		native.free()
		return
	rig = skeletons[0] as Skeleton3D
	animator = players[0] as AnimationPlayer
	for i in rig.get_bone_count():
		if str(rig.get_bone_name(i)).to_lower().ends_with("head"):
			head = i
			break
	for clip: StringName in animator.get_animation_list():
		var verb := str(clip).get_file()
		if verb in ["Feed", "Walking", "Idle"]: clips[verb] = clip
	if head < 0 or clips.size() != 3:
		native.free()
		return
	var coating := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = DUST
	coating.shader = shader
	mesh.material_overlay = coating
	body = native
	body.scale *= 0.38
	add_child(body)
	animator.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	animator.active = true
	_pose("Idle", 0.23)
	rig.force_update_all_bone_transforms()
	var forward := to_local(rig.to_global(rig.get_bone_global_pose(head).origin)).slide(Vector3.UP)
	var way := get_parent_node_3d().global_basis.inverse() * (shade.global_position - mouth.global_position)
	if not forward.is_zero_approx(): rotation.y = atan2(way.x, way.z) - atan2(forward.x, forward.z)
	settle()

func _exit_tree() -> void:
	if not _path.is_empty() and _requests != null:
		_requests.release(_path, self)
		_path = ""

func project(is_clear: bool) -> void:
	cleared = is_clear
	if not cleared: performing = false
	if not performing: settle()

func readable() -> bool:
	return cleared and is_instance_valid(body) and body.is_visible_in_tree()

func settle() -> void:
	performing = false
	if not is_inside_tree() or not is_instance_valid(body) or not is_instance_valid(shade): return
	visible = cleared
	if cleared:
		global_position = shade.global_position
		_pose("Idle", 0.23)

func begin_departure(still: bool) -> void:
	performing = true
	if still:
		# Hold the animal at the actual lip, with its rear feet still in the light.
		global_position = mouth.global_position.lerp(shade.global_position, 0.77)
		_pose("Walking", 0.33)
	else:
		advance(0.0)

func advance(seconds: float) -> void:
	if not performing or not is_instance_valid(body): return
	if seconds < DEPART:
		global_position = mouth.global_position
		_pose("Feed", lerpf(0.48, 0.68, seconds / DEPART))
		return
	var t := smoothstep(DEPART, SHELTER, seconds)
	global_position = mouth.global_position.lerp(shade.global_position, t)
	if seconds < SHELTER:
		_pose("Walking", fposmod((seconds - DEPART) / animator.get_animation(clips.Walking).length, 1.0))
	else:
		_pose("Idle", 0.23)

func brush_position() -> Vector3:
	return rig.to_global(rig.get_bone_global_pose(head).origin)

func _pose(verb: String, fraction: float) -> void:
	var clip: StringName = clips[verb]
	if animator.current_animation != clip: animator.play(clip, 0.0)
	animator.seek(animator.get_animation(clip).length * fraction, true)
	animator.advance(0.0)
