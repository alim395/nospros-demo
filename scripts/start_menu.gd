extends PanelContainer
class_name StartMenu

# User Header
@export var userIcon : TextureRect
@export var userLabel : RichTextLabel

# App Buttons
@export var browserButton : Button
@export var musicButton : Button
@export var wmpButton : Button
@export var pictureButton : Button
@export var notesButton : Button
@export var computerButton : Button
@export var settingButton : Button
## Placeholder entry: always shows an error
@export var errorButton : Button

# Favorites Panel, hidden until every secret is found
@export var favsPanel : Control
@export var documentsButton : Button
@export var picturesButton : Button
@export var folderMusicButton : Button
@export var videosButton : Button

# Power Footer
@export var shutdownButton : TextureButton
@export var shutdownLabel : RichTextLabel

# References
@export var appManager : Control
@export var startButton : Control

var appEntries : Array[Dictionary]

var shutdownNormal : Texture2D

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	appEntries = [
		{"button": browserButton, "icon": "Browser", "open": &"_on_browser_button_pressed"},
		{"button": musicButton, "icon": "Music", "open": &"_on_music_button_pressed"},
		{"button": wmpButton, "icon": "WMP", "open": &"_on_wmp_button_pressed"},
		{"button": pictureButton, "icon": "Picture", "open": &"_on_photo_button_pressed"},
		{"button": notesButton, "icon": "notes", "open": &"_on_textFile_button_pressed"},
		{"button": computerButton, "icon": "Computer", "open": &"_on_pc_button_pressed"},
		{"button": settingButton, "icon": "Setting", "open": &"_on_settings_button_pressed"},
	]
	for entry in appEntries:
		var b : Button = entry.button
		b.focus_mode = Control.FOCUS_NONE # Mouse only for now
		b.pressed.connect(_on_app_button_pressed.bind(entry.open))
	
	var folders : Dictionary = {
		documentsButton: FileDirectory.DOCUMENTS,
		picturesButton: FileDirectory.PICTURES,
		folderMusicButton: FileDirectory.MUSIC,
		videosButton: FileDirectory.VIDEOS,
	}
	for b : Button in folders:
		b.icon = FileDirectory.getFolderIcon(folders[b])
		b.pressed.connect(_on_folder_button_pressed.bind(folders[b]))
	
	errorButton.focus_mode = Control.FOCUS_NONE
	errorButton.pressed.connect(_on_error_button_pressed)
	
	shutdownNormal = shutdownButton.texture_normal
	shutdownLabel.mouse_filter = Control.MOUSE_FILTER_STOP
	shutdownLabel.gui_input.connect(_on_shutdown_label_gui_input)
	shutdownLabel.mouse_entered.connect(_setShutdownTexture.bind(shutdownButton.texture_hover))
	shutdownLabel.mouse_exited.connect(_setShutdownTexture.bind(shutdownNormal))
	
	globalParameters.unlockWMP.connect(_on_wmp_unlocked)
	applyTheme()
	refresh()
	visible = false

func open() -> void:
	refresh()
	visible = true

func close() -> void:
	visible = false
	_setShutdownTexture(shutdownNormal)

func toggle() -> void:
	if visible:
		close()
	else:
		open()

# Update and Apply Theme
func applyTheme() -> void:
	theme = globalParameters.defaultWindowTheme

func refresh() -> void:
	refreshUser()
	refreshIcons()
	refreshApps()

func refreshUser() -> void:
	userLabel.text = globalParameters.playerName
	if globalParameters.playerPFP:
		userIcon.texture = globalParameters.playerPFP

# Update Icons from IconManager
func refreshIcons() -> void:
	for entry in appEntries:
		var tex : Texture2D = globalParameters.icon_dict.get(entry.icon)
		if tex:
			entry.button.icon = tex

# Hide Secret Apps
func refreshApps() -> void:
	wmpButton.visible = globalParameters.secret3
	favsPanel.visible = globalParameters.allSecretsFound()

func _on_app_button_pressed(method : StringName) -> void:
	close()
	appManager.call(method)

func _on_folder_button_pressed(path : String) -> void:
	close()
	appManager._on_folder_button_pressed(path)

func _on_error_button_pressed() -> void:
	close()
	globalParameters.gameNode.spawnError()

func _on_wmp_unlocked() -> void:
	wmpButton.visible = true

# Shutdown Button and Label
func _on_shutdown_label_gui_input(event : InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.is_pressed():
			_setShutdownTexture(shutdownButton.texture_pressed)
		else:
			_setShutdownTexture(shutdownButton.texture_hover)
			if Rect2(Vector2.ZERO, shutdownLabel.size).has_point(event.position):
				shutdownButton.pressed.emit()

func _setShutdownTexture(tex : Texture2D) -> void:
	if shutdownButton and tex:
		shutdownButton.texture_normal = tex

# Close when clicking anywhere outside the menu
func _input(event : InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseButton and event.is_pressed():
		var mPos : Vector2 = get_global_mouse_position()
		if _globalRect(self).has_point(mPos):
			return
		if startButton and _globalRect(startButton).has_point(mPos):
			return
		close()

func _globalRect(c : Control) -> Rect2:
	return c.get_global_transform() * Rect2(Vector2.ZERO, c.size)
