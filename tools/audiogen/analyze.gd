extends SceneTree
## Development aid for the audio generator: prints numbers that stand in for ears.
##   godot --headless --path . -s res://tools/audiogen/analyze.gd -- <name filter> [more filters]
## Instrument notes (inst_<name>_<midi>.wav): loudness envelope over time, measured
## pitch against the nominal pitch in cents at several moments, and the level of the
## first harmonics shortly after the attack and later in the note.
## Everything else: loudness per second and the level in octave bands.

const Dsp := preload("res://tools/audiogen/dsp.gd")
const DIR := "res://assets/generated/audio/"
const SRF := 22050.0


func _init() -> void:
	var filters := OS.get_cmdline_user_args()
	var d := DirAccess.open(DIR)
	if d == null:
		print("no audio folder")
		quit(1)
		return
	var files := d.get_files()
	files.sort()
	for f in files:
		if not f.ends_with(".wav"):
			continue
		var hit := filters.is_empty()
		for flt in filters:
			if f.contains(flt):
				hit = true
		if not hit:
			continue
		var buf := _load(DIR + f)
		if buf.is_empty():
			print(f, ": unreadable")
			continue
		if f.begins_with("inst_"):
			_note(f, buf)
		else:
			_texture(f, buf)
	quit(0)


func _load(path: String) -> PackedFloat32Array:
	var s := AudioStreamWAV.load_from_file(ProjectSettings.globalize_path(path))
	var out := PackedFloat32Array()
	if s == null:
		return out
	var data := s.data
	var n := data.size() / 2
	out.resize(n)
	for i in n:
		out[i] = data.decode_s16(i * 2) / 32768.0
	return out


func _rms_db(buf: PackedFloat32Array, a: int, b: int) -> float:
	a = clampi(a, 0, buf.size())
	b = clampi(b, 0, buf.size())
	if b <= a:
		return -99.0
	var s := 0.0
	for i in range(a, b):
		s += buf[i] * buf[i]
	return linear_to_db(maxf(sqrt(s / (b - a)), 0.00001))


## Amplitude of the component at `freq` in a Hann-windowed stretch starting at `at`.
func _tone(buf: PackedFloat32Array, at: int, len_n: int, freq: float) -> float:
	var re := 0.0
	var im := 0.0
	var w := TAU * freq / SRF
	var wsum := 0.0
	for i in len_n:
		if at + i >= buf.size():
			break
		var win := 0.5 - 0.5 * cos(TAU * i / len_n)
		var v: float = buf[at + i] * win
		re += v * cos(w * i)
		im += v * sin(w * i)
		wsum += win
	return 2.0 * sqrt(re * re + im * im) / maxf(wsum, 1.0)


## Fundamental near `nominal` Hz: the frequency within +-60 cents that maximises the
## summed strength of the first harmonics (searched in 1-cent steps after a coarse pass).
func _pitch_cents(buf: PackedFloat32Array, at: int, len_n: int, nominal: float) -> float:
	var best := 0.0
	var best_c := 0.0
	var harmonics := mini(4, int(9000.0 / nominal))
	for coarse in range(-60, 61, 4):
		var f := nominal * pow(2.0, coarse / 1200.0)
		var s := 0.0
		for k in range(1, harmonics + 1):
			s += _tone(buf, at, len_n, f * k)
		if s > best:
			best = s
			best_c = coarse
	var fine_best := best_c
	for fine in range(int(best_c) - 4, int(best_c) + 5):
		var f := nominal * pow(2.0, fine / 1200.0)
		var s := 0.0
		for k in range(1, harmonics + 1):
			s += _tone(buf, at, len_n, f * k)
		if s > best:
			best = s
			fine_best = fine
	return fine_best


func _note(fname: String, buf: PackedFloat32Array) -> void:
	var midi := int(fname.get_basename().get_slice("_", fname.get_basename().get_slice_count("_") - 1))
	var f0 := Dsp.midi_hz(midi)
	var marks := [0.0, 0.01, 0.03, 0.1, 0.3, 0.6, 1.0, 1.5, 2.0, 2.5, 3.5]
	var line := "%-22s f0 %6.1f  env dB:" % [fname, f0]
	for i in marks.size() - 1:
		var a := int(float(marks[i]) * SRF)
		if a >= buf.size():
			break
		line += " %5.1f" % _rms_db(buf, a, int(float(marks[i + 1]) * SRF))
	print(line)
	var win := int(0.12 * SRF)
	var pl := "    pitch cents @"
	for t: float in [0.02, 0.15, 0.5, 1.0, 1.6, 2.2]:
		var at := int(t * SRF)
		if at + win >= buf.size():
			break
		pl += "  %.2fs %+3.0f" % [t, _pitch_cents(buf, at, win, f0)]
	print(pl)
	for t: float in [0.03, 0.4, 1.2]:
		var at := int(t * SRF)
		if at + win >= buf.size():
			break
		var c := _pitch_cents(buf, at, win, f0)
		var f := f0 * pow(2.0, c / 1200.0)
		var hl := "    harm @%.2fs:" % t
		var kmax := mini(14, int(10500.0 / f))
		for k in range(1, kmax + 1):
			hl += " %4.0f" % linear_to_db(maxf(_tone(buf, at, win, f * k), 0.00001))
		print(hl)


func _texture(fname: String, buf: PackedFloat32Array) -> void:
	var secs := buf.size() / SRF
	var line := "%-18s per-second dB:" % fname
	var step := 1.0 if secs > 3.0 else secs / 8.0
	var t := 0.0
	while t < secs - 0.0001:
		line += " %4.0f" % _rms_db(buf, int(t * SRF), int((t + step) * SRF))
		t += step
	print(line)
	var bl := "    octave bands dB (63 125 250 500 1k 2k 4k 8k):"
	for fc: float in [63.0, 125.0, 250.0, 500.0, 1000.0, 2000.0, 4000.0, 8000.0]:
		var band := buf.duplicate()
		Dsp.biquad(band, Dsp.bq_bandpass(fc, 1.414))
		Dsp.biquad(band, Dsp.bq_bandpass(fc, 1.414))
		bl += " %4.0f" % linear_to_db(maxf(Dsp.rms(band), 0.00001))
	print(bl)
