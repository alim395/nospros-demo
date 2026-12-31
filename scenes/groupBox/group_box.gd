@tool
class_name GroupBox
extends MarginContainer

@export var title := "GroupBox":
	set(value):
		title = value
		_update_title()
@export var title_color := Color("0046d5"):
	set(value):
		title_color = value
		_update_title()
@export var title_background := Color("ece9d8"):
	set(value):
		title_background = value
		_update_title()
@export var title_indent := 6.0:
	set(value):
		title_indent = value
		_update_title()

@onready var frame : PanelContainer = $Frame
@onready var content : VBoxContainer = $Frame/Content
@onready var _title : Label = $TitleLayer/Title
var _title_style := StyleBoxFlat.new()


func _ready() -> void:
	_title_style.content_margin_left = 3
	_title_style.content_margin_right = 3
	_title_style.content_margin_top = 0
	_title_style.content_margin_bottom = 0
	_title.add_theme_stylebox_override("normal", _title_style)
	_update_title()

func _update_title() -> void:
	if not is_node_ready():
		return
	_title.text = title
	_title.reset_size()
	_title.visible = not title.is_empty()
	_title.add_theme_color_override("font_color", title_color)
	var half := roundf(_title.get_combined_minimum_size().y * 0.5) if _title.visible else 0.0
	_title_style.bg_color = title_background
	var frame_style := frame.get_theme_stylebox("panel") as StyleBoxFlat
	_title_style.border_color = frame_style.bg_color if frame_style else title_background
	_title_style.border_width_bottom = maxi(int(half) - 1, 0)
	add_theme_constant_override("margin_top", int(half))
	_title.position = Vector2(title_indent, -half)

#func add_radio(text : String, group : ButtonGroup) -> CheckBox:
	#var radio := CheckBox.new()
	#radio.text = text
	#radio.button_group = group
	#content.add_child(radio)
	#return radio
