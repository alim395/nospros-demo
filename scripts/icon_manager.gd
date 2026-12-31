extends Control

@export var browserAppButton := TextureButton
@export var musicAppButton := TextureButton
@export var pictureAppButton := TextureButton
@export var settingAppButton := TextureButton
@export var errorAppButton := TextureButton
@export var memeFolderButton := TextureButton
@export var textFileButton := TextureButton
@export var pcButton := TextureButton
@export var wmpButton := TextureButton
@export var tyButton := TextureButton

# App Icon Refrences
@export var errorApp := Control
@export var memeFolder := Control
@export var wmpApp := Control
@export var tyApp := Control

# Icons
@export var classicIcons : Array[Texture2D]
@export var YTKIcons : Array[Texture2D]

var defaultStyle := globalParameters.defaultButtonStyle
var currentStyle = defaultStyle

# Other
@export var desktopColumns : VFlowContainer
var smallIcons : bool = false

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	print("Default = ", globalParameters.defaultButtonStyle)
	print("Current = ", currentStyle)
	defaultStyle = globalParameters.defaultButtonStyle
	changeStyle(defaultStyle)
	visible = false
	if globalParameters.secret1:
		errorApp.visible = true
	if globalParameters.secret2:
		memeFolder.visible = true
	if globalParameters.secret3:
		wmpApp.visible = true
	if globalParameters.creditsBool:
		tyApp.visible = true
	
	globalParameters.unlockWMP.connect(_on_secret_3_button_pressed)
	_on_small_icons_toggled(globalParameters.smallIcons)

func setButtonClassic() -> void:
	print("CLASSIC STYLE!")
	browserAppButton.texture_normal = classicIcons[0]
	globalParameters.icon_dict.set("Browser", classicIcons[0])
	musicAppButton.texture_normal = classicIcons[1]
	globalParameters.icon_dict.set("Music", classicIcons[1])
	pictureAppButton.texture_normal = classicIcons[2]
	globalParameters.icon_dict.set("Picture", classicIcons[2])
	settingAppButton.texture_normal = classicIcons[3]
	globalParameters.icon_dict.set("Setting", classicIcons[3])
	errorAppButton.texture_normal = classicIcons[4]
	globalParameters.icon_dict.set("Troll", classicIcons[4])
	memeFolderButton.texture_normal = classicIcons[5]
	globalParameters.icon_dict.set("memes", classicIcons[5])
	textFileButton.texture_normal = classicIcons[6]
	tyButton.texture_normal = classicIcons[6]
	globalParameters.icon_dict.set("notes", classicIcons[6])
	pcButton.texture_normal = classicIcons[7]
	globalParameters.icon_dict.set("Computer", classicIcons[7])
	wmpButton.texture_normal = classicIcons[8]
	globalParameters.icon_dict.set("WMP", classicIcons[8])
	
func setButtonY2K() -> void:
	print("Y2K STYLE!")
	browserAppButton.texture_normal = YTKIcons[0]
	globalParameters.icon_dict.set("Browser", YTKIcons[0])
	musicAppButton.texture_normal = YTKIcons[1]
	globalParameters.icon_dict.set("Music", YTKIcons[1])
	pictureAppButton.texture_normal = YTKIcons[2]
	globalParameters.icon_dict.set("Picture", YTKIcons[2])
	settingAppButton.texture_normal = YTKIcons[3]
	globalParameters.icon_dict.set("Setting", YTKIcons[3])
	errorAppButton.texture_normal = YTKIcons[4]
	globalParameters.icon_dict.set("Troll", YTKIcons[4])
	memeFolderButton.texture_normal = YTKIcons[5]
	globalParameters.icon_dict.set("memes", YTKIcons[5])
	textFileButton.texture_normal = YTKIcons[6]
	tyButton.texture_normal = YTKIcons[6]
	globalParameters.icon_dict.set("notes", YTKIcons[6])
	pcButton.texture_normal = YTKIcons[7]
	globalParameters.icon_dict.set("Computer", YTKIcons[7])
	wmpButton.texture_normal = YTKIcons[8]
	globalParameters.icon_dict.set("WMP", YTKIcons[8])

func changeStyle(styleIndex : globalParameters.buttonStyle) -> void:
	print("Change Style to : ", styleIndex)
	match styleIndex:
		globalParameters.buttonStyle.Classic:
			setButtonClassic()
			print(styleIndex)
		globalParameters.buttonStyle.Y2K:
			setButtonY2K()
			print(styleIndex)
		_:
			setButtonClassic()
			print("UNIDENTIFIED STYLE")
			print(styleIndex)
	
	# Update Global Parameters
	globalParameters.defaultButtonStyle = styleIndex
	currentStyle = globalParameters.defaultButtonStyle

func _on_secret_2_button_pressed() -> void:
	memeFolder.visible = true

func _on_secret_3_button_pressed() -> void:
	wmpApp.visible = true

func toggleSmallIcons() -> void:
	for app in desktopColumns.get_children():
		var button : TextureButton = app.get_child(0).get_child(0)
		var label : Label = app.get_child(0).get_child(1)
		button.custom_minimum_size = Vector2(32,32) if smallIcons else Vector2(64,64)
		label.add_theme_font_size_override("font_size", 16 if smallIcons else 24)
	print("SMALL ICONS TOGGLED")

func _on_small_icons_toggled(toggled_on: bool) -> void:
	smallIcons = toggled_on
	globalParameters.smallIcons = smallIcons
	toggleSmallIcons()
