extends Node3D

const Breakfast = preload("res://scripts/views/novel/bera_at_nessas.gd")
const Face = preload("res://scripts/views/novel/bera_asks_about_rats.gd")
const ID := "boots_and_supper"

var game: Node
var cast: Node3D
var bera: Face
var work: Breakfast
var motion: Tween
var focus := Vector3.ZERO
var axis := Vector3.BACK
var limits := PackedVector3Array()
var distance := 1.
var elevation := 0.
var fov := 40.
var observer := Vector3.ZERO
var still := false

static func earned(state: Node) -> bool:
	if not is_instance_valid(state): return false
	var done: Variant = state.get_flag("novel_done_boots_and_supper", false)
	return done is bool and done

static func passage(history: Array) -> Dictionary:
	var shots: Array[Dictionary] = [
		{"caption":"Bera lifts her damp heel. The sole opens at the back. “Ventilation.”", "seconds":1.15},
		{"caption":"Bera takes Nessa’s bundle in one hand and reclaims her broom with the other.", "seconds":2.15},
	]
	for row: Variant in history:
		if not row is Dictionary or row.get("kind") != "scene" or row.get("source_id") != Face.LAST: continue
		var spoken := str(row.get("text", "")).strip_edges()
		if not spoken.is_empty():
			shots.append({"caption":spoken, "seconds":1.55})
			break
	return {"shots":shots}

func mount(owner_game: Node) -> bool:
	game = owner_game
	# The station builder fits the worn boot, broom against the chair, bread
	# board and bundle in their original relation. Its meshes are shared.
	preload("res://scripts/builders/novel/tabletop.gd").dress(self, "meal")
	Breakfast.stand_at(self)
	cast = get_node_or_null(Breakfast.PLACE) as Node3D
	if cast == null: return false
	bera = cast.get_node_or_null(^"StreetSweeper") as Face
	if bera == null or bera.mesh == null or bera.mesh.get_blend_shape_count() < 3: return false
	work = Breakfast.begin(self, self)
	if work == null: return false
	work.cancel_work()
	return true

func show_action(page: int, reduced: bool) -> void:
	if is_instance_valid(motion): motion.kill()
	still = reduced
	limits.clear()
	bera.set_blend_shape_value(0, 0.)
	match page:
		0:
			work.cancel_work()
			var heel := Vector3(bera.mesh.get_meta("loose_heel"))
			var toe := Vector3(bera.mesh.get_meta("toe"))
			var boot := (toe-heel).slide(Vector3.UP).normalized()
			var outside := boot.cross(Vector3.UP)
			if outside.dot(heel.slide(Vector3.UP)) < 0.: outside = -outside
			axis = (bera.global_basis * (outside - .18*boot)).slide(Vector3.UP).normalized()
			focus = bera.to_global(heel.lerp(toe,.20)) + Vector3.UP*.053
			limits.append(bera.to_global(heel))
			limits.append(bera.to_global(toe))
			elevation = 9.
			fov = 35.
			distance = .60
			if still:
				bera.set_blend_shape_value(0, 1.)
			else:
				motion = _tween()
				motion.tween_interval(.08)
				motion.tween_method(_heel, .0, 1., .70)
		1:
			var eyes := bera.to_global(bera.mesh.get_meta("eyes"))
			var bread_start := cast.to_global(work.parcel_on_table.origin)
			var bread_end := cast.to_global(work.parcel_in_hand.origin)
			var brush := cast.to_global(work.broom_in_hand * (Vector3.UP*.15))
			var seat := cast.get_node_or_null(^"ChairByTheBroom") as Node3D
			var low := seat.to_global(Vector3.UP*.38) if seat != null else brush - Vector3.UP*.58
			focus = eyes.lerp(low,.43).lerp(bread_start.lerp(brush,.5),.17)
			limits.append(eyes+Vector3.UP*.11)
			limits.append(bread_start)
			limits.append(bread_end)
			limits.append(brush)
			limits.append(low)
			axis = (cast.global_basis * Vector3(.16,0.,1.)).slide(Vector3.UP).normalized()
			elevation = 4.
			fov = 42.
			distance = 1.58
			if still:
				work.advance(1.)
			else:
				# Same two seconds, including the reach before either prop lifts.
				work.advance(0.)
				motion = _tween()
				motion.tween_method(work.advance, 0., 1., 2.)
		2:
			work.advance(1.)
			var eyes := bera.to_global(bera.mesh.get_meta("eyes"))
			axis = (cast.global_basis * Vector3(-.34,0.,.94)).slide(Vector3.UP).normalized()
			focus = eyes - Vector3.UP*.085
			elevation = 5.
			fov = 35.
			distance = .83
			# Kael is the remembered listener. Only his eye line is needed
			# for this last reply; no sword or present-day player is staged.
			observer = eyes + axis*.98 + Vector3.UP*.13
			_reply(.49 if still else 0.)
			if not still:
				motion = _tween()
				motion.tween_method(_reply, 0., 1., 1.45)

func _tween() -> Tween:
	return create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)

func _heel(t: float) -> void:
	bera.set_blend_shape_value(0, smoothstep(0., 1., t))

func _reply(t: float) -> void:
	bera.remember_last_reply(observer, t, still)

func frame(camera: Camera3D, size: Vector2) -> void:
	if size.x <= 0. or size.y <= 0.: return
	var up := Vector3.UP
	var angle := deg_to_rad(elevation)
	var toward := (axis*cos(angle) + up*sin(angle)).normalized()
	var side := up.cross(toward).normalized()
	var vertical := toward.cross(side).normalized()
	var half_fov := tan(deg_to_rad(fov*.5))
	var aspect := size.x / size.y
	var half_y := half_fov if camera.keep_aspect == Camera3D.KEEP_HEIGHT else half_fov/aspect
	var half_x := half_y*aspect
	var fit := distance
	for point in limits:
		var offset := point-focus
		var nearest := offset.dot(toward)
		fit = maxf(fit, nearest + maxf((absf(offset.dot(side))+.075)/half_x,
				(absf(offset.dot(vertical))+.064)/half_y))
	camera.fov = fov
	camera.look_at_from_position(focus+toward*fit, focus, up)
