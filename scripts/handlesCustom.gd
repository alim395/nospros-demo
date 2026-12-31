extends Control

var resizing : bool = false
var resize_node : Node
@export var unresizable : bool = false
var defaultCursors : Dictionary[Control, Control.CursorShape] = {}

# Aspect lock, 0.0 means the window resizes freely
var lockedAspect : float = 0.0
var lockedChrome : Vector2 = Vector2.ZERO
var lockedMinWidth : float = 0.0
var lockedMaxWidth : float = 0.0
# Window rect and mouse position when the drag started
var dragStartRect : Rect2
var dragStartMouse : Vector2

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	var handles : Array[Control] = [$Top, $Bottom, $Left, $Right, $TLCorner, $BLCorner, $TRCorner, $BRCorner]
	for handle in handles:
		defaultCursors[handle] = handle.mouse_default_cursor_shape
		handle.gui_input.connect(func(event):
			if event is InputEventMouseButton:
				if event.button_index == MOUSE_BUTTON_LEFT:
					if !resizing: resize_node = handle
					resizing = event.is_pressed()
					dragStartRect = get_parent().get_rect()
					dragStartMouse = event.global_position
					get_parent().grab_focus())
	updateHandleIcons()


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(_delta: float) -> void:
	pass

func _input(event):
	if resizing and not unresizable:
		if event is InputEventMouseMotion:
			_resizeWindow(event.global_position)

# Keep the window's content at this width/height ratio while resizing
func lockAspect(aspect : float, chrome : Vector2, minWidth : float, maxWidth : float) -> void:
	lockedAspect = aspect
	lockedChrome = chrome
	lockedMinWidth = minWidth
	lockedMaxWidth = maxWidth

# Resize from the drag's start
func _resizeWindow(mouse : Vector2) -> void:
	var win : Control = get_parent()
	var onLeft : bool = resize_node in [$Left, $TLCorner, $BLCorner]
	var onRight : bool = resize_node in [$Right, $TRCorner, $BRCorner]
	var onTop : bool = resize_node in [$Top, $TLCorner, $TRCorner]
	var onBottom : bool = resize_node in [$Bottom, $BLCorner, $BRCorner]
	
	# How much the window should grow
	var direction : Vector2 = Vector2(int(onRight) - int(onLeft), int(onBottom) - int(onTop))
	var growth : Vector2 = (mouse - dragStartMouse) * direction
	
	if lockedAspect > 0.0:
		# Favor width, adjust height
		var fromHeight : float = growth.y * lockedAspect
		var change : float = growth.x if absf(growth.x) > absf(fromHeight) else fromHeight
		var width : float = clampf(dragStartRect.size.x + change, lockedMinWidth, lockedMaxWidth)
		win.size = Vector2(width, (width - lockedChrome.x) / lockedAspect + lockedChrome.y)
	else:
		win.size = dragStartRect.size + growth.round() # Whole pixels only
	
	# Keep the edge opposite to the handle in place
	win.position = dragStartRect.position
	if onLeft:
		win.position.x = dragStartRect.end.x - win.size.x
	if onTop:
		win.position.y = dragStartRect.end.y - win.size.y

func toggleUnresziable():
	unresizable = not unresizable
	updateHandleIcons()

func updateHandleIcons():
	for h in defaultCursors:
		h.mouse_default_cursor_shape = Control.CURSOR_FORBIDDEN if unresizable else defaultCursors[h]
