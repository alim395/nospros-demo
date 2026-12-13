extends WebImage
class_name WebGIF

## Frame data only; no AnimatedSprite node involved
@export var frames : SpriteFrames
@export var animationName : StringName = &"default"
@export var speedScale : float = 1.0
## Wait for the scanline reveal before animating (off = animate while loading)
@export var playAfterLoad : bool = true

var _frame : int = 0
var _time : float = 0.0
var _playing : bool = false


func _ready() -> void:
	# Show frame 0 first so the shader reveal and line-count cap use it
	if _has_frames():
		texture = frames.get_frame_texture(animationName, 0)
	else:
		push_warning("WebGif '%s': no frames for animation '%s'" % [name, animationName])
	super._ready()
	if playAfterLoad:
		load_finished.connect(play)
	else:
		play()


func _process(delta : float) -> void:
	if not _playing:
		return
	_time += delta * speedScale
	var dur : float = _frame_seconds(_frame)
	while _time >= dur:
		_time -= dur
		if not _advance():
			return
		dur = _frame_seconds(_frame)


func play() -> void:
	if _has_frames():
		_playing = true

func stop() -> void:
	_playing = false


func _advance() -> bool:
	var count : int = frames.get_frame_count(animationName)
	_frame += 1
	if _frame >= count:
		if frames.get_animation_loop(animationName):
			_frame = 0
		else:
			_frame = count - 1
			_playing = false
			return false
	texture = frames.get_frame_texture(animationName, _frame)
	return true

func _frame_seconds(i : int) -> float:
	var fps : float = maxf(frames.get_animation_speed(animationName), 0.01)
	return maxf(frames.get_frame_duration(animationName, i) / fps, 0.01)

func _has_frames() -> bool:
	return frames != null and frames.has_animation(animationName) \
		and frames.get_frame_count(animationName) > 0

func getCacheKey() -> String:
	if cacheKey != "":
		return cacheKey
	if frames and frames.resource_path != "":
		return frames.resource_path
	return ""
