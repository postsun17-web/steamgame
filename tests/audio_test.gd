extends SceneTree
## Headless check of the generated audio and of the music sequencer:
##   godot --headless --path . -s res://tests/audio_test.gd
##   godot --headless --path . -s res://tests/audio_test.gd -- score=<setting id>[,<mood>[,<seconds>]]
## The plain run verifies that every file named in audio.json exists and loads, then
## drives res://src/audio/music.gd through its whole public interface (title, all
## twelve settings, moods, ambience, previews, unknown names, stop) and counts the
## notes it schedules. Music time is simulated with Music.tick(), so minutes of music
## take a moment. Exit code 1 when any check fails.
## The score mode prints the notes one setting plays, as text, to read what the
## sequencer composes.

const DIR := "res://assets/generated/audio/"
const MUSIC := "res://src/audio/music.gd"
const SETTINGS: Array[String] = [
	"korea_silla", "korea_goryeo", "korea_joseon1", "korea_joseon2",
	"china_tang", "china_song", "china_ming", "china_qing",
	"japan_heian", "japan_kamakura", "japan_muromachi", "japan_edo",
]
const MOODS: Array[String] = ["calm", "busy", "tense", "festive"]
const LEADS := {"korea": "zither_ko", "china": "zither_cn", "japan": "zither_jp"}
const FRAME := 1.0 / 60.0

var _fails := 0
var _checks := 0
var _music: Node = null
var _by_sound: Dictionary = {}
var _log: Array[String] = []
var _logging := false
var _clock := 0.0
var _last_note := -1.0
var _max_gap := 0.0


func _initialize() -> void:
	_run()


func check(cond: bool, what: String) -> void:
	_checks += 1
	if not cond:
		_fails += 1
		print("  FAIL: ", what)


func _on_note(sound: String, midi: float, velocity: float) -> void:
	_by_sound[sound] = int(_by_sound.get(sound, 0)) + 1
	if _last_note >= 0.0:
		_max_gap = maxf(_max_gap, _clock - _last_note)
	_last_note = _clock
	if _logging:
		_log.append("%7.2fs  %-11s %6.2f  vel %.2f" % [_clock, sound, midi, velocity])


## Runs `seconds` of music time; lets a real frame pass now and then so the engine's
## own processing (players, signals) is exercised too.
func _simulate(seconds: float) -> void:
	var frames := int(seconds / FRAME)
	for i in frames:
		_music.tick(FRAME)
		_clock += FRAME
		if i % 240 == 239:
			await process_frame
	await process_frame


func _counts(names: Array) -> int:
	var n := 0
	for k: String in names:
		n += int(_by_sound.get(k, 0))
	return n


func _run() -> void:
	await process_frame
	var score := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("score="):
			score = a.substr(6)
	var t0 := Time.get_ticks_msec()
	var files_ok := _check_files()
	var script: GDScript = load(MUSIC)
	check(script != null, "music.gd loads")
	if script == null:
		await _finish(t0)
		return
	_music = script.new()
	# Every call must be harmless before the node is in the tree.
	check(not _music.is_ready(), "is_ready() is false before the node is ready")
	_music.play_title()
	_music.play_setting("korea_silla")
	_music.set_mood("festive")
	_music.set_ambience({"sea": 1.0})
	_music.preview("instrument", "zither_ko")
	_music.preview("style", "japan")
	_music.stop()
	_music.set_mood("calm")
	_music.set_ambience({})
	_music.tick(FRAME)
	_music.note_played.connect(_on_note)
	root.add_child(_music)
	# Compare the same composition sequence on every regression run.
	_music._rng.seed = 828
	await process_frame
	check(_music.is_ready() == files_ok, "is_ready() matches the state of the files")
	if not _music.is_ready():
		print("music is not ready (audio files missing?) - run tools\\run.ps1 audio first")
		check(false, "music ready")
		await _finish(t0)
		return
	if score != "":
		await _print_score(score)
		await _cleanup()
		quit(0)
		return

	var inst: Array[String] = _music.instrument_names()
	var drums: Array[String] = _music.drum_names()
	var amb: Array[String] = _music.ambience_names()
	var styles: Array[String] = _music.style_names()
	check(inst.size() == 8, "8 instruments (got %d)" % inst.size())
	check(drums.size() == 7, "7 drums (got %d)" % drums.size())
	check(amb.size() == 8, "8 ambience loops (got %d)" % amb.size())
	check(styles == ["korea", "china", "japan"], "style names")

	print("\nnotes scheduled (simulated time):")
	# title
	var before: int = _music.notes_played
	_by_sound.clear()
	_music.play_title()
	await _simulate(60.0)
	var title_notes: int = _music.notes_played - before
	print("  %-16s %4d notes in 60 s  %s" % ["title", title_notes, _summary()])
	check(title_notes >= 15, "title plays notes (%d)" % title_notes)
	check(int(_by_sound.get("zither_ko", 0)) > 0, "title uses the Korean zither")

	# all twelve settings, calm
	var per_nation := {"korea": 0, "china": 0, "japan": 0}
	for id in SETTINGS:
		before = _music.notes_played
		_by_sound.clear()
		_music.play_setting(id)
		await _simulate(3.0)               # the change-over from the previous music
		_last_note = -1.0
		_max_gap = 0.0
		await _simulate(177.0)
		var got: int = _music.notes_played - before
		var nation := id.get_slice("_", 0)
		per_nation[nation] = int(per_nation[nation]) + got
		print("  %-16s %4d notes in 180 s, longest pause %4.1f s  %s" % [id, got, _max_gap, _summary()])
		check(got >= 40, "%s plays notes (%d)" % [id, got])
		check(_max_gap < 16.0, "%s never falls silent for long (%.1f s between notes)" % [id, _max_gap])
		check(int(_by_sound.get(LEADS[nation], 0)) > 0, "%s uses its lead instrument" % id)
		check(str(_music._current) == id, "%s is the current music" % id)

	# moods on one setting per nation
	print("\nmoods (notes per minute, percussion strokes per minute):")
	var perc_names: Array = ["drum_low", "drum_high", "drum_rim", "wood_block", "clapper", "gong", "bell"]
	for id in ["korea_joseon2", "china_ming", "japan_edo"]:
		_music.play_setting(id)
		await _simulate(4.0)
		var line := "  %-16s" % id
		var rates: Dictionary = {}
		for mood in MOODS:
			_music.set_mood(mood)
			await _simulate(40.0)      # let the mood settle and a new section begin
			before = _music.notes_played
			_by_sound.clear()
			await _simulate(120.0)
			var got: int = _music.notes_played - before
			rates[mood] = got / 2.0
			line += "  %s %3d / %3d" % [mood, got / 2, _counts(perc_names) / 2]
			check(got > 10, "%s keeps playing in mood %s (%d)" % [id, mood, got])
		print(line)
		check(float(rates["festive"]) > float(rates["calm"]), "%s: festive is busier than calm" % id)
	_music.set_mood("no-such-mood")
	_music.set_mood("calm")

	# ambience mixer
	_music.set_ambience({"sea": 0.8, "birds": 0.5, "no_such_loop": 1.0, "wind": "loud"})
	await _simulate(3.0)
	var cur: Dictionary = _music._amb_cur
	check(absf(float(cur["sea"]) - 0.8) < 0.01, "sea ambience reaches 0.8 (%.2f)" % float(cur["sea"]))
	check(absf(float(cur["birds"]) - 0.5) < 0.01, "birds ambience reaches 0.5")
	check(float(cur["wind"]) == 0.0, "a non-numeric level is treated as 0")
	_music.set_ambience({"rain": 1.0})
	await _simulate(1.0)
	check(float(cur["sea"]) > 0.0 and float(cur["sea"]) < 0.8, "sea is fading (%.2f)" % float(cur["sea"]))
	await _simulate(2.0)
	check(float(cur["sea"]) == 0.0 and absf(float(cur["rain"]) - 1.0) < 0.01, "cross-fade to rain finished")
	_music.set_ambience({})
	await _simulate(2.5)
	var silent := true
	for n in amb:
		if float(cur[n]) != 0.0:
			silent = false
	check(silent, "all ambience faded out")

	# previews
	before = _music.notes_played
	for n in inst:
		_music.preview("instrument", n)
		await _simulate(4.0)
	for n in drums:
		_music.preview("drum", n)
		await _simulate(1.5)
	check(_music.notes_played - before > inst.size() * 8, "instrument and drum previews play")
	_music.preview("ambience", "sea")
	await _simulate(2.0)
	check(_music._pv_amb_left > 0.0, "ambience preview running")
	await _simulate(5.0)
	check(_music._pv_amb_left <= 0.0, "ambience preview ended")
	_music.play_setting("china_song")
	await _simulate(5.0)
	for s in styles:
		before = _music.notes_played
		_by_sound.clear()
		_music.preview("style", s)
		await _simulate(14.0)
		var got: int = _music.notes_played - before
		print("  style preview %-6s %3d notes in 14 s  %s" % [s, got, _summary()])
		check(got >= 12, "style preview %s plays (%d)" % [s, got])
		check(int(_by_sound.get(LEADS[s], 0)) > 0, "style preview %s uses its lead" % s)
	await _simulate(8.0)
	check(str(_music._current) == "china_song" and bool(_music._playing), "music resumes after a style preview")

	# unknown names and repeated calls
	_music.preview("instrument", "kazoo")
	_music.preview("drum", "anvil")
	_music.preview("ambience", "traffic")
	_music.preview("style", "mars")
	_music.preview("hologram", "x")
	for i in 5:
		_music.play_setting("japan_heian")
	await _simulate(6.0)
	check(str(_music._current) == "japan_heian", "repeated play_setting is stable")
	before = _music.notes_played
	_music.play_setting("atlantis_bronze")
	await _simulate(30.0)
	check(_music.notes_played > before, "unknown setting id still plays something")
	_music.play_setting("japan_future")
	_music.play_setting("")
	_music.play_title()
	_music.play_title()
	await _simulate(10.0)
	check(str(_music._current) == "title", "title after a burst of requests")

	# stop
	_music.stop()
	_music.stop()
	await _simulate(4.0)
	before = _music.notes_played
	await _simulate(20.0)
	check(_music.notes_played == before, "no notes after stop()")
	check(not bool(_music._playing), "sequencer halted after stop()")
	_music.play_setting("korea_goryeo")
	await _simulate(15.0)
	check(_music.notes_played > before, "music starts again after stop()")
	_music.stop()
	await _simulate(3.0)

	print("\nper style, 4 settings x 180 s: korea %d, china %d, japan %d notes" % [per_nation["korea"], per_nation["china"], per_nation["japan"]])
	await _finish(t0)


func _summary() -> String:
	var keys := _by_sound.keys()
	keys.sort()
	var parts: Array[String] = []
	for k: String in keys:
		parts.append("%s %d" % [k, int(_by_sound[k])])
	return "(" + ", ".join(parts) + ")"


func _finish(t0: int) -> void:
	print("\naudio test: %d checks, %d failed, %.1fs" % [_checks, _fails, (Time.get_ticks_msec() - t0) / 1000.0])
	await _cleanup()
	quit(1 if _fails > 0 else 0)


## Leaves nothing behind at exit: the node, its players and their streams.
func _cleanup() -> void:
	if _music != null:
		_music.stop()
		if _music.is_inside_tree():
			_music.queue_free()
		else:
			_music.free()
		_music = null
	# The audio server lets go of stopped playbacks on its own thread; give it a moment
	# of real time, or the engine reports them as leaked when it exits.
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < 400:
		await process_frame


## Every file the manifest names must exist, load, and be 16-bit mono at its rate.
func _check_files() -> bool:
	var path := DIR + "audio.json"
	check(FileAccess.file_exists(path), "audio.json exists")
	if not FileAccess.file_exists(path):
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	check(parsed is Dictionary, "audio.json parses")
	if not (parsed is Dictionary):
		return false
	var manifest: Dictionary = parsed
	var rate := int(manifest.get("rate", 0))
	var names: Array[String] = []
	var insts: Dictionary = manifest.get("instruments", {})
	for iname: String in insts:
		var entry: Dictionary = insts[iname]
		check(entry.has("sustain"), "%s has a sustain flag" % iname)
		for m: Variant in entry.get("notes", []):
			names.append("inst_%s_%d" % [iname, int(m)])
	for d: Variant in manifest.get("drums", []):
		names.append(str(d))
	for a: Variant in manifest.get("ambience", []):
		names.append("amb_" + str(a))
	var bad := 0
	var bytes := 0
	for n in names:
		var file := DIR + n + ".wav"
		var s: AudioStreamWAV = null
		if FileAccess.file_exists(file):
			s = AudioStreamWAV.load_from_file(ProjectSettings.globalize_path(file))
		var ok := s != null and s.format == AudioStreamWAV.FORMAT_16_BITS and not s.stereo \
			and s.mix_rate == rate and s.data.size() > 2000
		if ok:
			bytes += s.data.size()
		else:
			bad += 1
			print("  FAIL: ", n, ".wav missing or not 16-bit mono at ", rate, " Hz")
	check(bad == 0, "all %d files in audio.json load" % names.size())
	print("audio files: %d listed, %d bad, %.2f MB of samples at %d Hz" % [names.size(), bad, bytes / 1048576.0, rate])
	return bad == 0


## Prints what one setting plays: time, instrument, MIDI pitch, velocity.
func _print_score(spec: String) -> void:
	var parts := spec.split(",")
	var id := parts[0]
	var mood := parts[1] if parts.size() > 1 else "calm"
	var seconds := float(parts[2]) if parts.size() > 2 else 60.0
	_music.set_mood(mood)
	if id == "title":
		_music.play_title()
	else:
		_music.play_setting(id)
	_logging = true
	_clock = 0.0
	_last_note = -1.0
	_max_gap = 0.0
	await _simulate(seconds)
	_logging = false
	var cfg: Dictionary = _music._cfg
	print("score of %s, mood %s: mode %s, tonic %d, second %s" % [id, mood, _music._mode, int(cfg.get("tonic", 0)), _music._second_inst])
	for line in _log:
		print(line)
	print("%d notes in %.0f s, longest pause %.1f s  %s" % [_log.size(), seconds, _max_gap, _summary()])
