extends Node
## Tiny audio manager: ASMR sound effects + looping ambient bed.
## All sounds are procedurally generated (see tools/gen_audio.py), no licensing.

const SFX := ["select", "pour", "fill", "win", "click", "nope"]

var _players: Dictionary = {}
var _music: AudioStreamPlayer
var muted := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for name in SFX:
		var p := AudioStreamPlayer.new()
		var path := "res://assets/audio/%s.wav" % name
		if ResourceLoader.exists(path):
			p.stream = load(path)
		p.volume_db = -7.0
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
	_music.volume_db = -16.0
	add_child(_music)
	_music.play()

func set_muted(v: bool) -> void:
	muted = v
	_music.stream_paused = v
	for name in _players.keys():
		(_players[name] as AudioStreamPlayer).stream_paused = v

func play(name: String, pitch_variation: float = 0.06) -> void:
	if muted:
		return
	var p: AudioStreamPlayer = _players.get(name, null)
	if p == null or p.stream == null:
		return
	p.pitch_scale = 1.0 + randf_range(-pitch_variation, pitch_variation)
	p.play()

func squish() -> void:
	play("pour", 0.12)
