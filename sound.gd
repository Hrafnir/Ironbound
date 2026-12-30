extends Node
## The map score resumes where it left off after each battle.

# Mix levels in dB for travel, battle, wind and campfire.
const MIX := {
	"map": [-6.5, -80.0, -23.0, -80.0],
	"camp": [-11.0, -80.0, -32.0, -4.0],
	"battle": [-80.0, -8.0, -27.0, -80.0],
	"fort": [-80.0, -7.5, -21.0, -17.0],
	"coast": [-80.0, -8.5, -16.0, -80.0],
}

# Sample name, gain in dB and random pitch variation.
const EFFECTS := {
	"click": ["click", -12.0, 0.04],
	"travel": ["travel", -4.0, 0.045],
	"hit": ["hit", -3.0, 0.10],
	"miss": ["miss", -9.0, 0.13],
	"bow": ["arrow", -6.5, 0.06],
	"guard": ["guard", -5.0, 0.08],
	"equip": ["guard", -11.0, 0.12],
	"jewel": ["coin", -16.0, 0.10],
	"cloth": ["step", -13.0, 0.16],
	"step": ["step", -8.0, 0.13],
	"win": ["victory", -6.0, 0.0],
	"lose": ["defeat", -5.0, 0.0],
	"coin": ["coin", -10.0, 0.04],
	"level": ["level", -9.0, 0.0],
	"start": ["horn", -4.5, 0.025],
	"raven": ["raven", -19.0, 0.09],
}

var _mode := "map"
var _muted := false
var _beds: Array[AudioStreamPlayer] = []
var _samples: Dictionary = {}
var _voices: Array[AudioStreamPlayer2D] = []
var _next := 0
var _rng := RandomNumberGenerator.new()
var _call_in := 4.0
var _duck := 0.0
var _release := 0.0


func _ready() -> void:
	_rng.randomize()
	for path in ["map.ogg", "battle.ogg", "wind.wav", "fire.wav"]:
		var stream: AudioStream = load("res://audio/" + path)
		if stream is AudioStreamOggVorbis:
			stream.loop = true
		elif stream is AudioStreamWAV:
			stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		var bed := AudioStreamPlayer.new()
		bed.stream = stream
		bed.volume_db = -80.0
		add_child(bed)
		_beds.append(bed)
	for key in EFFECTS:
		_samples[key] = load("res://audio/%s.wav" % EFFECTS[key][0])
	for i in 12:
		var voice := AudioStreamPlayer2D.new()
		voice.attenuation = 0.001
		voice.max_distance = 2400.0
		voice.panning_strength = 2.0
		add_child(voice)
		_voices.append(voice)


func scene(mode: String) -> void:
	if mode in MIX:
		_mode = mode


func mute(value: bool) -> void:
	_muted = value
	if value:
		for bed in _beds:
			bed.volume_db = -80.0
			bed.stream_paused = true
		for voice in _voices:
			voice.stop()


func stop() -> void:
	# Allow the audio thread a few buffers to release its streams before quitting.
	_muted = true
	for bed in _beds:
		bed.stop()
	for voice in _voices:
		voice.stop()


func fx(key: String, pan := 0.0) -> void:
	if _muted or not _samples.has(key):
		return
	var info: Array = EFFECTS[key]
	var voice := _voices[_next]
	_next = (_next + 1) % _voices.size()
	voice.stream = _samples[key]
	voice.volume_db = info[1]
	voice.pitch_scale = 1.0 + _rng.randf_range(-info[2], info[2])
	# Pan each effect along the visible battlefield.
	var area := get_viewport().get_visible_rect()
	voice.global_position = area.get_center() + Vector2.RIGHT * area.size.x * 0.41 * clampf(pan, -1, 1)
	voice.play()
	if key == "win" or key == "lose":
		_duck = 25.0
		_release = 2.0
	elif key in ["hit", "guard", "level", "start"]:
		_duck = maxf(_duck, 4.0)
		_release = maxf(_release, 0.18)


func _process(delta: float) -> void:
	if _muted:
		return
	_release -= delta
	if _release <= 0:
		_duck = move_toward(_duck, 0.0, delta * 17.0)
	for index in _beds.size():
		var bed := _beds[index]
		var target: float = MIX[_mode][index]
		if target <= -80 and bed.volume_db < -60.0:
			if bed.playing:
				bed.stream_paused = true
			continue
		if bed.stream_paused:
			bed.stream_paused = false
		if not bed.playing:
			bed.play()
		if index < 2:
			target -= _duck
		var speed := 18.0 if _duck > 0 and index < 2 else 3.3
		bed.volume_linear = lerpf(bed.volume_linear, db_to_linear(target), 1.0 - exp(-delta * speed))
	_call_in -= delta
	if _call_in <= 0:
		if _mode != "camp":
			fx("raven", _rng.randf_range(-0.85, 0.85))
		_call_in = _rng.randf_range(23.0, 51.0)
