extends RefCounted

const Basket = preload("res://scripts/builders/novel/gate_cabbage_basket.gd")
const GateCart = preload("res://scripts/builders/novel/greyfen_gate_cart.gd")
const Carter = preload("res://scripts/views/novel/carter_misses_the_cabbage.gd")
const STATION := "novel_gate_hub_0"
const SEAT := "GreyfenGateHandcart/Carriage/CabbageSeat"
const LANDING := "GreyfenGateHandcart/CabbageLanding"
const RESULT := "UnloadedGateBasket"

var piece: Basket
var actor: CharacterBody3D
var rig: Skeleton3D
var ankle := -1
var ball := -1
var loose: MeshInstance3D
var home := Transform3D.IDENTITY
var seat := Transform3D.IDENTITY
var landing := Transform3D.IDENTITY
var exit_local := Vector3.FORWARD
var rim_offset := Vector3.ZERO
var outside := Vector3.ZERO
var turn := Basis.IDENTITY
var previous := Vector3.INF
var excluded: Array[RID] = []
var has_cart := false
var reduced := false
var water_carrier: MeshInstance3D
var carter: Carter


static func dress(layer: Node, station: Node3D) -> Node3D:
	GateCart.project(layer)
	var basket := station.get_node_or_null("Workpiece") as Basket
	if basket == null: basket = Basket.dress(station)
	var deck := layer.game.zone_root.get_node_or_null(SEAT) as Marker3D
	if is_instance_valid(deck):
		basket.basket.global_transform = deck.global_transform.orthonormalized()
	else:
		# A ground basket is still usable while the optional cart art streams.
		basket.basket.transform = Transform3D(Basis.IDENTITY, Vector3(-0.43, 0.012, -0.45))
	return basket


static func project_result(layer: Node) -> void:
	var zone_root := layer.game.zone_root as Node3D
	var old := zone_root.get_node_or_null(RESULT) as Basket
	var turn: Dictionary = layer.turns.get("gate_hub", {})
	if turn.get("index", -1) != 1 or layer.game.story_state.get_flag("novel_step_gate_hub", 0) != 1:
		if old != null:
			old.hide()
			old.name = "RetiringGateBasket"
			old.queue_free()
		return
	if old != null: return
	GateCart.project(layer)
	var edge := zone_root.get_node_or_null(LANDING) as Marker3D
	if edge == null: return
	# Continue knows the basket was unloaded, but has no saved boot position.
	var basket := Basket.dress(zone_root) as Basket
	basket.name = RESULT
	basket.basket.global_transform = edge.global_transform.orthonormalized()
	basket.heads.back().position = Vector3(0.23, Basket.FLOOR_RADIUS, 0.43)


static func begin(layer: Node, area: Node3D):
	if area.get("interaction_id") != STATION or not layer.work_is_current(area): return null
	var view := area.get_node_or_null("Workpiece") as Basket
	if view == null: return null
	var work := new()
	work.piece = view
	work.actor = layer.game.player as CharacterBody3D
	if work.actor == null: return null
	work.excluded.append(work.actor.get_rid())
	var settings: Node = layer.game.input_router.settings_manager
	work.reduced = settings != null and bool(settings.settings.get("reduced_motion", false))
	work.seat = view.basket.global_transform
	var point := layer.game.zone_root.get_node_or_null(LANDING) as Marker3D
	var siv := layer.game.zone_root.get_node_or_null("GreyfenGateHandcart/SivWithWaterPails") as MeshInstance3D
	if is_instance_valid(siv) and siv.mesh != null and siv.mesh.has_meta("siv_gate_poses") and siv.get_blend_shape_count() == 5:
		work.water_carrier = siv
	work.has_cart = point != null and layer.game.zone_root.has_node(SEAT)
	work.landing = point.global_transform.orthonormalized() if work.has_cart else work.seat.translated_local(Vector3(0.04, 0.0, 0.57))
	var driver: Node = layer.game.player.animation_driver
	if is_instance_valid(driver): work.rig = driver.get("skeleton") as Skeleton3D
	work._choose_boot()
	work._choose_head()
	var cart := layer.game.zone_root.get_node_or_null(GateCart.CART) as GateCart
	if work.has_cart and cart != null:
		work.carter = Carter.at_cart(cart.carter)
		if work.reduced and work.carter != null:
			work.carter.follow(work.outside,.64)
	return work


func _choose_boot() -> void:
	if not is_instance_valid(rig) or not actor.is_ancestor_of(rig): return
	var nearest := INF
	for side: String in ["l", "r"]:
		var foot := rig.find_bone("foot_" + side)
		var toe := rig.find_bone("ball_" + side)
		if foot < 0 or toe < 0: continue
		var point := _edge_of_boot(foot, toe, landing.origin)
		var distance := (point - landing.origin).slide(Vector3.UP).length_squared()
		if distance < nearest:
			nearest = distance
			ankle = foot
			ball = toe


func _edge_of_boot(foot: int, toe: int, from: Vector3) -> Vector3:
	var heel := rig.to_global(rig.get_bone_global_pose(foot).origin)
	var fore := rig.to_global(rig.get_bone_global_pose(toe).origin)
	var stride := (fore - heel).slide(Vector3.UP)
	var length := heel.distance_to(fore)
	# The heel and toe of Kael's boot extend beyond the two skinned joints.
	var a := (heel - stride * 0.20).slide(Vector3.UP)
	var b := (fore + stride * 0.34).slide(Vector3.UP)
	var edge := a
	if a.distance_squared_to(b) > 0.00001:
		edge = Geometry3D.get_closest_point_to_segment(from.slide(Vector3.UP), a, b)
	var outward := (from.slide(Vector3.UP) - edge).normalized()
	if outward.is_zero_approx(): outward = landing.basis.z
	edge += outward * (length * 0.31 + Basket.RADIUS)
	edge.y = fore.y
	return edge


func _choose_head() -> void:
	var toward := landing.basis.z
	if ankle >= 0:
		var target := _edge_of_boot(ankle, ball, landing.origin)
		var separation := (target - landing.origin).slide(Vector3.UP)
		# Leave the basket beside a player standing directly on the work mark.
		# Always put it on the road side of the cart's actual deck.
		if separation.length() < 0.62:
			var side := -1.0 if separation.dot(landing.basis.x) >= 0.0 else 1.0
			landing.origin += landing.basis.x * side * 0.63
		toward = (_edge_of_boot(ankle, ball, landing.origin) - landing.origin).slide(Vector3.UP)
	exit_local = (landing.basis.inverse() * toward).slide(Vector3.UP).normalized()
	if exit_local.is_zero_approx(): exit_local = Vector3.BACK
	if has_cart and exit_local.z < -0.15:
		# A player can reach the basket from the other side of the wheel.
		# Release the cabbage over a free side before turning back to the boot.
		exit_local = Vector3(-0.96 if exit_local.x < 0.0 else 0.96, 0, 0.27).normalized()
	var best := -INF
	for head: MeshInstance3D in piece.heads:
		var near := head.position.dot(exit_local)
		if near > best:
			best = near
			loose = head
	home = loose.transform
	var radius := 1.0 / sqrt(pow(exit_local.x / 0.418, 2) + pow(exit_local.z / 0.303, 2))
	rim_offset = exit_local * radius
	outside = landing * (rim_offset + exit_local * (Basket.RADIUS + 0.045))


func advance(fraction: float) -> void:
	if not is_instance_valid(loose) or (reduced and fraction < 1.0): return
	var p := clampf(fraction, 0.0, 1.0)
	_set_down_the_pails(p)
	var lift := smoothstep(0.0, 0.17, p) * (1.0 - smoothstep(0.19, 0.37, p))
	var moved := smoothstep(0.10, 0.37, p)
	piece.basket.global_transform = seat.interpolate_with(landing, moved)
	piece.basket.global_position += Vector3.UP * (0.095 * lift)
	if p <= 0.35: return
	var inside := piece.basket.global_transform * home.origin
	var lip := piece.basket.global_transform * (rim_offset + Vector3.UP * 0.352)
	var start := _on_road(outside)
	var pos := inside
	if p < 0.46:
		pos = inside.lerp(lip, smoothstep(0.35, 0.46, p))
	elif p < 0.57:
		var drop := (p - 0.46) / 0.11
		pos = lip.lerp(start, drop)
		pos.y = lerpf(lip.y, start.y, drop * drop)
	else:
		var end := start
		if is_instance_valid(rig) and ankle >= 0:
			end = _on_road(_edge_of_boot(ankle, ball, landing.origin))
		pos = _on_road(_roll_path(start, end, 1.0 - pow(1.0 - smoothstep(0.57, 0.96, p), 1.25)))
	if not reduced and previous.is_finite():
		var travelled := (pos - previous).slide(Vector3.UP)
		if travelled.length_squared() > 0.000001:
			turn = Basis(Vector3.UP.cross(travelled).normalized(), travelled.length() / Basket.RADIUS) * turn
	previous = pos
	loose.global_basis = turn * landing.basis * home.basis
	loose.global_position = pos
	if carter != null and not reduced: carter.follow(pos,p)


func _on_road(point: Vector3) -> Vector3:
	var y := landing.origin.y
	if Engine.is_in_physics_frame() and is_instance_valid(actor) and actor.is_inside_tree():
		var ray := Vector3(point.x, y, point.z)
		var hit := SpatialSurfaceContract.support_hit(actor.get_world_3d().direct_space_state, ray + Vector3.UP * 0.38, ray - Vector3.UP * 0.65, excluded)
		if not hit.is_empty(): y = float(hit.position.y)
	return Vector3(point.x, y + Basket.FLOOR_RADIUS, point.z)


func _roll_path(start: Vector3, end: Vector3, progress: float) -> Vector3:
	var points := PackedVector3Array([start])
	if has_cart:
		var a := seat.affine_inverse() * start
		var b := seat.affine_inverse() * end
		if b.z < 0.38 and a.z > b.z and absf(lerpf(a.x, b.x, clampf((a.z - 0.38) / (a.z - b.z), 0.0, 1.0))) < 0.75:
			var side := -1.0 if b.x < 0.0 else 1.0
			points.append(seat * Vector3(side * 0.88, 0.0, 0.58))
			if b.z < -0.28: points.append(seat * Vector3(side * 0.88, 0.0, -0.46))
	points.append(end)
	var length := 0.0
	for i in range(1, points.size()): length += (points[i] - points[i-1]).slide(Vector3.UP).length()
	var remaining := length * progress
	for i in range(1, points.size()):
		var distance := (points[i] - points[i-1]).slide(Vector3.UP).length()
		if distance > 0.0001 and remaining < distance: return points[i-1].lerp(points[i], remaining / distance)
		remaining -= distance
	return end


func _set_down_the_pails(p: float) -> void:
	if not is_instance_valid(water_carrier) or not water_carrier.is_visible_in_tree(): return
	# Each hand stays wrapped on its own bail until both pails have landed.
	# The hand comes up to the light only after her fingers have opened.
	var landed := smoothstep(.04, .48, p)
	var released := smoothstep(.49, .65, p)
	var raised := smoothstep(.66, .98, p)
	water_carrier.set_blend_shape_value(3, landed * (1.0 - released))
	water_carrier.set_blend_shape_value(4, released * (1.0 - raised))
	water_carrier.set_blend_shape_value(0, raised)

func reset() -> void:
	if carter != null: carter.release()
	_set_down_the_pails(0.0)
	if is_instance_valid(piece): piece.basket.global_transform = seat
	if is_instance_valid(loose): loose.transform = home


func leave_at_boot(layer: Node) -> void:
	if carter != null: carter.release()
	if not is_instance_valid(piece): return
	if reduced or not previous.is_finite(): advance(1.0)
	var zone_root := layer.game.zone_root as Node3D
	var restored := zone_root.get_node_or_null(RESULT) as Basket
	if restored != null and restored != piece:
		restored.name = "RetiringGateBasket"
		restored.hide()
		restored.queue_free()
	piece.reparent(zone_root, true)
	piece.name = RESULT
