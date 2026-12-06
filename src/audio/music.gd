extends Node
## Autoload "Music": endless generative music in Korean, Chinese and Japanese
## traditional idioms, plus the ambience loop mixer.
##
## Nothing here is a recording or a fixed tune. The instrument notes and ambience loops
## are synthesised by tools/audiogen (see assets/generated/audio/audio.json); this node
## composes while it plays:
##  - a piece picks a pentatonic mode, three short motifs and a plan of sections;
##  - sections differ in metre, tempo, density and in who plays;
##  - phrases are built from the motifs (repeated, moved within the scale, inverted,
##    stretched) and close on a resting tone, followed by silence;
##  - the texture is heterophony: one melody, and a second instrument that plays the
##    same line simplified, ornamented or a little late, an octave apart. No chords.
## Notes are played by pitch-shifting the nearest sampled note on a pooled player.
## A beat clock in _process schedules everything; tempo and density follow the mood.

const AUDIO_DIR := "res://assets/generated/audio/"
const MANIFEST_PATH := AUDIO_DIR + "audio.json"
const POOL_SIZE := 16
const FADE_IN := 0.5
const FADE_OUT := 1.6
const AMBIENCE_FADE := 2.0
const LOOKAHEAD_BEATS := 1.6
const STYLE_PREVIEW_SECONDS := 15.0
## Longest run of melody slots without a new note, in seconds (rests and "ma" together).
const MAX_SILENCE := 7.0

const NATIONS: Array[String] = ["korea", "china", "japan"]

## energy: where the tempo sits inside a metre's range; density: how busy the melody
## is; perc: how much of the drum cycle is played.
const MOODS := {
	"calm": {"energy": 0.1, "density": 0.3, "perc": 0.25},
	"busy": {"energy": 0.5, "density": 0.52, "perc": 0.6},
	"tense": {"energy": 0.72, "density": 0.48, "perc": 0.85},
	"festive": {"energy": 1.0, "density": 0.75, "perc": 1.0},
}

## Semitones above the tonic.
const SCALES := {
	"pyeongjo": [0, 2, 5, 7, 9], "gyemyeonjo": [0, 3, 5, 7, 10],
	"gong": [0, 2, 4, 7, 9], "shang": [0, 2, 5, 7, 10], "zhi": [0, 2, 5, 7, 9], "yu": [0, 3, 5, 7, 10],
	"yo": [0, 2, 5, 7, 9], "in": [0, 1, 5, 7, 8], "hirajoshi": [0, 2, 3, 7, 8], "insen": [0, 1, 5, 7, 10],
}
const DARK_MODES: Array[String] = ["gyemyeonjo", "yu", "shang", "in", "hirajoshi", "insen"]

## steps: grid steps per cycle; sub: steps per beat; slot: steps per motif slot;
## bpm: beats per minute from calm to festive; strong: accented steps of the cycle.
const METRES := {
	"jungmori": {"steps": 24, "sub": 2, "slot": 8, "bpm": [80.0, 92.0], "strong": [0, 16]},
	"gutgeori": {"steps": 12, "sub": 3, "slot": 6, "bpm": [58.0, 72.0], "strong": [0, 6]},
	"jajinmori": {"steps": 12, "sub": 3, "slot": 6, "bpm": [90.0, 116.0], "strong": [0, 6]},
	"semachi": {"steps": 9, "sub": 3, "slot": 9, "bpm": [64.0, 84.0], "strong": [0]},
	"sizhu": {"steps": 16, "sub": 4, "slot": 8, "bpm": [54.0, 92.0], "strong": [0, 8]},
	"ma": {"steps": 16, "sub": 2, "slot": 8, "bpm": [50.0, 62.0], "strong": [0]},
}

## Korean drum cycles as [step, stroke, weight]. Strokes: deong = both heads, kung = low
## head, deok = stick head, ttak = rim, gideok = grace + stick, roll = bouncing stick.
## A stroke sounds when its weight clears a threshold that drops as the percussion
## level rises, so a calm city hears only the skeleton of the cycle.
const JANGDAN := {
	"jungmori": [[0, "deong", 1.0], [2, "kung", 0.5], [4, "ttak", 0.45], [6, "kung", 0.5], [8, "ttak", 0.45],
		[10, "ttak", 0.4], [12, "kung", 0.6], [14, "kung", 0.45], [16, "deok", 0.95], [18, "kung", 0.55], [20, "kung", 0.4]],
	"gutgeori": [[0, "deong", 1.0], [2, "gideok", 0.5], [3, "kung", 0.6], [4, "roll", 0.4],
		[6, "kung", 0.8], [8, "gideok", 0.5], [9, "kung", 0.6], [10, "roll", 0.4]],
	"jajinmori": [[0, "deong", 1.0], [3, "kung", 0.6], [6, "kung", 0.75], [8, "deok", 0.55], [9, "kung", 0.6]],
	"semachi": [[0, "deong", 1.0], [3, "deong", 0.7], [5, "deok", 0.5], [6, "kung", 0.65], [8, "deok", 0.5]],
}
## Which Korean cycles suit which mood (weights).
const KOREA_METRES := {
	"calm": {"jungmori": 1.0, "gutgeori": 1.0, "semachi": 0.6},
	"busy": {"gutgeori": 1.2, "semachi": 1.0, "jungmori": 0.6},
	"tense": {"jajinmori": 1.2, "jungmori": 0.8},
	"festive": {"jajinmori": 1.5, "semachi": 0.6},
}

## Per-setting character. tonic: MIDI note of the lead's home tone; modes / second:
## weighted choices; tempo, density, perc: offsets on top of the mood; second_lead: how
## often the sustained instrument carries the melody; flowers: how much the second
## voice ornaments (China); lute, bell: how often shamisen / temple bell appear (Japan).
const SETTINGS := {
	"title": {"nation": "korea", "tonic": 50, "mood": "calm", "modes": {"pyeongjo": 1.0},
		"second": {"flute_ko": 1.0}, "tempo": 0.9, "density": -0.08, "perc": 0.35, "second_lead": 0.3,
		"metres": {"gutgeori": 2.0, "semachi": 0.5}},
	"korea_silla": {"nation": "korea", "tonic": 51, "modes": {"pyeongjo": 3.0, "gyemyeonjo": 1.0},
		"second": {"flute_ko": 1.0}, "tempo": 0.93, "density": -0.08, "perc": 0.7, "second_lead": 0.4,
		"metres": {"semachi": 0.7}},
	"korea_goryeo": {"nation": "korea", "tonic": 53, "modes": {"pyeongjo": 2.0, "gyemyeonjo": 2.0},
		"second": {"flute_ko": 2.0, "bowed": 1.5}, "tempo": 1.0, "density": 0.0, "perc": 0.9, "second_lead": 0.25,
		"metres": {}},
	"korea_joseon1": {"nation": "korea", "tonic": 51, "modes": {"pyeongjo": 3.0, "gyemyeonjo": 1.5},
		"second": {"flute_ko": 2.0, "bowed": 2.0}, "tempo": 0.96, "density": -0.03, "perc": 0.85, "second_lead": 0.25,
		"metres": {"jungmori": 1.6}},
	"korea_joseon2": {"nation": "korea", "tonic": 55, "modes": {"gyemyeonjo": 3.0, "pyeongjo": 1.5},
		"second": {"bowed": 3.0, "flute_ko": 1.5}, "tempo": 1.06, "density": 0.08, "perc": 1.1, "second_lead": 0.15,
		"metres": {"gutgeori": 1.4, "semachi": 1.3}},
	"china_tang": {"nation": "china", "tonic": 50, "modes": {"gong": 2.0, "yu": 1.5, "shang": 1.0, "zhi": 0.5},
		"second": {"flute_cn": 3.0, "bowed": 0.5}, "tempo": 0.95, "density": 0.0, "perc": 0.9, "second_lead": 0.3, "flowers": 0.5},
	"china_song": {"nation": "china", "tonic": 52, "modes": {"shang": 2.0, "zhi": 1.5, "yu": 1.5, "gong": 1.0},
		"second": {"flute_cn": 3.0, "bowed": 1.0}, "tempo": 0.92, "density": -0.08, "perc": 0.6, "second_lead": 0.35, "flowers": 0.45},
	"china_ming": {"nation": "china", "tonic": 55, "modes": {"gong": 2.0, "zhi": 2.0, "shang": 1.0, "yu": 1.0},
		"second": {"flute_cn": 2.0, "bowed": 2.0}, "tempo": 1.0, "density": 0.03, "perc": 1.0, "second_lead": 0.25, "flowers": 0.65},
	"china_qing": {"nation": "china", "tonic": 57, "modes": {"zhi": 2.0, "gong": 2.0, "yu": 1.5, "shang": 1.0},
		"second": {"bowed": 3.0, "flute_cn": 1.5}, "tempo": 1.06, "density": 0.1, "perc": 1.1, "second_lead": 0.2, "flowers": 0.8},
	"japan_heian": {"nation": "japan", "tonic": 50, "modes": {"yo": 2.5, "insen": 1.0, "in": 0.5},
		"second": {"flute_jp": 1.0}, "tempo": 0.9, "density": -0.12, "perc": 0.4, "second_lead": 0.6, "lute": 0.0, "bell": 0.15},
	"japan_kamakura": {"nation": "japan", "tonic": 52, "modes": {"insen": 2.0, "in": 2.0, "yo": 1.0},
		"second": {"flute_jp": 1.0}, "tempo": 0.95, "density": -0.05, "perc": 0.7, "second_lead": 0.35, "lute": 0.25, "bell": 0.5},
	"japan_muromachi": {"nation": "japan", "tonic": 50, "modes": {"in": 2.0, "hirajoshi": 1.5, "insen": 1.5, "yo": 0.5},
		"second": {"flute_jp": 1.0}, "tempo": 0.97, "density": -0.02, "perc": 0.9, "second_lead": 0.4, "lute": 0.3, "bell": 0.3},
	"japan_edo": {"nation": "japan", "tonic": 52, "modes": {"hirajoshi": 2.5, "in": 2.0, "yo": 1.5},
		"second": {"flute_jp": 1.0}, "tempo": 1.06, "density": 0.1, "perc": 0.9, "second_lead": 0.15, "lute": 0.9, "bell": 0.15},
}
## Nation-wide fall-backs for unknown setting ids and for the style preview.
const NATION_DEFAULT := {"korea": "korea_joseon1", "china": "china_ming", "japan": "japan_edo"}
const LEAD := {"korea": "zither_ko", "china": "zither_cn", "japan": "zither_jp"}

## Mix level per instrument in dB (samples are peak-normalised, so loudness differs).
const GAIN_DB := {
	"zither_ko": -7.0, "zither_cn": -5.5, "zither_jp": -5.0, "lute_jp": -6.0,
	"flute_ko": -12.0, "flute_cn": -13.0, "flute_jp": -14.0, "bowed": -15.0,
	"drum_low": -9.0, "drum_high": -13.0, "drum_rim": -15.0, "wood_block": -13.0,
	"clapper": -14.0, "bell": -9.0, "gong": -13.0,
}
const AMBIENCE_TRIM_DB := {"birds": -2.0, "crickets": -4.0, "wind": -1.0, "rain": -1.0}

const RHYTHM_CELLS_3 := [[3], [2, 1], [1, 2], [1, 1, 1]]
const RHYTHM_BIAS_3 := [1.0, 1.6, 0.7, 1.0]
const RHYTHM_CELLS_4 := [[4], [2, 2], [3, 1], [2, 1, 1], [1, 1, 2], [1, 1, 1, 1], [1, 2, 1]]
const RHYTHM_BIAS_4 := [1.0, 1.3, 0.9, 1.0, 0.8, 0.8, 0.4]


## One pooled player and the state of the note it is sounding.
class Voice:
	var player: AudioStreamPlayer
	var active: bool = false
	var seq: bool = false            # belongs to the sequencer (follows the music fade)
	var age: float = 0.0
	var length: float = 0.0          # seconds until the sample ends at the current pitch
	var base_pitch: float = 1.0
	var gain_db: float = 0.0
	var key: int = 0                 # instrument + pitch, to damp a string that is re-plucked
	var sustain: bool = false
	var off_at: float = INF          # age at which the release starts
	var release: float = 0.15
	var faded: float = 0.0           # dB taken off by the release so far
	var vib_depth: float = 0.0       # cents
	var vib_rate: float = 5.0
	var vib_delay: float = 0.0
	var bend_from: float = 0.0       # semitones at the start, gliding to 0
	var bend_hold: float = 0.0
	var bend_time: float = 0.1
	var bend_to: float = 0.0         # semitones reached later in the note
	var bend_to_at: float = 0.0
	var bend_to_time: float = 0.2


## Emitted for every note that starts: instrument or drum name, MIDI pitch (a detune in
## semitones for drums) and velocity 0..1. For visualisers and tests.
signal note_played(sound: String, midi: float, velocity: float)

## Notes started so far (melody, drums and previews); for the sound test and tests.
var notes_played: int = 0

var _ok: bool = false
var _inst: Dictionary = {}            # name -> {"notes": PackedInt32Array, "streams": Array, "sustain": bool}
var _drums: Dictionary = {}           # name -> AudioStream
var _amb_streams: Dictionary = {}     # name -> looping AudioStream
var _inst_names: Array[String] = []
var _drum_names: Array[String] = []
var _amb_names: Array[String] = []
var _voices: Array[Voice] = []
var _rng := RandomNumberGenerator.new()

# ambience mixer
var _amb_players: Dictionary = {}     # name -> AudioStreamPlayer
var _amb_cur: Dictionary = {}         # name -> current gain 0..1
var _amb_target: Dictionary = {}      # name -> target gain 0..1
var _amb_request: Dictionary = {}     # what set_ambience was last given (kept for calls before loading)

# transport
var _want: String = ""                # what should be playing ("" = nothing, "title", setting id)
var _current: String = ""
var _pending: String = ""             # started once the current music has faded out
var _playing: bool = false
var _fading_out: bool = false
var _fade: float = 0.0
var _seq_db: float = 0.0
var _mood: String = "calm"
var _mood_cut: bool = false           # the mood changed: end the running section soon
var _energy: float = 0.1
var _density: float = 0.3
var _perc: float = 0.25
var _bpm: float = 60.0
var _bpm_target: float = 60.0
var _beat: float = 0.0
var _gen_beat: float = 0.0
var _queue: Array[Dictionary] = []

# composition state
var _cfg: Dictionary = {}
var _demo: bool = false
var _piece_count: int = 0
var _mode: String = "pyeongjo"
var _scale: Array = [0, 2, 5, 7, 9]
var _motifs: Array = []               # three contours (Array[int] of scale-degree offsets)
var _second_inst: String = ""
var _sections: Array[Dictionary] = []
var _sec_i: int = 0
var _sec: Dictionary = {}
var _sec_cycles: int = 4
var _metre_name: String = ""
var _metre: Dictionary = {}
var _cycle_i: int = 0
var _slot_i: int = 0
var _phrase: Array[String] = []
var _phrase_pos: int = 0
var _phrase_count: int = 0
var _theme: int = 0
var _contrast: int = 1
var _ma_left: int = 0
var _silent_slots: int = 0            # slots in a row without a new melody note
var _deg_lo: int = -5                 # lowest / highest scale degree the lead can reach
var _deg_hi: int = 7
var _last_deg: int = 0
var _last_start: int = 0
var _rhythms: Dictionary = {}         # motif index -> {"r": Array[int], "d": density it was made for}
var _prev_lead: Array = []

# previews
var _pv_queue: Array[Dictionary] = []
var _pv_time: float = 0.0
var _pv_busy: float = 0.0             # seconds an instrument / drum demonstration still runs
var _duck_db: float = 0.0
var _pv_amb: AudioStreamPlayer = null
var _pv_amb_left: float = 0.0
var _style_left: float = 0.0
var _resume: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_load_all()
	if not _ok:
		return
	var bus := _bus("Music")
	for i in POOL_SIZE:
		var v := Voice.new()
		v.player = AudioStreamPlayer.new()
		v.player.bus = bus
		add_child(v.player)
		_voices.append(v)
	_pv_amb = AudioStreamPlayer.new()
	_pv_amb.bus = _bus("Ambience")
	add_child(_pv_amb)
	_apply_ambience()
	if _want != "":
		_begin(_want)


func _process(delta: float) -> void:
	tick(delta)


# =====================================================================================
# Public interface
# =====================================================================================

## False when the generated audio files are missing; every call is then a silent no-op.
func is_ready() -> bool:
	return _ok


## Calm theme for the title screen.
func play_title() -> void:
	_request("title")


## Music for a city: "<nation>_<era>" ids such as "korea_silla" or "japan_edo".
## Unknown ids fall back to their nation's default, or to Korea.
func play_setting(setting_id: String) -> void:
	_request(setting_id)


## Fades the music out (ambience is not touched).
func stop() -> void:
	_want = ""
	_pending = ""
	_resume = ""
	_style_left = 0.0
	if _playing:
		_fading_out = true


## "calm" | "busy" | "tense" | "festive": tempo, density and percussion drift to the
## new mood; the metre changes with the next section.
func set_mood(mood: String) -> void:
	if not MOODS.has(mood) or mood == _mood:
		return
	_mood = mood
	_mood_cut = true


## Ambience name -> target gain 0..1. Names not mentioned fade to silence.
func set_ambience(levels: Dictionary) -> void:
	_amb_request = levels.duplicate()
	_apply_ambience()


## Short demonstration for a sound-test window. kind: "instrument" (a phrase),
## "drum" (a few strokes), "ambience" (about 6 s of the loop), "style" (about 15 s of
## "korea" | "china" | "japan", after which whatever played before resumes).
@warning_ignore("shadowed_variable_base_class")
func preview(kind: String, name: String) -> void:
	if not _ok:
		return
	match kind:
		"instrument":
			_preview_instrument(name)
		"drum":
			_preview_drum(name)
		"ambience":
			_preview_ambience(name)
		"style":
			_preview_style(name)


func instrument_names() -> Array[String]:
	return _inst_names.duplicate()


func drum_names() -> Array[String]:
	return _drum_names.duplicate()


func ambience_names() -> Array[String]:
	return _amb_names.duplicate()


func style_names() -> Array[String]:
	return NATIONS.duplicate()


## Advances everything by delta seconds. _process calls this; tests call it directly
## to run the sequencer faster than real time.
func tick(delta: float) -> void:
	if not _ok:
		return
	delta = clampf(delta, 0.0, 0.1)
	_tick_ambience(delta)
	_tick_preview(delta)
	_tick_sequencer(delta)
	_tick_voices(delta)


# =====================================================================================
# Loading
# =====================================================================================

func _bus(bus_name: String) -> String:
	return bus_name if AudioServer.get_bus_index(bus_name) >= 0 else "Master"


## Imported resource when the editor has imported the file, the raw WAV otherwise.
func _load_wav(path: String) -> AudioStreamWAV:
	var s: AudioStreamWAV = null
	if ResourceLoader.exists(path):
		s = load(path) as AudioStreamWAV
	if s == null and FileAccess.file_exists(path):
		s = AudioStreamWAV.load_from_file(ProjectSettings.globalize_path(path))
	return s


func _looped(s: AudioStreamWAV) -> AudioStreamWAV:
	var d: AudioStreamWAV = s.duplicate()
	var frames := 0
	if d.format == AudioStreamWAV.FORMAT_16_BITS:
		frames = d.data.size() / (4 if d.stereo else 2)
	elif d.format == AudioStreamWAV.FORMAT_8_BITS:
		frames = d.data.size() / (2 if d.stereo else 1)
	else:
		frames = roundi(d.get_length() * d.mix_rate)
	d.loop_mode = AudioStreamWAV.LOOP_FORWARD
	d.loop_begin = 0
	d.loop_end = frames
	return d


func _load_all() -> void:
	_ok = false
	if not FileAccess.file_exists(MANIFEST_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
	if not (parsed is Dictionary):
		return
	var manifest: Dictionary = parsed
	var insts: Variant = manifest.get("instruments", {})
	if insts is Dictionary:
		for iname: String in insts:
			var entry: Variant = insts[iname]
			if not (entry is Dictionary):
				continue
			var notes := PackedInt32Array()
			var streams: Array = []
			var listed: Array = entry.get("notes", [])
			listed.sort()
			for m: Variant in listed:
				var s := _load_wav(AUDIO_DIR + "inst_%s_%d.wav" % [iname, int(m)])
				if s != null:
					notes.append(int(m))
					streams.append(s)
			if notes.is_empty():
				continue
			_inst[iname] = {"notes": notes, "streams": streams, "sustain": bool(entry.get("sustain", false))}
			_inst_names.append(iname)
	var drums: Variant = manifest.get("drums", [])
	if drums is Array:
		for dname: Variant in drums:
			var s := _load_wav(AUDIO_DIR + str(dname) + ".wav")
			if s != null:
				_drums[str(dname)] = s
				_drum_names.append(str(dname))
	var amb: Variant = manifest.get("ambience", [])
	if amb is Array:
		for aname: Variant in amb:
			var s := _load_wav(AUDIO_DIR + "amb_" + str(aname) + ".wav")
			if s != null:
				_amb_streams[str(aname)] = _looped(s)
				_amb_names.append(str(aname))
				_amb_cur[str(aname)] = 0.0
				if not _amb_target.has(str(aname)):
					_amb_target[str(aname)] = 0.0
	_ok = not _inst.is_empty()


# =====================================================================================
# Ambience mixer
# =====================================================================================

func _apply_ambience() -> void:
	for n in _amb_names:
		var level: Variant = _amb_request.get(n, 0.0)
		_amb_target[n] = clampf(float(level), 0.0, 1.0) if (level is float or level is int) else 0.0


func _tick_ambience(delta: float) -> void:
	for n in _amb_names:
		var cur: float = _amb_cur[n]
		var target: float = _amb_target.get(n, 0.0)
		if cur == target and cur <= 0.0:
			continue
		cur = move_toward(cur, target, delta / AMBIENCE_FADE)
		_amb_cur[n] = cur
		var p: AudioStreamPlayer = _amb_players.get(n)
		if p == null:
			p = AudioStreamPlayer.new()
			p.bus = _bus("Ambience")
			p.stream = _amb_streams[n]
			add_child(p)
			_amb_players[n] = p
		if cur <= 0.0:
			p.stop()
			continue
		p.volume_db = linear_to_db(cur) + float(AMBIENCE_TRIM_DB.get(n, 0.0))
		if not p.playing:
			p.play(_rng.randf() * maxf(p.stream.get_length() - 0.1, 0.0))


# =====================================================================================
# Voices
# =====================================================================================

static func _smooth(u: float) -> float:
	u = clampf(u, 0.0, 1.0)
	return u * u * (3.0 - 2.0 * u)


func _tick_voices(delta: float) -> void:
	for v in _voices:
		if not v.active:
			continue
		v.age += delta
		if v.age > v.length + 0.05 or (v.age > 0.1 and not v.player.playing):
			v.player.stop()
			v.active = false
			continue
		var semis := 0.0
		var moving := false
		if v.bend_from != 0.0:
			var u := (v.age - v.bend_hold) / v.bend_time
			if u < 1.0:
				semis += v.bend_from * (1.0 - _smooth(u))
			else:
				v.bend_from = 0.0
			moving = true
		if v.bend_to != 0.0 and v.age >= v.bend_to_at:
			semis += v.bend_to * _smooth((v.age - v.bend_to_at) / v.bend_to_time)
			moving = true
		if v.vib_depth > 0.0 and v.age > v.vib_delay:
			var t := v.age - v.vib_delay
			semis += v.vib_depth * 0.01 * minf(t / 0.35, 1.0) * sin(TAU * v.vib_rate * t)
			moving = true
		if moving:
			v.player.pitch_scale = v.base_pitch * pow(2.0, semis / 12.0)
		var db := v.gain_db
		if v.age >= v.off_at:
			v.faded += delta * 60.0 / v.release
			if v.faded >= 60.0:
				v.player.stop()
				v.active = false
				continue
			db -= v.faded
		if v.seq:
			db += _seq_db
		v.player.volume_db = db


## Starts one note. `midi` is a (possibly fractional) MIDI pitch for instruments and a
## detune in semitones for drums. dur_s > 0 releases a sustained note after that time.
func _start_voice(sound: String, midi: float, vel: float, dur_s: float, fx: Dictionary, seq: bool) -> void:
	var stream: AudioStream = null
	var pitch := 1.0
	var sustain := false
	var key := 0
	if _drums.has(sound):
		stream = _drums[sound]
		pitch = pow(2.0, midi / 12.0)
		key = sound.hash()
	elif _inst.has(sound):
		var d: Dictionary = _inst[sound]
		var notes: PackedInt32Array = d["notes"]
		var lo: int = notes[0]
		var hi: int = notes[notes.size() - 1]
		while midi > hi + 2.5:
			midi -= 12.0
		while midi < lo - 2.5:
			midi += 12.0
		var best := 0
		var best_dist := 999.0
		for i in notes.size():
			var dist := absf(midi - notes[i])
			if dist < best_dist:
				best_dist = dist
				best = i
		var streams: Array = d["streams"]
		stream = streams[best]
		pitch = pow(2.0, (midi - notes[best]) / 12.0)
		sustain = d["sustain"]
		key = sound.hash() + roundi(midi * 4.0)
	else:
		return
	# A re-plucked string stops its old ring; then take a free voice or the oldest one.
	var pick: Voice = null
	var oldest: Voice = null
	for other in _voices:
		if other.active and other.key == key and not other.sustain and other.off_at == INF:
			other.off_at = other.age
			other.release = 0.07
		if not other.active:
			if pick == null:
				pick = other
		elif oldest == null or other.age > oldest.age:
			oldest = other
	if pick == null:
		pick = oldest
	if pick == null:
		return
	var v := pick
	v.active = true
	v.seq = seq
	v.age = 0.0
	v.key = key
	v.sustain = sustain
	v.base_pitch = pitch
	v.length = stream.get_length() / pitch
	v.gain_db = float(GAIN_DB.get(sound, -10.0)) + 26.0 * log(clampf(vel, 0.05, 1.2)) / log(10.0)
	v.off_at = INF
	v.release = 0.16
	v.faded = 0.0
	if sustain and dur_s > 0.0:
		v.off_at = maxf(dur_s, 0.1)
	v.vib_depth = float(fx.get("vd", 0.0))
	v.vib_rate = float(fx.get("vr", 5.0))
	v.vib_delay = float(fx.get("vl", 0.15))
	v.bend_from = float(fx.get("bf", 0.0))
	v.bend_hold = float(fx.get("bh", 0.0))
	v.bend_time = maxf(float(fx.get("bt", 0.1)), 0.01)
	v.bend_to = float(fx.get("et", 0.0))
	v.bend_to_at = float(fx.get("ea", 0.25))
	v.bend_to_time = maxf(float(fx.get("ett", 0.2)), 0.01)
	v.player.stream = stream
	v.player.pitch_scale = pitch * pow(2.0, v.bend_from / 12.0)
	v.player.volume_db = v.gain_db + (_seq_db if seq else 0.0)
	v.player.play()
	notes_played += 1
	note_played.emit(sound, midi, vel)


# =====================================================================================
# Transport
# =====================================================================================

func _request(id: String) -> void:
	_want = id
	_resume = ""
	_style_left = 0.0
	if not _ok or not is_inside_tree():
		return
	if _playing and _current == id and not _demo:
		# Already playing this; if it was fading out, let it come back.
		_fading_out = false
		_pending = ""
		return
	if _playing:
		_pending = id
		_fading_out = true
	else:
		_begin(id)


func _config_for(id: String) -> Dictionary:
	var key := id
	if not SETTINGS.has(key):
		var nation := id.get_slice("_", 0)
		key = NATION_DEFAULT.get(nation, NATION_DEFAULT["korea"])
	var cfg: Dictionary = (SETTINGS[key] as Dictionary).duplicate(true)
	cfg["id"] = key
	cfg["lead"] = LEAD[cfg["nation"]]
	return cfg


func _begin(id: String, demo: bool = false) -> void:
	_cfg = _config_for(id)
	_demo = demo
	if demo:
		_cfg["mood"] = "busy"
	_current = id
	_playing = true
	_fading_out = false
	_fade = 0.0
	_queue.clear()
	_beat = 0.0
	_gen_beat = 0.5
	_sections.clear()
	_sec_i = 0
	_piece_count = 0
	_mood_cut = false
	var mp: Dictionary = MOODS[_mood_name()]
	_energy = mp["energy"]
	_density = mp["density"]
	_perc = mp["perc"]


func _halt() -> void:
	_playing = false
	_fading_out = false
	_queue.clear()
	for v in _voices:
		if v.active and v.seq:
			v.player.stop()
			v.active = false


func _mood_name() -> String:
	return str(_cfg.get("mood", _mood))


func _tick_sequencer(delta: float) -> void:
	if not _playing:
		return
	if _fading_out:
		_fade = move_toward(_fade, 0.0, delta / FADE_OUT)
		if _fade <= 0.0:
			_halt()
			if _pending != "":
				var id := _pending
				_pending = ""
				if id.begins_with("demo:"):
					_begin(str(NATION_DEFAULT[id.trim_prefix("demo:")]), true)
				else:
					_begin(id)
			return
	else:
		_fade = move_toward(_fade, 1.0, delta / FADE_IN)
	_seq_db = linear_to_db(maxf(_fade, 0.0001)) + _duck_db
	var mp: Dictionary = MOODS[_mood_name()]
	_energy = move_toward(_energy, float(mp["energy"]), delta * 0.12)
	_density = move_toward(_density, float(mp["density"]), delta * 0.1)
	_perc = move_toward(_perc, float(mp["perc"]), delta * 0.15)
	_bpm = move_toward(_bpm, _bpm_target, delta * maxf(3.0, _bpm * 0.05))
	_beat += delta * _bpm / 60.0
	var guard := 0
	var grew := false
	while _gen_beat < _beat + LOOKAHEAD_BEATS and guard < 8:
		_generate_slot()
		guard += 1
		grew = true
	if grew:
		_queue.sort_custom(_by_beat)
	var horizon := _beat + delta * _bpm / 120.0
	while not _queue.is_empty() and float(_queue[0]["b"]) <= horizon:
		var ev: Dictionary = _queue.pop_front()
		_start_voice(str(ev["i"]), float(ev["m"]), float(ev["v"]), float(ev["d"]) * 60.0 / _bpm, ev["fx"], true)


static func _by_beat(a: Dictionary, b: Dictionary) -> bool:
	return float(a["b"]) < float(b["b"])


# =====================================================================================
# Composition: pieces and sections
# =====================================================================================

func _pick(weights: Dictionary) -> String:
	var total := 0.0
	for k: String in weights:
		total += maxf(float(weights[k]), 0.0)
	var r := _rng.randf() * total
	var last := ""
	for k: String in weights:
		last = k
		r -= maxf(float(weights[k]), 0.0)
		if r <= 0.0:
			return k
	return last


func _chance(p: float) -> bool:
	return _rng.randf() < p


## A melodic shape as scale-degree offsets from its first note.
func _make_contour(rng: RandomNumberGenerator) -> Array:
	var shape := rng.randi() % 4
	var c: Array = [0]
	var pos := 0
	for i in range(1, 7):
		var up := 0.5
		match shape:
			0: up = 0.8 if i < 4 else 0.2      # arch
			1: up = 0.25                        # falling
			2: up = 0.75                        # rising
			_: up = 0.75 if i % 2 == 1 else 0.25  # wave
		var r := rng.randf()
		var step := 1
		if r < 0.55:
			step = 1
		elif r < 0.8:
			step = 2
		elif r < 0.9:
			step = 0
		else:
			step = 3
		pos = clampi(pos + (step if rng.randf() < up else -step), -4, 5)
		c.append(pos)
	return c


func _new_piece() -> void:
	_piece_count += 1
	var nation: String = _cfg["nation"]
	var mood := _mood_name()
	var weights := {}
	var modes: Dictionary = _cfg["modes"]
	for m: String in modes:
		var w: float = modes[m]
		var dark := DARK_MODES.has(m)
		if mood == "tense":
			w *= 2.5 if dark else 0.5
		elif mood == "festive":
			w *= 0.4 if dark else 2.0
		weights[m] = w
	_mode = _pick(weights)
	_scale = SCALES[_mode]
	_fit_range()
	# Motif 0 is the setting's own signature (seeded by its id, so a city is always
	# recognisable); the other two are new for every piece.
	var sig := RandomNumberGenerator.new()
	sig.seed = hash(str(_cfg["id"]))
	_motifs.clear()
	if str(_cfg["id"]) == "title":
		_motifs.append([0, 1, 2, 1, 0, -1, 0])
		_motifs.append([0, -1, -2, -3, -2, -1, -2])
	else:
		_motifs.append(_make_contour(sig))
		_motifs.append(_make_contour(_rng))
	_motifs.append(_make_contour(_rng))
	_second_inst = _pick(_cfg["second"])
	if not _inst.has(_second_inst):
		_second_inst = ""
	_sections = _plan_sections(nation, mood)
	_sec_i = 0
	_last_deg = 3 if _chance(0.6) else 0
	_phrase_count = 0
	_begin_section()


func _section(kind: String, secs_lo: float, secs_hi: float, dens: float, tempo_a: float, tempo_b: float,
		lead: String, second: String, perc: float) -> Dictionary:
	return {"kind": kind, "secs": _rng.randf_range(secs_lo, secs_hi), "dens": dens, "tempo": tempo_a,
		"tempo_end": tempo_b, "lead": lead, "second": second, "perc": perc, "lute": "", "ma": 0.0, "mark": "", "gap": 1.0}


func _plan_sections(nation: String, mood: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var lively := mood == "festive" or mood == "tense"
	var second_lead: float = _cfg.get("second_lead", 0.2)
	if _second_inst == "":
		second_lead = 0.0
	if _demo:
		var s := _section("demo", 60.0, 60.0, 0.08, 1.0, 1.05, "pluck", "simplify", 0.8)
		if nation == "china":
			s["second"] = "flowers"
		elif nation == "japan":
			s["tempo"] = 1.3
			s["tempo_end"] = 1.45
			s["lute"] = "double"
		out.append(s)
		return out
	match nation:
		"china":
			# Slow and ornamented first, then quicker and plainer, as in Jiangnan sizhu.
			if not lively and _chance(0.8):
				out.append(_section("intro", 16.0, 24.0, -0.15, 0.92, 0.95, "pluck", "tacet", 0.0))
			var flowers: float = _cfg.get("flowers", 0.6)
			var s1 := _section("slow", 35.0, 50.0, 0.0, 1.0, 1.02, "pluck", "flowers" if _chance(flowers) else "simplify", 0.8)
			s1["mark"] = "gong"
			out.append(s1)
			if _chance(second_lead * 2.0):
				out.append(_section("song", 30.0, 45.0, -0.04, 1.05, 1.07, "second", "simplify", 0.8))
			var s3 := _section("fast", 35.0, 50.0, 0.12, 1.14, 1.2, "pluck", "flowers" if _chance(flowers * 0.6) else "simplify", 1.0)
			s3["mark"] = "gong"
			out.append(s3)
			var s4 := _section("coda", 14.0, 20.0, -0.12, 0.92, 0.82, "pluck", "long", 0.4)
			s4["mark"] = "gong"
			out.append(s4)
		"japan":
			# Jo-ha-kyu: slow and sparse, quickening and thickening, a fast peak, a slow close.
			var lute: float = _cfg.get("lute", 0.0)
			if not _inst.has("lute_jp"):
				lute = 0.0
			var jo := _section("jo", 28.0, 38.0, -0.2, 1.0, 1.06, "second" if _chance(second_lead) else "pluck",
				_pick({"echo": 2.0, "long": 1.0, "tacet": 1.0}), 0.0)
			jo["ma"] = 0.7
			jo["gap"] = 3.0
			if mood != "festive":
				out.append(jo) # Festivals open on the quicker ensemble response.
			var ha1 := _section("ha", 30.0, 40.0, -0.05, 1.12, 1.25, "pluck", "simplify", 0.45)
			ha1["ma"] = 0.08 if mood == "festive" else 0.35
			ha1["lute"] = "double" if _chance(lute * 0.7) else ""
			out.append(ha1)
			var ha2 := _section("ha", 30.0, 40.0, 0.08, 1.28, 1.45, "lute" if _chance(lute * 0.5) else "pluck",
				_pick({"simplify": 2.0, "echo": 1.0}), 0.7)
			ha2["ma"] = 0.15
			ha2["lute"] = "double" if _chance(lute) else ""
			out.append(ha2)
			var kyu := _section("kyu", 25.0, 35.0, 0.22, 1.5, 1.7, "pluck", "simplify", 1.0)
			kyu["ma"] = 0.05
			kyu["lute"] = "double" if _chance(lute + 0.2) and lute > 0.0 else ""
			kyu["gap"] = 2.0
			out.append(kyu)
			var close := _section("close", 14.0, 20.0, -0.22, 1.0, 0.85, "pluck", "long", 0.0)
			close["ma"] = 0.5
			close["mark"] = "bell"
			out.append(close)
		_:
			if not lively and _chance(0.8):
				out.append(_section("intro", 20.0, 30.0, -0.12, 0.97, 1.0, "pluck", "tacet", 0.0))
			out.append(_section("main", 35.0, 50.0, 0.0, 1.0, 1.0, "pluck", _pick({"simplify": 2.0, "echo": 1.0, "long": 1.0}), 1.0))
			if _chance(second_lead * 2.0):
				out.append(_section("song", 30.0, 45.0, -0.06, 0.98, 1.0, "second", "simplify", 0.7))
			out.append(_section("dance", 35.0, 50.0, 0.1, 1.04, 1.06, "pluck", _pick({"simplify": 2.0, "flowers": 1.0}), 1.0))
			out.append(_section("coda", 16.0, 24.0, -0.15, 0.96, 0.88, "pluck", "long", 0.5))
	if _second_inst == "":
		for s in out:
			s["second"] = "tacet"
			if str(s["lead"]) == "second":
				s["lead"] = "pluck"
	return out


func _section_bpm(progress: float) -> float:
	var range_bpm: Array = _metre["bpm"]
	return lerpf(float(range_bpm[0]), float(range_bpm[1]), _energy) * float(_cfg.get("tempo", 1.0)) \
		* lerpf(float(_sec["tempo"]), float(_sec["tempo_end"]), progress)


func _begin_section() -> void:
	_sec = _sections[_sec_i]
	var nation: String = _cfg["nation"]
	var metre_name := "sizhu"
	if nation == "japan":
		metre_name = "ma"
	elif nation == "korea":
		var w: Dictionary = (KOREA_METRES[_mood_name()] as Dictionary).duplicate()
		var bias: Dictionary = _cfg.get("metres", {})
		for k: String in bias:
			if w.has(k):
				w[k] = float(w[k]) * float(bias[k])
		metre_name = _pick(w)
	var changed := metre_name != _metre_name
	_metre_name = metre_name
	_metre = METRES[metre_name]
	_bpm_target = _section_bpm(0.0)
	if changed or _sec_i == 0:
		# A new metre counts a different beat (quarter or dotted quarter): start at its tempo.
		_bpm = _bpm_target
	var beats_per_cycle := float(_metre["steps"]) / float(_metre["sub"])
	var cycle_s := beats_per_cycle * 60.0 / _bpm_target
	_sec_cycles = maxi(2, roundi(float(_sec["secs"]) / cycle_s))
	_cycle_i = 0
	_slot_i = 0
	_phrase.clear()
	_phrase_pos = 0
	_ma_left = 0
	_silent_slots = 0
	_rhythms.clear()
	_prev_lead = []
	_mood_cut = false
	if _sec_i == 0:
		_piece_opening()


func _end_section() -> void:
	var gap: float = _sec["gap"]
	_sec_i += 1
	if _sec_i >= _sections.size():
		# A few seconds of rest, then a new piece is planned when the clock gets there.
		_gen_beat += _rng.randf_range(3.5, 6.5) * _bpm_target / 60.0
		_sections.clear()
		return
	_gen_beat += gap
	_begin_section()


func _eff_density() -> float:
	return clampf(_density + float(_sec.get("dens", 0.0)) + float(_cfg.get("density", 0.0)), 0.05, 0.95)


func _eff_perc() -> float:
	return clampf(_perc * float(_sec.get("perc", 1.0)) * float(_cfg.get("perc", 1.0)), 0.0, 1.2)


# =====================================================================================
# Composition: phrases, motifs, cadences
# =====================================================================================

func _semi(deg: int) -> int:
	return int(_scale[posmod(deg, 5)]) + 12 * floori(deg / 5.0)


func _is_stable(deg: int, tonic_only: bool) -> bool:
	var i := posmod(deg, 5)
	return i == 0 or (i == 3 and not tonic_only)


func _nearest_stable(deg: int, tonic_only: bool) -> int:
	for dist in 6:
		if _is_stable(deg - dist, tonic_only) and deg - dist >= _deg_lo:
			return deg - dist
		if _is_stable(deg + dist, tonic_only) and deg + dist <= _deg_hi:
			return deg + dist
	return 0


## True when `sound` has samples for `midi`, so the note is not folded into another octave.
func _in_range(sound: String, midi: float) -> bool:
	if not _inst.has(sound):
		return false
	var notes: PackedInt32Array = (_inst[sound] as Dictionary)["notes"]
	return midi >= notes[0] - 2.5 and midi <= notes[notes.size() - 1] + 2.5


## The span of scale degrees the plucked lead can play in this piece's key and mode. The
## melody stays inside it, so a falling line never jumps up an octave at the bottom.
func _fit_range() -> void:
	_deg_lo = -5
	_deg_hi = 7
	var lead: String = _cfg["lead"]
	var tonic: int = _cfg["tonic"]
	while _deg_lo < -1 and not _in_range(lead, float(tonic + _semi(_deg_lo))):
		_deg_lo += 1
	while _deg_hi > 4 and not _in_range(lead, float(tonic + _semi(_deg_hi))):
		_deg_hi -= 1


func _plan_phrase(slots_per_cycle: int) -> Array[String]:
	var d := _eff_density()
	var nation: String = _cfg["nation"]
	var length := slots_per_cycle if slots_per_cycle >= 3 else 4
	if nation == "japan":
		length = _rng.randi_range(2, 4)
	var sparse := d < 0.32
	var plans: Array = []
	match length:
		2:
			plans = [["A", "cad"]]
			if sparse:
				plans.append(["cad", "rest"])
		3:
			plans = [["A", "B", "cad"], ["A", "A2", "cad"]]
			if sparse:
				plans.append(["A", "cad", "rest"])
				plans.append(["A", "cad", "rest"])
		_:
			plans = [["A", "A2", "B", "cad"], ["A", "B", "A2", "cad"], ["A", "half", "B", "cad"]]
			if sparse:
				plans.append(["A", "rest", "A2", "cad"])
				plans.append(["A", "B", "cad", "rest"])
				plans.append(["A", "cad", "rest", "rest"])
	var chosen: Array = plans[_rng.randi() % plans.size()]
	var out: Array[String] = []
	for k: String in chosen:
		out.append(k)
	return out


## Step lengths that fill one slot (negative = rest). Low density favours long notes,
## high density runs; the 12/8 cycles lean towards the long-short lilt.
func _make_rhythm(slot: int, sub: int, d: float) -> Array:
	var g := 3 if sub == 3 else 4
	var cells: Array = RHYTHM_CELLS_3 if g == 3 else RHYTHM_CELLS_4
	var bias: Array = RHYTHM_BIAS_3 if g == 3 else RHYTHM_BIAS_4
	var want := 1.0 + (g - 1) * pow(d, 1.3)
	var out: Array = []
	var left := slot
	while left > 0:
		if left < g:
			out.append(left)
			break
		if left >= 2 * g and _chance((1.0 - d) * (1.0 - d) * 0.5):
			out.append(2 * g)
			left -= 2 * g
			continue
		var total := 0.0
		var weights: Array[float] = []
		for i in cells.size():
			var count: int = (cells[i] as Array).size()
			var w := float(bias[i]) * exp(-(count - want) * (count - want) / 0.98)
			weights.append(w)
			total += w
		var r := _rng.randf() * total
		var pick := 0
		for i in weights.size():
			r -= weights[i]
			if r <= 0.0:
				pick = i
				break
		var cell: Array = cells[pick]
		if cell.size() == 1 and not out.is_empty() and _chance(maxf(0.3 - d, 0.0) * 1.2):
			out.append(-g)
		else:
			for len_steps: int in cell:
				out.append(len_steps)
		left -= g
	return out


func _rhythm_for(idx: int, vary: bool) -> Array:
	var d := _eff_density()
	var slot: int = _metre["slot"]
	var sub: int = _metre["sub"]
	if vary and _chance(0.4):
		return _make_rhythm(slot, sub, clampf(d + _rng.randf_range(-0.12, 0.12), 0.05, 0.95))
	if _rhythms.has(idx):
		var cached: Dictionary = _rhythms[idx]
		if absf(float(cached["d"]) - d) < 0.15:
			return cached["r"]
	var r := _make_rhythm(slot, sub, d)
	_rhythms[idx] = {"r": r, "d": d}
	return r


## One slot of melody from motif `idx`: returns [[start step, length, degree], ...].
func _motif_slot(kind: String) -> Array:
	var idx := _contrast if kind == "B" else _theme
	var rhythm := _rhythm_for(idx, kind == "A2")
	var contour: Array = _motifs[idx]
	var flip := -1 if (kind == "A2" and _chance(0.2)) else 1
	var start := _last_deg
	if kind == "A" and _phrase_pos == 1:
		# A phrase sets out from a resting tone near where the last one ended.
		start = _nearest_stable(_last_deg + _rng.randi_range(-1, 1), false)
	elif kind == "A2":
		# Sequence: the same shape a step or two away.
		start = _last_start + (_rng.randi_range(1, 2) if _chance(0.5) else -_rng.randi_range(1, 2))
	else:
		start = _last_deg + int([-2, -1, -1, 0, 1, 1, 2][_rng.randi() % 7])
	# Calm passages sometimes stretch the motif to twice its note lengths.
	var stretch := 1
	if kind == "A2" and _eff_density() < 0.35 and _chance(0.3):
		stretch = 2
	var slot: int = _metre["slot"]
	var degs: Array[int] = []
	var notes: Array = []
	var step := 0
	var ci := 0
	var last_off := 0
	for len_steps: int in rhythm:
		if step >= slot:
			break
		var take := mini(absi(len_steps) * stretch, slot - step)
		if len_steps > 0:
			var off := 0
			if ci < contour.size():
				off = int(contour[ci])
			else:
				off = last_off + (1 if _chance(0.5) else -1)
			last_off = off
			ci += 1
			degs.append(flip * off)
			notes.append([step, take, 0])
		step += take
	if notes.is_empty():
		return notes
	if step < slot:
		var tail: Array = notes[notes.size() - 1]
		tail[1] = int(tail[1]) + slot - step
	var lo := 99
	var hi := -99
	for dg in degs:
		lo = mini(lo, dg)
		hi = maxi(hi, dg)
	# Motifs keep off the very lowest string; only a cadence comes to rest there.
	var floor_deg := maxi(_deg_lo, -4)
	if floor_deg - lo <= _deg_hi - hi:
		start = clampi(start, floor_deg - lo, _deg_hi - hi)
	else:
		start = floori((floor_deg + _deg_hi - lo - hi) / 2.0)
	for i in notes.size():
		var n: Array = notes[i]
		n[2] = start + degs[i]
	_last_start = start
	_last_deg = start + degs[degs.size() - 1]
	return notes


## A closing figure: zero to two step-wise approach notes, then a held resting tone.
func _cadence(final: bool, tonic_only: bool) -> Array:
	var slot: int = _metre["slot"]
	var sub: int = _metre["sub"]
	var d := _eff_density()
	var target := _nearest_stable(_last_deg, tonic_only)
	var approach := 0
	if _chance(0.35 + d * 0.5):
		approach = 1
		if _chance(d * 0.7):
			approach = 2
	var unit := 2 if sub == 4 else 1
	if sub == 2 and d < 0.3:
		unit = 2
	var dir := signi(_last_deg - target)
	if dir == 0:
		dir = 1 if _chance(0.5) else -1
	if target + dir * approach < _deg_lo or target + dir * approach > _deg_hi:
		dir = -dir
	var notes: Array = []
	for i in approach:
		notes.append([i * unit, unit, target + dir * (approach - i)])
	notes.append([approach * unit, slot - approach * unit, target])
	_last_deg = target
	_last_start = target
	if final:
		_last_deg = 0
	return notes


## The next entry of the running phrase plan; plans a new phrase when one is used up.
func _next_kind(per_cycle: int) -> String:
	if _phrase_pos >= _phrase.size():
		_phrase = _plan_phrase(per_cycle)
		_phrase_pos = 0
		_phrase_count += 1
		_theme = _phrase_count % 2
		_contrast = 2 if _chance(0.35) else 1 - _theme
	var kind := _phrase[_phrase_pos]
	_phrase_pos += 1
	if _phrase_pos >= _phrase.size():
		# "Ma": after a phrase, sometimes one or two slots of deliberate silence.
		var ma: float = _sec.get("ma", 0.0)
		if _chance(ma):
			_ma_left = 2 if _chance(ma * 0.4) else 1
	return kind


func _generate_slot() -> void:
	if _sections.is_empty() or _sec_i >= _sections.size():
		_new_piece()
	var steps: int = _metre["steps"]
	var sub: int = _metre["sub"]
	var slot: int = _metre["slot"]
	var per_cycle := steps / slot
	var step_b := 1.0 / sub
	var start := _gen_beat
	if _slot_i == 0:
		_cycle_start(start)
	var last_cycle := _cycle_i >= _sec_cycles - 1
	var last_slot := last_cycle and _slot_i == per_cycle - 1
	var last_section := _sec_i == _sections.size() - 1
	var kind := "rest"
	if last_slot:
		kind = "final"
	else:
		# Silence is part of the music, but the band must not seem to have gone home:
		# no more than MAX_SILENCE seconds of slots without a new note.
		var slot_s := slot * step_b * 60.0 / maxf(_bpm_target, 1.0)
		var quiet_ok := _silent_slots < maxi(1, floori(MAX_SILENCE / slot_s))
		if _ma_left > 0 and quiet_ok:
			_ma_left -= 1
		else:
			_ma_left = 0
			kind = _next_kind(per_cycle)
			var guard := 0
			while kind == "rest" and not quiet_ok and guard < 6:
				_ma_left = 0
				kind = _next_kind(per_cycle)
				guard += 1
	var lead: Array = []
	match kind:
		"rest":
			pass
		"final":
			lead = _cadence(true, true)
		"cad":
			lead = _cadence(false, _chance(0.55))
		"half":
			lead = _cadence(false, false)
		_:
			lead = _motif_slot(kind)
	_emit_slot(lead, start, step_b, kind)
	if kind == "final":
		_section_close(start + float(int((lead[lead.size() - 1] as Array)[0])) * step_b, last_section)
	_silent_slots = _silent_slots + 1 if lead.is_empty() else 0
	_prev_lead = lead
	_gen_beat += slot * step_b
	_slot_i += 1
	if _slot_i >= per_cycle:
		_slot_i = 0
		_cycle_i += 1
		if _cycle_i >= _sec_cycles:
			_end_section()


# =====================================================================================
# Composition: turning a slot into notes for each instrument
# =====================================================================================

func _push(beat: float, sound: String, midi: float, vel: float, dur_beats: float, fx: Dictionary = {}) -> void:
	# A few milliseconds of human looseness.
	var jitter := _rng.randfn(0.0, 0.007) * _bpm_target / 60.0
	_queue.append({"b": maxf(beat + jitter, 0.0), "i": sound, "m": midi, "v": clampf(vel, 0.05, 1.2), "d": dur_beats, "fx": fx})


## An ornament or doubling note: left out when the instrument has no string for it
## (folded into another octave it would land on, or above, the note it decorates).
func _push_extra(beat: float, sound: String, midi: float, vel: float) -> void:
	if _in_range(sound, midi):
		_push(beat, sound, midi, vel, 0.0)


## Seconds -> beats at the tempo the section is heading for.
func _sec_beats(seconds: float) -> float:
	return seconds * _bpm_target / 60.0


func _accent(step_in_slot: int) -> float:
	var steps: int = _metre["steps"]
	var sub: int = _metre["sub"]
	var slot: int = _metre["slot"]
	var s := (_slot_i * slot + step_in_slot) % steps
	var strong: Array = _metre["strong"]
	if strong.has(s):
		return 0.95
	if s % sub == 0:
		return 0.78
	return 0.62


func _emit_slot(lead: Array, start: float, step_b: float, kind: String) -> void:
	if lead.is_empty():
		return
	var role: String = _sec["lead"]
	var pluck: String = _cfg["lead"]
	var second_mode: String = _sec["second"]
	var first := kind == "A" and _phrase_pos == 1
	match role:
		"second":
			_emit_sustained(lead, _second_inst, start, step_b, 1.0, true)
			# The zither accompanies with the bare outline, a touch behind the flute.
			_emit_plucked(_derive(lead, "simplify"), pluck, start + _sec_beats(0.03), step_b, 0.7, false, false)
		"lute":
			_emit_lute(lead, start, step_b, 1.0)
			_emit_plucked(_derive(lead, "simplify"), pluck, start, step_b, 0.75, true, first)
			if second_mode != "tacet" and _second_inst != "":
				_emit_sustained(_derive(lead, "long"), _second_inst, start + step_b, step_b, 0.7, false)
		_:
			_emit_plucked(lead, pluck, start, step_b, 1.0, true, first)
			if second_mode != "tacet" and _second_inst != "":
				var line := _derive(lead, second_mode)
				var lag := 0.0
				if second_mode == "simplify":
					lag = _sec_beats(_rng.randf_range(0.03, 0.09))
				elif second_mode == "long":
					lag = step_b
				_emit_sustained(line, _second_inst, start + lag, step_b, 0.8, second_mode == "flowers")
	if str(_sec.get("lute", "")) == "double" and role != "lute":
		_emit_lute(lead, start, step_b, 0.7)


## The second voice's version of the lead line.
##  simplify: only the notes on the beat, each held until the next one
##  flowers:  "adding flowers" - long notes are filled with turns and passing notes
##  echo:     the previous slot's line, simplified (a delayed answer)
##  long:     one held tone
func _derive(lead: Array, mode: String) -> Array:
	var sub: int = _metre["sub"]
	var slot: int = _metre["slot"]
	var out: Array = []
	match mode:
		"simplify":
			for n: Array in lead:
				var st: int = n[0]
				if out.is_empty() or (st % sub == 0 and int(n[1]) >= sub):
					out.append([st, int(n[1]), int(n[2])])
			for i in out.size():
				var cur: Array = out[i]
				var until := slot
				if i + 1 < out.size():
					until = int((out[i + 1] as Array)[0])
				else:
					var tail: Array = lead[lead.size() - 1]
					until = int(tail[0]) + int(tail[1])
				cur[1] = until - int(cur[0])
		"flowers":
			for i in lead.size():
				var n: Array = lead[i]
				var st: int = n[0]
				var ln: int = n[1]
				var dg: int = n[2]
				var nxt := dg
				if i + 1 < lead.size():
					nxt = int((lead[i + 1] as Array)[2])
				var dir := signi(nxt - dg)
				if dir == 0:
					dir = 1
				if ln >= 4 and ln % 4 == 0 and _chance(0.75):
					var q := ln / 4
					if absi(nxt - dg) >= 2:
						out.append([st, q * 2, dg])
						out.append([st + q * 2, q, dg + dir])
						out.append([st + q * 3, q, dg + dir * 2])
					else:
						out.append([st, q, dg])
						out.append([st + q, q, dg + 1])
						out.append([st + q * 2, q, dg])
						out.append([st + q * 3, q, dg - 1])
				elif ln == 3 and _chance(0.6):
					out.append([st, 1, dg])
					out.append([st + 1, 1, dg + 1])
					out.append([st + 2, 1, dg])
				elif ln == 2 and _chance(0.5):
					out.append([st, 1, dg])
					out.append([st + 1, 1, dg + dir])
				else:
					out.append([st, ln, dg])
		"echo":
			if not _prev_lead.is_empty():
				out = _derive(_prev_lead, "simplify")
		_:
			var head: Array = lead[0]
			var tail2: Array = lead[lead.size() - 1]
			var dg2: int = tail2[2] if _is_stable(int(tail2[2]), false) else head[2]
			out.append([int(head[0]), int(tail2[0]) + int(tail2[1]) - int(head[0]), dg2])
	return out


func _emit_plucked(notes: Array, sound: String, start: float, step_b: float, gain: float, ornaments: bool, phrase_start: bool) -> void:
	var tonic: int = _cfg["tonic"]
	var nation: String = _cfg["nation"]
	var sub: int = _metre["sub"]
	for i in notes.size():
		var n: Array = notes[i]
		var st: int = n[0]
		var ln: int = n[1]
		var dg: int = n[2]
		var beat := start + st * step_b
		var acc := _accent(st)
		var vel := (acc + _rng.randf_range(-0.06, 0.06)) * gain
		var midi := float(tonic + _semi(dg))
		var fx := {}
		var long := ln >= sub
		if ornaments:
			var semi_class := posmod(_semi(dg), 12)
			match nation:
				"korea":
					if _mode == "gyemyeonjo" and semi_class == 7 and ln >= 2:
						# The "trembling tone" a fourth below the tonic: wide, slow vibrato.
						fx = {"vd": _rng.randf_range(42.0, 58.0), "vr": _rng.randf_range(4.2, 4.8), "vl": 0.08}
					elif _mode == "gyemyeonjo" and semi_class == 3 and _chance(0.55):
						# The "breaking tone": struck a semitone high, it falls at once.
						midi -= 1.0
						fx = {"bf": 1.0, "bh": 0.06, "bt": 0.09}
					elif long and _chance(0.55):
						fx = {"vd": _rng.randf_range(14.0, 26.0), "vr": _rng.randf_range(5.0, 5.6), "vl": 0.18}
					elif ln >= 2 and _chance(0.12):
						fx = {"bf": -2.0, "bh": 0.0, "bt": 0.08}
					if acc > 0.9 and _chance(0.4):
						_push_extra(beat, sound, float(tonic + _semi(dg - 5)), vel * 0.6)
					elif i > 0 and _chance(0.08):
						_push_extra(beat - _sec_beats(0.09), sound, float(tonic + _semi(dg + 1)), vel * 0.5)
				"china":
					if phrase_start and i == 0 and _chance(0.3):
						# A sweep across the strings into the first note of the phrase.
						var count := _rng.randi_range(4, 6)
						var from_above := _chance(0.6)
						for k in count:
							var off := (count - k) * (1 if from_above else -1)
							_push_extra(beat - _sec_beats(0.055 * (count - k)), sound, float(tonic + _semi(dg + off)), (0.3 + 0.05 * k) * gain)
					if ln >= 2 and _chance(0.18):
						fx = {"bf": float(_semi(dg - 1) - _semi(dg)), "bh": 0.0, "bt": 0.1}
					elif long and _chance(0.45):
						fx = {"vd": _rng.randf_range(10.0, 18.0), "vr": _rng.randf_range(5.6, 6.2), "vl": 0.15}
					if acc > 0.9 and _chance(0.45):
						_push_extra(beat - _sec_beats(0.02), sound, float(tonic + _semi(dg - 5)), vel * 0.65)
					if ln >= sub * 2 and _energy > 0.4 and _chance(0.3):
						# Tremolo on a long note.
						var reps := ln * 2
						for k in range(1, reps):
							_push(beat + k * step_b * 0.5, sound, midi, vel * (0.45 + 0.15 * sin(PI * k / reps)), 0.0)
				_:
					if phrase_start and i == 0 and _chance(0.22):
						# Three neighbouring strings in a quick falling run.
						_push_extra(beat - _sec_beats(0.24), sound, float(tonic + _semi(dg + 2)), vel * 0.6)
						_push_extra(beat - _sec_beats(0.12), sound, float(tonic + _semi(dg + 1)), vel * 0.65)
					elif i > 0 and _chance(0.1):
						_push_extra(beat - _sec_beats(0.07), sound, float(tonic + _semi(dg - 1)), vel * 0.5)
					if long and _chance(0.2):
						# Pressing the string behind the bridge after the pluck raises the pitch.
						fx = {"et": minf(float(_semi(dg + 1) - _semi(dg)), 2.0), "ea": 0.22, "ett": 0.18}
					elif long and _chance(0.15):
						fx = {"vd": _rng.randf_range(8.0, 12.0), "vr": 5.5, "vl": 0.2}
					if acc > 0.9 and _chance(0.35):
						_push_extra(beat, sound, float(tonic + _semi(dg - 5)), vel * 0.7)
		_push(beat, sound, midi, vel, 0.0, fx)


func _emit_sustained(notes: Array, sound: String, start: float, step_b: float, gain: float, ornaments: bool) -> void:
	if sound == "" or notes.is_empty():
		return
	var tonic: int = _cfg["tonic"]
	var shape := notes.size()
	for i in notes.size():
		var n: Array = notes[i]
		var st: int = n[0]
		var ln: int = n[1]
		var dg: int = n[2]
		var beat := start + st * step_b
		var dur := maxf(ln * step_b * 0.97, _sec_beats(0.16))
		var midi := float(tonic + 12 + _semi(dg))
		# A gentle arch of loudness over the slot.
		var vel := (0.62 + 0.14 * sin(PI * (i + 0.5) / shape) + _rng.randf_range(-0.04, 0.04)) * gain
		if ornaments and ln >= 2 and _chance(0.2):
			# A quick grace note from the neighbour above.
			var g := _sec_beats(0.085)
			_push(beat - g, sound, float(tonic + 12 + _semi(dg + 1)), vel * 0.85, g * 0.9)
		_push(beat, sound, midi, vel, dur)


## Shamisen: the line struck dryly, a hair ahead of the koto; long notes are re-struck.
func _emit_lute(notes: Array, start: float, step_b: float, gain: float) -> void:
	if not _inst.has("lute_jp"):
		return
	var tonic: int = _cfg["tonic"]
	var sub: int = _metre["sub"]
	for n: Array in notes:
		var st: int = n[0]
		var ln: int = n[1]
		var dg: int = n[2]
		if gain < 1.0 and ln < sub and _chance(0.3):
			continue
		var beat := start + st * step_b - _sec_beats(0.02)
		var vel := (_accent(st) + _rng.randf_range(-0.06, 0.06)) * gain
		var midi := float(tonic + _semi(dg))
		_push(beat, "lute_jp", midi, vel, 0.0)
		if ln >= sub * 2:
			_push(beat + ln * step_b * 0.5, "lute_jp", midi, vel * 0.7, 0.0)
			if _chance(0.4):
				_push(beat + ln * step_b * 0.75, "lute_jp", midi, vel * 0.55, 0.0)


# =====================================================================================
# Composition: percussion and punctuation
# =====================================================================================

func _hit(beat: float, sound: String, vel: float) -> void:
	if not _drums.has(sound):
		return
	_push(beat, sound, _rng.randf_range(-0.25, 0.25), vel, 0.0)


## Called at the first slot of every cycle: tempo for the cycle and its drum pattern.
func _cycle_start(start: float) -> void:
	var progress := float(_cycle_i) / maxf(_sec_cycles - 1, 1.0)
	_bpm_target = _section_bpm(progress)
	var last_section := _sec_i == _sections.size() - 1
	if last_section and _cycle_i >= _sec_cycles - 1:
		_bpm_target *= 0.86
	# A changed mood should not wait for a long section to run out.
	if _mood_cut:
		_mood_cut = false
		if not last_section:
			_sec_cycles = mini(_sec_cycles, _cycle_i + 2)
	var perc := _eff_perc()
	if perc < 0.08:
		return
	var sub: int = _metre["sub"]
	var step_b := 1.0 / sub
	var thr := 1.02 - perc * 0.65
	var vol := lerpf(0.5, 0.92, clampf(perc, 0.0, 1.0))
	match str(_cfg["nation"]):
		"korea":
			var pattern: Array = JANGDAN.get(_metre_name, [])
			for e: Array in pattern:
				var w: float = e[2]
				if w < thr:
					continue
				var beat := start + int(e[0]) * step_b
				match str(e[1]):
					"deong":
						_hit(beat, "drum_low", 0.9 * vol * w)
						_hit(beat, "drum_high", 0.6 * vol * w)
					"kung":
						_hit(beat, "drum_low", 0.72 * vol)
					"deok":
						_hit(beat, "drum_high", 0.85 * vol)
					"ttak":
						_hit(beat, "drum_rim", 0.7 * vol)
					"gideok":
						_hit(beat - _sec_beats(0.08), "drum_rim", 0.4 * vol)
						_hit(beat, "drum_high", 0.7 * vol)
					"roll":
						var offs := [0.0, 0.42, 0.74, 0.98]
						for k in offs.size():
							_hit(beat + float(offs[k]) * step_b, "drum_high", (0.6 - 0.11 * k) * vol)
			# At a festival the gong marks the head of every cycle.
			if perc > 0.9 and _mood_name() == "festive":
				_hit(start, "gong", 0.45)
		"china":
			# One "ban" (clapper) and three "yan" (wood block) to the bar.
			var bar := [[0, "clapper", 1.0, 0.75], [4, "wood_block", 0.55, 0.5], [8, "wood_block", 0.7, 0.6],
				[12, "wood_block", 0.55, 0.5], [2, "wood_block", 0.3, 0.32], [6, "wood_block", 0.3, 0.32],
				[10, "wood_block", 0.3, 0.32], [14, "wood_block", 0.3, 0.38], [0, "drum_low", 0.42, 0.7], [8, "drum_low", 0.36, 0.55]]
			for e: Array in bar:
				if float(e[2]) >= thr:
					_hit(start + int(e[0]) * step_b, str(e[1]), float(e[3]) * vol)
		_:
			var bar := [[0, "drum_low", 0.75, 0.8], [8, "drum_low", 0.5, 0.6], [12, "drum_low", 0.38, 0.5],
				[6, "drum_rim", 0.42, 0.5], [14, "drum_rim", 0.42, 0.55], [15, "drum_high", 0.34, 0.4]]
			for e: Array in bar:
				if float(e[2]) >= thr:
					_hit(start + int(e[0]) * step_b, str(e[1]), float(e[3]) * vol)


## Gestures that open a piece.
func _piece_opening() -> void:
	var id := str(_cfg["id"])
	var at := _gen_beat
	match str(_cfg["nation"]):
		"japan":
			if id == "japan_edo" and _chance(0.5) and not _demo:
				# Wooden clappers, quickening, as before a curtain rises.
				var t := 0.0
				var gap := 0.55
				for k in 9:
					_hit(at + _sec_beats(t), "clapper", 0.45 + 0.05 * k)
					t += gap
					gap = maxf(gap * 0.74, 0.07)
				_gen_beat += _sec_beats(t + 0.8)
			elif _chance(float(_cfg.get("bell", 0.0))) and not _demo:
				_hit(at, "bell", 0.7)
				_gen_beat += _sec_beats(3.0)
		"china":
			if _chance(0.3) and not _demo:
				_hit(at, "gong", 0.5)
				_gen_beat += _sec_beats(1.2)
		_:
			pass


## Punctuation on the last note of a section; `beat` is where that note falls.
func _section_close(beat: float, last_section: bool) -> void:
	var mark: String = _sec.get("mark", "")
	var tonic: int = _cfg["tonic"]
	var pluck: String = _cfg["lead"]
	if mark == "gong":
		_hit(beat, "gong", 0.7 if last_section else 0.5)
	elif mark == "bell":
		_hit(beat + _sec_beats(0.4), "bell", 0.75)
	if last_section:
		# The piece comes to rest on the tonic in octaves.
		var octave := float(tonic - 12) if _in_range(pluck, float(tonic - 12)) else float(tonic + 12)
		_push(beat + _sec_beats(0.03), pluck, octave, 0.6, 0.0)
		if str(_cfg["nation"]) == "korea" and _eff_perc() > 0.1:
			_hit(beat, "drum_low", 0.7)
			_hit(beat, "drum_high", 0.4)


# =====================================================================================
# Previews for the sound test
# =====================================================================================

func _tick_preview(delta: float) -> void:
	_pv_time += delta
	while not _pv_queue.is_empty() and float(_pv_queue[0]["t"]) <= _pv_time:
		var ev: Dictionary = _pv_queue.pop_front()
		_start_voice(str(ev["i"]), float(ev["m"]), float(ev["v"]), float(ev["d"]), {}, false)
	# While an instrument is being demonstrated the music steps back.
	_pv_busy = maxf(_pv_busy - delta, 0.0)
	_duck_db = move_toward(_duck_db, -14.0 if _pv_busy > 0.0 else 0.0, delta * 40.0)
	if _pv_amb_left > 0.0 and _pv_amb != null:
		_pv_amb_left -= delta
		var since := 6.0 - _pv_amb_left
		var g := minf(minf(since / 0.4, _pv_amb_left / 0.8), 1.0)
		if _pv_amb_left <= 0.0:
			_pv_amb.stop()
		else:
			_pv_amb.volume_db = linear_to_db(maxf(g, 0.001))
	if _style_left > 0.0:
		_style_left -= delta
		if _style_left <= 0.0:
			# Back to whatever was playing before the demonstration.
			_want = _resume
			_pending = _resume
			_resume = ""
			if _playing:
				_fading_out = true


func _preview_instrument(iname: String) -> void:
	if not _inst.has(iname):
		return
	var d: Dictionary = _inst[iname]
	var notes: PackedInt32Array = d["notes"]
	var sustain: bool = d["sustain"]
	var scale: Array = SCALES["pyeongjo"]
	if iname.ends_with("_cn"):
		scale = SCALES["gong"]
	elif iname.ends_with("_jp"):
		scale = SCALES["in"]
	elif iname == "bowed":
		scale = SCALES["gyemyeonjo"]
	var lo: int = notes[0]
	var hi: int = notes[notes.size() - 1]
	var tonic := lo + int((hi - lo) * 0.3)
	var degs := [0, 1, 2, 3, 4, 5, 3, 5]
	_pv_queue.clear()
	var t := _pv_time + 0.05
	for i in degs.size():
		var dg: int = degs[i]
		var midi := float(tonic + int(scale[dg % 5]) + 12 * (dg / 5))
		var last := i == degs.size() - 1
		var dur := 1.7 if last else 0.3
		_pv_queue.append({"t": t, "i": iname, "m": midi, "v": 0.85, "d": dur if sustain else 0.0})
		t += 0.36 if i == 5 else 0.3
	_pv_busy = t - _pv_time + (1.8 if sustain else 1.2)


func _preview_drum(dname: String) -> void:
	if not _drums.has(dname):
		return
	_pv_queue.clear()
	var t := _pv_time + 0.05
	if dname == "bell" or dname == "gong":
		_pv_queue.append({"t": t, "i": dname, "m": 0.0, "v": 0.9, "d": 0.0})
		_pv_busy = 3.0 if dname == "bell" else 1.8
		return
	var hits := [[0.0, 0.75], [0.42, 0.5], [0.63, 0.5], [0.84, 0.9]]
	for h: Array in hits:
		_pv_queue.append({"t": t + float(h[0]), "i": dname, "m": 0.0, "v": float(h[1]), "d": 0.0})
	_pv_busy = 1.6


func _preview_ambience(aname: String) -> void:
	if not _amb_streams.has(aname) or _pv_amb == null:
		return
	var s: AudioStream = _amb_streams[aname]
	_pv_amb.stop()
	_pv_amb.stream = s
	_pv_amb.volume_db = -60.0
	_pv_amb.play(_rng.randf() * maxf(s.get_length() - 0.1, 0.0))
	_pv_amb_left = 6.0


func _preview_style(nation: String) -> void:
	if not NATIONS.has(nation):
		return
	if _style_left <= 0.0:
		_resume = _want
	if _playing:
		# Let the running music fade first; the demonstration starts when it is gone.
		_style_left = STYLE_PREVIEW_SECONDS + _fade * FADE_OUT
		_pending = "demo:" + nation
		_fading_out = true
	else:
		_style_left = STYLE_PREVIEW_SECONDS
		_begin(str(NATION_DEFAULT[nation]), true)
