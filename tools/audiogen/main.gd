extends SceneTree
## Audio generator entry point: synthesises every instrument sample and ambience loop
## the game's music uses, from scratch (no recordings, no third-party code).
##   godot --headless --path . -s res://tools/audiogen/main.gd              full build
##   godot --headless --path . -s res://tools/audiogen/main.gd -- flute     only files whose
##                                                                          name contains "flute"
## Output: 16-bit mono WAV files in res://assets/generated/audio/
##   inst_<instrument>_<midi note>.wav   one note every 3-4 semitones; the player
##                                       pitch-shifts to the notes in between
##   <drum>.wav                          unpitched single hits (drums, bell, gong ...)
##   amb_<name>.wav                      seamless ambience loops
## and the manifest audio.json that src/audio/music.gd reads.
## Every file is seeded from its own name, so a rebuild gives identical files.

const Dsp := preload("res://tools/audiogen/dsp.gd")
const Strings := preload("res://tools/audiogen/strings.gd")
const Winds := preload("res://tools/audiogen/winds.gd")
const Perc := preload("res://tools/audiogen/perc.gd")
const Ambience := preload("res://tools/audiogen/ambience.gd")

const OUT_DIR := "res://assets/generated/audio/"
const RATE := 22050

## Sampled notes per instrument (MIDI numbers) and whether the note is held by the
## player (true) or rings out on its own (false).
const INSTRUMENTS := {
	"zither_ko": {"notes": [43, 47, 50, 54, 57, 61, 64, 68, 71], "sustain": false},
	"zither_cn": {"notes": [45, 49, 52, 56, 59, 63, 66, 70, 73, 77, 80], "sustain": false},
	"zither_jp": {"notes": [45, 49, 52, 56, 59, 63, 66, 70, 73, 77], "sustain": false},
	"lute_jp": {"notes": [45, 49, 52, 56, 59, 63, 66, 70], "sustain": false},
	"flute_ko": {"notes": [55, 59, 62, 66, 69, 73, 76, 80, 83], "sustain": true},
	"flute_cn": {"notes": [60, 64, 67, 71, 74, 78, 81, 85, 88], "sustain": true},
	"flute_jp": {"notes": [50, 54, 57, 61, 64, 68, 71, 75, 78], "sustain": true},
	"bowed": {"notes": [55, 59, 62, 66, 69, 73, 76, 80, 83], "sustain": true},
}
const DRUMS: Array[String] = ["drum_low", "drum_high", "drum_rim", "wood_block", "bell", "gong", "clapper"]
const AMBIENCE: Array[String] = ["sea", "wind", "rain", "birds", "crickets", "market", "fire", "battle"]

var _files := 0
var _bytes := 0


func _init() -> void:
	var filter := ""
	for a in OS.get_cmdline_user_args():
		if a != "":
			filter = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var t0 := Time.get_ticks_msec()

	for inst: String in INSTRUMENTS:
		var notes: Array = INSTRUMENTS[inst]["notes"]
		for m: int in notes:
			var fname := "inst_%s_%d" % [inst, m]
			if filter != "" and not fname.contains(filter):
				continue
			seed(fname.hash())
			var buf: PackedFloat32Array
			match inst:
				"zither_ko": buf = Strings.zither_ko(m)
				"zither_cn": buf = Strings.zither_cn(m)
				"zither_jp": buf = Strings.zither_jp(m)
				"lute_jp": buf = Strings.lute_jp(m)
				"flute_ko": buf = Winds.flute_ko(m)
				"flute_cn": buf = Winds.flute_cn(m)
				"flute_jp": buf = Winds.flute_jp(m)
				_: buf = Winds.bowed(m)
			_save(fname, buf)

	for d in DRUMS:
		if filter != "" and not d.contains(filter):
			continue
		seed(d.hash())
		var buf: PackedFloat32Array
		match d:
			"drum_low": buf = Perc.drum_low()
			"drum_high": buf = Perc.drum_high()
			"drum_rim": buf = Perc.drum_rim()
			"wood_block": buf = Perc.wood_block()
			"bell": buf = Perc.bell()
			"gong": buf = Perc.gong()
			_: buf = Perc.clapper()
		_save(d, buf)

	for a in AMBIENCE:
		var fname := "amb_" + a
		if filter != "" and not fname.contains(filter):
			continue
		seed(fname.hash())
		var buf: PackedFloat32Array
		match a:
			"sea": buf = Ambience.sea()
			"wind": buf = Ambience.wind()
			"rain": buf = Ambience.rain()
			"birds": buf = Ambience.birds()
			"crickets": buf = Ambience.crickets()
			"market": buf = Ambience.market()
			"fire": buf = Ambience.fire()
			_: buf = Ambience.battle()
		_save(fname, buf)

	_write_manifest()
	print("audiogen: %d files, %.2f MB in %.1fs" % [_files, _bytes / 1048576.0, (Time.get_ticks_msec() - t0) / 1000.0])
	quit(0)


func _save(fname: String, buf: PackedFloat32Array) -> void:
	var written := Dsp.write_wav(OUT_DIR + fname + ".wav", buf, RATE)
	if written == 0:
		push_error("audiogen: could not write " + fname)
		return
	_files += 1
	_bytes += written
	print("  %-22s %5.2fs  peak %5.1f dB  rms %5.1f dB  %4d KB" % [
		fname + ".wav", float(buf.size()) / RATE, linear_to_db(maxf(Dsp.peak(buf), 0.00001)),
		linear_to_db(maxf(Dsp.rms(buf), 0.00001)), written / 1024])


## The manifest always lists the full set, also when a filter limited what was rebuilt.
func _write_manifest() -> void:
	var manifest := {
		"rate": RATE,
		"instruments": INSTRUMENTS,
		"drums": DRUMS,
		"ambience": AMBIENCE,
	}
	var f := FileAccess.open(OUT_DIR + "audio.json", FileAccess.WRITE)
	if f == null:
		push_error("audiogen: could not write audio.json")
		return
	f.store_string(JSON.stringify(manifest, "\t"))
	f.close()
