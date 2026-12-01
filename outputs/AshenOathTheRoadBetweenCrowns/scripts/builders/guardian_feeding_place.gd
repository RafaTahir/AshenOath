extends "res://scripts/builders/novel/community_work_geometry.gd"

const FOLD := Vector3(13.4, 0, -11.6)
# The northern fence rails stop on either side of x=11. The pan can be seen through that gap.
const OUTER_FEEDING_PLACE := Vector3(10.7, 0, -14.6)
const PALE_PAINT := Color(0.84, 0.76, 0.54)
const BOARD := Color(0.17, 0.12, 0.08)

static func build(host: Object, parent: Node3D, plan: String) -> void:
	var relocated := plan == "relocated"
	_feeding_bowl(host, parent, OUTER_FEEDING_PLACE if relocated else FOLD)
	if relocated:
		_marked_post(host, parent, "GuardianBoundaryPostLeft", Vector3(10.05, 0, -13.85))
		_sign(host, parent, "GuardianBoundarySign", Vector3(12.48, 0, -13.82), -19.0, "STOP AT THE POSTS\nGuardian beyond")
	else:
		_sign(host, parent, "GuardianWatchSign", Vector3(14.25, 0, -12.0), -56.0, "SHEEPFOLD WATCH\nCall before feeding")

static func memorial_marker(host: Object, parent: Node3D) -> void:
	_sign(host, parent, "GuardianMarker", Vector3(14.05, 0, -12.38), -65.0, "THE GUARDIAN IS GONE\nThe fold must be watched")

static func _marked_post(host: Object, parent: Node3D, id: String, point: Vector3) -> void:
	var post := _box(host, parent, point + Vector3.UP * 0.73, Vector3(0.13, 1.46, 0.13), WOOD)
	post.name = id
	for height: float in [0.92, 1.08]:
		_box(host, post, Vector3(0, height - 0.73, 0), Vector3(0.142, 0.065, 0.142), PALE_PAINT)

static func _sign(host: Object, parent: Node3D, id: String, point: Vector3, yaw: float, words: String) -> void:
	var stand := Node3D.new()
	stand.name = id + "Stand"
	stand.position = point
	stand.rotation.y = deg_to_rad(yaw)
	parent.add_child(stand)
	var height := 0.94 if id == "GuardianMarker" else 1.44
	if id == "GuardianMarker":
		_box(host, stand, Vector3.UP * 0.47, Vector3(0.10, 0.94, 0.10), WOOD)
	else:
		_marked_post(host, stand, "GuardianBoundaryPostRight" if id == "GuardianBoundarySign" else "WatchPost", Vector3.ZERO)
	_box(host, stand, Vector3(0, height, 0.085), Vector3(1.94, 0.51, 0.075), BOARD).name = id + "Board"
	var notice := Label3D.new()
	notice.name = id
	notice.text = words
	notice.font_size = 34 if id == "GuardianMarker" else 39
	notice.pixel_size = 0.0039
	notice.outline_size = 1
	notice.modulate = Color(0.97, 0.90, 0.72)
	notice.position = Vector3(0, height, 0.128)
	notice.visibility_range_end = 16.0
	stand.add_child(notice)

static func _feeding_bowl(host: Object, parent: Node3D, point: Vector3) -> void:
	var bowl := Node3D.new()
	bowl.name = "GuardianWaterBowl"
	bowl.position = point
	parent.add_child(bowl)
	var body := CylinderMesh.new()
	body.bottom_radius = 0.19
	body.top_radius = 0.245
	body.height = 0.15
	body.radial_segments = 16
	_mesh(host, bowl, body, Vector3.UP * 0.075, WOOD)
	var rim := Node3D.new()
	rim.position.y = 0.153
	rim.scale = Vector3(2.4, 1.0, 2.4)
	bowl.add_child(rim)
	_bowl(host, rim, Vector3.ZERO)
	var water := CylinderMesh.new()
	water.bottom_radius = 0.204
	water.top_radius = 0.204
	water.height = 0.006
	water.radial_segments = 16
	_mesh(host, bowl, water, Vector3.UP * 0.154, Color(0.32, 0.46, 0.49))
