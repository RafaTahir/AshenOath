extends RefCounted

const FIGURE := "res://assets/characters/siv_ferry.tscn"
const SHOULDERS := &"father_coat_shoulders"
const PALM := Vector3(.245, 0, .351)
const LOW := 1.24
const HIGH := 1.48

static func remember_coat(driver: Node, posed: Node3D, world_to_zone: Transform3D) -> void:
	if driver == null: return
	var rig := driver.get_skeleton() as Skeleton3D
	if rig == null: return
	var shoulders := PackedVector3Array()
	for side: String in ["l","r"]:
		var upper := rig.find_bone("upperarm_" + side)
		var lower := rig.find_bone("lowerarm_" + side)
		if upper < 0 or lower < 0: return
		var frame := world_to_zone * rig.global_transform
		var seam := (frame * rig.get_bone_global_pose(upper)).origin
		var elbow := (frame * rig.get_bone_global_pose(lower)).origin
		shoulders.append(seam.lerp(elbow, .13) + Vector3.UP * .045)
	# Sample both shoulders from the father's actual coat once, just before
	# his posed mesh is packed. The closest shoulder can change with the seat.
	var scores := PackedFloat32Array([INF,INF])
	var contacts := shoulders.duplicate()
	for piece: MeshInstance3D in posed.find_children("*","MeshInstance3D",true,false):
		if piece.mesh == null: continue
		for index in piece.mesh.get_surface_count():
			var arrays := piece.mesh.surface_get_arrays(index)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			if vertices.size() != normals.size(): continue
			for i in vertices.size():
				var pt := piece.transform * vertices[i]
				if absf(pt.y - shoulders[0].y) > .22 and absf(pt.y - shoulders[1].y) > .22: continue
				var normal := (piece.basis * normals[i]).normalized()
				if normal.y < .35: continue
				for side in 2:
					var score := pt.distance_squared_to(shoulders[side])
					if score < scores[side]:
						scores[side] = score
						contacts[side] = pt
	posed.set_meta(SHOULDERS,contacts)

static func figure() -> PackedScene:
	if ResourceLoader.exists(FIGURE, "PackedScene"):
		return load(FIGURE) as PackedScene
	return null

static func stand_with_father(household: Node3D, bearing_pole: bool) -> void:
	var siv := household.get_node_or_null("siv") as Node3D
	var father := household.get_node_or_null("siv_father") as Node3D
	if siv == null or father == null: return
	var figure := siv.get_node_or_null("SivCrossing") as MeshInstance3D
	if figure == null: return
	var pole := figure.get_node("CarryingPole") as Node3D
	pole.visible = bearing_pole
	if bearing_pole:
		siv.rotation.y = .26
		figure.set_blend_shape_value(0,0.0)
		figure.set_blend_shape_value(1,0.0)
		return
	var contacts: PackedVector3Array = father.get_meta(SHOULDERS,PackedVector3Array())
	var target := father.position + Vector3(-.14,1.38,0)
	if contacts.size() == 2:
		var first := father.transform * contacts[0]
		var second := father.transform * contacts[1]
		target = first if first.distance_squared_to(siv.position) < second.distance_squared_to(siv.position) else second
	var direction := (target-siv.position).slide(Vector3.UP)
	siv.rotation.y = atan2(direction.x,direction.z) - atan2(PALM.x,PALM.z)
	var high := clampf((target.y-siv.position.y-LOW)/(HIGH-LOW),0,1)
	figure.set_blend_shape_value(0,1.0-high)
	figure.set_blend_shape_value(1,high)
	var palm := siv.basis * PALM
	siv.position.x = target.x - palm.x
	siv.position.z = target.z - palm.z
