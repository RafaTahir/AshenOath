extends Node3D

const Timber = preload("res://scripts/prop_craft_geometry.gd")
const Vessels = preload("res://scripts/held_prop_geometry.gd")
const HandContact = preload("res://scripts/views/novel/mill_cup_reach.gd")
const STATION := "novel_north_drain_0"
const DRAIN := "novel_north_drain_1"
const SITE := "VarganNorthDrainWork"
const ORIGIN := Vector3(3.52, 0.060, 5.72)
const PASTE := Vector3(0.35, 0.043, -1.12)
const SHADE := Vector3(0.05, 0.0, 0.10)
const OUTLET := Vector3(-1.32, 0.025, -1.17)
const PIVOT := Vector3(0.756, 1.129, 0.0)
const JOINT_X := -0.716
const BEARING_Z := -0.312
const LEDGE_Y := 1.039
const BEARER_HALF := 0.046
const TIP_START := -0.305
const TIP_END := -0.155
const WEDGE_LENGTH := 0.20
const WEDGE_TIP := 0.004
const WEDGE_HEEL := 0.054

var rail: Node3D
var wedge: MeshInstance3D
var ash_pan: Node3D
var brace: Marker3D
var thumb: Marker3D
var hand_mark: Marker3D
var hand: HandContact
var secured := false
var working := false
var reduced := false
var alone := false
static var _shim_mesh: ArrayMesh

## The feeder meets the existing twelve-metre channel west of the cistern,
## between the iron bars at z=4.425 and z=4.675. Both Use points stay on paving.
static func project(layer: Node) -> Node3D:
	if layer.zone != "vargan_court": return null
	var state: Node = layer.game.story_state
	var step: Variant = state.get_flag("novel_step_north_drain", 0)
	var done: Variant = state.get_flag("novel_done_north_drain", false)
	var wedged: bool = (typeof(done) == TYPE_BOOL and done) or ((step is int or step is float) and step >= 1)
	var turn: Dictionary = layer.turns.get("north_drain", {})
	var active: bool = turn.get("index", -1) == 0
	var root: Node3D = layer.game.zone_root
	var site = root.get_node_or_null(SITE)
	if not wedged and not active:
		if site != null:
			site.cancel_work()
			site.hide()
		return null
	if site == null:
		site = new()
		site.name = SITE
		site.position = ORIGIN
		root.add_child(site)
		site._build()
	site.show()
	if site.secured != wedged or not active: site.cancel_work()
	site.secured = wedged
	if not site.working: site._pose(1.0 if wedged else 0.0, false)
	var work := layer.stations.get(STATION) as Node3D
	if active and is_instance_valid(work):
		work.set_meta("interaction_anchor", work.to_local(site.brace.global_position))
	return site

static func begin(layer: Node, area: Node3D):
	if not is_instance_valid(area) or area.get("interaction_id") != STATION or not layer.work_is_current(area): return null
	var site = project(layer)
	if site == null or site.secured: return null
	var settings = layer.game.input_router.settings_manager
	site.reduced = settings != null and bool(settings.settings.get("reduced_motion", false))
	site.working = true
	site.alone = layer.turns.north_drain.beat.get("unaccompanied", true) == true
	site.advance(0.0)
	site.hand = HandContact.fit(layer.game.player, site.hand_mark)
	if is_instance_valid(site.hand): site.hand.name = "CupboardJointContact"
	return site

func advance(fraction: float) -> void:
	if not working: return
	var p := 0.46 if reduced else clampf(fraction, 0.0, 1.0)
	_pose(p, true)
	if is_instance_valid(hand):
		hand.weight = smoothstep(0.0, 0.14, p) * (1.0 - smoothstep(0.86, 1.0, p))

func cancel_work() -> void:
	if is_instance_valid(hand):
		hand.active = false
		hand.queue_free()
		hand = null
	working = false
	if is_instance_valid(rail): _pose(1.0 if secured else 0.0, false)

func _exit_tree() -> void:
	if is_instance_valid(hand):
		hand.active = false
		hand.queue_free()
		hand = null

func _pose(p: float, in_hand: bool) -> void:
	var inserted := smoothstep(0.50, 0.83, p)
	var tip := lerpf(TIP_START, TIP_END, inserted)
	wedge.position = Vector3(JOINT_X, LEDGE_Y, tip)
	# The tapered top actually meets the dropped bearer. Kael takes its weight
	# while the pan slides onto the side board and lets it settle onto the shim.
	var thickness := lerpf(WEDGE_TIP, WEDGE_HEEL, clampf((tip - BEARING_Z) / WEDGE_LENGTH, 0.0, 1.0))
	var load_y := LEDGE_Y + thickness
	var lift := smoothstep(0.025, 0.26, p) * (1.0 - smoothstep(0.78, 1.0, p)) if in_hand else 0.0
	load_y = lerpf(load_y, PIVOT.y - BEARER_HALF + 0.007, lift)
	rail.rotation.z = asin(clampf((PIVOT.y - BEARER_HALF - load_y) / (PIVOT.x - JOINT_X), -0.08, 0.08))
	var slide := smoothstep(0.23, 0.57, p)
	var x := lerpf(-0.435, -1.000, slide)
	var shelf_top := PIVOT.y + BEARER_HALF + (x - PIVOT.x) * tan(rail.rotation.z)
	var over_side := smoothstep(0.72, 0.87, -x)
	ash_pan.position = Vector3(x, lerpf(shelf_top, PIVOT.y + BEARER_HALF, over_side), -0.091)
	ash_pan.rotation.z = rail.rotation.z * (1.0 - over_side)
	hand_mark.global_position = brace.global_position
	if alone and in_hand:
		# With Toma's written petition, Kael slides the real pan by its handle,
		# then moves the same hand to the heel of the wedge.
		var pan_grip := ash_pan.to_global(Vector3(0, 0.044, -0.183))
		var grip := brace.global_position.lerp(pan_grip, smoothstep(0.12, 0.26, p))
		hand_mark.global_position = grip.lerp(thumb.global_position, smoothstep(0.53, 0.68, p))

func _build() -> void:
	_mark(self, "PasteExit", PASTE)
	_mark(self, "CupboardShade", SHADE)
	_mark(self, "WaterOutlet", OUTLET)
	_drain()
	var frame := Timber.material(Color("#64513e"))
	var boards := Timber.material(Color("#81705a"))
	var worn := Timber.material(Color("#a18b69"))
	var soot := Timber.material(Color("#514c43"))
	for x in [-0.77, 0.77]:
		for z in [-0.322, 0.322]:
			_box(self, "Stile", Vector3(x, 0.808, z), Vector3(0.081, 1.616, 0.081), frame)
	for i in 6:
		_box(self, "BackBoard", Vector3(-0.625 + i * 0.25, 1.159, 0.337), Vector3(0.245, 0.879, 0.039), boards if i % 2 == 0 else frame)
	_box(self, "BottomShelf", Vector3(0, 0.719, 0), Vector3(1.61, 0.067, 0.697), boards)
	_box(self, "Crown", Vector3(0, 1.622, 0), Vector3(1.68, 0.072, 0.74), frame)
	# Leave the open front, and the entire 0.685 m passage below the shelf.
	_box(self, "BackSkirt", Vector3(0, 0.50, 0.325), Vector3(1.48, 0.37, 0.038), soot)
	var joint := Vector3(JOINT_X, LEDGE_Y, BEARING_Z)
	_box(self, "BearingCleat", joint - Vector3.UP * 0.044, Vector3(0.197, 0.088, 0.186), frame)
	rail = Node3D.new()
	rail.name = "LoadedAshShelf"
	rail.position = PIVOT
	add_child(rail)
	_box(rail, "ShelfBoards", Vector3(-PIVOT.x, 0.022, 0), Vector3(1.57, 0.048, 0.618), boards)
	_box(rail, "LooseFrontBearer", Vector3(-PIVOT.x, 0, BEARING_Z), Vector3(1.58, BEARER_HALF * 2.0, 0.072), frame)
	brace = _mark(rail, "BracedJoint", Vector3(JOINT_X - PIVOT.x + 0.085, -0.012, BEARING_Z - 0.044))
	wedge = _mesh(self, "TaperedWedge", _shim(), Vector3.ZERO, worn)
	thumb = _mark(wedge, "WedgeHeel", Vector3(0.0, WEDGE_HEEL * 0.72, -WEDGE_LENGTH))
	hand_mark = _mark(self, "KaelsGrip", Vector3.ZERO)
	# A low scuff and two iron nailheads make the lifted joint readable at rest.
	for x in [-0.051, 0.051]:
		_box(self, "CleatNail", joint + Vector3(x, -0.045, -0.095), Vector3(0.012, 0.012, 0.004), soot)
	_box(self, "SideBoard", Vector3(-0.99, PIVOT.y + 0.024, -0.07), Vector3(0.43, 0.044, 0.42), worn)
	for z in [-0.19, 0.07]:
		var support := _box(self, "SideBracket", Vector3(-0.925, PIVOT.y - 0.1, z), Vector3(0.342, 0.052, 0.042), frame)
		support.rotation.z = -0.55
	ash_pan = Node3D.new()
	ash_pan.name = "AshPan"
	add_child(ash_pan)
	var iron := Timber.material(Color("#585950"), "iron")
	_mesh(ash_pan, "ShallowIronPan", Vessels.vessel(0.128, 0.091, 0.053, 0.007, 20), Vector3.UP * 0.0265, iron)
	_box(ash_pan, "PanHandle", Vector3(0, 0.041, -0.149), Vector3(0.041, 0.011, 0.098), iron)
	var powder := SphereMesh.new()
	powder.radial_segments = 12
	powder.rings = 4
	powder.radius = 0.5
	powder.height = 1.0
	_mesh(ash_pan, "ColdAsh", powder, Vector3(0.010, 0.032, 0.002), Timber.material(Color("#a09a88"), "stone")).scale = Vector3(0.196, 0.039, 0.154)
	_pose(0.0, false)

func _drain() -> void:
	var dark := Timber.material(Color("#424846"), "stone")
	var lip := Timber.material(Color("#858379"), "stone")
	_surface("FeederBed", PASTE - Vector3.UP * 0.006, OUTLET - Vector3.UP * 0.006, 0.184, 0.024, dark)
	var across := (OUTLET - PASTE).slide(Vector3.UP).normalized().cross(Vector3.UP)
	for side in [-1.0, 1.0]:
		for i in 4:
			var offset: Vector3 = across * side * 0.121 + Vector3.UP * 0.012
			# Stop just before the original long stone lip at x=2.44.
			var a := PASTE.lerp(OUTLET, 0.004 + i * 0.209) + offset
			var b := PASTE.lerp(OUTLET, 0.205 + i * 0.209) + offset
			_surface("FeederStone", a, b, 0.063, 0.032, lip)

func _surface(title: String, start: Vector3, finish: Vector3, width: float, deep: float, material: Material) -> void:
	var lengthwise := start.direction_to(finish)
	var across := lengthwise.cross(Vector3.UP).normalized()
	var normal := across.cross(lengthwise)
	var plank := _box(self, title, Vector3.ZERO, Vector3(start.distance_to(finish), deep, width), material)
	plank.transform = Transform3D(Basis(lengthwise, normal, across), (start + finish) * 0.5 - normal * deep * 0.5)

static func _shim() -> ArrayMesh:
	if _shim_mesh != null: return _shim_mesh
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	var left := -0.052
	var right := 0.052
	var heel := -WEDGE_LENGTH
	var a := Vector3(left, 0, heel)
	var b := Vector3(right, 0, heel)
	var c := Vector3(right, 0, 0)
	var d := Vector3(left, 0, 0)
	var h := Vector3.UP * WEDGE_HEEL
	var tip := Vector3.UP * WEDGE_TIP
	_face(t, a, b, c, d, Vector3.DOWN)
	_face(t, a + h, b + h, c + tip, d + tip, Vector3(0, WEDGE_LENGTH, WEDGE_HEEL - WEDGE_TIP).normalized())
	_face(t, a, b, b + h, a + h, Vector3.FORWARD)
	_face(t, d, c, c + tip, d + tip, Vector3.BACK)
	_face(t, a, d, d + tip, a + h, Vector3.LEFT)
	_face(t, b, c, c + tip, b + h, Vector3.RIGHT)
	t.index()
	_shim_mesh = t.commit()
	return _shim_mesh

static func _face(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3) -> void:
	var corners := [a, b, c, a, c, d] if (b - a).cross(c - a).dot(normal) < 0.0 else [a, c, b, a, d, c]
	for point: Vector3 in corners:
		tool.set_normal(normal)
		tool.add_vertex(point)

static func _box(parent: Node3D, title: String, at: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	return _mesh(parent, title, Timber.box(size), at, material)

static func _mesh(parent: Node3D, title: String, mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.name = title
	piece.mesh = mesh
	piece.position = at
	piece.material_override = material
	parent.add_child(piece, true)
	return piece

static func _mark(parent: Node3D, title: String, at: Vector3) -> Marker3D:
	var point := Marker3D.new()
	point.name = title
	point.position = at
	parent.add_child(point)
	return point
