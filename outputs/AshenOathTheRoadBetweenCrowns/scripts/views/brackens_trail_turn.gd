extends SkeletonModifier3D

## The heavy plated tail follows the real turn a little later than the feet.
## This modifier only samples its own three tracks; Walking owns the stride.
const ART := "res://assets/companions/brackens_trail_turn.res"
var animal: CharacterBody3D
var bend: Animation
var joints := PackedInt32Array()
var delay := PackedFloat32Array()
var pressure := Vector3.ZERO
var heading := INF
var last_at := Vector3.INF

static func install(body: CharacterBody3D, skeleton: Skeleton3D):
	if not ResourceLoader.exists(ART,"Animation"): return null
	var clip := load(ART) as Animation
	if clip == null or clip.get_track_count() != 3: return null
	var spans: PackedFloat32Array = clip.get_meta("segment_lengths",PackedFloat32Array())
	if spans.size() != 3: return null
	var tail := new()
	tail.animal = body
	tail.bend = clip
	for i in 3:
		var path := clip.track_get_path(i)
		var joint := skeleton.find_bone(path.get_subname(0))
		if joint < 0 or (i > 0 and skeleton.get_bone_parent(joint) != tail.joints[i-1]):
			tail.free()
			return null
		tail.joints.append(joint)
		# The thicker root follows the hips first. Distal sections catch up as
		# their parent comes round, rather than reversing together at a corner.
		tail.delay.append(.048 + .087*spans[i] + .022*i)
	tail.name = "BrackensTravellingTail"
	tail.active = false
	skeleton.add_child(tail)
	return tail

func _ordinary_walk() -> bool:
	if not animal.adopted or animal.command != "follow" or animal.placement_pending or not animal.is_visible_in_tree(): return false
	if animal.sheltering or not animal.threats.is_empty() or animal.trial_direction.is_finite(): return false
	if animal.care_kind != "" or animal.care_pose.kind != "" or animal.scent_remaining > 0.: return false
	var host: Node = animal.game
	if not host.game_started or host.zone_transition_pending or host._journey_load_pending() or host.zone_root != animal.get_parent(): return false
	if not is_instance_valid(host.player) or not host.player.can_control or not host.input_router.is_gameplay_context(): return false
	var settings: Node = host.input_router.settings_manager
	return settings == null or not bool(settings.settings.get("reduced_motion",false))

func step(speed: float, seconds: float) -> void:
	if not _ordinary_walk():
		_reset()
		return
	var dt := minf(seconds,.10)
	var yaw := atan2(animal.global_basis.z.x,animal.global_basis.z.z)
	var here := animal.global_position
	if dt <= 0. or not is_finite(heading) or last_at.distance_squared_to(here) > .75:
		_reset()
		heading = yaw
		last_at = here
		return
	var rate := angle_difference(heading,yaw)/dt
	heading = yaw
	last_at = here
	var response := -clampf(rate/2.65,-1.,1.) * smoothstep(.12,1.15,speed)
	for i in 3:
		pressure[i] = lerpf(pressure[i],response,1.-exp(-dt/delay[i]))
		response = pressure[i]
	if pressure.length_squared() < .000006:
		pressure = Vector3.ZERO
		active = false
	else:
		active = true

func _process_modification() -> void:
	if not _ordinary_walk():
		_reset()
		return
	var rig := get_skeleton()
	for i in 3:
		var turn := bend.rotation_track_interpolate(i,absf(pressure[i]))
		if pressure[i] < 0.: turn = turn.inverse()
		var bone := joints[i]
		rig.set_bone_pose_rotation(bone,(rig.get_bone_pose_rotation(bone)*turn).normalized())

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED: _reset()

func _reset() -> void:
	active = false
	pressure = Vector3.ZERO
	heading = INF
	last_at = Vector3.INF
