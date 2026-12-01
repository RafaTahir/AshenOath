extends Node3D

const Worker = preload("res://scripts/views/novel/field_cast.gd")
const ActorMark = preload("res://scripts/views/novel/field_actor_mark.gd")
const WAIT := Vector3(-3.6,0,5.55)
const SCALES := Vector3(1.55,0,5.10)
const EXIT := Vector3(-.85,0,8.60)

var game: Node
var mark := ActorMark.new()
var resident := Worker.new()
var requested := {}
var destination := WAIT
var step := 0
var retry := 0.0

static func project(layer: Node) -> void:
	var queue := layer.get_node_or_null("GrainQueue")
	var turn: Dictionary = layer.turns.get("grain_lane",{})
	if layer.zone != "assembly" or turn.is_empty() or int(turn.index) > 1:
		if queue != null: queue.depart()
		return
	if queue == null:
		queue = new()
		queue.name = "GrainQueue"
		queue.game = layer.game
		layer.add_child(queue)
		queue.global_transform = layer.game.zone_root.global_transform
		queue.mark.position = WAIT if int(turn.index) == 0 else SCALES
		queue.add_child(queue.mark)
	queue.step = int(turn.index)
	queue.destination = WAIT if queue.step == 0 else SCALES

func depart() -> void:
	step = 2
	destination = EXIT

func _physics_process(delta: float) -> void:
	if not is_instance_valid(game) or not is_instance_valid(game.zone_root) or not game.zone_root.is_ancestor_of(self): return
	if not is_instance_valid(resident.actor):
		if step == 2:
			queue_free()
			return
		retry -= delta
		if retry <= 0.0:
			retry = .6
			resident.take(game,self,mark,"grain_customer","generic_villager_01",requested)
		return
	var before := mark.position
	mark.position = before.move_toward(destination,delta * .9)
	var travel := mark.position - before
	if travel.length_squared() > 0.000001: mark.rotation.y = atan2(-travel.x,-travel.z)
	resident.follow_bearer(mark.global_position.y,delta)
	if step == 2 and mark.position.is_equal_approx(EXIT): queue_free()

func _exit_tree() -> void:
	resident.release()
