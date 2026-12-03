extends Node3D
## Nessa's own freckled face. The extra colour belongs to proximity to her
## working kitchen; it never follows her to a different street or region.

const ART := "res://assets/characters/nessas_bakery_complexion.res"
const HEADS := &"nessa_bakehouse_portraits"
const HEARTHS := &"nessa_working_kitchen"
const HOLDER := ^"NessasBakeryComplexion"
var finish: StandardMaterial3D
var hearth: Node3D
var coverage: Image
var mask: ImageTexture
var last_level := 0

static func attach(owner: Node3D) -> void:
	var body := owner.find_child("C11_MotionFittedAssembly",true,false) as MeshInstance3D
	if body == null or body.mesh == null or body.has_node(HOLDER): return
	var skin := body.get_active_material(0) as StandardMaterial3D
	if skin == null or skin.albedo_texture == null or not ResourceLoader.exists(ART): return
	var authored := load(ART) as StandardMaterial3D
	if authored == null or skin.albedo_texture.resource_path != str(authored.get_meta("source_atlas", "")): return
	var portrait := new()
	portrait.name = "NessasBakeryComplexion"
	portrait.finish = authored.duplicate(false) as StandardMaterial3D
	body.set_surface_override_material(0,portrait.finish)
	body.add_child(portrait)

static func mark_counter(pot: Node3D) -> void:
	pot.add_to_group(HEARTHS)
	if pot.is_inside_tree():
		_introduce(pot)
	else:
		pot.tree_entered.connect(_introduce.bind(pot),CONNECT_ONE_SHOT)

static func _introduce(pot: Node3D) -> void:
	for portrait in pot.get_tree().get_nodes_in_group(HEADS):
		portrait.bind_counter(pot)

func _enter_tree() -> void:
	add_to_group(HEADS)
	for pot in get_tree().get_nodes_in_group(HEARTHS):
		bind_counter(pot as Node3D)

func bind_counter(pot: Node3D) -> void:
	if not is_instance_valid(pot) or not pot.is_inside_tree() or hearth == pot: return
	# GreyfenVillageDetails parents the actual pot. A prebuilt copy of the
	# sector can coexist with the visible one during a regional transition.
	var sector := pot.get_parent().get_parent()
	if not sector.is_ancestor_of(self): return
	hearth = pot
	hearth.tree_exiting.connect(_leave_counter,CONNECT_ONE_SHOT)
	set_notify_transform(true)
	_update_heat()

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED and is_instance_valid(hearth) and is_inside_tree():
		_update_heat()

func _update_heat() -> void:
	var gap := global_position - hearth.global_position
	var distance := Vector2(gap.x,gap.z).length()
	var level := roundi(48.0 * (1.0 - smoothstep(1.45,3.10,distance)))
	if level == last_level: return
	if mask == null:
		coverage = Image.create(1,1,false,Image.FORMAT_L8)
		mask = ImageTexture.create_from_image(coverage)
		finish.detail_mask = mask
	last_level = level
	var weight := float(level)/48.0
	coverage.fill(Color(weight,weight,weight))
	mask.update(coverage)
	finish.detail_enabled = level > 0

func _leave_counter() -> void:
	set_notify_transform(false)
	hearth = null
	last_level = 0
	finish.detail_enabled = false

func _exit_tree() -> void:
	if is_instance_valid(hearth) and hearth.tree_exiting.is_connected(_leave_counter):
		hearth.tree_exiting.disconnect(_leave_counter)
	_leave_counter()
