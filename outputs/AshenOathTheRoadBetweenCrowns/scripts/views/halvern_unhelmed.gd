extends MeshInstance3D
## The named ward captain wears one instance of the original M04 plate.
## His helmet on the floor, other gravebound actors and the boss stay independent.

const FACE := "res://assets/characters/halvern_unhelmed/halverns_face_and_coat.res"
const LIDS := "res://assets/characters/halvern_unhelmed/halverns_eyelids.res"
const UNHELMED := "res://assets/characters/len_empty_watch_plate.res"
const ITEM := &"HalvernAtTheDoorway"
const STASH := &"halvern_unhelmed_appearance"

var actor: Node3D
var plate: MeshInstance3D
var rig: Skeleton3D
var original: Mesh
var stripped: ArrayMesh
var old_overrides: Array[Material]=[]
var pins := {}
var recipe := {}
var tracking := false
var retired := false
var lids: MeshInstance3D
var closure := 0.0

static func install(person: Node3D) -> Node:
	if not is_instance_valid(person) or person.is_queued_for_deletion() or person.get("interaction_id")!="halvern": return null
	var cached := person.get_meta(STASH) as WeakRef if person.has_meta(STASH) else null
	var existing = cached.get_ref() if cached!=null else null
	if is_instance_valid(existing) and not existing.retired: return existing
	var native := person.find_child("M04_FittedArmourAssembly",true,false) as MeshInstance3D
	if native==null or native.mesh==null or native.skin==null or native.mesh.get_surface_count()!=2: return null
	var bones := native.get_node_or_null(native.skeleton) as Skeleton3D
	if bones==null or not ResourceLoader.exists(FACE,"ArrayMesh") or not ResourceLoader.exists(UNHELMED,"ArrayMesh"): return null
	var cut := load(FACE) as ArrayMesh
	var shell := load(UNHELMED) as ArrayMesh
	if cut==null or shell==null or shell.get_surface_count()!=2 or not cut.has_meta("anatomy"): return null
	var view := new()
	view.name=ITEM
	view.actor=person
	view.plate=native
	view.rig=bones
	view.original=native.mesh
	view.stripped=shell
	if not view._bind(cut.get_meta("anatomy")):
		view.free()
		return null
	view.mesh=cut
	view.skin=native.skin
	view.layers=native.layers
	view.cast_shadow=native.cast_shadow
	view.lod_bias=native.lod_bias
	view.visibility_range_begin=native.visibility_range_begin
	view.visibility_range_end=native.visibility_range_end
	view.visibility_range_begin_margin=native.visibility_range_begin_margin
	view.visibility_range_end_margin=native.visibility_range_end_margin
	view.visibility_range_fade_mode=native.visibility_range_fade_mode
	var bounds:=native.custom_aabb if native.custom_aabb.has_volume() else native.get_aabb()
	view.custom_aabb=bounds.merge(cut.get_aabb())
	var iron:=native.get_active_material(0)
	var linen:=native.get_active_material(1)
	for i in native.mesh.get_surface_count(): view.old_overrides.append(native.get_surface_override_material(i))
	# The cut has matching original slots and LODs. Only this MeshInstance's
	# resource reference changes; its live iron and funerary linen are retained.
	native.mesh=shell
	native.set_surface_override_material(0,iron)
	native.set_surface_override_material(1,linen)
	native.add_child(view)
	view.skeleton=view.get_path_to(bones)
	view._fit_lids(cut)
	for key: String in view.recipe:
		var pin:=Marker3D.new()
		pin.name=key
		view.add_child(pin)
		view.pins[key]=pin
	person.set_meta(STASH,weakref(view))
	return view

func _fit_lids(head: ArrayMesh) -> void:
	var slot:=head.surface_find_by_name("Face and neck")
	if slot<0 or not ResourceLoader.exists(LIDS,"ArrayMesh"): return
	var folds:=load(LIDS) as ArrayMesh
	if folds==null or folds.get_blend_shape_count()!=2: return
	lids=MeshInstance3D.new()
	lids.name="HalvernUpperLids"
	lids.mesh=folds
	lids.skin=skin
	lids.layers=layers
	lids.cast_shadow=cast_shadow
	lids.lod_bias=lod_bias
	lids.visibility_range_begin=visibility_range_begin
	lids.visibility_range_end=visibility_range_end
	lids.visibility_range_begin_margin=visibility_range_begin_margin
	lids.visibility_range_end_margin=visibility_range_end_margin
	lids.visibility_range_fade_mode=visibility_range_fade_mode
	lids.custom_aabb=custom_aabb
	var lid_skin:=head.surface_get_material(slot).duplicate(false) as StandardMaterial3D
	lid_skin.normal_enabled=false
	lids.set_surface_override_material(0,lid_skin)
	add_child(lids)
	lids.skeleton=lids.get_path_to(rig)

static func set_eyes_at_rest(person: Node3D, amount: float) -> void:
	if not is_instance_valid(person) or not person.has_meta(STASH): return
	var ref:=person.get_meta(STASH) as WeakRef
	var view=ref.get_ref() if ref!=null else null
	if not is_instance_valid(view) or view.retired or not is_instance_valid(view.lids): return
	var close:=clampf(amount,0.,1.)
	if is_equal_approx(close,view.closure): return
	view.closure=close
	view.lids.set_blend_shape_value(0,1.-absf(2.*close-1.))
	view.lids.set_blend_shape_value(1,maxf(0.,2.*close-1.))

func _bind(data: Dictionary) -> bool:
	var slots: Dictionary={}
	for i in plate.skin.get_bind_count():
		var joint:=plate.skin.get_bind_name(i)
		if joint==&"" and plate.skin.get_bind_bone(i)>=0: joint=rig.get_bone_name(plate.skin.get_bind_bone(i))
		slots[str(joint)]=i
	for key: String in data:
		var mark: Dictionary=data[key]
		var samples: Array[Dictionary]=[]
		for row: Array in mark.samples:
			var joint:=rig.find_bone(row[0])
			if joint<0 or not slots.has(str(row[0])): return false
			var bind:=plate.skin.get_bind_pose(slots[str(row[0])])
			samples.append({"joint":joint,"weight":float(row[1]),"p":bind*Vector3(row[2]),
					"n":bind.basis.inverse().transposed()*Vector3(mark.normal)})
		if samples.is_empty(): return false
		recipe[key]=samples
	return recipe.has("HalvernEyes") and recipe.has("HalvernNeckMark")

static func marker(person: Node3D, key: StringName) -> Marker3D:
	if not is_instance_valid(person) or not person.is_inside_tree(): return null
	var ref:=person.get_meta(STASH) as WeakRef if person.has_meta(STASH) else null
	var view=ref.get_ref() if ref!=null else null
	if not is_instance_valid(view) or view.retired or not view.is_visible_in_tree() or view.layers==0 or not view.pins.has(str(key)): return null
	view.tracking=true
	view._watch()
	view._follow()
	return view.pins[str(key)] as Marker3D

func _watch() -> void:
	if not is_instance_valid(rig): return
	if tracking and is_visible_in_tree() and not retired:
		if not rig.skeleton_updated.is_connected(_follow): rig.skeleton_updated.connect(_follow)
	elif rig.skeleton_updated.is_connected(_follow): rig.skeleton_updated.disconnect(_follow)

func _follow() -> void:
	if retired or not is_inside_tree() or not is_instance_valid(rig): return
	var transforms := {}
	for key: String in recipe:
		var p:=Vector3.ZERO
		var n:=Vector3.ZERO
		for entry: Dictionary in recipe[key]:
			var joint:=int(entry.joint)
			if not transforms.has(joint): transforms[joint]=rig.get_bone_global_pose(joint)
			var pose: Transform3D=transforms[joint]
			p+=(pose*Vector3(entry.p))*float(entry.weight)
			n+=(pose.basis.inverse().transposed()*Vector3(entry.n))*float(entry.weight)
		var normal: Vector3=(rig.global_basis.inverse().transposed()*n).normalized()
		if normal.is_zero_approx(): continue
		var up:=Vector3.UP if absf(normal.dot(Vector3.UP))<.98 else rig.global_basis.x.normalized()
		(pins[key] as Marker3D).global_transform=Transform3D(Basis.looking_at(-normal,up),rig.to_global(p))

func _notification(what: int) -> void:
	if what==NOTIFICATION_VISIBILITY_CHANGED and is_inside_tree(): _watch()

func retire() -> void:
	if retired: return
	retired=true
	hide()
	_watch()
	if is_instance_valid(plate) and not plate.is_queued_for_deletion() and plate.mesh==stripped:
		plate.mesh=original
		for i in old_overrides.size(): plate.set_surface_override_material(i,old_overrides[i])
	if is_instance_valid(actor):
		var ref:=actor.get_meta(STASH) as WeakRef if actor.has_meta(STASH) else null
		if ref!=null and ref.get_ref()==self: actor.remove_meta(STASH)
	queue_free()
