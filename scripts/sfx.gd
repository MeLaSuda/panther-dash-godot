extends Node
## Sound effects and music. Effects play from a small pool of voices; the two music loops (sky and
## Xibalba) cross-fade when you fall into the underworld or rise back out. The rain loop follows the storm.

const NAMES := ["pop1", "pop2", "pop3", "shot", "smash", "catch", "hoop", "ring", "wisp", "box", "powerup",
	"roar", "leap", "land", "ollie", "fall", "rise", "day", "faster", "warning", "crack", "gameover", "newbest",
	"click", "charge", "laser", "alienboom", "thunder", "thunderfar", "screech"]

const VOLUME := {"pop1": 0.45, "pop2": 0.45, "pop3": 0.45, "shot": 0.3, "smash": 0.7, "fall": 0.8, "roar": 0.8,
	"click": 0.5, "warning": 0.55, "charge": 0.45, "laser": 0.5, "alienboom": 0.8, "thunder": 0.85, "thunderfar": 0.6, "screech": 0.55}
const MIN_GAP := {"pop1": 0.03, "pop2": 0.03, "pop3": 0.03, "shot": 0.04, "smash": 0.05}
const MUSIC_VOLUME := 0.55
const FADE_SECONDS := 1.5

var _streams := {}
var _voices: Array = []
var _next_voice := 0
var _last_played := {}
var _sky: AudioStreamPlayer
var _xibalba: AudioStreamPlayer
var _rain: AudioStreamPlayer
var _sky_level := 0.0
var _xibalba_level := 0.0
var _rain_level := 0.0
var _rain_target := 0.0
var _track := ""
var _clock := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for sound in NAMES:
		var stream = load("res://audio/sfx_%s.wav" % sound)
		if stream:
			_streams[sound] = stream
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_voices.append(p)
	_sky = _music_player("res://audio/music_sky.ogg")
	_xibalba = _music_player("res://audio/music_xibalba.ogg")
	_rain = AudioStreamPlayer.new()
	var rain = load("res://audio/ambience_rain.wav")
	if rain is AudioStreamWAV:
		rain.loop_mode = AudioStreamWAV.LOOP_FORWARD
		rain.loop_begin = 0
		rain.loop_end = int(rain.get_length() * rain.mix_rate)
	_rain.stream = rain
	_rain.volume_db = -80
	add_child(_rain)


func _music_player(path: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	var stream = load(path)
	if stream is AudioStreamOggVorbis:
		stream.loop = true
	p.stream = stream
	p.volume_db = -80
	add_child(p)
	return p


func play(sound: String, volume := 1.0) -> void:
	if not Save.sound_on or not _streams.has(sound):
		return
	var gap: float = MIN_GAP.get(sound, 0.08)
	if _clock - float(_last_played.get(sound, -10.0)) < gap:
		return
	_last_played[sound] = _clock
	var voice: AudioStreamPlayer = _voices[_next_voice]
	_next_voice = (_next_voice + 1) % _voices.size()
	voice.stream = _streams[sound]
	voice.volume_db = linear_to_db(maxf(0.001, float(VOLUME.get(sound, 0.75)) * volume))
	voice.play()


## One of the three popcorn pops, at random.
func pop() -> void:
	play(["pop1", "pop2", "pop3"].pick_random())


func play_music(track: String) -> void:
	_track = track


func set_rain(level: float) -> void:
	_rain_target = level


func _process(delta: float) -> void:
	_clock += delta
	var step := delta / FADE_SECONDS
	var sky_target := 1.0 if _track == "sky" and Save.music_on else 0.0
	var xib_target := 1.0 if _track == "xibalba" and Save.music_on else 0.0
	_sky_level = move_toward(_sky_level, sky_target, step)
	_xibalba_level = move_toward(_xibalba_level, xib_target, step)
	_apply(_sky, _sky_level * MUSIC_VOLUME)
	_apply(_xibalba, _xibalba_level * MUSIC_VOLUME)
	var rain_target := _rain_target if Save.sound_on else 0.0
	_rain_level = move_toward(_rain_level, rain_target, delta)
	_apply(_rain, _rain_level * 0.6)


func _apply(player: AudioStreamPlayer, level: float) -> void:
	if level <= 0.001:
		if player.playing:
			player.stop()
		return
	if not player.playing and player.stream:
		player.play()
	player.volume_db = linear_to_db(level)
