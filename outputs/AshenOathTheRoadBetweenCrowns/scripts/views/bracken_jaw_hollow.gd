extends MeshInstance3D

## This detail is fitted only to Bracken's prepared companion instance. Each
## contact follows the same three skin vertices, not a point on a rigid head.
const ART := "res://assets/companions/bracken_jaw_hollow.res"
const SLEEP_LIDS := "res://assets/companions/brackens_sleeping_lids.res"
const NAME := &"BrackensJawHollow"
const TOUCH := &"BareChinContact"
const RUB_END := &"BareChinStrokeEnd"
const NEAR_EYE := &"BrackensNearEye"
var _body: MeshInstance3D
var _rig: Skeleton3D
var _samples: Array[Dictionary]=[]
var _pins: Array[Marker3D]=[]
var _tracking := false
var _lids: MeshInstance3D
var _touch_lids: ArrayMesh
var _settle := 0.0
var _voice: AudioStreamWAV
var _vibration: AudioStreamPlayer3D
var _voice_start := -1.

static func attach(visual: Node3D) -> void:
	if not is_instance_valid(visual) or not visual.has_meta("companion_contract"): return
	var body := visual.find_child("M13_CompiledPrivateBody",true,false) as MeshInstance3D
	if body==null or body.skin==null or body.mesh==null or body.get_node_or_null(NodePath(NAME))!=null: return
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	if rig==null or not ResourceLoader.exists(ART,"ArrayMesh"): return
	var piece := load(ART) as ArrayMesh
	if piece==null or not piece.has_meta("contacts") or piece.get_surface_count()!=1: return
	var detail := new()
	detail.name=NAME
	detail._body=body
	detail._rig=rig
	detail.mesh=piece
	detail._voice = piece.get_meta("hearth_voice", null) as AudioStreamWAV
	detail.skin=body.skin
	detail.layers=body.layers
	detail.lod_bias=body.lod_bias
	detail.visibility_range_begin=body.visibility_range_begin
	detail.visibility_range_end=body.visibility_range_end
	detail.visibility_range_begin_margin=body.visibility_range_begin_margin
	detail.visibility_range_end_margin=body.visibility_range_end_margin
	detail.visibility_range_fade_mode=body.visibility_range_fade_mode
	detail.custom_aabb=body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	detail.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not detail._bind(piece.get_meta("contacts")):
		detail.free()
		return
	var active_coat := body.get_active_material(0) as BaseMaterial3D
	var finish := piece.surface_get_material(0) as ShaderMaterial
	if active_coat==null or active_coat.albedo_texture==null or finish==null:
		# The pads still have their original surface contracts if a different
		# coat is in use. Omit only the material layer.
		detail.mesh=null
	else:
		var local := finish.duplicate(false) as ShaderMaterial
		local.set_shader_parameter("coat",active_coat.albedo_texture)
		local.set_shader_parameter("coat_tint",active_coat.albedo_color)
		local.set_shader_parameter("coat_roughness",active_coat.roughness)
		detail.set_surface_override_material(0,local)
		var folded := piece.get_meta("lids",null) as ArrayMesh
		if folded!=null and folded.get_blend_shape_count()==4:
			detail._lids=MeshInstance3D.new()
			detail._lids.name=&"RestingUpperLids"
			detail._lids.mesh=folded
			detail._touch_lids=folded
			detail._lids.skin=body.skin
			detail._lids.layers=body.layers
			detail._lids.lod_bias=body.lod_bias
			detail._lids.visibility_range_begin=body.visibility_range_begin
			detail._lids.visibility_range_end=body.visibility_range_end
			detail._lids.visibility_range_begin_margin=body.visibility_range_begin_margin
			detail._lids.visibility_range_end_margin=body.visibility_range_end_margin
			detail._lids.visibility_range_fade_mode=body.visibility_range_fade_mode
			detail._lids.custom_aabb=detail.custom_aabb
			detail._lids.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			detail._lids.set_surface_override_material(0,active_coat)
			detail._lids.hide()
			detail.add_child(detail._lids)
	body.add_child(detail)
	detail.skeleton=detail.get_path_to(rig)
	if detail._lids!=null: detail._lids.skeleton=detail._lids.get_path_to(rig)

func _bind(samples: Array) -> bool:
	if samples.size()!=3: return false
	for sample: Dictionary in samples:
		var slots: PackedInt32Array=sample.joints
		var joints := PackedInt32Array()
		var points := PackedVector3Array()
		var normals := PackedVector3Array()
		for i in slots.size():
			var slot := slots[i]
			if slot<0 or slot>=skin.get_bind_count(): return false
			var bone := _rig.find_bone(skin.get_bind_name(slot))
			if bone<0: bone=skin.get_bind_bone(slot)
			if bone<0: return false
			var bind := skin.get_bind_pose(slot)
			joints.append(bone)
			points.append(bind*(sample.point[i] as Vector3))
			normals.append(bind.basis.inverse().transposed()*(sample.normal[i] as Vector3))
		_samples.append({"joints":joints,"points":points,"normals":normals,"weights":sample.weights})
		var pin := Marker3D.new()
		pin.name=[TOUCH,RUB_END,NEAR_EYE][_pins.size()]
		add_child(pin)
		_pins.append(pin)
	return true

static func marker(companion: Node3D,rub_end: bool=false) -> Marker3D:
	return _pin(companion,1 if rub_end else 0)

static func eye(companion: Node3D) -> Marker3D:
	return _pin(companion,2)

static func _pin(companion: Node3D,index: int) -> Marker3D:
	if not is_instance_valid(companion) or not companion.is_visible_in_tree(): return null
	var detail = companion.find_child(str(NAME),true,false)
	if detail==null or not detail.is_visible_in_tree() or detail._body.layers==0 or detail._pins.size()!=3: return null
	detail._tracking=true
	detail._watch()
	detail._follow()
	return detail._pins[index] as Marker3D

func use_sleeping_lids(sleeping: bool) -> void:
	if not is_instance_valid(_lids): return
	var shape := _touch_lids
	if sleeping:
		if not ResourceLoader.exists(SLEEP_LIDS,"ArrayMesh"): return
		shape = load(SLEEP_LIDS) as ArrayMesh
		if shape == null or shape.get_blend_shape_count() != 4: return
	if _lids.mesh != shape:
		set_lid_settle(0.)
		_lids.mesh = shape
		_lids.set_surface_override_material(0,_body.get_active_material(0))

func set_lid_settle(amount: float) -> void:
	if not is_instance_valid(_lids): return
	var value := clampf(amount,0.,1.) if is_finite(amount) and is_visible_in_tree() else 0.
	if is_equal_approx(value,_settle): return
	_settle=value
	var step := value*4.
	for i in 4:
		_lids.set_blend_shape_value(i,maxf(0.,1.-absf(step-float(i+1))))
	_lids.visible=value>.0001

func resonate(companion: Node3D, touching: bool, gain: float, quiet: bool) -> void:
	if not is_inside_tree() or not is_visible_in_tree() or _body.layers == 0 or _voice == null: return
	var clock := float(companion.care_elapsed)
	if _voice_start < 0.:
		if not touching or gain <= .02: return
		_voice_start = clock
		if _vibration == null:
			_vibration = AudioStreamPlayer3D.new()
			_vibration.name = "BrackensLowVoice"
			_vibration.stream = _voice
			_vibration.unit_size = 1.6
			_vibration.max_distance = 5.
			_pins[0].add_child(_vibration)
		_tracking = true
		_follow()
		_watch()
		if is_instance_valid(companion.game.audio): _vibration.bus = companion.game.audio.cue_bus_name
		_vibration.volume_db = -10. + linear_to_db(maxf(.0001, gain))
		_vibration.play()
		if companion.care_watching:
			companion.game.hud.toast("A low sound vibrates against Kael’s palm.")
	var t := clock - _voice_start
	var inhale := smoothstep(.015,.37,t)*(1.-smoothstep(.44,.8,t))
	var exhale := smoothstep(.82,1.18,t)*(1.-smoothstep(1.27,1.74,t))
	var finish := get_surface_override_material(0) as ShaderMaterial if mesh != null else null
	if finish != null:
		finish.set_shader_parameter("gular_tension", 0. if quiet else gain*(inhale+.76*exhale))
	if _vibration.playing:
		_vibration.volume_db = -10. + linear_to_db(maxf(.0001, gain))

func hush() -> void:
	_voice_start = -1.
	if is_instance_valid(_vibration): _vibration.stop()
	if mesh != null:
		var finish := get_surface_override_material(0) as ShaderMaterial
		if finish != null: finish.set_shader_parameter("gular_tension",0.)

static func rest(companion: Node3D) -> void:
	if not is_instance_valid(companion): return
	var detail = companion.find_child(str(NAME),true,false)
	if detail!=null:
		detail.set_lid_settle(0.)
		detail.hush()
		detail._tracking=false
		detail._watch()

func _follow() -> void:
	if not is_inside_tree() or not is_instance_valid(_rig): return
	# The two nearby points share only three joints in Bracken's actual rig.
	var poses := {}
	for k in _samples.size():
		var s: Dictionary=_samples[k]
		var p := Vector3.ZERO
		var n := Vector3.ZERO
		for i in s.joints.size():
			var joint := int(s.joints[i])
			if not poses.has(joint): poses[joint]=_rig.get_bone_global_pose(joint)
			var at: Transform3D=poses[joint]
			p+=(at*(s.points[i] as Vector3))*float(s.weights[i])
			n+=(at.basis.inverse().transposed()*(s.normals[i] as Vector3))*float(s.weights[i])
		var normal := (_rig.global_basis.inverse().transposed()*n).normalized()
		if normal.is_zero_approx(): continue
		# Use the tongue-to-snout direction as our second axis on a surface
		# that points steeply down. The marker's +Z is always the outside.
		var up_axis := _rig.global_basis.y if k==2 else _rig.global_basis.z
		var up := up_axis.slide(normal).normalized()
		if up.is_zero_approx(): up=Vector3.RIGHT.slide(normal).normalized()
		_pins[k].global_transform=Transform3D(Basis.looking_at(-normal,up),_rig.to_global(p))

func _watch() -> void:
	if not is_instance_valid(_rig): return
	if _tracking and is_visible_in_tree():
		if not _rig.skeleton_updated.is_connected(_follow): _rig.skeleton_updated.connect(_follow)
	elif _rig.skeleton_updated.is_connected(_follow): _rig.skeleton_updated.disconnect(_follow)

func _notification(what: int) -> void:
	if what==NOTIFICATION_VISIBILITY_CHANGED and is_inside_tree():
		if not is_visible_in_tree():
			_tracking=false
			set_lid_settle(0.)
			hush()
		_watch()

func _exit_tree() -> void:
	set_lid_settle(0.)
	hush()
	_tracking=false
	if is_instance_valid(_rig) and _rig.skeleton_updated.is_connected(_follow): _rig.skeleton_updated.disconnect(_follow)
