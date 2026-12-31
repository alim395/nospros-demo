extends VBoxContainer
class_name FilmstripView

signal pictureSelected(entry : Dictionary, pictureSize : Vector2i)
signal pictureOpened(entry : Dictionary)
signal folderOpened(entry : Dictionary)

@export var previewRatio : AspectRatioContainer
@export var preview : TextureRect
@export var prevButton : Button
@export var nextButton : Button
@export var nameLabel : Label
@export var wallpaperButton : Button
@export var stripScroll : ScrollContainer
@export var strip : HBoxContainer

const THUMB_SIZE : Vector2 = Vector2(68, 46)
const THUMB_PIXELS : int = 192
const SELECTED_STYLE : StyleBox = preload("res://themes/eXP/styles/explorer/thumbSelected.tres")
const NORMAL_STYLE : StyleBox = preload("res://themes/eXP/styles/explorer/thumbNormal.tres")

var pictures : Array[Dictionary] = []
var thumbs : Array[Button] = []
var current : int = -1
var loadCount : int = 0

# Small copies of the pictures, kept until the game closes
static var thumbCache : Dictionary[String, Texture2D] = {}

func _ready() -> void:
	prevButton.pressed.connect(step.bind(-1))
	nextButton.pressed.connect(step.bind(1))
	wallpaperButton.pressed.connect(_on_wallpaper_pressed)
	preview.gui_input.connect(_on_preview_gui_input)

# Fill the strip and select a picture by its file name
func setPictures(newPictures : Array[Dictionary], startName : String, canSetWallpaper : bool, folders : Array[Dictionary] = []) -> void:
	pictures = newPictures
	current = -1
	wallpaperButton.visible = canSetWallpaper
	for thumb in strip.get_children():
		strip.remove_child(thumb)
		thumb.queue_free()
	thumbs.clear()
	for folder in folders:
		strip.add_child(_makeFolder(folder))
	
	var group : ButtonGroup = ButtonGroup.new()
	var start : int = 0
	for i in pictures.size():
		thumbs.append(_makeThumb(i, group))
		strip.add_child(thumbs[i])
		if pictures[i].name == startName:
			start = i
	select(start)
	_loadThumbs()

func select(index : int) -> void:
	current = index
	var entry : Dictionary = pictures[index]
	var picture : Texture2D = load(FileDirectory.getStillImage(entry.source))
	preview.texture = picture
	previewRatio.ratio = picture.get_size().aspect()
	nameLabel.text = entry.name
	var thumb : Button = thumbs[index]
	thumb.button_pressed = true # Also releases the last one
	updateWallpaperButton()
	pictureSelected.emit(entry, Vector2i(picture.get_size()))
	# The strip needs time before scroll can work
	await get_tree().process_frame
	if is_instance_valid(thumb) and index == current:
		stripScroll.ensure_control_visible(thumb)

func step(direction : int) -> void:
	MusicManager.sfx_player.play_SFX_from_library_poly("click")
	select(posmod(current + direction, pictures.size()))

func getCurrentName() -> String:
	return pictures[current].name if current >= 0 else ""

func updateWallpaperButton() -> void:
	if globalParameters.gameNode and current >= 0:
		wallpaperButton.disabled = globalParameters.gameNode.Wallpaper.texture.resource_path == pictures[current].source

func _on_wallpaper_pressed() -> void:
	MusicManager.sfx_player.play_SFX_from_library_poly("click")
	globalParameters.gameNode.setWallpaper(preview.texture)
	updateWallpaperButton()

func _on_preview_gui_input(event : InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pictureOpened.emit(pictures[current])

func _makeThumb(index : int, group : ButtonGroup) -> Button:
	var thumb : Button = Button.new()
	thumb.custom_minimum_size = THUMB_SIZE
	thumb.focus_mode = Control.FOCUS_NONE
	thumb.toggle_mode = true
	thumb.button_group = group
	thumb.tooltip_text = pictures[index].name
	for style in ["normal", "hover", "disabled"]:
		thumb.add_theme_stylebox_override(style, NORMAL_STYLE)
	for style in ["pressed", "hover_pressed"]:
		thumb.add_theme_stylebox_override(style, SELECTED_STYLE)
	thumb.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	thumb.expand_icon = true
	thumb.icon = thumbCache.get(pictures[index].source)
	thumb.pressed.connect(func():
		MusicManager.sfx_player.play_SFX_from_library_poly("click")
		select(index))
	return thumb

func _makeFolder(folder : Dictionary) -> Button:
	var button : Button = Button.new()
	button.custom_minimum_size = THUMB_SIZE
	button.focus_mode = Control.FOCUS_NONE
	button.text = folder.name
	button.icon = folder.icon
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	button.add_theme_constant_override("icon_max_width", 24)
	button.add_theme_constant_override("h_separation", 0)
	for style in ["normal", "hover"]:
		button.add_theme_stylebox_override(style, NORMAL_STYLE)
	button.add_theme_stylebox_override("pressed", SELECTED_STYLE)
	button.pressed.connect(func():
		MusicManager.sfx_player.play_SFX_from_library_poly("click")
		folderOpened.emit(folder))
	return button

func _loadThumbs() -> void:
	loadCount += 1
	var thisLoad : int = loadCount
	for i in pictures.size():
		var source : String = pictures[i].source
		if not thumbCache.has(source):
			await get_tree().process_frame
			if thisLoad != loadCount:
				return # Another folder was opened
			thumbCache[source] = _shrink(load(FileDirectory.getStillImage(source)))
		thumbs[i].icon = thumbCache[source]

# A small copy for the strip, better for memory
func _shrink(picture : Texture2D) -> Texture2D:
	var image : Image = picture.get_image()
	if image == null or image.is_empty():
		return picture
	var longest : int = maxi(image.get_width(), image.get_height())
	if longest <= THUMB_PIXELS:
		return picture
	if image.is_compressed():
		image.decompress()
	var factor : float = float(THUMB_PIXELS) / longest
	image.resize(maxi(1, roundi(image.get_width() * factor)), maxi(1, roundi(image.get_height() * factor)), Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(image)
