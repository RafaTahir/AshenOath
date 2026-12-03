extends Node3D
## Both children and their contacts stay in the real square bench's frame.
## The caller owns the short observation clock and any journey of the crumb.

@onready var figure: MeshInstance3D = $Figure
var contacts := {}
var progress := 0.
var still := false

func _ready() -> void:
	contacts = figure.mesh.get_meta("bench_children_contacts", {})
	$OfferedCrumb/BreadCrumb.mesh = figure.mesh.get_meta("bread_crumb") as Mesh
	set_progress(progress, still)

func set_progress(amount: float, reduced: bool = false) -> void:
	progress = clampf(amount, 0., 1.)
	still = reduced
	if contacts.is_empty(): return
	var offer := 1. if reduced else smoothstep(.06, .48, progress)
	var follow := 0. if reduced else smoothstep(.58, .96, progress)
	offer *= 1. - follow
	figure.set_blend_shape_value(0, offer)
	figure.set_blend_shape_value(1, follow)
	var waiting: Dictionary = contacts.Waiting
	for id: String in waiting:
		var here: Vector3 = waiting[id]
		var extended: Vector3 = contacts.Bargaining[id]
		var turned: Vector3 = contacts.Following[id]
		var marker := get_node(NodePath(id)) as Marker3D
		marker.position = here + (extended - here) * offer + (turned - here) * follow
