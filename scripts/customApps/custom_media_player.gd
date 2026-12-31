extends customWindow

var isMinimize : bool = false
#@export var myTaskButton : taskbarButton

@export var seekSlider : HSlider

@export var playButton : BaseButton
@export var pauseButton : BaseButton
@export var stopButton : BaseButton

@export var muteButton : BaseButton
@export var muteIcons : Array[Texture2D]
@export var volumeSlider : HSlider
@export var fullscreenButton : Button

var isSeeking : bool = false

# Fullscreen Constants
const FULLSCREEN_LAYER := 1000
const REVEAL_ZONE := 48.0
const HIDE_DELAY := 0.75
const SLIDE_TIME := 0.15

var isFullscreen : bool = false

# Fullscreen nodes (built on demand)
var fsLayer : CanvasLayer
var fsRoot : Control
var fsVideo : TextureRect
var controlsDock : PanelContainer

# Window sizing: the content is a plain Panel, so its VBox can't grow the window by itself
var contentBox : Control
var baseWindowMin : Vector2
var windowChrome : Vector2

# Where the Controls bar lives in the window, so it can be put back
var controlsNode : Control
var controlsParent : Node
var controlsIndex : int

var controlsShown : bool = true
var hideTimer : float = 0.0
var slideTween : Tween

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	super._ready()
	if videoPlayer:
		if videoPlayer.stream:
			if not videoPlayer.stream.resource_name.is_empty():
				print(videoPlayer.stream.resource_name)
				setTitle(videoPlayer.stream.resource_name + " - Media Player")
			else:
				setTitle("Untitled - Media Player")
			#_on_play_button_button_up()
			seekSlider.value = 0
			seekSlider.max_value = videoPlayer.get_stream_length()
	controlsNode = $WindowContainer/Layout/PanelMargin/Panel/VBoxContainer/Controls
	
	# Grow the window whenever its content needs more room (e.g. the extra fullscreen button)
	contentBox = $WindowContainer/Layout/PanelMargin/Panel/VBoxContainer
	baseWindowMin = myWindow.custom_minimum_size
	windowChrome = baseWindowMin - contentBox.custom_minimum_size # Title bar + borders + margins
	contentBox.minimum_size_changed.connect(_fitWindowToContent)
	_fitWindowToContent.call_deferred()
	if fullscreenButton:
		fullscreenButton.toggle_mode = true
		fullscreenButton.toggled.connect(setFullscreen)
		fullscreenButton.disabled = true # Enabled once a video plays
	# Double-click the video to enter fullscreen
	videoPlayer.gui_input.connect(_on_video_gui_input)


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	if videoPlayer.is_playing():
		updateSeekSlider(videoPlayer.stream_position)
	if isFullscreen:
		# Playback can be recreated (e.g. Stop), so always grab the current frame texture
		fsVideo.texture = videoPlayer.get_video_texture()
		# The dock's height is only known a frame after the Controls move in
		if not (slideTween and slideTween.is_running()):
			if not is_equal_approx(controlsDock.size.y, controlsDock.get_combined_minimum_size().y):
				_layoutDock()
		_updateControlsReveal(delta)

func _input(event : InputEvent) -> void:
	if isFullscreen and event.is_action_pressed("ui_cancel"):
		setFullscreen(false)
		get_viewport().set_input_as_handled()

# FIX: Video Node clipping through window
func _fitWindowToContent() -> void:
	var needed : Vector2 = contentBox.get_combined_minimum_size() + windowChrome
	myWindow.custom_minimum_size = baseWindowMin.max(needed)

func _on_minimize_button_button_up() -> void:
	super._on_minimize_button_button_up()
	if myTaskButton:
		myTaskButton.button_pressed = false

func minimizeWindow() -> void:
	if myTaskButton:
		isMinimize = true
		myWindow.visible = not isMinimize
		if myTaskButton.button_pressed:
			isMinimize = false
			myWindow.visible = not isMinimize
			myWindow.grab_focus()

func openWindow() -> void:
	myWindow.visible = true
	_on_window_container_focus_entered()
	_on_play_button_button_up()
	
func _on_close_button_button_up() -> void:
	super._on_close_button_button_up()
	closeWindow()

func closeWindow() -> void:
	setFullscreen(false)
	_on_stop_button_button_up()
	myWindow.visible = false
	if get_parent():
		myTaskButton.close_task()
	queue_free()

func setTaskButton(tB : taskbarButton) -> void:
	myTaskButton = tB
	myTaskButton.pressed.connect(minimizeWindow)

func updateSeekSlider(seconds := 0.0):
	if not isSeeking:
		seekSlider.set_value_no_signal(seconds)

func _on_seek_slider_drag_started() -> void:
	isSeeking = true
	videoPlayer.paused = true

func _on_seek_slider_drag_ended(value_changed: bool) -> void:
	isSeeking = false
	if value_changed:
		videoPlayer.stream_position = seekSlider.value
	_on_play_button_button_up()

func _on_play_button_button_up() -> void:
	videoPlayer.paused = false
	videoPlayer.play()
	playButton.disabled = true
	
	pauseButton.disabled = false
	stopButton.disabled = false
	if fullscreenButton:
		fullscreenButton.disabled = false

func _on_pause_button_button_up() -> void:
	videoPlayer.paused = true
	pauseButton.disabled = true
	
	playButton.disabled = false
	stopButton.disabled = false

func _on_stop_button_button_up() -> void:
	videoPlayer.stop()
	videoPlayer.play()
	videoPlayer.stream_position = seekSlider.step
	videoPlayer.paused = true
	updateSeekSlider()
	
	stopButton.disabled = true
	pauseButton.disabled = true
	playButton.disabled = false
	if fullscreenButton:
		fullscreenButton.disabled = true
	if isFullscreen:
		setFullscreen(false)

func _on_mute_button_toggled(toggled_on: bool) -> void:
	if toggled_on:
		videoPlayer.volume_db = linear_to_db(0)
		muteButton.icon = muteIcons[1]
	else:
		videoPlayer.volume_db = linear_to_db(volumeSlider.value)
		muteButton.icon = muteIcons[0]

func _on_volume_slider_value_changed(value: float) -> void:
	if not muteButton.button_pressed:
		videoPlayer.volume_db = linear_to_db(value)

func _on_video_player_finished() -> void:
	_on_stop_button_button_up()

func updateProgramIcon() -> void:
	setProgamIcon(globalParameters.icon_dict.get("WMP"))

func setFullscreen(on : bool) -> void:
	if on == isFullscreen:
		return
	# Also blocks double-clicking a stopped video
	if on and fullscreenButton and fullscreenButton.disabled:
		return
	isFullscreen = on
	if fullscreenButton:
		fullscreenButton.set_pressed_no_signal(on)
	if on:
		_enterFullscreen()
	else:
		_exitFullscreen()

func toggleFullscreen() -> void:
	setFullscreen(not isFullscreen)

func _enterFullscreen() -> void:
	_buildOverlay()
	fsRoot.theme = theme
	controlsDock.add_theme_stylebox_override("panel", contentPanel.get_theme_stylebox("panel"))
	
	# Move Controls into the dock
	controlsParent = controlsNode.get_parent()
	controlsIndex = controlsNode.get_index()
	controlsNode.reparent(controlsDock, false)
	
	fsLayer.visible = true
	fsVideo.texture = videoPlayer.get_video_texture()
	controlsShown = true
	hideTimer = HIDE_DELAY
	_layoutDock.call_deferred()

func _exitFullscreen() -> void:
	if slideTween:
		slideTween.kill()
	# Replace Control bar back where it was in the window
	if controlsNode and controlsParent and controlsNode.get_parent() != controlsParent:
		controlsNode.reparent(controlsParent, false)
		controlsParent.move_child(controlsNode, controlsIndex)
	if fsLayer:
		fsLayer.visible = false
		fsVideo.texture = null

func _buildOverlay() -> void:
	if fsLayer:
		return
	fsLayer = CanvasLayer.new()
	fsLayer.name = "FullscreenLayer"
	fsLayer.layer = FULLSCREEN_LAYER
	add_child(fsLayer)
	
	fsRoot = Control.new()
	fsRoot.name = "FullscreenRoot"
	fsRoot.set_anchors_preset(Control.PRESET_FULL_RECT)
	fsRoot.mouse_filter = Control.MOUSE_FILTER_STOP
	fsRoot.gui_input.connect(_on_fullscreen_gui_input)
	fsRoot.resized.connect(_layoutDock)
	fsLayer.add_child(fsRoot)
	
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fsRoot.add_child(bg)
	
	fsVideo = TextureRect.new()
	fsVideo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fsVideo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fsVideo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	fsVideo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	fsVideo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fsRoot.add_child(fsVideo)
	
	# Positioned by hand (not anchored) so it can slide in and out
	controlsDock = PanelContainer.new()
	controlsDock.name = "ControlsDock"
	fsRoot.add_child(controlsDock)

# Full width, sitting on (or just below) the bottom edge
func _layoutDock() -> void:
	if not fsRoot or not controlsDock:
		return
	var h : float = controlsDock.get_combined_minimum_size().y
	controlsDock.size = Vector2(fsRoot.size.x, h)
	controlsDock.position = Vector2(0, _dockY(controlsShown))

func _dockY(shown : bool) -> float:
	var h : float = controlsDock.size.y
	return fsRoot.size.y - h if shown else fsRoot.size.y

func _updateControlsReveal(delta : float) -> void:
	var mouseY : float = fsRoot.get_local_mouse_position().y
	var zone : float = maxf(REVEAL_ZONE, controlsDock.size.y)
	var wantShown : bool = mouseY >= fsRoot.size.y - zone or isSeeking
	if wantShown:
		hideTimer = HIDE_DELAY
		_slideControls(true)
	else:
		hideTimer -= delta
		if hideTimer <= 0.0:
			_slideControls(false)

func _slideControls(show : bool) -> void:
	if show == controlsShown:
		return
	controlsShown = show
	if slideTween:
		slideTween.kill()
	slideTween = create_tween()
	slideTween.tween_property(controlsDock, "position:y", _dockY(show), SLIDE_TIME)

func _on_video_gui_input(event : InputEvent) -> void:
	if event is InputEventMouseButton and event.double_click and event.button_index == MOUSE_BUTTON_LEFT:
		setFullscreen(true)

func _on_fullscreen_gui_input(event : InputEvent) -> void:
	if event is InputEventMouseButton and event.double_click and event.button_index == MOUSE_BUTTON_LEFT:
		setFullscreen(false)
