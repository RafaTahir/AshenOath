extends Node3D
## One ring changes resting places only when the caller has a relief receipt.

func set_relieved(value: bool) -> void:
	var ring := get_node_or_null(^"LooseRing") as MeshInstance3D
	var place := get_node_or_null(^"StoolSeat" if value else ^"DustSeat") as Marker3D
	if ring!=null and place!=null: ring.transform=place.transform
