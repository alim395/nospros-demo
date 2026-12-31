extends customWindow

@export var photoViewer : customWindow
var isMinimize : bool = false

# Explorer layout
@export var folderRows : HFlowContainer
@export var filesArea : ScrollContainer
@export var addressBar : OptionButton
@export var objectsLabel : RichTextLabel
@export var detailsLabel : RichTextLabel
@export var backButton : Button
@export var forwardButton : Button
@export var upButton : Button
@export var viewsGroup : Control
@export var viewsButton : Button
@export var filesPanel : Control
@export var filmstrip : FilmstripView

const FILE_BUTTON : PackedScene = preload("res://scenes/buttons/fileButton.tscn")
const BACK_ICONS : Array[Texture2D] = [preload("res://sprites/UI/XP/panels/LeftArrowCircle.png"), preload("res://sprites/UI/XP/panels/LeftArrowCircle_Disabled.png")]
const FORWARD_ICONS : Array[Texture2D] = [preload("res://sprites/UI/XP/panels/RightArrowCircle.png"), preload("res://sprites/UI/XP/panels/RightArrowCircle_Disabled.png")]
var selectedFile : FileButton = null

# Navigation
var currentPath : String = FileDirectory.MEMES
var history : Array[String] = []
var historyIndex : int = -1
var contents : Array[Dictionary] = []

# Picture sizes, remembered so that each file is only measured once
var sizeCache : Dictionary[String, String] = {}
var loadCount : int = 0

# Folders shown as a filmstrip. The others use tiles
const FILMSTRIP_SIZE : Vector2 = Vector2(440, 332)
var filmstripFolders : Dictionary[String, bool] = {FileDirectory.EXTRAS: true}

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	super._ready()
	filesArea.gui_input.connect(_on_files_area_gui_input)
	for path in FileDirectory.ADDRESS_LIST:
		addressBar.add_icon_item(FileDirectory.getFolderIcon(path), FileDirectory.getAddress(path))
	# Small icons and no radio buttons in the open list
	var addressMenu : PopupMenu = addressBar.get_popup()
	for i in addressMenu.item_count:
		addressMenu.set_item_icon_max_width(i, 14)
		addressMenu.set_item_as_radio_checkable(i, false)
		addressMenu.set_item_as_checkable(i, false)
	addressBar.item_selected.connect(_on_address_selected)
	backButton.pressed.connect(goBack)
	forwardButton.pressed.connect(goForward)
	upButton.pressed.connect(goUp)
	viewsButton.pressed.connect(toggleFilmstrip)
	filmstrip.pictureSelected.connect(_on_filmstrip_selected)
	filmstrip.pictureOpened.connect(func(entry): openPicture(entry.name))
	filmstrip.folderOpened.connect(func(entry): openFolder(entry.path))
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

# --- Navigation ---

# Go to a folder. Anything that was ahead in the history is forgotten
func openFolder(path : String) -> void:
	if history.is_empty() or history[historyIndex] != path:
		history.resize(historyIndex + 1)
		history.append(path)
		historyIndex += 1
	showFolder(path)

func clearHistory() -> void:
	history.clear()
	historyIndex = -1

func goBack() -> void:
	if historyIndex > 0:
		historyIndex -= 1
		showFolder(history[historyIndex])

func goForward() -> void:
	if historyIndex < history.size() - 1:
		historyIndex += 1
		showFolder(history[historyIndex])

func goUp() -> void:
	if canGoUp():
		openFolder(currentPath.get_base_dir())

# The rest of the folders are a secret until everything is unlocked
func canGoUp() -> bool:
	return globalParameters.allSecretsFound() and not currentPath.get_base_dir().is_empty()

func showFolder(path : String) -> void:
	currentPath = path
	contents = FileDirectory.getContents(path)
	selectedFile = null
	for file in folderRows.get_children():
		file.queue_free()
	filesArea.scroll_vertical = 0
	selectFile(null)
	setTitle(FileDirectory.getTitle(path))
	updateNavigation()
	updateProgramIcon()
	showFiles()

# --- Views ---

func showFiles(startName : String = "") -> void:
	var pictures : Array[Dictionary] = getPictures()
	var isFilmstrip : bool = isFilmstripOpen()
	viewsGroup.visible = not pictures.is_empty()
	viewsButton.tooltip_text = "View as Tiles" if isFilmstrip else "View as Filmstrip"
	filmstrip.visible = isFilmstrip
	filesPanel.visible = not isFilmstrip
	fitWindow()
	if isFilmstrip:
		loadCount += 1 # Stops measuring tiles
		if startName.is_empty() and globalParameters.gameNode:
			# Start at the picture that is on the desktop
			startName = globalParameters.gameNode.Wallpaper.texture.resource_path.get_file()
		filmstrip.setPictures(pictures, startName, currentPath in [FileDirectory.WALLPAPERS, FileDirectory.EXTRAS], getFolders())
	else:
		for entry in contents:
			addFile(entry)
		_loadSizes()

func isFilmstripOpen() -> bool:
	return filmstripFolders.get(currentPath, false) and not getPictures().is_empty()

func getPictures() -> Array[Dictionary]:
	return contents.filter(func(entry): return entry.kind == FileDirectory.Kind.PICTURE)

func getFolders() -> Array[Dictionary]:
	return contents.filter(func(entry): return entry.kind == FileDirectory.Kind.FOLDER)

func toggleFilmstrip() -> void:
	filmstripFolders[currentPath] = not isFilmstripOpen()
	showFolder(currentPath)

# The filmstrip needs a taller window. Only touches the default sizes, so a window that the player resized stays as it is
func fitWindow() -> void:
	var tilesSize : Vector2 = myWindow.custom_minimum_size
	var from : Vector2 = tilesSize if isFilmstripOpen() else FILMSTRIP_SIZE
	if isMaximize or not myWindow.size.is_equal_approx(from):
		return
	var center : Vector2 = myWindow.position + myWindow.size * 0.5
	myWindow.size = FILMSTRIP_SIZE if isFilmstripOpen() else tilesSize
	myWindow.position = (center - myWindow.size * 0.5).clamp(Vector2.ZERO, maxSize - myWindow.size)

func _on_restore_button_button_up() -> void:
	super._on_restore_button_button_up()
	fitWindow()

func _on_filmstrip_selected(entry : Dictionary, pictureSize : Vector2i) -> void:
	objectsLabel.text = "%d of %d pictures" % [filmstrip.current + 1, filmstrip.pictures.size()]
	detailsLabel.text = "%d x %d" % [pictureSize.x, pictureSize.y]

# Show the Extras folder right away when Secret 5 is found
func refreshPictures() -> void:
	if is_visible_in_tree() and currentPath == FileDirectory.WALLPAPERS:
		contents = FileDirectory.getContents(currentPath)
		if isFilmstripOpen():
			showFiles(filmstrip.getCurrentName())
		else:
			showFolder(currentPath)

func updateNavigation() -> void:
	backButton.disabled = historyIndex <= 0
	backButton.icon = BACK_ICONS[int(backButton.disabled)]
	forwardButton.disabled = historyIndex >= history.size() - 1
	forwardButton.icon = FORWARD_ICONS[int(forwardButton.disabled)]
	upButton.disabled = not canGoUp()
	
	# The list only has the main folders. In a subfolder nothing is selected, so write its address by hand
	addressBar.mouse_filter = Control.MOUSE_FILTER_STOP if globalParameters.allSecretsFound() else Control.MOUSE_FILTER_IGNORE
	addressBar.select(FileDirectory.ADDRESS_LIST.find(currentPath))
	addressBar.text = FileDirectory.getAddress(currentPath)
	addressBar.icon = FileDirectory.getFolderIcon(currentPath)

func _on_address_selected(index : int) -> void:
	openFolder(FileDirectory.ADDRESS_LIST[index])

# Update My Documents when a note is saved
func _on_notes_changed() -> void:
	if currentPath == FileDirectory.DOCUMENTS and is_visible_in_tree():
		showFolder(currentPath)

# --- Files ---

func addFile(entry : Dictionary) -> void:
	var file : FileButton = FILE_BUTTON.instantiate()
	folderRows.add_child(file)
	file.setFile(entry.name, entry.icon, sizeCache.get(entry.get("source", ""), entry.detail), entry.type)
	file.pressed.connect(_on_file_pressed.bind(file, entry))
	entry["button"] = file

# Pictures have to be loaded to know their size, so measure one per frame instead of freezing the game
func _loadSizes() -> void:
	loadCount += 1
	var thisLoad : int = loadCount
	for entry in contents:
		var source : String = entry.get("source", "")
		if source.is_empty() or sizeCache.has(source):
			continue
		await get_tree().process_frame
		if thisLoad != loadCount:
			return # Another folder was opened
		var mediaSize : Vector2i = _measure(load(source))
		sizeCache[source] = "%d x %d" % [mediaSize.x, mediaSize.y]
		entry.button.setDetail(sizeCache[source])

func _measure(media : Resource) -> Vector2i:
	if media is VideoStream:
		# Only a player knows the size of a video
		var player : VideoStreamPlayer = VideoStreamPlayer.new()
		player.stream = media
		var videoSize : Vector2i = player.get_video_texture().get_size()
		player.free()
		return videoSize
	return (media as Texture2D).get_size()

# Highlight one file, or none with null
func selectFile(file : FileButton) -> void:
	if selectedFile:
		selectedFile.setSelected(false)
	selectedFile = file
	if selectedFile:
		selectedFile.setSelected(true)
		objectsLabel.text = "1 object selected"
		detailsLabel.text = selectedFile.typeLabel.text
	else:
		objectsLabel.text = "%d objects" % contents.size()
		detailsLabel.text = ""

# Clicking an empty spot clears the selection
func _on_files_area_gui_input(event : InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		selectFile(null)
		myWindow.grab_focus()

# Open each kind of file in its own app
func _on_file_pressed(file : FileButton, entry : Dictionary) -> void:
	MusicManager.sfx_player.play_SFX_from_library_poly("click")
	selectFile(file)
	match entry.kind:
		FileDirectory.Kind.FOLDER:
			openFolder.call_deferred(entry.path)
		FileDirectory.Kind.PICTURE:
			openPicture(entry.name)
		FileDirectory.Kind.SONG:
			get_parent().openSong(entry.album, entry.track)
		FileDirectory.Kind.VIDEO:
			get_parent().openCustomMediaPlayer()
		FileDirectory.Kind.NOTE:
			get_parent().openNote(entry.note)

func openPicture(pictureName : String) -> void:
	# Previous and Next go through the pictures in this folder
	var pictures : Dictionary[String, String] = {}
	for entry in getPictures():
		pictures[entry.name] = entry.source
	photoViewer.closeWindow() # Also removes the old taskbar button
	photoViewer.setMedia(pictures)
	photoViewer.openMedia(pictureName)
	photoViewer.myWindow.grab_focus()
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
	if currentPath == FileDirectory.WALLPAPERS:
		setProgamIcon(globalParameters.icon_dict.get("Picture"))
		return
	setProgamIcon(FileDirectory.FOLDER_ICONS.get(currentPath, globalParameters.icon_dict.get("memes")))
