extends SceneTree
## Numeric check of the ambience loop seams:
##   godot --headless --path . -s res://tools/audiogen/loopcheck.gd
## For every amb_*.wav it compares what happens at the loop point (last sample -> first
## sample) with what happens everywhere else inside the file:
##   step    jump between the last and the first sample, as a multiple of the typical
##           (RMS) sample-to-sample step of the whole file; "max" is the largest
##           multiple found anywhere inside the file
##   bend    the same for the second difference (a kink in the slope)
##   level   loudness of the last 100 ms minus the first 100 ms, next to the typical
##           and largest difference between neighbouring 100 ms windows inside the file
##   bright  the same for the high-frequency content (RMS of the first difference)
## A seam is inaudible when its numbers stay inside the file's own range.

const DIR := "res://assets/generated/audio/"


func _init() -> void:
	var d := DirAccess.open(DIR)
	if d == null:
		print("no audio folder")
		quit(1)
		return
	var files := d.get_files()
	files.sort()
	var bad := 0
	print("%-18s %14s %14s %24s %24s" % ["file", "step (max)", "bend (max)", "level dB (typ / max)", "bright dB (typ / max)"])
	for f in files:
		if not (f.begins_with("amb_") and f.ends_with(".wav")):
			continue
		var s := AudioStreamWAV.load_from_file(ProjectSettings.globalize_path(DIR + f))
		if s == null:
			print(f, ": unreadable")
			bad += 1
			continue
		var data := s.data
		var n := data.size() / 2
		var x := PackedFloat32Array()
		x.resize(n)
		for i in n:
			x[i] = data.decode_s16(i * 2) / 32768.0
		# sample-to-sample statistics inside the file
		var d1_sq := 0.0
		var d1_max := 0.0
		var d2_sq := 0.0
		var d2_max := 0.0
		for i in range(1, n - 1):
			var a: float = x[i] - x[i - 1]
			var b: float = x[i + 1] - 2.0 * x[i] + x[i - 1]
			d1_sq += a * a
			d2_sq += b * b
			d1_max = maxf(d1_max, absf(a))
			d2_max = maxf(d2_max, absf(b))
		var d1_rms := sqrt(d1_sq / (n - 2))
		var d2_rms := sqrt(d2_sq / (n - 2))
		var step := absf(x[0] - x[n - 1])
		var bend := maxf(absf(x[0] - 2.0 * x[n - 1] + x[n - 2]), absf(x[1] - 2.0 * x[0] + x[n - 1]))
		# 100 ms windows
		var win := int(0.1 * s.mix_rate)
		var count := n / win
		var lev: Array[float] = []
		var bri: Array[float] = []
		for w in count:
			var sq := 0.0
			var dq := 0.0
			var base := w * win if w < count - 1 else n - win
			for i in range(base, base + win):
				sq += x[i] * x[i]
				if i > base:
					var dd: float = x[i] - x[i - 1]
					dq += dd * dd
			lev.append(linear_to_db(maxf(sqrt(sq / win), 0.00003)))
			bri.append(linear_to_db(maxf(sqrt(dq / win), 0.00003)))
		var lev_typ := 0.0
		var lev_max := 0.0
		var bri_typ := 0.0
		var bri_max := 0.0
		for w in count - 1:
			var dl := absf(lev[w + 1] - lev[w])
			var db := absf(bri[w + 1] - bri[w])
			lev_typ += dl
			bri_typ += db
			lev_max = maxf(lev_max, dl)
			bri_max = maxf(bri_max, db)
		lev_typ /= count - 1
		bri_typ /= count - 1
		var lev_seam := lev[count - 1] - lev[0]
		var bri_seam := bri[count - 1] - bri[0]
		var ok := step <= d1_max and bend <= d2_max and absf(lev_seam) <= lev_max + 0.01 and absf(bri_seam) <= bri_max + 0.01
		if not ok:
			bad += 1
		print("%-18s %5.2f (%5.1f) %6.2f (%5.1f) %+7.2f (%4.2f / %5.2f) %+7.2f (%4.2f / %5.2f)  %s" % [
			f, step / d1_rms, d1_max / d1_rms, bend / d2_rms, d2_max / d2_rms,
			lev_seam, lev_typ, lev_max, bri_seam, bri_typ, bri_max, "ok" if ok else "SEAM"])
	print("%d loop(s) with a seam outside the file's own range" % bad)
	quit(0)
