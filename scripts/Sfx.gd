extends Node
## Audio + haptics manager. All samples are procedurally generated
## (see tools/gen_audio.py): ASMR squish, chimes, sparkles and a calm loop.

const SFX := ["select", "pour", "fill", "win", "click", "nope", "combo", "coin", "star", "unlock"]

var _players: Dictionary = {}
var _music: AudioStreamPlayer
var muted := false
var music_muted := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for name in SFX:
		var p := AudioStreamPlayer.new()
		var path := "res://assets/audio/%s.wav" % name
		if ResourceLoader.exists(path):
			p.stream = load(path)
		p.volume_db = -8.0
		add_child(p)
		_players[name] = p

	_music = AudioStreamPlayer.new()
	var mpath := "res://assets/audio/bgm.wav"
	if ResourceLoader.exists(mpath):
		var stream: AudioStreamWAV = load(mpath)
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = int(stream.get_length() * stream.mix_rate)
		_music.stream = stream
	_music.volume_db = -17.0
	add_child(_music)
	_music.play()

func apply_settings(sound: bool, music: bool) -> void:
	muted = not sound
	music_muted = not music
	_music.stream_paused = music_muted
	if not music_muted and not _music.playing:
		_music.play()

func play(name: String, pitch_variation: float = 0.06) -> void:
	if muted:
		return
	var p: AudioStreamPlayer = _players.get(name, null)
	if p == null or p.stream == null:
		return
	p.pitch_scale = clampf(1.0 + randf_range(-pitch_variation, pitch_variation), 0.5, 2.0)
	p.play()

## Play at an explicit pitch — used so every slime colour has its own "voice".
func play_at(name: String, pitch: float) -> void:
	if muted:
		return
	var p: AudioStreamPlayer = _players.get(name, null)
	if p == null or p.stream == null:
		return
	p.pitch_scale = clampf(pitch, 0.5, 2.0)
	p.play()

func pour_for_color(color_index: int) -> void:
	play_at("pour", 0.88 + float(color_index % 6) * 0.075)

func haptic(ms: int = 18) -> void:
	var enabled := true
	var prog := get_node_or_null("/root/Progress")
	if prog != null:
		enabled = bool(prog.get("haptics_on"))
	if not enabled:
		return
	if OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios"):
		Input.vibrate_handheld(ms)
