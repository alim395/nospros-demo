extends customWindow

const APP_NAME : String = "Picture Viewer"
const APP_ICON : Texture2D = preload("res://sprites/icons/Photo_Icon2.png")
const DEFAULT_SIZE : Vector2 = Vector2(440, 300)
const STAGE_MARGIN : float = 4.0
const ZOOM_STEP : float = 1.25
const ZOOM_MIN : float = 0.1
const ZOOM_MAX : float = 4.0

@export var stage : Control
@export var prevButton : Button
@export var nextButton : Button
@export var fitButton : Button
@export var zoomInButton : Button
@export var zoomOutButton : Button
@export var rotateRightButton : Button
@export var rotateLeftButton : Button
@export var deleteButton : Button

var isMinimize : bool = false

# Media
var mediaDict : Dictionary[String, Resource] = {}
var currentKey : String = ""

# View
var mediaSize : Vector2 = Vector2.ZERO
var zoom : float = 1.0
var isFit : bool = true
var quarterTurns : int = 0
var pan : Vector2 = Vector2.ZERO
var isPanning : bool = false

func _ready() -> void:
	super._ready()
	setProgamIcon(APP_ICON)
	stage.resized.connect(updateView)
	stage.gui_input.connect(_on_stage_gui_input)
	
	_connectButton(prevButton, step.bind(-1))
	_connectButton(nextButton, step.bind(1))
	_connectButton(fitButton, fitView)
	_connectButton(zoomInButton, zoomBy.bind(ZOOM_STEP))
	_connectButton(zoomOutButton, zoomBy.bind(1.0 / ZOOM_STEP))
	_connectButton(rotateRightButton, rotateBy.bind(1))
	_connectButton(rotateLeftButton, rotateBy.bind(-1))
	_connectButton(deleteButton, _on_delete_pressed)
	
	# DEBUG
	if get_tree().current_scene == self:
		_loadTestMedia()

func _connectButton(button : Button, action : Callable) -> void:
	button.pressed.connect(func():
		myWindow.grab_focus()
		action.call())

# Keys are the names
func setMedia(media : Dictionary[String, Resource]) -> void:
	mediaDict = media
	prevButton.disabled = mediaDict.size() < 2
	nextButton.disabled = mediaDict.size() < 2

func openMedia(key : String) -> void:
	if not mediaDict.has(key):
		push_warning("PHOTO VIEWER : Unknown media ", key)
		return
	currentKey = key
	videoPlayer.stop()
	
	var media : Resource = mediaDict[key]
	if media is VideoStream:
		videoPlayer.stream = media
		imageDisplay.texture = videoPlayer.get_video_texture()
		videoPlayer.play()
	else:
		videoPlayer.stream = null
		imageDisplay.texture = media as Texture2D
	
	mediaSize = imageDisplay.texture.get_size()
	setTitle(getFileName() + " - " + APP_NAME)
	quarterTurns = 0
	fitView()
	openWindow()

func step(direction : int) -> void:
	if mediaDict.is_empty():
		return
	MusicManager.sfx_player.play_SFX_from_library_poly("click")
	var keys : Array = mediaDict.keys()
	openMedia(keys[posmod(keys.find(currentKey) + direction, keys.size())])

# Videos = GIFs
func getFileName() -> String:
	var media : Resource = mediaDict[currentKey]
	var extension : String = "gif" if media is VideoStream else media.resource_path.get_extension()
	return currentKey + "." + extension

func fitView() -> void:
	isFit = true
	pan = Vector2.ZERO
	updateView()

func zoomBy(factor : float) -> void:
	isFit = false
	var newZoom : float = clampf(zoom * factor, ZOOM_MIN, ZOOM_MAX)
	pan *= newZoom / zoom # Keep the same spot in the middle
	zoom = newZoom
	updateView()

func rotateBy(turns : int) -> void:
	quarterTurns = posmod(quarterTurns + turns, 4)
	pan = pan.rotated(turns * PI / 2)
	updateView()

func _turnedSize() -> Vector2:
	return Vector2(mediaSize.y, mediaSize.x) if quarterTurns % 2 == 1 else mediaSize

# Every change ends here: works out where the media goes from zoom, turns and pan
func updateView() -> void:
	if mediaSize.x <= 0 or mediaSize.y <= 0:
		return
	var turned : Vector2 = _turnedSize()
	if isFit:
		var room : Vector2 = (stage.size - Vector2.ONE * STAGE_MARGIN * 2).max(Vector2.ONE)
		zoom = minf(1.0, minf(room.x / turned.x, room.y / turned.y))
	
	# Only pan as far as the media sticks out of the stage
	var overflow : Vector2 = _getOverflow()
	pan = pan.clamp(-overflow, overflow)
	stage.mouse_default_cursor_shape = Control.CURSOR_DRAG if overflow != Vector2.ZERO else Control.CURSOR_ARROW
	
	imageDisplay.size = mediaSize * zoom
	imageDisplay.pivot_offset = imageDisplay.size * 0.5
	imageDisplay.rotation = quarterTurns * PI / 2
	imageDisplay.position = (stage.size - imageDisplay.size) * 0.5 + pan

func _getOverflow() -> Vector2:
	return ((_turnedSize() * zoom - stage.size) * 0.5).max(Vector2.ZERO)

func _on_stage_gui_input(event : InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		isPanning = event.pressed
		myWindow.grab_focus()
	elif event is InputEventMouseMotion and isPanning:
		pan += event.relative
		updateView()

func _on_delete_pressed() -> void:
	if currentKey.is_empty():
		return
	var msg : String = "Cannot delete " + getFileName() + ": This meme is still in use."
	match currentKey:
		"RickRoll":
			msg = "Never gonna give you up
			Never gonna let you down
			Never gonna run around and desert you ;)"
	if globalParameters.gameNode:
		globalParameters.gameNode.spawnError(msg)
	else:
		print(msg) # No desktop to show the error on when testing

func openWindow() -> void:
	visible = true
	myWindow.visible = true
	_on_window_container_focus_entered()

func closeWindow() -> void:
	videoPlayer.stop()
	myWindow.visible = false
	if myTaskButton:
		myTaskButton.close_task()

func _on_close_button_button_up() -> void:
	super._on_close_button_button_up()
	closeWindow()

# The base window restores to its minimum size, the viewer has a bigger default
func _on_restore_button_button_up() -> void:
	super._on_restore_button_button_up()
	myWindow.size = DEFAULT_SIZE
	myWindow.position = (maxSize - DEFAULT_SIZE) * 0.5

func setTaskButton(tB : taskbarButton) -> void:
	myTaskButton = tB
	myTaskButton.pressed.connect(minimizeWindow)

func _on_minimize_button_button_up() -> void:
	super._on_minimize_button_button_up()
	if myTaskButton:
		myTaskButton.button_pressed = false

func minimizeWindow() -> void:
	if myTaskButton:
		isMinimize = not myTaskButton.button_pressed
		myWindow.visible = not isMinimize
		if not isMinimize:
			myWindow.grab_focus()

# DEBUG
func _loadTestMedia() -> void:
	var media : Dictionary[String, Resource] = {}
	for path in ["res://sprites/memes/", "res://video/memes/"]:
		for file in ResourceLoader.list_directory(path):
			if not file.ends_with("/"):
				media[file.get_basename()] = load(path + file)
	setMedia(media)
	openMedia(media.keys()[0])
