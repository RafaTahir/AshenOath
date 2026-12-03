extends Node3D

## Inside the fold, with space between the sheep, Toma's doorway and the lower rail.
const EWE := "res://assets/narrative_props/greyfen/tomas_fold_ewe.tscn"
const PAIR := ^"TomasFoldSheep"
const NEAR := Vector3(9.12, 0.0, -9.42)
const FAR := Vector3(10.44, 0.0, -8.43)

var host: Node
var sight: VisibleOnScreenNotifier3D
var cast: Array[Node3D] = []
var heads: Array[Node3D] = []
var ears: Array[Node3D] = []
var due := false
var reduced := false
var clock := 0.
var sample_in := 0.
var call_time := -1.
var called := false
var jaw: Node3D

static func install(context: ZoneBuildContext) -> void:
	if context.zone_root.has_node(PAIR): return
	var group := new()
	group.name = "TomasFoldSheep"
	group.host = context.construction_host().coordinator
	group.position = NEAR
	context.zone_root.add_child(group)

func _ready() -> void:
	sight = VisibleOnScreenNotifier3D.new()
	sight.aabb = AABB(Vector3(-1.,0.,-1.), Vector3(3.5,1.3,3.))
	add_child(sight)
	sight.screen_entered.connect(_screen_changed)
	sight.screen_exited.connect(_screen_changed)
	_bind()
	_refresh()

func _enter_tree() -> void:
	# A cached Greyfen subtree can re-enter without a second _ready.
	if is_instance_valid(sight):
		_bind()
		_refresh()

func _bind() -> void:
	if not is_instance_valid(host): return
	if is_instance_valid(host.quests) and not host.quests.changed.is_connected(_refresh):
		host.quests.changed.connect(_refresh)
	if is_instance_valid(host.story_state) and not host.story_state.changed.is_connected(_refresh):
		host.story_state.changed.connect(_refresh)
	if is_instance_valid(host.settings) and not host.settings.changed.is_connected(_settings):
		host.settings.changed.connect(_settings)

func _exit_tree() -> void:
	if not is_instance_valid(host): return
	if is_instance_valid(host.quests) and host.quests.changed.is_connected(_refresh):
		host.quests.changed.disconnect(_refresh)
	if is_instance_valid(host.story_state) and host.story_state.changed.is_connected(_refresh):
		host.story_state.changed.disconnect(_refresh)
	if is_instance_valid(host.settings) and host.settings.changed.is_connected(_settings):
		host.settings.changed.disconnect(_settings)

func _refresh() -> void:
	if not is_instance_valid(host) or not is_instance_valid(host.quests) or not is_instance_valid(host.story_state): return
	var quests: Node = host.quests
	var state: Node = host.story_state
	var chapter: bool = quests.is_active("main_teeth_in_rain") or quests.is_active("side_black_dog")
	due = chapter and not quests.is_completed("side_black_dog") and not quests.is_completed("main_teeth_in_rain") \
		and state.get_flag("black_dog_fate","") == "" and state.get_flag("guardian_plan","") == "" \
		and state.get_flag("novel_done_loaded_ground",false) != true
	for sheep in cast: sheep.visible = due
	_settings(host.settings.settings if is_instance_valid(host.settings) else {})

func _settings(values: Dictionary) -> void:
	reduced = bool(values.get("reduced_motion",false))
	_screen_changed()

func _screen_changed() -> void:
	if not is_inside_tree() or not is_instance_valid(sight) or not sight.is_inside_tree(): return
	var watching := due and sight.is_on_screen()
	if watching and cast.is_empty(): _mount()
	if watching and not cast.is_empty(): _pose()
	set_process(watching and not reduced and not cast.is_empty())

func _mount() -> void:
	if not ResourceLoader.exists(EWE, "PackedScene"): return
	var sheep := load(EWE) as PackedScene
	if sheep == null: return
	for i in 2:
		var body := sheep.instantiate() as Node3D
		var head := body.get_node("ListeningHead") as Node3D
		add_child(body)
		body.position = Vector3.ZERO if i == 0 else FAR - NEAR
		body.rotation.y = deg_to_rad(-142. if i == 0 else -97.)
		if i == 1:
			body.scale = Vector3(.96,.93,.98)
			var fleece := body.get_node("FleeceAndFeet") as MeshInstance3D
			var heather := fleece.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
			heather.albedo_color = Color(.82,.80,.77)
			fleece.set_surface_override_material(0,heather)
		cast.append(body)
		heads.append(head)
		ears.append(head.get_node("EarLeft") as Node3D)
		ears.append(head.get_node("EarRight") as Node3D)
		if i == 0: jaw = head.get_node_or_null("LowerJaw") as Node3D

func hear_the_fence() -> bool:
	if not due or called or not is_inside_tree() or host.current_zone_id != "greyfen": return false
	if cast.is_empty(): _mount()
	if heads.size() != 2 or not is_instance_valid(jaw): return false
	var bleat := heads[0].get_node_or_null("Bleat") as AudioStreamPlayer3D
	if bleat == null or bleat.stream == null: return false
	if is_instance_valid(host.audio): bleat.bus = host.audio.cue_bus_name
	called = true
	var voice := create_tween()
	voice.tween_method(_call_at, 0., 1.60, 1.60)
	voice.parallel().tween_callback(_sound_from_the_fold.bind(bleat)).set_delay(.26)
	voice.tween_callback(_settle)
	return true

func _sound_from_the_fold(bleat: AudioStreamPlayer3D) -> void:
	if due and is_instance_valid(bleat) and is_inside_tree(): bleat.play()

func _call_at(t: float) -> void:
	call_time = t
	if due and is_inside_tree(): _pose()

func _settle() -> void:
	call_time = -1.
	if is_instance_valid(jaw): jaw.rotation.x = 0.
	if due and is_inside_tree(): _pose()

func _process(delta: float) -> void:
	clock = fmod(clock+delta, 1452.)
	sample_in -= delta
	if sample_in > 0.: return
	sample_in = .065
	_pose()

func _pose() -> void:
	for i in heads.size():
		# The stronger animal watches the low rail; the other dips its muzzle
		# and listens. Each ear can cock while the feet still carry full weight.
		var t := 0.0 if reduced else clock
		var rhythm := TAU*t/(12. if i == 0 else 11.)
		var listen := smoothstep(.27,.86,sin(rhythm + i*2.1))
		var dip := smoothstep(.12,.94,sin(rhythm*.75 + i*1.7))
		heads[i].rotation = Vector3(.085 + dip*(.18 if i == 0 else .29), lerpf(-.10,.27,listen), -.035*i)
		var flick := pow(maxf(0.,sin(TAU*t/(5.5 if i == 0 else 6.) + i*2.3)), 22.)
		ears[i*2].rotation = Vector3(-.06, -.12*listen, .09 + flick*.19)
		ears[i*2+1].rotation = Vector3(.04,.19*listen, -.13 + dip*.10)
		if call_time < 0.: continue
		var onset := 0. if i == 0 else .35
		var attention := smoothstep(onset, onset+.22, call_time)*(1.-smoothstep(1.13,1.57,call_time))
		if reduced: attention = .55
		heads[i].rotation.x -= (.19 if i == 0 else .09)*attention
		ears[i*2].rotation.y += (.26 if i == 0 else -.20)*attention
		ears[i*2+1].rotation.y -= .19*attention
		if i == 0 and is_instance_valid(jaw):
			var vowel := smoothstep(.20,.38,call_time)*(1.-smoothstep(.94,1.13,call_time))
			var tremble := 1.-.09*pow(sin(PI*7.*call_time),2.)
			jaw.rotation.x = .14 if reduced else .31*vowel*tremble
