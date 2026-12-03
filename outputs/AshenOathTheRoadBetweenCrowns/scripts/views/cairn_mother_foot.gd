extends Node
## The same low travelling foot that bears her shell spreads when the
## original ecology response lowers her, and gradually takes its old shape.
const Ecology = preload("res://scripts/models/ecology_response.gd")
const CUT := "res://assets/characters/cairn_mother_travelling_foot.res"
const NODE := &"CairnMothersFoot"

var rig: Skeleton3D
var driver: Node
var settings: Node
var motion: Ecology
var joints := PackedInt32Array()
var body_bind: Basis
var last := Vector3(-1.,-1.,-1.)

static func install(area: Area3D, controller: Node, response: Ecology, host: Node) -> void:
	var skeleton: Skeleton3D = controller.get_skeleton()
	if skeleton == null: return
	var existing := skeleton.get_node_or_null(NodePath(NODE))
	if existing != null:
		existing.motion = response
		return
	var animal := area.find_child("M17_RuntimeAssembly",true,false) as MeshInstance3D
	if animal == null or animal.skin == null or animal.get_node_or_null(animal.skeleton) != skeleton: return
	var old := animal.mesh as ArrayMesh
	if old == null or old.get_surface_count()!=1 or old.get_blend_shape_count()!=0: return
	if not ResourceLoader.exists(CUT): return
	var recipe := load(CUT)
	if recipe == null or animal.skin.get_bind_count()!=int(recipe.get_meta("first_slot")): return
	var surface: Dictionary = old.get("_surfaces")[0].duplicate(false)
	var bytes: PackedByteArray = surface.skin_data
	if hash(bytes)!=recipe.get_meta("original_skin") or hash(surface.vertex_data)!=recipe.get_meta("original_geometry"): return
	var parent_slot := int(recipe.get_meta("parent_slot"))
	if animal.skin.get_bind_name(parent_slot)!=&"Body": return
	var parent := skeleton.find_bone("Body")
	var names: PackedStringArray = recipe.get_meta("controls")
	if parent<0 or names.size()!=6: return
	for key in names:
		if skeleton.find_bone(key)>=0: return
	var runs: PackedInt32Array = recipe.get_meta("runs")
	var rows: PackedByteArray = recipe.get_meta("rows")
	var buffer := StreamPeerBuffer.new()
	buffer.data_array = bytes.duplicate()
	var source := 0
	if runs.size()%2!=0: return
	for i in range(0,runs.size(),2):
		var size := runs[i+1]
		if runs[i]<0 or size<1 or runs[i]+size>bytes.size() or source+size>rows.size(): return
		buffer.seek(runs[i])
		if buffer.put_data(rows.slice(source,source+size))!=OK: return
		source+=size
	if source!=rows.size(): return
	surface.skin_data=buffer.data_array
	surface.bone_aabbs=recipe.get_meta("bone_bounds")
	var shaped:=ArrayMesh.new()
	shaped.set("_surfaces",[surface])
	var skin:=animal.skin.duplicate() as Skin
	var bind:=skin.get_bind_pose(parent_slot)
	var foot:=new()
	foot.name=NODE
	foot.rig=skeleton
	foot.driver=controller
	foot.settings=host.get("settings")
	foot.motion=response
	foot.body_bind=bind.basis
	for key in names:
		skeleton.add_bone(key)
		var bone:=skeleton.find_bone(key)
		skeleton.set_bone_parent(bone,parent)
		skeleton.set_bone_rest(bone,Transform3D.IDENTITY)
		skeleton.reset_bone_pose(bone)
		skin.add_named_bind(key,bind)
		foot.joints.append(bone)
	var finish:=animal.get_surface_override_material(0)
	var bounds:=animal.custom_aabb if animal.custom_aabb.has_volume() else old.get_aabb()
	animal.custom_aabb=bounds.grow(.13)
	animal.mesh=shaped
	animal.skin=skin
	animal.set_surface_override_material(0,finish)
	skeleton.add_child(foot)
	foot.plant(Vector3.ZERO)

func _process(_seconds: float) -> void:
	if motion == null or not is_instance_valid(driver): return
	var pressure:=Vector3.ZERO
	if motion.state in [Ecology.State.ALERT,Ecology.State.RETURN] and not driver.dead and not driver.distance_suspended and not driver.action_active and not driver.story_dialogue_active and rig.is_visible_in_tree():
		if str(driver.observation_clip).get_file().to_lower()==motion.selected_clip().to_lower():
			var still:=is_instance_valid(settings) and bool(settings.settings.get("reduced_motion",false))
			if still:
				pressure=Vector3.ONE*.72
			else:
				var release:=motion.state==Ecology.State.RETURN
				var length:=float(motion.profile.settle if release else motion.profile.commit)
				var t:=clampf(motion.elapsed/length,0.,1.)
				# Toes feel the weight first. The wider central foot and tail
				# take it in succession. Hold one pressure until she releases.
				pressure=Vector3(smoothstep(.32,1.,t),smoothstep(.14,.86,t),smoothstep(0.,.66,t))
				if release: pressure=Vector3.ONE-pressure
	plant(pressure)

func plant(pressure: Vector3) -> void:
	if last.is_equal_approx(pressure): return
	last=pressure
	for i in joints.size():
		var station:=i%3
		var side:=-1. if i<3 else 1.
		var load:=pressure[station]
		var lateral:=Vector3(.020,.029,.017)[station]+Vector3(.075,.106,.087)[station]*load
		var depth:=Vector3(-.021,.006,.038)[station]*load
		var offset:=Vector3(side*lateral, .003-.016*load, depth)
		rig.set_bone_pose_position(joints[i],body_bind*offset)
