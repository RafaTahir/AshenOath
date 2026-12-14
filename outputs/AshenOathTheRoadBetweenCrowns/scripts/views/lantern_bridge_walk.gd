extends RefCounted

enum Progress { OFF_BRIDGE, ON_BRIDGE, ARRIVED }

const FLAG := "community_first_load_on_bridge"
const WEST := "first_load_bridge"
const EAST := "first_load_bridge_east"
const DECK := 0.185
const WEST_END := Vector3(3.7, DECK, 0)
const EAST_END := Vector3(9.65, DECK, 0)
const FAR_EDGE := 9.5

static func progress(feet: Vector3, saved: Variant) -> Progress:
	# Feet must touch the raised planks. Crossing the river on the footway or
	# moving along the channel bed does not bring the load over the bridge.
	var on_deck := absf(feet.z) <= 1.05 and feet.x >= 2.65 and feet.x <= 10.5 and feet.y >= 0.10 and feet.y <= 0.65
	var tracking: bool = saved is bool and saved
	if on_deck and not tracking:
		# Saves that predate the bridge marker may resume partway across.
		tracking = (feet.x >= 3.45 and feet.x <= 5.0) or (saved == null and feet.x > 5.0 and feet.x < FAR_EDGE)
	elif tracking and (absf(feet.z) > 1.45 or feet.y < 0.09 or feet.x < 2.65 or feet.x > 10.5):
		tracking = false
	if tracking and on_deck and feet.x >= FAR_EDGE: return Progress.ARRIVED
	return Progress.ON_BRIDGE if tracking else Progress.OFF_BRIDGE

static func set_stations(stations: Dictionary, eastward: bool) -> void:
	for id: String in [WEST, EAST]:
		if not stations.has(id): continue
		var point := stations[id].get_ref() as Area3D
		if not is_instance_valid(point): continue
		point.visible = eastward if id == EAST else not eastward
		point.set_interaction_enabled(point.visible)
