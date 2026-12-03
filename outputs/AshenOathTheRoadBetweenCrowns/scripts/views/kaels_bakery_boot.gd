extends Node3D
## Temporary detail for Nessa's actual Greyfen kitchen visit. The heel follows
## the existing P01 leather. The mark stays on the ground that took its weight.
const ART := "res://assets/characters/kaels_bakery_boot.res"
const Cast = preload("res://scripts/story_cast_profile.gd")
const Floor = preload("res://scripts/spatial_surface_contract.gd")
const LABEL := &"KaelsBootAtTheBakery"

var game: Node
var zone: Node3D
var customer: CharacterBody3D
var baker: Node3D
var kitchen: Node3D
var body: MeshInstance3D
var rig: Skeleton3D
var artwork: ArrayMesh
var dirt: MeshInstance3D
var heel: Marker3D
var transfer: Marker3D
var foot := -1
var inverse_foot := Transform3D.IDENTITY
var samples: Array[Dictionary] = []
var retired := false


static func kitchen_for(host: Node, nessa: Node3D) -> Node3D:
	if not is_instance_valid(host) or host.current_zone_id!="greyfen" or not is_instance_valid(host.zone_root) or not is_instance_valid(nessa): return null
	var sector := host.zone_root as Node3D
	if nessa!=Cast.registered_actor(sector,"saga_nessa") or not nessa.is_visible_in_tree() or not nessa.is_interaction_enabled(): return null
	var details := sector.get_node_or_null(^"GreyfenVillageDetails")
	if details==null: return null
	var pot := details.props.get("kitchen_lid") as Node3D
	var kael := host.player as CharacterBody3D
	if pot==null or not pot.is_inside_tree() or not is_instance_valid(kael) or not kael.is_inside_tree(): return null
	# The baker also visits the lane, table and other regions. The floor in
	# this observation belongs to her actual kitchen counter.
	if nessa.global_position.distance_squared_to(pot.global_position)>4.41 or kael.global_position.distance_squared_to(pot.global_position)>11.22: return null
	if kael.global_position.distance_squared_to(nessa.global_position)>9. or host.zone_transition_pending: return null
	return pot

static func begin(host: Node, nessa: Node3D) -> Node:
	var pot := kitchen_for(host, nessa)
	if pot == null: return null
	var sector := host.zone_root as Node3D
	var kael := host.player as CharacterBody3D
	var existing = sector.get_node_or_null(NodePath(LABEL))
	if is_instance_valid(existing) and not existing.is_queued_for_deletion() and existing.customer==kael and existing.baker==nessa: return existing
	var driver: Node = kael.animation_driver
	if not is_instance_valid(driver) or not is_instance_valid(driver.character_root): return null
	var native := driver.character_root.find_child("P01_MotionFittedAssembly",true,false) as MeshInstance3D
	var skeleton := driver.get_skeleton() as Skeleton3D
	if native==null or native.skin==null or native.layers==0 or not native.is_visible_in_tree() or native.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: return null
	if skeleton==null or native.get_node_or_null(native.skeleton)!=skeleton or not ResourceLoader.exists(ART,"ArrayMesh"): return null
	var art := load(ART) as ArrayMesh
	if art==null or not art.has_meta("heel") or not art.has_meta("print"): return null
	var visit := new()
	visit.name=LABEL
	visit.game=host
	visit.zone=sector
	visit.customer=kael
	visit.baker=nessa
	visit.kitchen=pot
	visit.body=native
	visit.rig=skeleton
	visit.artwork=art
	if not visit._bind():
		visit.free()
		return null
	sector.add_child(visit)
	visit._dress()
	visit._place_print()
	if visit.transfer==null:
		# A turning dialogue pose can finish planting the foot on the next beat.
		visit.get_tree().create_timer(.22,true).timeout.connect(visit._place_print,CONNECT_ONE_SHOT)
	kael.tree_exiting.connect(visit.retire,CONNECT_ONE_SHOT)
	nessa.tree_exiting.connect(visit.retire,CONNECT_ONE_SHOT)
	return visit


func _bind() -> bool:
	foot=rig.find_bone(&"foot_r")
	if foot<0:return false
	var transforms:={}
	for i in body.skin.get_bind_count():
		var name_in_skin:=body.skin.get_bind_name(i)
		if name_in_skin==&"" and body.skin.get_bind_bone(i)>=0: name_in_skin=rig.get_bone_name(body.skin.get_bind_bone(i))
		transforms[name_in_skin]=body.skin.get_bind_pose(i)
	if not transforms.has(&"foot_r"):return false
	inverse_foot=transforms[&"foot_r"]
	for row:Dictionary in artwork.get_meta("heel").samples:
		var joint:=rig.find_bone(row.bone)
		if joint<0 or not transforms.has(row.bone): return false
		var bind:Transform3D=transforms[row.bone]
		samples.append({"joint":joint,"weight":float(row.weight),"point":bind*Vector3(row.point),
			"normal":bind.basis.inverse().transposed()*Vector3(row.normal)})
	return not samples.is_empty()


func _dress() -> void:
	dirt=MeshInstance3D.new()
	dirt.name="WetClayOnKaelsRightHeel"
	dirt.mesh=artwork
	dirt.skin=body.skin
	dirt.layers=body.layers
	dirt.lod_bias=body.lod_bias
	dirt.custom_aabb=body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	dirt.visibility_range_begin=body.visibility_range_begin
	dirt.visibility_range_end=body.visibility_range_end
	dirt.visibility_range_end_margin=body.visibility_range_end_margin
	dirt.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dirt.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	body.add_child(dirt)
	dirt.skeleton=dirt.get_path_to(rig)
	heel=Marker3D.new()
	heel.name="KaelsMuddyHeel"
	add_child(heel)
	_follow()
	rig.skeleton_updated.connect(_follow)


func _present() -> bool:
	return not retired and is_instance_valid(game) and game.current_zone_id=="greyfen" and game.zone_root==zone and game.player==customer and not game.zone_transition_pending and is_instance_valid(customer) and customer.is_inside_tree() and is_instance_valid(baker) and baker.is_visible_in_tree() and is_instance_valid(kitchen) and kitchen.is_inside_tree() and customer.global_position.distance_squared_to(kitchen.global_position)<=11.22 and baker.global_position.distance_squared_to(kitchen.global_position)<=4.41


func _follow() -> void:
	if not _present():
		retire()
		return
	var point:=Vector3.ZERO
	var normal:=Vector3.ZERO
	var total:=0.
	for corner in samples:
		var frame:=rig.get_bone_global_pose(corner.joint)
		point+=(frame*Vector3(corner.point))*float(corner.weight)
		normal+=(frame.basis.inverse().transposed()*Vector3(corner.normal))*float(corner.weight)
		total+=float(corner.weight)
	var out:Vector3=(rig.global_basis.inverse().transposed()*normal).normalized()
	if total>0. and not out.is_zero_approx():
		heel.global_transform=Transform3D(Basis.looking_at(-out,Vector3.UP),rig.to_global(point/total))


func _support(at:Vector3) -> Dictionary:
	var world:=customer.get_world_3d()
	if world==null:return {}
	var hit:=Floor.support_hit(world.direct_space_state,at+Vector3.UP*.12,at-Vector3.UP*.17,[customer.get_rid()])
	if hit.is_empty() or not hit.collider is StaticBody3D or Vector3(hit.normal).y<.80: return {}
	return hit


func _place_print() -> void:
	if not _present() or is_instance_valid(transfer):return
	var last:=rig.global_transform*rig.get_bone_global_pose(foot)*inverse_foot
	var center:Vector3=last*Vector3(artwork.get_meta("foot"))
	var floor_hit:=_support(center)
	if floor_hit.is_empty(): return
	var seat:Vector3=floor_hit.position
	var normal:Vector3=floor_hit.normal
	# The heel has to be down. A raised shoe in a dialogue turn leaves no print.
	if absf((center-seat).dot(normal))>.052: return
	var fore:=last.basis.z.slide(normal).normalized()
	if fore.is_zero_approx() or last.basis.y.normalized().dot(normal)<.73: return
	var right:=normal.cross(fore).normalized()
	var size:=last.basis.get_scale().abs()
	var frame:=Transform3D(Basis(right*size.x,normal,fore*size.z),seat+normal*.0018)
	# Across a stepped sill, broken board, or gap the inked rectangle has
	# no one support plane. The still-useful heel remains available on its own.
	var corners:PackedVector3Array=artwork.get_meta("print_corners")
	for corner:Vector3 in corners:
		var test:=frame*corner
		var contact:=_support(test)
		if contact.is_empty() or Vector3(contact.normal).dot(normal)<.96 or absf((Vector3(contact.position)-seat).dot(normal))>.003: return
	var mark:=MeshInstance3D.new()
	mark.name="MudFromTheOuterHeel"
	mark.mesh=artwork.get_meta("print") as ArrayMesh
	mark.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mark.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	add_child(mark)
	mark.global_transform=frame
	transfer=Marker3D.new()
	transfer.name="TheHeelPrint"
	add_child(transfer)
	# +Z on this mark is the real floor normal, pointing into the room.
	transfer.global_transform=Transform3D(Basis.looking_at(-normal,fore),frame*Vector3(artwork.get_meta("print_mark")))


func marker(key:StringName) -> Marker3D:
	if not _present():return null
	if key==&"Print": return transfer if is_instance_valid(transfer) else null
	if key==&"Heel" and is_instance_valid(dirt) and dirt.is_visible_in_tree() and body.layers!=0 and body.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
		_follow()
		return heel
	return null


func retire() -> void:
	if retired:return
	retired=true
	hide()
	if is_inside_tree():name="RetiringBakeryBoot"
	_release_mesh()
	queue_free()


func _release_mesh() -> void:
	if is_instance_valid(rig) and rig.skeleton_updated.is_connected(_follow): rig.skeleton_updated.disconnect(_follow)
	if is_instance_valid(dirt):
		dirt.hide()
		if not dirt.is_queued_for_deletion():dirt.queue_free()
	dirt=null


func _exit_tree() -> void:
	retired=true
	_release_mesh()
