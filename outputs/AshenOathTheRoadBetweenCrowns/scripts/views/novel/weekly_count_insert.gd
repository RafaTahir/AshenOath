extends RefCounted

const Table = preload("res://scripts/builders/novel/tabletop.gd")
const Paper = preload("res://scripts/views/novel/cinematic_paper_props.gd")

var chest: Node3D
var hinge: Node3D
var tray: MeshInstance3D
var book: MeshInstance3D
var lid_at_rest: Transform3D
var tray_at_rest: Transform3D

static func passage() -> Dictionary:
	return {"shots":[{"site_arrangement":new(), "subject":"node:RefusalColumn", "framing":"insert", "include_player":false,
		"distance":0.40, "elevation_degrees":76.0, "seconds":4.0,
		"caption":"Two zeroes. On the next line, half a measure withheld."}]}

func bind_site(game: Node, site: Node3D, shot: Dictionary) -> bool:
	if game.current_zone_id != "record_hall" or site.get("interaction_id") != "novel_weekly_count_1": return false
	chest = preload("res://scripts/builders/novel/vargan_kitchen_lock.gd").weekly_chest(game.zone_root)
	if chest == null or not chest.is_visible_in_tree(): return false
	hinge = chest.get_node_or_null("LidHinge") as Node3D
	var lid := chest.get_node_or_null("LidHinge/Lid") as MeshInstance3D
	tray = chest.get_node_or_null("CoinTray") as MeshInstance3D
	book = chest.get_node_or_null("WrappedVolume") as MeshInstance3D
	for part: MeshInstance3D in [lid, tray, book]:
		if part == null or part.mesh == null or not part.is_visible_in_tree(): return false
	lid_at_rest = hinge.transform
	tray_at_rest = tray.transform
	# The count is legible from the unhinged edge. Keep that edge toward
	# the bottom of the frame even if the station's orientation changes.
	shot.axis = chest.global_basis * Vector3.FORWARD
	var screen := game.get_viewport().get_visible_rect().size
	if screen.x > 0 and screen.x < screen.y:
		var aspect := screen.x / screen.y
		var frame_width := 2.0 * tan(deg_to_rad(18.5)) * aspect * minf(1.7, 1.0 / aspect)
		shot.distance = maxf(float(shot.distance), 0.25 / frame_width)
	return true

func dress(stage: Node3D) -> void:
	stage.tree_exiting.connect(_close, CONNECT_ONE_SHOT)
	chest.tree_exiting.connect(Callable(stage.get_parent(), "skip"), CONNECT_DEFERRED | CONNECT_ONE_SHOT)
	hinge.rotation.x += deg_to_rad(97.0)
	# Put the lifted tray on the stone beside the case. Its original mesh
	# bounds include the underside, which is below the imported pivot.
	var tray_bounds := tray.transform * tray.mesh.get_aabb()
	var stone := chest.get_node("WeeklyTrayRest") as Marker3D
	tray.position += stone.position - Vector3.UP * tray_bounds.position.y
	var top := book.mesh.get_aabb()
	var entry := Table.box(stage, Vector3.ZERO, Vector3(0.210, 0.003, 0.123), Color("#d2bd91"))
	entry.name = "RefusalColumn"
	entry.global_transform = book.global_transform
	entry.global_position = book.to_global(Vector3(top.get_center().x, top.end.y + 0.002, top.get_center().z))
	# Only the ration column protrudes from the wrapping. All household
	# identities remain covered and the book remains fixed in the case.
	entry.rotate_object_local(Vector3.UP, PI)
	var numbers := Paper.inscribe(entry, "0\n0\n½", Paper.IRON_GALL)
	numbers.font_size = 45
	numbers.pixel_size = 0.00058
	numbers.line_spacing = -6
	numbers.position.y = 0.0032
	for z: float in [-0.052, -0.017, 0.017, 0.052]:
		Table.box(entry, Vector3(0, 0.0021, z), Vector3(0.185, 0.0006, 0.0015), Color("#967650"))

func _close() -> void:
	if is_instance_valid(hinge): hinge.transform = lid_at_rest
	if is_instance_valid(tray): tray.transform = tray_at_rest
