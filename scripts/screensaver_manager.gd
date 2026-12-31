extends CanvasLayer
class_name ScreensaverManager

# Constants
const SCREENSAVER_LAYER := 1005
const DISMISS_DELAY := 2
var delayCount : float = 0

# Timer and Activity
var idleTime := 0.0
var active : Control = null

func _ready() -> void:
	layer = SCREENSAVER_LAYER

func _process(delta : float) -> void:
	if active:
		delayCount +=delta
		if delayCount >= DISMISS_DELAY:
			active.dismiss_on_input = true
		return
	if not _canStart():
		idleTime = 0.0
		return
	idleTime += delta
	if idleTime >= globalParameters.screensaverWaitMinutes * 60.0:
		if _isVideoPlaying():
			idleTime = 0.0
		else:
			start()

# Find all Video Nodes and check if playing
func _isVideoPlaying() -> bool:
	var apps : Node = globalParameters.gameNode.appManager
	for player in apps.find_children("*", "VideoStreamPlayer", true, false):
		if player.is_visible_in_tree() and player.is_playing() and not player.paused:
			return true
	return false

func _input(event : InputEvent) -> void:
	# If mouse moves, stop screensaver
	if event is InputEventMouseMotion and event.relative.is_zero_approx():
		return
	idleTime = 0.0


func start() -> void:
	if active:
		return
	var ss_Scene : PackedScene = globalParameters.getScreensaverScene()
	if ss_Scene != null:
		active = ss_Scene.instantiate()
		active.dismiss_on_input = false
		delayCount = 0.0
		globalParameters.applyScreensaverSettings(active)
		add_child(active)
		active.dismissed.connect(stop)
	else:
		idleTime = 0.0

func stop() -> void:
	if active:
		active.queue_free()
		active = null
	idleTime = 0.0

func isActive() -> bool:
	return active != null

func _canStart() -> bool:
	var game = globalParameters.gameNode
	return game != null and game.has_method("canStartScreensaver") and game.canStartScreensaver()
