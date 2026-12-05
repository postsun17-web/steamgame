extends SceneTree
## Numeric vetting of sound files before they are allowed into the game:
##   godot --headless --path . -s res://tools/audiocheck.gd -- <folder> [name-filter ...]
## Prints, per WAV file: length, peak level, loudness (RMS), silence before the sound
## starts, clipped samples and DC offset, and flags anything outside the usual limits.
## It cannot judge how a sound *feels*; that is what the in-game sound test is for.


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		print("usage: audiocheck.gd -- <folder> [filter ...]")
		quit(1)
		return
	var root: String = args[0]
	var filters: Array[String] = []
	for i in range(1, args.size()):
		filters.append(args[i])
	var files: Array[String] = []
	_collect(root, files)
	files.sort()
	print("%-34s %6s %6s %6s %6s %5s %6s  %s" % ["file", "sec", "peak", "rms", "lead", "clip", "dc", "flags"])
	var flagged := 0
	var shown := 0
	for f in files:
		var rel := f.trim_prefix(root).trim_prefix("/")
		if not filters.is_empty():
			var hit := false
			for flt in filters:
				if rel.contains(flt):
					hit = true
			if not hit:
				continue
		var r := analyse(f)
		if r.is_empty():
			print("%-34s  unreadable" % rel)
			flagged += 1
			continue
		shown += 1
		var flags: Array[String] = []
		if r["clip"] > 4:
			flags.append("CLIPPING")
		if r["peak_db"] < -12.0:
			flags.append("quiet")
		if r["lead_ms"] > 40.0:
			flags.append("late-start")
		if absf(r["dc"]) > 0.02:
			flags.append("dc-offset")
		if r["rate"] < 22050:
			flags.append("low-rate")
		if not flags.is_empty():
			flagged += 1
		print("%-34s %6.2f %6.1f %6.1f %5.0fms %5d %6.3f  %s" % [rel, r["sec"], r["peak_db"], r["rms_db"], r["lead_ms"], r["clip"], r["dc"], " ".join(flags)])
	print("%d files, %d flagged" % [shown, flagged])
	quit(0)


func _collect(dir_path: String, out: Array[String]) -> void:
	var d := DirAccess.open(dir_path)
	if d == null:
		return
	for sub in d.get_directories():
		_collect(dir_path.path_join(sub), out)
	for f in d.get_files():
		if f.to_lower().ends_with(".wav"):
			out.append(dir_path.path_join(f))


static func analyse(path: String) -> Dictionary:
	var s := AudioStreamWAV.load_from_file(path)
	if s == null or s.format != AudioStreamWAV.FORMAT_16_BITS:
		return {}
	var data := s.data
	var ch := 2 if s.stereo else 1
	var n := data.size() / 2
	if n == 0:
		return {}
	var peak := 0.0
	var sum_sq := 0.0
	var sum := 0.0
	var clip := 0
	var first := -1
	for i in n:
		var v := data.decode_s16(i * 2) / 32768.0
		var a := absf(v)
		if a > peak:
			peak = a
		if a >= 0.999:
			clip += 1
		if first < 0 and a > 0.01:
			first = i
		sum_sq += v * v
		sum += v
	var frames := n / ch
	return {
		"sec": float(frames) / s.mix_rate,
		"rate": s.mix_rate,
		"stereo": s.stereo,
		"peak_db": linear_to_db(maxf(peak, 0.00001)),
		"rms_db": linear_to_db(maxf(sqrt(sum_sq / n), 0.00001)),
		"lead_ms": (float(maxi(first, 0)) / ch) / s.mix_rate * 1000.0,
		"clip": clip,
		"dc": sum / n,
	}
