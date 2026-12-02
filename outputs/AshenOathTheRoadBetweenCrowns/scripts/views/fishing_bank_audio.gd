extends AudioStreamPlayer

enum Cue { CAST, BITE, LAND }
const SAMPLE_RATE := 16000
const DURATIONS := [0.24, 0.25, 0.40]
const LEVEL_DB := [-12.0, -9.0, -12.5]
static var _waves: Array[AudioStreamWAV] = []

func _ready() -> void:
	# Prepare once on arriving at a bank, before an actionable bite.
	if _waves.is_empty():
		for cue: int in [Cue.CAST, Cue.BITE, Cue.LAND]:
			_waves.append(_render(cue, DURATIONS[cue]))

func sound(cue: Cue, audio: Node) -> void:
	if not is_instance_valid(audio) or audio.game_paused or not is_inside_tree():
		return
	var effects_bus := StringName(audio.cue_bus_name)
	if AudioServer.get_bus_index(effects_bus) < 1:
		return
	bus = effects_bus
	stream = _waves[cue]
	volume_db = LEVEL_DB[cue]
	play()

static func _render(cue: int, duration: float) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 47339 + cue
	var frames := roundi(duration * SAMPLE_RATE)
	var pcm := PackedByteArray()
	pcm.resize(frames * 2)
	var spray := 0.0
	var body := 0.0
	for frame in range(frames):
		var t := float(frame) / SAMPLE_RATE
		spray = lerpf(spray, rng.randf_range(-1.0, 1.0), 0.48)
		body = lerpf(body, spray, 0.11)
		var sample := 0.0
		match cue:
			Cue.CAST:
				# A single sweep of line over the guides, with a soft trailing rasp.
				var sweep := sin(PI * t / duration)
				var guides := 0.78 + 0.22 * sin(TAU * (66.0 * t + 170.0 * t * t))
				sample = (spray - body) * sweep * sweep * guides * 1.6
			Cue.BITE:
				# Two short rising water pops as the float pulls under.
				sample = 0.74 * _bubble(t, 540.0, 2100.0) + 0.52 * _bubble(t - 0.103, 760.0, 1900.0)
			Cue.LAND:
				# A broad wet slap, a smaller tail flick and the last drop.
				var slosh := _burst(t, 13.0) + 0.55 * _burst(t - 0.145, 22.0)
				sample = (1.70 * body + 0.58 * spray) * slosh
				sample += 0.38 * _bubble(t, 175.0, 680.0) + 0.19 * _bubble(t - 0.27, 590.0, 1300.0)
		var edge := smoothstep(0.0, 0.003, t) * smoothstep(0.0, 0.018, duration - t)
		pcm.encode_s16(frame * 2, roundi(clampf(sample * edge, -1.0, 1.0) * 32767.0))
	var result := AudioStreamWAV.new()
	result.format = AudioStreamWAV.FORMAT_16_BITS
	result.mix_rate = SAMPLE_RATE
	result.data = pcm
	return result

static func _burst(age: float, decay: float) -> float:
	if age <= 0.0: return 0.0
	return smoothstep(0.0, 0.008, age) * exp(-decay * age)

static func _bubble(age: float, frequency: float, sweep: float) -> float:
	if age <= 0.0: return 0.0
	var phase := TAU * (frequency * age + 0.5 * sweep * age * age)
	return _burst(age, 38.0) * (sin(phase) + 0.12 * sin(phase * 2.0))
