extends Node3D
## Three stones already in the bank. Once the native shovel dislodges one it
## comes to rest in the silt and remains there for this visit.
const ART := "res://assets/characters/silt_maw/sluice_sortings.scn"
const STATION := "design_ecology:silt_maw"
const ENDPOINT := [Vector2(.32,.09), Vector2(.25,-.077), Vector2(.365,-.021)]
const DURATION := [.78, .66, .89]
const RELEASE_PHASE := .46

var controller: Node
var game: Node
var site: Area3D
var rig: Skeleton3D
var art: Node3D
var skin: MeshInstance3D
var contact_binds: Array = []
var rocks: Array[MeshInstance3D] = []
var starts := PackedVector2Array()
var heights := PackedByteArray()
var grid_origin := Vector2.ZERO
var grid_size := Vector2i.ZERO
var grid_step := 0.
var bed_height_scale := 1.
var previous_phase := -1.
var latest := 0
var moving := false
var elapsed := 0.

static func install(area: Area3D, driver: Node, host: Node) -> void:
	if area.get("interaction_id") != STATION or host.current_zone_id != "old_mill": return
	if area.has_node(^"SluiceSortingBank") or not ResourceLoader.exists(ART, "PackedScene"): return
	var skeleton := driver.get_skeleton() as Skeleton3D
	if skeleton == null: return
	var body := skeleton.get_node_or_null(^"M09_RuntimeAssembly") as MeshInstance3D
	if body == null or body.skin == null or body.get_node_or_null(body.skeleton) != skeleton: return
	var packed := load(ART) as PackedScene
	if packed == null: return
	var view := new()
	view.name = "SluiceSortingBank"
	view.game = host
	view.site = area
	view.rig = skeleton
	view.controller = driver
	view.art = packed.instantiate() as Node3D
	area.add_child(view)
	view.add_child(view.art)
	view._place(body)

func _place(body: MeshInstance3D) -> void:
	for bindings: Dictionary in art.get_meta("contacts"):
		var contact := {}
		for bone: StringName in bindings:
			var joint := rig.find_bone(bone)
			if joint < 0:
				queue_free()
				return
			contact[joint] = bindings[bone]
		contact_binds.append(contact)
	var first := _lip(0, true)
	# The bank lies on the original Old Mill ground. Its axes follow the
	# prepared body's native +X jaw plate, irrespective of this actor's yaw.
	var jaw := rig.find_bone(&"Jaw")
	var slot := -1
	for i in body.skin.get_bind_count():
		if body.skin.get_bind_name(i) == &"Jaw" or (body.skin.get_bind_name(i) == &"" and body.skin.get_bind_bone(i) == jaw):
			slot = i
			break
	if jaw < 0 or slot < 0:
		queue_free()
		return
	var mapping := rig.global_transform * rig.get_bone_global_rest(jaw) * body.skin.get_bind_pose(slot)
	var outward := mapping.basis.x.slide(Vector3.UP).normalized()
	var forward := outward.cross(Vector3.UP).normalized()
	global_transform = Transform3D(Basis(outward,Vector3.UP,forward), Vector3(first.x,site.global_position.y+.001,first.z))
	grid_origin = art.get_meta("bank_origin")
	grid_step = art.get_meta("bank_step")
	grid_size = art.get_meta("bank_size")
	heights = art.get_meta("bank_heights_mm")
	skin = art.get_node(^"PlateSilt") as MeshInstance3D
	skin.reparent(body,false)
	skin.transform = Transform3D.IDENTITY
	skin.skin = body.skin
	skin.skeleton = skin.get_path_to(rig)
	skin.layers = body.layers
	skin.lod_bias = body.lod_bias
	skin.custom_aabb = body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	skin.visibility_range_end = minf(body.visibility_range_end,12.) if body.visibility_range_end>0. else 12.
	skin.visibility_range_end_margin = minf(1.,skin.visibility_range_end*.1)
	skin.visibility_range_fade_mode = body.visibility_range_fade_mode
	for i in ENDPOINT.size():
		var rock := art.get_node("NosedStone" + str(i+1)) as MeshInstance3D
		rock.visibility_range_end = 12.
		rocks.append(rock)
		var near_lip := to_local(_lip(i, true))
		starts.append(Vector2(near_lip.x+.009,near_lip.z))
	# Seat the lip of the packed silt beneath the native skin. Both the
	# visible bank and the rolling surfaces use the same vertical fit.
	var bank := art.get_node(^"SedimentFan") as MeshInstance3D
	var radius: Vector3 = rocks[0].get_meta("radii")
	var touch_height := first.y - global_position.y - radius.y*1.65
	bed_height_scale = clampf(touch_height / maxf(.012,_height_at(starts[0])), .55, 2.8)
	bank.scale.y = bed_height_scale
	for i in rocks.size(): _roll(i, 0.)
	var notifier := VisibleOnScreenNotifier3D.new()
	notifier.aabb = AABB(Vector3(-.55,-.04,-.48),Vector3(1.24,.52,.98))
	add_child(notifier)
	notifier.screen_entered.connect(_visible.bind(true))
	notifier.screen_exited.connect(_visible.bind(false))
	set_process(notifier.is_on_screen())
	if _reduced(): _settle_bank()

func _lip(i: int, rest: bool) -> Vector3:
	var point := Vector3.ZERO
	var bind: Dictionary = contact_binds[i]
	for joint: int in bind:
		var pose := rig.get_bone_global_rest(joint) if rest else rig.get_bone_global_pose(joint)
		point += (pose * Vector3(bind[joint].point)) * float(bind[joint].weight)
	return rig.to_global(point)

func _visible(value: bool) -> void:
	if not value:
		previous_phase = -1.
		if moving: _arrive()
	set_process(value and latest < rocks.size())

func _reduced() -> bool:
	var settings: Node = game.input_router.settings_manager
	return settings != null and bool(settings.settings.get("reduced_motion",false))

func _process(delta: float) -> void:
	if not is_instance_valid(controller) or not is_instance_valid(rig) or not is_instance_valid(game.player): return
	if _reduced():
		_settle_bank()
		return
	if controller.distance_suspended or controller.dead or controller.action_active or controller.story_dialogue_active or game.zone_transition_pending or not game.player.can_control or game.player.global_position.distance_squared_to(global_position)>49.:
		previous_phase = -1.
		if moving: _arrive()
		return
	if moving:
		elapsed += delta
		if elapsed >= float(DURATION[latest]): _arrive()
		else: _roll(latest,elapsed/float(DURATION[latest]))
		return
	var sample: Dictionary = controller.observation_motion_sample()
	if str(sample.get("clip","")).get_file().to_lower() != "feed":
		previous_phase = -1.
		return
	var phase := float(sample.phase)
	# The artist's native Feed opens Jaw about its X axis, peaking at .50.
	# No unseen animation jump may eject a stone at an unrelated pose.
	if previous_phase >= 0. and previous_phase < RELEASE_PHASE and phase >= RELEASE_PHASE and phase < .65:
		var mouth := to_local(_lip(latest, false))
		var projected := Vector2(mouth.x, mouth.z)
		if projected.distance_squared_to(starts[latest]) <= .013:
			moving = true
			elapsed = 0.
	previous_phase = phase

func _arrive() -> void:
	_roll(latest,1.)
	moving = false
	latest += 1
	if latest >= rocks.size(): set_process(false)

func _settle_bank() -> void:
	while latest < rocks.size(): _arrive()
	set_process(false)

func _roll(i: int, t: float) -> void:
	var rock := rocks[i]
	var size: Vector3 = rock.get_meta("radii")
	var bend := .012 * sin(PI*t) * (1. if i%2==0 else -1.)
	var progress := 1. - pow(1.-t,2.15)
	var p := starts[i].lerp(ENDPOINT[i],progress) + Vector2(0.,bend)
	var along := starts[i].direction_to(ENDPOINT[i])
	var axis := Vector3(along.y,0.,-along.x)
	var radians := starts[i].distance_to(ENDPOINT[i])*progress / maxf(.016,(size.x+size.y)*.5)
	rock.basis = Basis(axis,radians)
	var half_height := Vector3(size.x*rock.basis.x.y,size.y*rock.basis.y.y,size.z*rock.basis.z.y).length()
	var rattle := .005 * absf(sin(progress*TAU*1.4))*(1.-progress)
	rock.position = Vector3(p.x,_height_at(p)+half_height*.92+rattle,p.y)

func _height_at(p: Vector2) -> float:
	var uv := (p-grid_origin)/grid_step
	var pos := Vector2i(floori(uv.x), floori(uv.y))
	if pos.x<0 or pos.y<0 or pos.x+1>=grid_size.x or pos.y+1>=grid_size.y: return 0.
	var rel := uv-Vector2(pos)
	var i := pos.y*grid_size.x+pos.x
	var a := lerpf(heights[i],heights[i+1],rel.x)
	var b := lerpf(heights[i+grid_size.x],heights[i+grid_size.x+1],rel.x)
	return lerpf(a,b,rel.y)*.001*bed_height_scale

func _exit_tree() -> void:
	if is_instance_valid(skin): skin.queue_free()
