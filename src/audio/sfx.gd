extends Node
## Autoload "Sfx": short sound effects by event name, plus the audio buses and their
## volumes. Which files play for which event is data (assets/audio/sfx_map.json), so
## sounds can be swapped without code changes. Events without a sound are silent.

const MAP_PATH := "res://assets/audio/sfx_map.json"
const FILE_DIR := "res://assets/third_party/plinkfx/"
const VOICES := 10

var events: Dictionary = {}      # event -> Array[AudioStream]
var files: Dictionary = {}       # event -> Array[String]
var gains: Dictionary = {}       # event -> dB added on top of the caller's volume
var _players: Array[AudioStreamPlayer] = []
var _next: int = 0
var _last_played: Dictionary = {}


func _ready() -> void:
	for bus in ["Music", "SFX", "Ambience"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus)
			AudioServer.set_bus_send(idx, "Master")
	apply_volumes()
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_players.append(p)
	reload()


func reload() -> void:
	events.clear()
	files.clear()
	gains.clear()
	if not FileAccess.file_exists(MAP_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MAP_PATH))
	if not (parsed is Dictionary):
		return
	for ev: String in parsed:
		var entry: Dictionary = parsed[ev]
		var list: Array[AudioStream] = []
		var names: Array[String] = []
		for file: String in entry.get("files", []):
			var path := FILE_DIR + file + ".wav"
			if ResourceLoader.exists(path):
				var s := load(path) as AudioStream
				if s != null:
					list.append(s)
					names.append(path)
		if not list.is_empty():
			events[ev] = list
			files[ev] = names
			gains[ev] = float(entry.get("db", 0.0))


func apply_volumes() -> void:
	for bus in Settings.BUSES:
		var idx := AudioServer.get_bus_index(bus)
		if idx < 0:
			continue
		var v: float = Settings.volume.get(bus, 1.0)
		AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(v, 0.0001)))
		AudioServer.set_bus_mute(idx, bool(Settings.muted.get(bus, false)) or v <= 0.0)


func has_event(event: String) -> bool:
	return events.has(event)


## Plays one of the sounds mapped to `event`. Repeats of the same event within
## `min_gap` seconds are dropped so drags do not machine-gun.
func play(event: String, volume_db: float = 0.0, min_gap: float = 0.04) -> void:
	if not events.has(event):
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_last_played.get(event, -10.0)) < min_gap:
		return
	_last_played[event] = now
	var list: Array = events[event]
	play_stream(list[randi() % list.size()], volume_db + float(gains.get(event, 0.0)))


func play_stream(stream: AudioStream, volume_db: float = 0.0) -> void:
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = 1.0
	p.play()
