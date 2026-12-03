extends RefCounted

const TABLE := ^"BatchedPropCollisions/CampTableCollision"
const SCENE := "res://assets/narrative_props/bandit_road/senn_washing_bowl.tscn"

static func place(zone: Node3D) -> void:
	var table := zone.get_node_or_null(TABLE) as CollisionShape3D
	if table == null or not table.shape is BoxShape3D or table.has_node("SennsWashingBowl"): return
	if not ResourceLoader.exists(SCENE,"PackedScene"): return
	var packed := load(SCENE) as PackedScene
	if packed == null: return
	var dish := packed.instantiate() as MeshInstance3D
	var half := (table.shape as BoxShape3D).size * .5
	dish.position = Vector3(-half.x * .51, half.y+.001, half.z * .22)
	table.add_child(dish)
	var nick := Marker3D.new()
	nick.name = &"ChipInTheGlaze"
	dish.add_child(nick)
	nick.position = dish.mesh.get_meta("chip")
