extends customWindow

@export var photoViewer : customWindow
var isMinimize : bool = false

var mediaDict : Dictionary[String, Resource] = {}

@export var folderRows : HFlowContainer
var mBScene: PackedScene = preload("res://scenes/buttons/photoButton.tscn")
var photoMemesPath : String = "res://sprites/memes/"
var videoMemesPath : String = "res://video/memes/"

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	super._ready()
	setProgamIcon(globalParameters.icon_dict.get("memes"))
	generateMemeButtons()
	photoViewer.setMedia(mediaDict)
	globalParameters.icon_dict.set(photoViewer.APP_NAME, photoViewer.APP_ICON) # For its taskbar button
	photoViewer.myWindow.focus_entered.connect(_on_viewer_focus_entered)

func setTaskButton(tB : taskbarButton) -> void:
	myTaskButton = tB
	myTaskButton.pressed.connect(minimizeWindow)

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

func _on_window_container_focus_entered() -> void:
	super._on_window_container_focus_entered()
	move_child(myWindow, -1)

func _on_close_button_button_up() -> void:
	super._on_close_button_button_up()
	closeWindow()

func closeWindow() -> void:
	myWindow.visible = false
	if myTaskButton:
		myTaskButton.close_task()
		#_on_sub_window_close_requested()

func closeEverything() -> void:
	closeWindow()
	photoViewer.closeWindow()

func generateMemeButtons() -> void:
	# Load Images
	if ResourceLoader.list_directory(photoMemesPath):
		var photoMemes : PackedStringArray = ResourceLoader.list_directory(photoMemesPath)
		for p in photoMemes:
			# Ignore Directories
			if p.contains("/"):
				continue
			var memeName : String = p.split(".")[0]
			var memePhoto : Texture2D = ResourceLoader.load(photoMemesPath + p) as Texture2D
			# Add to Media Dictionary
			mediaDict[memeName] = memePhoto
			# Add button
			var mB = mBScene.instantiate()
			mB.call("setPhoto", memePhoto)
			mB.call("setLabel", memeName)
			var mBButton : TextureButton = mB.pButton
			mBButton.connect("pressed", _on_meme_button_pressed.bind(memeName))
			mBButton.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
			folderRows.add_child(mB)
	# Load Videos
	if ResourceLoader.list_directory(videoMemesPath):
		var videoMemes : PackedStringArray = ResourceLoader.list_directory(videoMemesPath)
		var videoThumbs : PackedStringArray = ResourceLoader.list_directory(videoMemesPath + "thumb/")
		# Construct Thumbnail Dict
		var vidThumbDict : Dictionary[String, Texture2D] = {}
		for t in videoThumbs:
			# Ignore Directories
			if t.contains("/"):
				continue
			var thumbName : String = t.split(".")[0]
			var thumbPhoto : Texture2D = ResourceLoader.load(videoMemesPath + "thumb/" + t) as Texture2D
			# Add to thumb Dictionary
			vidThumbDict[thumbName] = thumbPhoto
		# Make Video Buttons
		for v in videoMemes:
			# Ignore Directories
			if v.contains("/"):
				continue
			var memeName : String = v.split(".")[0]
			# Get Thumbnail
			var memePhoto : Texture2D = vidThumbDict[memeName]
			# Get Video
			var memeVideo : VideoStreamTheora = ResourceLoader.load(videoMemesPath + v) as VideoStreamTheora
			# Add to Media Dictionary
			mediaDict[memeName] = memeVideo
			# Add button
			var mB = mBScene.instantiate()
			mB.call("setPhoto", memePhoto)
			mB.call("setLabel", memeName)
			var mBButton : TextureButton = mB.pButton
			mBButton.connect("pressed", _on_meme_button_pressed.bind(memeName))
			mBButton.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
			folderRows.add_child(mB)

func _on_meme_button_pressed(key : String) -> void:
	MusicManager.sfx_player.play_SFX_from_library_poly("click")
	photoViewer.closeWindow() # Also removes the old taskbar button
	photoViewer.openMedia(key)
	if get_parent().get_parent():
		photoViewer.setTaskButton(%Taskbar.openTask(photoViewer.APP_NAME))

# The viewer lives inside this app, so raise the whole app above the others
func _on_viewer_focus_entered() -> void:
	if get_parent() and get_parent().is_node_ready():
		get_parent().move_child(self, -1)

func updateTheme() -> void:
	super.updateTheme()
	photoViewer.theme = theme

func updateProgramIcon() -> void:
	setProgamIcon(globalParameters.icon_dict.get("memes"))
