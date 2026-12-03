extends RefCounted

const CLIP := &"OldStones"
const CLICK_AT := .68

static func begin(setting: Node3D, screen: SubViewport, reduced: bool, audio: Node) -> void:
	var mare := setting.get_node("Mare") as Node3D
	var wrap := mare.find_child("LegWrap", true, false) as Node3D
	var tack := mare.find_child("RoadTack", true, false) as Node3D
	if wrap != null: wrap.hide()
	if tack != null: tack.show()
	var click := setting.get_node_or_null("Wychwood/TongueClick") as AudioStreamPlayer
	if click != null and is_instance_valid(audio):
		click.bus = audio.cue_bus_name
	var motion := mare.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if motion == null or not motion.has_animation(CLIP): return
	motion.play(CLIP)
	motion.pause()
	var duration := motion.get_animation(CLIP).length
	if reduced:
		motion.seek(duration,true)
		screen.render_target_update_mode=SubViewport.UPDATE_ONCE
		if click != null: setting.create_tween().tween_callback(click.play).set_delay(CLICK_AT)
		return
	motion.seek(0.,true)
	var pose := func(t: float) -> void:
		motion.seek(t,true)
		screen.render_target_update_mode=SubViewport.UPDATE_ONCE
	var timeline := setting.create_tween()
	timeline.tween_method(pose,0.,duration,duration)
	if click!=null: timeline.parallel().tween_callback(click.play).set_delay(CLICK_AT)

static func frame(setting: Node3D) -> void:
	var mare := setting.get_node("Mare") as Node3D
	var camera := setting.get_node("Shot") as Camera3D
	var eye := mare.find_child("NearEye", true, false) as Node3D
	var nose := mare.find_child("Muzzle", true, false) as Node3D
	var ear := mare.find_child("NearEar", true, false) as Node3D
	if eye==null or nose==null: return
	var ear_tip := ear.global_position if ear!=null else eye.global_position+Vector3(0,.39,-.18)
	var focus := eye.global_position.lerp(nose.global_position,.30).lerp(ear_tip,.21)
	var direction := (mare.global_basis * Vector3(.90,.035,.44)).normalized()
	var right := Vector3.UP.cross(direction).normalized()
	var up := direction.cross(right).normalized()
	var size := camera.get_viewport().get_visible_rect().size
	if size.x<=0. or size.y<=0.: return
	camera.keep_aspect=Camera3D.KEEP_WIDTH if size.x<size.y else Camera3D.KEEP_HEIGHT
	var aspect := size.x/size.y
	var half := tan(deg_to_rad(camera.fov*.5))
	var distance := 1.23
	for point: Vector3 in [eye.global_position,nose.global_position,ear_tip]:
		var offset := point-focus
		distance=maxf(distance,offset.dot(direction)+maxf((absf(offset.dot(right))+.155)/(half*maxf(aspect,1.)),(absf(offset.dot(up))+.12)/(half/minf(aspect,1.))))
	camera.look_at_from_position(focus+direction*distance,focus,Vector3.UP)
