extends Node3D

const SCENE := "res://assets/narrative_props/greyfen/oren_bench_coat.tscn"
const STITCH := Color("#7d6953")

static func mount(parent: Node3D):
	if not ResourceLoader.exists(SCENE,"PackedScene"): return null
	var packed := load(SCENE) as PackedScene
	if packed == null: return null
	var coat := packed.instantiate() as Node3D
	parent.add_child(coat)
	return coat

func show_pose(folded: bool, sewn: bool, loose: Vector3) -> void:
	var opened := $OpenCoat as MeshInstance3D
	var tucked := $FoldedCoat as MeshInstance3D
	opened.visible = not folded
	tucked.visible = folded
	var wool := tucked.mesh if folded else opened.mesh
	$MendedCuff.position = wool.get_meta("mended_cuff")
	var button := $ReplacementButton as MeshInstance3D
	button.position = wool.get_meta("button_seat") if sewn else loose
	var normal: Vector3 = wool.get_meta("button_normal",Vector3.UP) if sewn else Vector3.UP
	button.quaternion = Quaternion(Vector3.UP,normal.normalized())
	var sewing := button.get_node_or_null("LinenThread") as Node3D
	if sewn and sewing == null:
		sewing = Node3D.new()
		sewing.name = "LinenThread"
		button.add_child(sewing)
		var left: Vector3 = button.mesh.get_meta("left_hole")
		var right: Vector3 = button.mesh.get_meta("right_hole")
		var stitching := preload("res://scripts/builders/novel/cinematic_memory_props.gd")
		var bridge := left.lerp(right,.5) + Vector3.UP*.0006
		stitching._rod(sewing,left-Vector3.UP*.0015,left,.00045,STITCH)
		stitching._rod(sewing,left,bridge,.00045,STITCH)
		stitching._rod(sewing,bridge,right,.00045,STITCH)
		stitching._rod(sewing,right,right-Vector3.UP*.0015,.00045,STITCH)
	if sewing != null: sewing.visible = sewn

static func inspect_button(owner: Node, game: Node, button: Node3D) -> bool:
	var shot := {"subject":"site", "framing":"insert", "target_height":0., "distance":.36,
		"axis":button.global_basis*Vector3(.12,0,1), "elevation_degrees":34., "seconds":3.3,
		"caption":"Anwen has sewn the new button in place. A strand of linen passes through both holes."}
	return preload("res://scripts/views/novel/cinematic_direction.gd").look_at_landmark(owner,game,"orens_new_button",button,shot,"Oren’s coat")
