extends RefCounted
## Original procedural score and foley. All waveforms are synthesized locally,
## not sampled from recordings; the exact cue IDs select distinct arrangements.
const RATE := 16000
const TAU_F := 6.283185307179586

static func render(folder: String, id: String) -> AudioStreamWAV:
	var samples: PackedFloat32Array
	if folder == "music":
		samples = _music(id)
	else:
		samples = _effect(id)
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	var peak := 0.8
	for value in samples:
		peak = maxf(peak, absf(value))
	var gain := 0.82 / peak
	for i in samples.size():
		bytes.encode_s16(i * 2, roundi(clampf(samples[i] * gain, -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.data = bytes
	return stream

static func _freq(midi: float) -> float:
	return 440.0 * pow(2.0, (midi - 69.0) / 12.0)

static func _tone(buf: PackedFloat32Array, start: float, duration: float, midi: float, gain: float, kind: String) -> void:
	var at := roundi(start * RATE)
	var count := roundi(duration * RATE)
	var f := _freq(midi)
	for j in count:
		var t := float(j) / RATE
		var x := TAU_F * f * t
		var value := 0.0
		var envelope := minf(1.0, t / 0.012) * minf(1.0, (duration - t) / 0.08)
		match kind:
			"pluck":
				value = (sin(x) + 0.42 * sin(2.0 * x) * exp(-t * 3.0) + 0.15 * sin(3.0 * x)) * exp(-t * 3.4)
			"bell":
				value = (0.8 * sin(x) + 0.27 * sin(x * 2.01) + 0.20 * sin(x * 2.76) * exp(-t * 4.0)) * exp(-t * 2.3)
			"drum":
				value = (sin(TAU_F * (56.0 * t + 4.0 * (1.0 - exp(-t * 10.0)))) + 0.20 * sin(x * 2.0)) * exp(-t * 16.0)
			"flute":
				var y := x + 0.18 * sin(TAU_F * 5.0 * t)
				value = 0.9 * sin(y) + 0.18 * sin(y * 2.0) + 0.06 * sin(y * 3.0)
				envelope *= minf(1.0, t / 0.11)
			_:
				value = 0.8 * sin(x) + 0.12 * sin(x * 2.002)
				envelope *= minf(1.0, t / 0.22)
		buf[(at + j) % buf.size()] += value * envelope * gain

static func _music(id: String) -> PackedFloat32Array:
	var bpm := 84.0
	var root := 50
	var motif := [0, 3, 2, 4, 2, 1, 0, 4]
	if id == "kupala_prep":
		bpm = 104.0
		root = 57
		motif = [0, 2, 4, 5, 4, 3, 2, 1]
	elif id == "ritual_theme":
		bpm = 78.0
		root = 50
		motif = [0, 4, 3, 2, 0, 2, 5, 4]
	var beat := 60.0 / bpm
	var buf := PackedFloat32Array()
	buf.resize(roundi(beat * 32.0 * RATE))
	var scale := [0, 2, 3, 5, 7, 9, 10]
	var chords := [0, 3, 0, 4, 5, 3, 4, 0]
	for bar in 8:
		var begin := float(bar * 4) * beat
		var chord: int = chords[bar]
		_tone(buf, begin, beat * 4.02, root + int(scale[chord]) - 12, 0.10, "drone")
		_tone(buf, begin, beat * 4.0, root + int(scale[chord]) - 5, 0.04, "drone")
		for j in 4:
			var st := begin + float(j) * beat
			_tone(buf, st, beat * 0.96, root + int(scale[(chord + j * 2) % 7]), 0.13, "pluck")
			var degree: int = motif[(bar * 2 + j) % motif.size()]
			if bar == 7 and j >= 2:
				degree = 0
			var kind := "pluck" if id == "martyn_theme" else ("bell" if id == "ritual_theme" and j == 0 else "flute")
			_tone(buf, st + beat * 0.04, beat * 0.9, root + int(scale[degree]) + 12, 0.14, kind)
			if id != "martyn_theme" and j % 2 == 0:
				_tone(buf, st, 0.22, 36, 0.08, "drum")
	var dry := buf.duplicate()
	var n := buf.size()
	var delay := roundi(RATE * 0.21)
	for i in n:
		buf[i] += dry[(i - delay + n) % n] * 0.17
	_edges(buf, 0.012)
	return buf

static func _effect(id: String) -> PackedFloat32Array:
	var duration := 1.0
	match id:
		"string_pluck": duration = 1.2
		"boards_creak": duration = 1.6
		"descend": duration = 2.1
		"wind_syllable": duration = 2.3
		"house_bind": duration = 2.4
		"ui_click": duration = 0.16
		"ui_success": duration = 0.7
		"ui_spell": duration = 1.1
	var buf := PackedFloat32Array()
	buf.resize(roundi(duration * RATE))
	match id:
		"string_pluck":
			_tone(buf, 0.0, 1.15, 62, 0.55, "pluck")
			_tone(buf, 0.08, 0.95, 69, 0.23, "pluck")
		"boards_creak", "wind_syllable":
			var rnd := RandomNumberGenerator.new()
			rnd.seed = id.hash()
			var smooth := 0.0
			for i in buf.size():
				var t := float(i) / RATE
				var env := pow(sin(PI * t / duration), 1.5)
				smooth = smooth * 0.94 + rnd.randf_range(-1.0, 1.0) * 0.06
				if id == "boards_creak":
					buf[i] = env * (0.4 * smooth + 0.18 * sin(TAU_F * (105.0 * t + 15.0 * sin(t * 5.0))) * pow(sin(t * 7.0), 2.0))
				else:
					buf[i] = env * (0.35 * smooth + 0.10 * sin(TAU_F * (180.0 * t + 25.0 * t * t)))
			if id == "wind_syllable":
				_tone(buf, 0.45, 1.65, 76, 0.22, "bell")
		"descend":
			for j in 5:
				_tone(buf, 0.22 + float(j) * 0.28, 0.23, 40 - j, 0.30, "drum")
		"house_bind":
			var notes := [50, 57, 62, 66]
			for j in notes.size():
				_tone(buf, float(j) * 0.12, duration - float(j) * 0.12 - 0.05, notes[j], 0.18, "bell")
			_tone(buf, 0.3, 1.9, 38, 0.14, "drone")
		"ui_click":
			_tone(buf, 0.005, 0.13, 81, 0.18, "pluck")
		"ui_success":
			_tone(buf, 0.0, 0.45, 69, 0.2, "bell")
			_tone(buf, 0.15, 0.48, 74, 0.16, "bell")
		"ui_spell":
			_tone(buf, 0.0, 0.9, 74, 0.18, "bell")
			_tone(buf, 0.12, 0.9, 81, 0.11, "flute")
	_edges(buf, 0.005)
	return buf

static func _edges(buf: PackedFloat32Array, seconds: float) -> void:
	var edge := mini(roundi(seconds * RATE), buf.size() / 2)
	for i in edge:
		var gain := float(i) / edge
		buf[i] *= gain
		buf[buf.size() - 1 - i] *= gain
