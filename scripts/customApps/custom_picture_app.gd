extends customWindow

#@export var myTaskButton : taskbarButton
var isMinimize : bool = false

@export var desktopWallpaper : TextureRect
@export var defaultWallpaper : Texture2D
var wallpaperPath : String = "res://sprites/backgrounds/wallpapers/"

# Extra Photos
var extraPath : String = "res://sprites/backgrounds/extras/"
@export var extraEnabled : bool = false
var extrasGenerated : bool = false

@export var folderRows : FlowContainer
var pBScene: PackedScene = preload("res://scenes/buttons/photoButton.tscn")

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	super._ready()
	if desktopWallpaper:
		if globalParameters.defaultWallpaper:
			desktopWallpaper.texture = globalParameters.defaultWallpaper
		else:
			desktopWallpaper.texture = defaultWallpaper
	setProgamIcon(globalParameters.icon_dict.get("Picture"))
	generatePhotoButtons()
	if extraEnabled or globalParameters.extraPhotosUnlocked:
		generateExtraPhotoButtons()

func generatePhotoButtons() -> void:
	addPhotoButtons(wallpaperPath)

func generateExtraPhotoButtons() -> void:
	if extrasGenerated:
		return
	extrasGenerated = true
	globalParameters.extraPhotosUnlocked = true
	addPhotoButtons(extraPath)

func addPhotoButtons(path : String) -> void:
	for p in ResourceLoader.list_directory(path):
		if p.contains("/"):
			continue   # ignore directories
		var photo : Texture2D = ResourceLoader.load(path + p) as Texture2D
		if not photo:
			continue
		var pB = pBScene.instantiate()
		pB.call("setPhoto", photo)
		pB.call("setLabel", p.split(".")[0].replace("_", " "))
		var pBButton : TextureButton = pB.pButton
		if pBButton:
			pBButton.connect("pressed", _on_photo_button_pressed.bind(pBButton))
		folderRows.add_child(pB)

func _on_photo_button_pressed(source: TextureButton) -> void:
	MusicManager.sfx_player.play_SFX_from_library_poly("click")
	globalParameters.defaultWallpaper = source.texture_normal
	globalParameters.registerWallpaper(globalParameters.defaultWallpaper)
	if desktopWallpaper:
		desktopWallpaper.texture = globalParameters.defaultWallpaper

func setTaskButton(tB : taskbarButton) -> void:
	myTaskButton = tB
	myTaskButton.pressed.connect(minimizeWindow)

func openWindow() -> void:
	myWindow.visible = true
	_on_window_container_focus_entered()

func _on_close_button_button_up() -> void:
	super._on_close_button_button_up()
	closeWindow()

func closeWindow() -> void:
	myWindow.visible = false
	if myTaskButton:
		myTaskButton.close_task()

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

func updateProgramIcon() -> void:
	setProgamIcon(globalParameters.icon_dict.get("Picture"))
