extends MultiMeshInstance3D
## The opening road shows six good shafts and the two worn ones Kael saves.
## Each visible shaft belongs to inventory. The nocked arrow belongs in his hand.
const Ammo = preload("res://scripts/models/ammo_loadout_model.gd")
const ArrowVisual = preload("res://scripts/arrow_visual.gd")

# X/Z positions measured at the rolled leather mouth, with the depth of each
# point in the rounded toe. The shafts spread slightly above the bindings.
const SEATS := [
	Vector3(-.050,-.265,.004), Vector3(.049,-.252,-.023),
	Vector3(.020,-.267,.041), Vector3(-.026,-.252,-.043),
	Vector3(.051,-.263,.019), Vector3(-.027,-.259,.043),
	Vector3(.013,-.248,-.048), Vector3(.002,-.268,.000)]
const VANE_TURNS := [11.,52.,94.,29.,77.,5.,102.,61.]
const MOUTH_HEIGHT := .30

var inventory: Node
var nocked_family := ""

func fit(model: Node3D) -> void:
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
		var seat:Vector3=SEATS[i]
		var rise:=Vector3(seat.x*.93,1.,seat.z*.88).normalized()
		var right:=Vector3.RIGHT.rotated(Vector3.UP,deg_to_rad(VANE_TURNS[i])).slide(rise).normalized()
		var axes:=Basis(right,-rise,right.cross(-rise)).scaled(Vector3.ONE*size_ratio)
		var tip:=Vector3(seat.x,MOUTH_HEIGHT,seat.z)+rise*((seat.y-MOUTH_HEIGHT)/rise.y)
		group.set_instance_transform(i,Transform3D(axes,tip-axes*Vector3(0,bounds.end.y,0)))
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
