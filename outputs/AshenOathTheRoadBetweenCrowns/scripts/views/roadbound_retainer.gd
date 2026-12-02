extends RefCounted

const OUTFIT := "res://assets/characters/roadbound_retainer.res"

static func dress(mapped: Node3D) -> void:
	var actor := mapped.find_child("M04_FittedArmourAssembly", true, false) as MeshInstance3D
	if actor == null or actor.skin == null: return
	var human := load(OUTFIT) as ArrayMesh
	if human == null: return
	var equipment := human.get_surface_count() - 1
	if human.surface_get_name(equipment) != "NativeHandEquipment": return
	# Replace the complete burial suit on this instance. The native attack and
	# surrender clips still drive its original skeleton and right-hand equipment.
	var iron := actor.get_active_material(0)
	actor.mesh = human
	actor.material_override = null
	for i in human.get_surface_count():
		actor.set_surface_override_material(i, iron if i == equipment else null)
