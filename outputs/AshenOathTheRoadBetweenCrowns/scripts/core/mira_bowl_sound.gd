extends RefCounted

## The ceramic foot meets wood once. Water settles against the inside rim.
static var _contact: AudioStreamWAV

static func on_sill() -> AudioStreamWAV:
	if _contact != null: return _contact
	const RATE := 16000
	const SECONDS := 0.32
	var frames := roundi(RATE * SECONDS)
	var pcm := PackedByteArray()
	pcm.resize(frames * 2)
	for frame in frames:
		var t := float(frame) / RATE
		var wood := 0.26 * sin(TAU * 205.0 * t) * exp(-83.0 * t)
		var glaze := 0.24 * sin(TAU * 1115.0 * t) * exp(-48.0 * t)
		glaze += 0.13 * sin(TAU * 1827.0 * t) * exp(-64.0 * t)
		var wet := maxf(0.0, t - 0.064)
		var ripple := 0.084 * sin(TAU * (620.0 * wet + 610.0 * wet * wet)) * exp(-24.0 * wet)
		var finish := smoothstep(0.0, 0.002, t) * (1.0 - smoothstep(0.255, SECONDS, t))
		pcm.encode_s16(frame * 2, roundi((wood + glaze + ripple) * finish * 32767.0))
	_contact = AudioStreamWAV.new()
	_contact.format = AudioStreamWAV.FORMAT_16_BITS
	_contact.mix_rate = RATE
	_contact.data = pcm
	return _contact
