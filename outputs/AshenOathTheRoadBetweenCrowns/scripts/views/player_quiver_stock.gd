extends MultiMeshInstance3D
## The opening road shows six good shafts and the two worn ones Kael saves.
## Each visible shaft belongs to inventory. The nocked arrow belongs in his hand.
const Ammo = preload("res://scripts/models/ammo_loadout_model.gd")
const ArrowVisual = preload("res://scripts/arrow_visual.gd")

# X/Z positions measured at the rolled leather mouth, with the depth of each
# point in the rounded toe. The shafts spread slightly above the bindings.
# Narrow the case and the seat spacing together. The shafts and feathers
# keep their full size when the same arrow transfers to the drawing hand.
const CASE_SCALE := Vector3(.75, 1., .75)
const SEATS := [
	Vector3(-.050,-.265,.004), Vector3(.049,-.252,-.023),
	Vector3(.020,-.267,.041), Vector3(-.026,-.252,-.043),
	Vector3(.051,-.263,.019), Vector3(-.027,-.259,.043),
	Vector3(.013,-.248,-.048), Vector3(.002,-.268,.000)]
const VANE_TURNS := [11.,52.,94.,29.,77.,5.,102.,61.]
const MOUTH_HEIGHT := .30

var inventory: Node
var nocked_family := ""
var carrier: CharacterBody3D
var resting_stock: Array[Transform3D] = []
var sampled := false
var previous_velocity := Vector3.ZERO
var previous_height := 0.
var lean := Vector2.ZERO
var lean_velocity := Vector2.ZERO

func fit(model: Node3D, traveller: CharacterBody3D = null) -> void:
	carrier = traveller
	set_physics_process(false)
	resting_stock.clear()
	var shaft := ArrowVisual.shaft_mesh(model)
	if shaft==null or not shaft.mesh is ArrayMesh: return
	var source := shaft.mesh as ArrayMesh
	var bounds := source.get_aabb()
	if bounds.size.y<=0.: return
	var stock := load(ArrowVisual.ROAD_FLIGHTS) as ArrayMesh if ResourceLoader.exists(ArrowVisual.ROAD_FLIGHTS,"ArrayMesh") else null
	if stock==null:
		stock=source.duplicate(false) as ArrayMesh
		var feather:=stock.surface_get_material(ArrowVisual.FLIGHTS).duplicate(false) as StandardMaterial3D
		feather.albedo_color=Color.WHITE
		feather.vertex_color_use_as_albedo=true
		stock.surface_set_material(ArrowVisual.FLIGHTS,feather)
	var group:=MultiMesh.new()
	group.transform_format=MultiMesh.TRANSFORM_3D
	group.use_colors=true
	group.use_custom_data=true
	group.mesh=stock
	group.instance_count=SEATS.size()
	var size_ratio:=ArrowVisual.LENGTH/bounds.size.y
	for i in SEATS.size():
		var seat: Vector3 = SEATS[i] * CASE_SCALE
		var rise:=Vector3(seat.x*.93,1.,seat.z*.88).normalized()
		var right:=Vector3.RIGHT.rotated(Vector3.UP,deg_to_rad(VANE_TURNS[i])).slide(rise).normalized()
		var axes:=Basis(right,-rise,right.cross(-rise)).scaled(Vector3.ONE*size_ratio)
		var tip:=Vector3(seat.x,MOUTH_HEIGHT,seat.z)+rise*((seat.y-MOUTH_HEIGHT)/rise.y)
		var resting := Transform3D(axes,tip-axes*Vector3(0,bounds.end.y,0))
		resting_stock.append(resting)
		group.set_instance_transform(i,resting)
	group.visible_instance_count=0
	multimesh=group

func observe(value: Node) -> void:
	if inventory!=value:
		if is_instance_valid(inventory) and inventory.changed.is_connected(_refresh):
			inventory.changed.disconnect(_refresh)
		inventory=value
		if inventory!=null: inventory.changed.connect(_refresh)
	_refresh()

func show_arrow_in_hand(family: String) -> void:
	if nocked_family==family: return
	nocked_family=family
	_refresh()

func _refresh() -> void:
	if multimesh==null: return
	var filled:=0
	if is_instance_valid(inventory):
		# Give every carried family a visible seat before adding additional
		# shafts. Training arrows come from the range's own supply.
		for layer in SEATS.size():
			for family in Ammo.FAMILY_IDS:
				var available:=Ammo.quantity(inventory.items.get(family,0))-int(family==nocked_family)
				if available<=layer: continue
				var wear:=ArrowVisual.reserve_wear(family,layer+1)
				multimesh.set_instance_color(filled,ArrowVisual.flight_color(family).srgb_to_linear())
				multimesh.set_instance_custom_data(filled,Color(wear,0,0,0))
				filled+=1
				if filled==SEATS.size(): break
			if filled==SEATS.size(): break
	multimesh.visible_instance_count=filled
	if filled == 0: _seat_stock()
	set_physics_process(filled > 0 and is_instance_valid(carrier))

func _physics_process(delta: float) -> void:
	var input: Node = carrier.get("input_source")
	var settings: Node = input.get("settings_manager") if input != null else null
	if not is_visible_in_tree() or layers == 0 or not carrier.can_control or delta <= 0. or delta > .10 or (settings != null and settings.settings.get("reduced_motion",false)):
		_seat_stock()
		return
	var velocity := carrier.get_real_velocity().slide(Vector3.UP)
	var shoulder_height := global_position.y - carrier.global_position.y
	var impetus := Vector2.ZERO
	if sampled:
		# The rolled mouth rides the upper spine. A step lifts it before the
		# loose ends catch up. Braking shifts the bundle toward Kael's shoulder.
		var acceleration := global_basis.orthonormalized().inverse()*((velocity-previous_velocity)/delta)
		var step := clampf((shoulder_height-previous_height)/delta,-1.3,1.3)*smoothstep(.2,2.3,velocity.length())
		impetus = Vector2(-acceleration.x*.0011+.024*step,-acceleration.z*.0017+.013*step)
		impetus = impetus.limit_length(.068)
	previous_height = shoulder_height
	previous_velocity = velocity
	sampled = true
	if impetus.is_zero_approx() and lean == Vector2.ZERO: return
	var steps := maxi(1,ceili(delta/.012))
	var dt := delta/steps
	for i in steps:
		lean_velocity += ((impetus-lean)*215.-lean_velocity*15.)*dt
		lean += lean_velocity*dt
	if impetus.length_squared() < .00000004 and lean.length_squared() < .00000004 and lean_velocity.length_squared() < .000004:
		_seat_stock()
		return
	for i in multimesh.visible_instance_count:
		var seat: Vector3 = SEATS[i] * CASE_SCALE
		var rim := Vector3(seat.x,MOUTH_HEIGHT,seat.z)
		var looseness := (.76 + 2.*(seat.z+.05) + float(i%3)*.07) * CASE_SCALE.x
		var tilt := Basis(Vector3.BACK,-lean.x*looseness)*Basis(Vector3.RIGHT,lean.y*looseness)
		var rest := resting_stock[i]
		multimesh.set_instance_transform(i,Transform3D(tilt*rest.basis,rim+tilt*(rest.origin-rim)))

func _seat_stock() -> void:
	sampled = false
	if lean == Vector2.ZERO and lean_velocity == Vector2.ZERO: return
	lean = Vector2.ZERO
	lean_velocity = Vector2.ZERO
	for i in resting_stock.size():
		multimesh.set_instance_transform(i,resting_stock[i])
