extends RefCounted
## A stroke advances one span. The ferryman holds position between the crew's pulls.
var leg: int
var span := 0
var position := 0.0
var yaw := 0.0
var mistake := false
var secured := false
const SPANS := 4

func _init(number: int) -> void:
	leg = number

func underway() -> bool:
	return position < float(span) / SPANS

func needs_slack() -> bool:
	# The unladen return rides high. It swings first and again at the landing.
	return span in [0,2] if leg == 2 else span == (2 if leg == 1 else 1)

func command(action: String, assisted: bool) -> void:
	if secured or underway(): return
	if span == SPANS:
		if action == "use": secured = true
		return
	if action == "use":
		if not assisted:
			mistake = false
			yaw = move_toward(yaw, 0.0, 0.12)
			return
		action = "left" if needs_slack() else "right"
	if action not in ["left","right"]: return
	mistake = (action == "left") != needs_slack()
	if not mistake: span += 1

func tick(delta: float) -> void:
	position = move_toward(position,float(span)/SPANS,maxf(0,delta) * (.32 if leg == 2 else .21))
	var turn := 0.0
	if not underway() and span < SPANS:
		turn = (.16 if leg != 2 else -.23) if needs_slack() else -.045
		if mistake: turn *= 1.8
	yaw = move_toward(yaw,turn,maxf(0,delta)*.7)

func cue() -> String:
	if span == SPANS and not underway(): return "The ferryman has the landing ring. Make the lighter fast."
	if underway(): return "The lighter answers. The ferryman keeps his pole clear."
	if needs_slack():
		return "The line is bar-tight and the bow swings downstream. Give the ferryman room to bring it round."
	return "The bow points at the landing. A bight hangs loose. Take up the hauling line."
