extends Button
class_name FileButton

# A file in the Explorer style: icon on the left, name and details on the right

const SELECTED_STYLE : StyleBox = preload("res://themes/eXP/styles/explorer/fileSelected.tres")

@export var fileIcon : TextureRect
@export var nameLabel : Label
@export var detailLabel : Label
@export var typeLabel : Label

const MAX_NAME_WIDTH : float = 84.0

func setFile(fileName : String, fIcon : Texture2D, detail : String, type : String) -> void:
	nameLabel.text = fileName
	tooltip_text = fileName
	# Trim long names, but keep the highlight as wide as short ones
	var nameWidth : float = nameLabel.get_theme_font("font").get_string_size(fileName, HORIZONTAL_ALIGNMENT_LEFT, -1, nameLabel.get_theme_font_size("font_size")).x
	if nameWidth > MAX_NAME_WIDTH:
		nameLabel.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nameLabel.custom_minimum_size.x = MAX_NAME_WIDTH
	fileIcon.texture = fIcon
	setDetail(detail)
	typeLabel.text = type
	typeLabel.visible = not type.is_empty()

func setDetail(detail : String) -> void:
	detailLabel.text = detail

func setSelected(on : bool) -> void:
	if on:
		nameLabel.add_theme_stylebox_override("normal", SELECTED_STYLE)
		nameLabel.add_theme_color_override("font_color", Color.WHITE)
	else:
		nameLabel.remove_theme_stylebox_override("normal")
		nameLabel.add_theme_color_override("font_color", Color.BLACK)
