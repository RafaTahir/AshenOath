extends RefCounted

const GARMENT := "res://assets/narrative_props/greyfen/oren_bench_coat.tscn"
const COAT := "OrensFoldedCoat"
## Packed earth at the near end of the smaller, third mound in willow_graves.
const KNOLL := Vector3(.66,.048,.164)

static func place(graves: MeshInstance3D) -> Node3D:
	if not is_instance_valid(graves): return null
	var existing:=graves.get_node_or_null(NodePath(COAT)) as Node3D
	if existing!=null: return existing
	if not ResourceLoader.exists(GARMENT,"PackedScene"): return null
	var scene:=load(GARMENT) as PackedScene
	if scene==null: return null
	var coat:=scene.instantiate() as Node3D
	if coat==null: return null
	if not coat.has_method(&"show_pose"):
		coat.free()
		return null
	coat.name=COAT
	coat.position=KNOLL
	graves.add_child(coat)
	# Anwen has sewn the larger button by the burial, whether or not Kael noticed the earlier mend.
	coat.show_pose(true,true,Vector3.ZERO)
	return coat

static func feature(graves: MeshInstance3D, cuff: bool) -> Node3D:
	var coat:=place(graves)
	if coat==null or not coat.is_visible_in_tree(): return null
	var target:=coat.get_node_or_null("MendedCuff" if cuff else "ReplacementButton") as Node3D
	if target==null or not target.is_visible_in_tree(): return null
	if target is MeshInstance3D and (target as MeshInstance3D).mesh==null: return null
	return target
