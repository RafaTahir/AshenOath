extends RefCounted

const Basket = preload("res://scripts/views/novel/cinematic_bracken_basket.gd")
const LocalBracken = preload("res://scripts/views/novel/bracken_by_the_pallet.gd")
const Rest = preload("res://scripts/views/bracken_settles_to_rest.gd")
const Jaw = preload("res://scripts/views/bracken_jaw_hollow.gd")
const Ground = preload("res://scripts/spatial_surface_contract.gd")

var companion: LocalBracken
var rest: Rest
var idle: StringName
var floor_y := 0.
var still := false
var jaw: Jaw
var stage: Node3D
var masked := {}

func bind_site(game: Node, site: Node3D, shot: Dictionary) -> bool:
	if game.current_zone_id != "greyfen" or site.get("interaction_id") != "novel_bracken_brick_1": return false
	# The basket belongs to Kael's completed action even if Bracken stayed home.
	if not Engine.is_in_physics_frame() or not is_instance_valid(game.spatial_service): return true
	var local = LocalBracken.local_companion(game)
	if local == null: return true
	var actor = local.body
	var bed := site.to_global(Vector3(-.88, 0., -.14))
	var service: Node = game.spatial_service
	if not actor.is_on_floor() or actor.global_position.distance_to(site.global_position) > 3.4 or service.bank_for(bed) != service.bank_for(actor.global_position) or not actor._scent_line_clear(actor.global_position + Vector3.UP*.35, bed + Vector3.UP*.35):
		local.cast.free()
		return true
	var exclude: Array[RID] = [actor.get_rid(), game.player.get_rid()]
	var space := site.get_world_3d().direct_space_state
	var ground := Ground.support_hit(space, bed + Vector3.UP*.44, bed - Vector3.UP*.46, exclude)
	if ground.is_empty() or ground.normal.y < .93 or absf(ground.position.y - site.global_position.y) > .13:
		local.cast.free()
		return true
	for clip in local.player.get_animation_list():
		if str(clip).get_file() == "Idle":
			idle = clip
			break
	rest = Rest.new()
	if idle == &"" or not rest.fit(local.rig, local.cast):
		local.cast.free()
		return true
	companion = local
	floor_y = ground.position.y
	var settings: Node = game.input_router.settings_manager
	still = is_instance_valid(settings) and bool(settings.settings.get("reduced_motion", false))
	shot.subject = "node:BrackenByTheLinen"
	shot.seconds = 4.8
	shot.axis = (site.global_basis * Vector3(.34, 0., 1.)).normalized()
	shot.distance = 2.13
	shot.elevation_degrees = 18.
	shot.caption = "Bracken folds his hind legs beside the warm basket. His head comes down under the edge of a plate."
	return true

func dress(root: Node3D) -> void:
	Basket.stage(root)
	if companion == null: return
	stage = root
	var cast := companion.cast
	cast.name = "BrackenAtTheWarmBasket"
	stage.add_child(cast)
	cast.rotation.y = 1.31
	var player := companion.player
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	player.play(idle)
	player.advance(0.)
	player.pause()
	# Preserve the scale of the animal who followed Kael. Only his muzzle can
	# project over the low west rim; his breast and his feet stay on the road.
	var aim := stage.to_local(companion._jaw_world())
	cast.position += Vector3(-.51 - aim.x, 0., -.04 - aim.z)
	var sole_height := INF
	for i in rest.shins.size():
		var sole := rest.rig.get_bone_global_pose(rest.shins[i]) * rest.pads[i]
		sole_height = minf(sole_height, rest.rig.to_global(sole).y)
	cast.global_position += Vector3.UP * (floor_y - sole_height)
	Jaw.attach(cast)
	jaw = cast.find_child(str(Jaw.NAME), true, false) as Jaw
	if jaw != null: jaw.use_sleeping_lids(true)
	var focus := Marker3D.new()
	focus.name = "BrackenByTheLinen"
	stage.add_child(focus)
	focus.position = stage.to_local(companion._jaw_world()).lerp(Vector3(-.47,.19,0.),.35)
	# Mask just the live instance's geometry. Its follower, care controller and
	# visibility state keep their own lifetimes if the sector unloads mid-shot.
	var original: Node3D = companion.body.get("visual")
	for node: Node in original.find_children("*", "GeometryInstance3D", true, false):
		var surface := node as GeometryInstance3D
		if surface.layers != 0:
			masked[weakref(surface)] = surface.layers
			surface.layers = 0
	stage.tree_exiting.connect(_release, CONNECT_ONE_SHOT)
	if still:
		_settle(1.)
	else:
		_settle(0.)
		stage.create_tween().tween_method(_settle, 0., 1., 4.25)

func _settle(t: float) -> void:
	if not is_instance_valid(companion.cast): return
	var rig := companion.rig
	rig.reset_bone_poses()
	companion.player.seek(lerpf(.18, .78, t) * companion.player.get_animation(idle).length, true)
	rig.force_update_all_bone_transforms()
	# The first half of the same sole-fitted rest settles each hock and curls
	# the tail. Hold its gathered pose rather than sampling the rising half.
	rest.perform(lerpf(0., .52, smoothstep(.04, .70, t)), false)
	var gathered := smoothstep(.42, .91, t)
	var up := (rig.global_basis.inverse()*Vector3.UP).normalized()
	var side := (rig.get_bone_global_pose(rest.roots[0]).origin-rig.get_bone_global_pose(rest.roots[1]).origin).slide(up).normalized()
	rest._rotate(rest.head, Quaternion(up, -.36*gathered) * Quaternion(side, .14*gathered))
	rig.force_update_all_bone_transforms()
	if is_instance_valid(jaw): jaw.set_lid_settle(smoothstep(.65, .96, t))

func _release() -> void:
	for ref: WeakRef in masked:
		var surface := ref.get_ref() as GeometryInstance3D
		if is_instance_valid(surface) and surface.layers == 0: surface.layers = masked[ref]
	masked.clear()
