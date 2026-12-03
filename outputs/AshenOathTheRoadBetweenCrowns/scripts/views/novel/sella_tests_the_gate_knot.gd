extends RefCounted

const OUTWARD := Vector3(.39,.84,-.37)
const CAPTION := "Sella holds her red knot under her thumb. Anwen’s grey thread crosses it. She tests the knot with one finger, then lets it lie."
var figure: MeshInstance3D
var knot: MeshInstance3D
var camera: Camera3D
var screen: SubViewport
var wide: Transform3D
var wide_aspect := Camera3D.KEEP_HEIGHT
var close := false
var reduced := false
var motion: Tween
var touch := -1
var lifted := -1
var strain := -1

static func install(setting: Node3D, parcel: Node3D, display: SubViewport, still: bool):
	var cast := setting.get_node_or_null("SellaCheckingTheParcel") as MeshInstance3D
	var cord := setting.get_node_or_null("TokenSeat/TheCrossedThreads") as MeshInstance3D
	var lens := setting.get_node_or_null("Shot") as Camera3D
	if parcel==null or cord==null or cast==null or lens==null or cord.mesh==null or not cord.mesh.has_meta("index"): return null
	var take := new()
	take.touch=cast.find_blend_shape_by_name("TouchBinding")
	take.lifted=cast.find_blend_shape_by_name("TestKnot")
	take.strain=cord.find_blend_shape_by_name("UnderHerFingers")
	if mini(take.touch,mini(take.lifted,take.strain))<0: return null
	cord.reparent(parcel,false)
	cord.transform=Transform3D.IDENTITY
	cord.show()
	take.knot=cord
	take.figure=cast
	take.camera=lens
	take.wide=lens.transform
	take.wide_aspect=lens.keep_aspect
	take.screen=display
	take.reduced=still
	take.replay()
	return take

func replay() -> void:
	if motion!=null: motion.kill()
	if reduced:
		_pose(.53)
		return
	_pose(0.)
	motion=figure.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	motion.tween_method(_pose,0.,1.,3.1)

func _pose(t: float) -> void:
	var reach := smoothstep(.05,.35,t)*(1.-smoothstep(.79,.98,t))
	var pull := smoothstep(.38,.53,t)*(1.-smoothstep(.64,.76,t))
	figure.set_blend_shape_value(touch,reach*(1.-pull))
	figure.set_blend_shape_value(lifted,reach*pull)
	knot.set_blend_shape_value(strain,reach*pull)
	screen.render_target_update_mode=SubViewport.UPDATE_ONCE

func turn() -> void:
	close=not close
	reframe()
	replay()

func prefer_still(still: bool) -> void:
	if reduced==still: return
	reduced=still
	if reduced: replay()

func reframe() -> void:
	if not close:
		camera.transform=wide
		camera.keep_aspect=wide_aspect
		return
	var size := screen.get_visible_rect().size
	if size.x<1. or size.y<1.: return
	var aspect := size.x/size.y
	camera.keep_aspect=Camera3D.KEEP_WIDTH if aspect<1. else Camera3D.KEEP_HEIGHT
	var thumb := knot.to_global(knot.mesh.get_meta("thumb"))
	var index := knot.to_global(knot.mesh.get_meta("index_lift"))
	var neck := thumb.lerp(index,.56)
	# Look across the fingers from the far end of the loop. Its return
	# and the corner that stays folded remain in frame on narrow screens.
	var left_edge := knot.to_global(Vector3(-.027,.014,.002))
	var loop := knot.to_global(Vector3(.009,.089,-.004))
	var gaze := OUTWARD.normalized()
	var horizontal := Vector3.UP.cross(gaze).normalized()
	var up := gaze.cross(horizontal).normalized()
	var span := tan(deg_to_rad(camera.fov*.5))
	var distance := .134
	for mark: Vector3 in [thumb,index,loop,left_edge]:
		var offset := mark-neck
		distance=maxf(distance,offset.dot(gaze)+maxf((absf(offset.dot(horizontal))+.011)/(span*maxf(aspect,1.)),(absf(offset.dot(up))+.010)/(span/minf(aspect,1.))))
	camera.look_at_from_position(neck+gaze*distance,neck,Vector3.UP)
