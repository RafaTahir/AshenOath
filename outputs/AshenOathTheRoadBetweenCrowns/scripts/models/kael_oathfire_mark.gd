extends RefCounted

const LAST_RELEASE := "kael_oathfire_palm_hour"

static func hour(clock: Node) -> int:
	return int(clock.day_count)*24+floori(float(clock.get_time())/60.)

static func record_release(story: Node, clock: Node) -> void:
	if story!=null and clock!=null: story.set_flag(LAST_RELEASE,hour(clock))

static func is_fresh(story: Node, clock: Node) -> bool:
	if clock==null or story==null: return false
	var released: Variant=story.get_flag(LAST_RELEASE,-1)
	if not (released is int or released is float) or not is_finite(float(released)) or released<0: return false
	var age := hour(clock)-int(released)
	return age>=0 and age<48
