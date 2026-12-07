class_name Flipbook
extends Sprite2D
## A sprite that steps through a list of textures (SKAction.animate).

signal finished

var frames: Array = []
var time_per_frame := 0.1
var looping := true
var playing := false
var _t := 0.0
var _index := 0


func play(list: Array, tpf: float, loop := true) -> void:
	frames = list
	time_per_frame = maxf(tpf, 0.001)
	looping = loop
	_t = 0.0
	_index = 0
	playing = not list.is_empty()
	if playing:
		texture = list[0]


## Starts on a random frame (so a group of the same sprite doesn't move in lockstep).
func randomize_phase() -> void:
	if frames.is_empty():
		return
	_index = randi() % frames.size()
	_t = randf() * time_per_frame
	texture = frames[_index]


func stop() -> void:
	playing = false


func _process(delta: float) -> void:
	if not playing:
		return
	_t += delta
	while _t >= time_per_frame:
		_t -= time_per_frame
		_index += 1
		if _index >= frames.size():
			if looping:
				_index = 0
			else:
				_index = frames.size() - 1
				playing = false
				texture = frames[_index]
				finished.emit()
				return
		texture = frames[_index]


## A one-shot animation that removes itself when done.
static func burst(list: Array, tpf: float) -> Flipbook:
	var f := Flipbook.new()
	f.play(list, tpf, false)
	f.finished.connect(f.queue_free)
	return f
