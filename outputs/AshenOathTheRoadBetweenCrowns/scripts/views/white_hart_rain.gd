extends Node3D
## Rain belongs to the peaceful, independently instanced glade witness.
const ART := "res://assets/characters/white_hart_rain.res"
const RAIN := ^"WhiteHartRain"
const END_OF_FALL := .54

class SurfacePin:
	extends Marker3D
	var rig: Skeleton3D
	var joint := -1
	var in_bone := Vector3.ZERO
	var normal_in_bone := Vector3.ZERO

	func current() -> Transform3D:
		if not is_inside_tree() or not is_instance_valid(rig) or not rig.is_inside_tree():
			return Transform3D(Basis.IDENTITY,Vector3.INF)
		var bone := rig.global_transform * rig.get_bone_global_pose(joint)
		var normal := (bone.basis.inverse().transposed()*normal_in_bone).normalized()
		var up := Vector3.UP if absf(normal.y)<.97 else Vector3.BACK
		return Transform3D(Basis.looking_at(-normal,up),bone*in_bone)

var witness: Node3D
var rack: MeshInstance3D
var rig: Skeleton3D
var socket: BoneAttachment3D
var tine: SurfacePin
var muzzle: SurfacePin
var bead: MeshInstance3D
var water: StandardMaterial3D
var clear_tint := Color.WHITE
var watching := false
var released := false
var falling := false
var external_clock := false
var fall_seconds := 0.
var from := Vector3.ZERO
var departure_velocity := Vector3.ZERO
var last_tip := Vector3.INF
var last_tick := 0


static func attach(display: Node3D) -> Node:
	if not is_instance_valid(display) or display.name!=&"WhiteHartWitnessDisplay" or display is CharacterBody3D or not display.get_meta("focal_creature",false): return null
	var installed := display.get_node_or_null(RAIN)
	if installed!=null: return installed
	var driver := display.find_child("HartWitnessAnimation",true,false)
	var antlers := display.find_child("Stag_Horns",true,false) as MeshInstance3D
	var body := display.find_child("Stag",true,false) as MeshInstance3D
	if driver==null or antlers==null or body==null or antlers.skin==null or body.skin==null: return null
	var skeleton := antlers.get_node_or_null(antlers.skeleton) as Skeleton3D
	if skeleton==null or body.get_node_or_null(body.skeleton)!=skeleton or skeleton.find_bone(&"Head")<0 or not ResourceLoader.exists(ART,"ArrayMesh"): return null
	var art := load(ART) as ArrayMesh
	if art==null or not art.has_meta("Tine") or not art.has_meta("Muzzle") or not art.has_meta("bead"): return null
	var rain := new()
	rain.name = "WhiteHartRain"
	rain.witness = display
	rain.rack = antlers
	rain.rig = skeleton
	rain.process_mode = Node.PROCESS_MODE_ALWAYS
	rain._mount(art)
	display.add_child(rain)
	return rain


func _mount(art: ArrayMesh) -> void:
	var film := MeshInstance3D.new()
	film.name = "RainCaughtOnTheTines"
	film.mesh = art
	film.skin = rack.skin
	film.layers = rack.layers
	film.lod_bias = rack.lod_bias
	film.custom_aabb = rack.custom_aabb if rack.custom_aabb.has_volume() else rack.get_aabb()
	film.visibility_range_begin = rack.visibility_range_begin
	film.visibility_range_end = rack.visibility_range_end
	film.visibility_range_end_margin = rack.visibility_range_end_margin
	film.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	film.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	rack.add_child(film)
	film.skeleton = film.get_path_to(rig)
	socket = BoneAttachment3D.new()
	socket.name = "HartRainHeadSocket"
	rig.add_child(socket)
	socket.bone_name = &"Head"
	socket.bone_idx = rig.find_bone(&"Head")
	tine = _pin(art,&"Tine")
	muzzle = _pin(art,&"Muzzle")
	bead = MeshInstance3D.new()
	bead.name = "SingleGladeRainDrop"
	bead.mesh = art.get_meta("bead") as ArrayMesh
	water = bead.mesh.surface_get_material(0).duplicate(false) as StandardMaterial3D
	clear_tint = water.albedo_color
	bead.set_surface_override_material(0,water)
	bead.layers = rack.layers
	bead.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	bead.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bead.hide()
	tine.add_child(bead)


func _pin(art: ArrayMesh, key: StringName) -> SurfacePin:
	var data: Dictionary = art.get_meta(key)
	var pin := SurfacePin.new()
	pin.name = "HartBrowTine" if key==&"Tine" else "HartMuzzle"
	pin.rig = rig
	pin.joint = socket.bone_idx
	pin.in_bone = data.bone_point
	pin.normal_in_bone = data.bone_normal
	var outward := pin.normal_in_bone.normalized()
	var up := Vector3.UP if absf(outward.y)<.97 else Vector3.BACK
	pin.transform = Transform3D(Basis.looking_at(-outward,up),pin.in_bone)
	socket.add_child(pin)
	return pin


func _ready() -> void:
	set_process(false)
	# Construction can happen before the sector is on the tree. Seat it
	# after the display's real ground placement and Head socket are live.
	call_deferred("_initial_bead")


func _initial_bead() -> void:
	if not watching and not released and _visible_rack(): _attached(false)


func _visible_rack() -> bool:
	return is_instance_valid(witness) and witness.is_inside_tree() and witness.is_visible_in_tree() and not witness.is_queued_for_deletion() and is_instance_valid(rack) and rack.is_visible_in_tree() and rack.layers!=0 and is_instance_valid(rig)


static func _local(display: Node3D):
	return display.get_node_or_null(RAIN) if is_instance_valid(display) else null


static func marker(display: Node3D, key: StringName) -> Marker3D:
	var rain = _local(display)
	if rain==null or not rain._visible_rack(): return null
	match key:
		&"Tine": return rain.tine
		&"Muzzle": return rain.muzzle
	return null


## Read current Head even from another skeleton modifier, ahead of attachment updates.
static func sample(mark: Marker3D) -> Transform3D:
	var pin := mark as SurfacePin
	return pin.current() if is_instance_valid(pin) else Transform3D(Basis.IDENTITY,Vector3.INF)


## Begin an explicitly selected showing. Repeated calls during the same
## showing don't put another drop back after the tine has shed it.
static func begin_turn(display: Node3D) -> void:
	var rain = _local(display)
	if rain!=null and not rain.watching and rain._visible_rack(): rain._begin()


func _begin() -> void:
	watching = true
	released = false
	falling = false
	external_clock = false
	fall_seconds = 0.
	departure_velocity = Vector3.ZERO
	last_tip = Vector3.INF
	last_tick = 0
	set_process(false)
	_attached(true)
	if not rig.skeleton_updated.is_connected(_follow): rig.skeleton_updated.connect(_follow)


func _attached(world_vertical: bool) -> void:
	var frame := tine.current()
	if not frame.origin.is_finite(): return
	bead.top_level = world_vertical
	water.albedo_color = clear_tint
	bead.global_transform = Transform3D(Basis.IDENTITY,frame.origin+frame.basis.z*.00015)
	bead.show()


func _follow() -> void:
	if not watching or released or not _visible_rack(): return
	var frame := tine.current()
	if not frame.origin.is_finite(): return
	var point := frame.origin+frame.basis.z*.00015
	var stamp := Time.get_ticks_usec()
	var seconds := float(stamp-last_tick)*.000001
	if last_tip.is_finite() and seconds>=.001 and seconds<=.25:
		departure_velocity = ((point-last_tip)/seconds).limit_length(.18)
	elif seconds>.25: departure_velocity = Vector3.ZERO
	if seconds>=.001:
		last_tip = point
		last_tick = stamp
	bead.global_transform = Transform3D(Basis.IDENTITY,point)


static func drop(display: Node3D, still: bool) -> void:
	var rain = _local(display)
	if rain==null or not rain._visible_rack(): return
	if not rain.watching: rain._begin()
	rain._release_drop(still)


func _release_drop(still: bool) -> void:
	if still:
		# A settings change during a viewing also selects the attached still.
		set_process(false)
		released = true
		falling = false
		_attached(false)
		return
	if released: return
	_follow()
	released = true
	falling = true
	bead.top_level = true
	from = bead.global_position
	fall_seconds = 0.
	external_clock = false
	set_process(true)


## Pass zero immediately after drop to take over the clock. With an external
## page clock, a held caption, paused delivery or hidden window also holds the fall.
static func advance_drop(display: Node3D, seconds_since_release: float) -> void:
	var rain = _local(display)
	if rain==null or not rain.falling or not is_finite(seconds_since_release): return
	rain.external_clock = true
	rain.set_process(false)
	rain._fall(maxf(rain.fall_seconds,seconds_since_release))


func _process(delta: float) -> void:
	if not _visible_rack():
		_end()
		return
	if falling and not external_clock: _fall(fall_seconds+minf(delta,.10))


func _fall(t: float) -> void:
	fall_seconds = clampf(t,0.,END_OF_FALL)
	if fall_seconds>=END_OF_FALL:
		falling = false
		bead.hide()
		set_process(false)
		return
	var seconds := fall_seconds
	var rounded := smoothstep(0.,.085,seconds)
	var fall := departure_velocity*(.14*(1.-exp(-seconds/.14))) + Vector3.DOWN*(4.905*seconds*seconds)
	# Preserve the centre while surface tension rounds the now-free bead.
	var shape := Vector3(1.+.06*rounded,1.-.19*rounded,1.+.06*rounded)
	bead.global_transform = Transform3D(Basis.IDENTITY.scaled(shape),from+fall+Vector3.DOWN*.0008*rounded)
	var tint := clear_tint
	tint.a *= 1.-smoothstep(.36,END_OF_FALL,seconds)
	water.albedo_color = tint


static func rest(display: Node3D) -> void:
	var rain = _local(display)
	if rain!=null: rain._end()


func _end() -> void:
	set_process(false)
	if is_instance_valid(rig) and rig.skeleton_updated.is_connected(_follow): rig.skeleton_updated.disconnect(_follow)
	if is_instance_valid(bead) and bead.is_inside_tree():
		if falling: bead.hide()
		elif bead.visible and _visible_rack(): _attached(false)
	watching = false
	falling = false
	external_clock = false


func _exit_tree() -> void:
	_end()
