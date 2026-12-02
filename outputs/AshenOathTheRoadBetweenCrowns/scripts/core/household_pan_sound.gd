extends RefCounted

## A single impact on a shallow iron pan. Its short, unevenly spaced modes
## share one onset, so the fading ring cannot be mistaken for a second blow.
const FIRST_BLOW := 0.075
const BETWEEN_BLOWS := 0.125
const QUICK_BLOWS := 9
static var _ring: AudioStreamWAV
static var _attempt: AudioStreamWAV

static func stream() -> AudioStreamWAV:
	if _ring != null: return _ring
	const RATE := 16000
	const LENGTH := 0.31
	var frames := int(RATE * LENGTH)
	var pcm := PackedByteArray()
	pcm.resize(frames * 2)
	for i in frames:
		var t := float(i) / RATE
		var low := 0.40 * sin(TAU * 374.0 * t) * exp(-16.0 * t)
		var rim := 0.25 * sin(TAU * 951.0 * t) * exp(-22.0 * t)
		var bright := 0.13 * sin(TAU * 1543.0 * t) * exp(-34.0 * t)
		var contact := 0.13 * sin(TAU * 2461.0 * t) * exp(-189.0 * t)
		var envelope := minf(1.0, t / 0.0015) * minf(1.0, (LENGTH - t) / 0.025)
		pcm.encode_s16(i * 2, roundi((low + rim + bright + contact) * envelope * 32767.0))
	_ring = AudioStreamWAV.new()
	_ring.format = AudioStreamWAV.FORMAT_16_BITS
	_ring.mix_rate = RATE
	_ring.stereo = false
	_ring.data = pcm
	return _ring

## Nine copies of the actual hit, on one audio clock. Frame skips cannot
## merge several starts or play back a late burst after the work is canceled.
static func rehearsal() -> AudioStreamWAV:
	if _attempt != null: return _attempt
	var strike := stream()
	var hit := strike.data
	var frames := hit.size() / 2
	var last := roundi((FIRST_BLOW + (QUICK_BLOWS - 1) * BETWEEN_BLOWS) * strike.mix_rate)
	var pcm := PackedByteArray()
	pcm.resize((last + frames) * 2)
	for blow in QUICK_BLOWS:
		var onset := roundi((FIRST_BLOW + blow * BETWEEN_BLOWS) * strike.mix_rate)
		for sample in frames:
			var at := (onset + sample) * 2
			var mixed := pcm.decode_s16(at) + hit.decode_s16(sample * 2)
			pcm.encode_s16(at, clampi(mixed, -32768, 32767))
	_attempt = AudioStreamWAV.new()
	_attempt.format = strike.format
	_attempt.mix_rate = strike.mix_rate
	_attempt.stereo = false
	_attempt.data = pcm
	return _attempt
