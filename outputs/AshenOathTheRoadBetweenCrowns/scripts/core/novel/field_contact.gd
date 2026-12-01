extends RefCounted
## A chosen grip is provisional until Use confirms it. Story owners commit beats.
var steps: Array
var step := 0
var contact := 0
var complete := false

func _init(authored: Array) -> void:
	steps = authored

func choose(side: int) -> void:
	if not complete: contact = clampi(side, -1, 1)

func supported() -> bool:
	return not complete and contact == int(steps[step].support)

func confirm(assist: bool) -> bool:
	if complete: return false
	if not supported():
		if assist: choose(int(steps[step].support))
		return false
	step += 1
	contact = 0
	complete = step == steps.size()
	return true

func progress() -> float:
	if complete: return 1.0
	var grip := 0.55 if supported() else 0.12 if contact != 0 else 0.0
	return (step + grip) / float(steps.size())
