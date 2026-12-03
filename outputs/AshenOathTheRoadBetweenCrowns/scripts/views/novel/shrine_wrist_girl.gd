extends MeshInstance3D
## The field or camera owns the pose clock. All landmarks use the same two
## weights as the actual girl; the one wedge can be passed between both hands.

var _marks: Dictionary
var _points := {}
var _fruit: Array[ShaderMaterial] = []
var _offended := 0.
var _collect := 0.
var _shown := false
var _offset := Vector3.ZERO

func _notification(what: int) -> void:
	if what == NOTIFICATION_SCENE_INSTANTIATED: set_gesture(_offended,_collect,_shown)

func _ready() -> void:
	if _points.is_empty(): set_gesture(_offended,_collect,_shown)

func gesture_state() -> Dictionary:
	return {"offended":_offended,"collect":_collect,"fruit_visible":_shown,"apple_offset":_offset}

func set_gesture(offended: float, collect: float, fruit_visible: bool) -> void:
	_offended=clampf(offended,0.,1.)
	_collect=clampf(collect,0.,1.)
	_shown=fruit_visible
	if not _prepare(): return
	var protest := _offended*(1.-_collect)
	set_blend_shape_value(0,protest)
	set_blend_shape_value(1,_collect)
	for key: String in _points:
		var at: Vector3=_marks.Waiting[key]
		var motion := (Vector3(_marks.Offended[key])-at)*protest+(Vector3(_marks.CollectApple[key])-at)*_collect
		_points[key].position=at+motion
	for mat in _fruit: mat.set_shader_parameter("offered",fruit_visible)
	_position_apple()

func set_apple_offset(offset: Vector3) -> void:
	_offset=offset
	if _prepare(): _position_apple()

func _position_apple() -> void:
	_points.Apple.position=_points.AppleAtPalm.position+_offset
	_points.AppleContact.position=_points.ContactAtPalm.position+_offset
	for mat in _fruit: mat.set_shader_parameter("offer_offset",_offset)

func _prepare() -> bool:
	if not _points.is_empty(): return true
	if not mesh is ArrayMesh or not mesh.has_meta("shrine_marks"): return false
	_marks=mesh.get_meta("shrine_marks")
	for key: String in _marks.Waiting:
		var point := get_node(NodePath(key)) as Marker3D
		_points[key]=point
		point.position=_marks.Waiting[key]
	for i in mesh.get_surface_count():
		if not (mesh as ArrayMesh).surface_get_name(i).begins_with("Apple"): continue
		var mat := mesh.surface_get_material(i).duplicate(false) as ShaderMaterial
		set_surface_override_material(i,mat)
		_fruit.append(mat)
	return true
