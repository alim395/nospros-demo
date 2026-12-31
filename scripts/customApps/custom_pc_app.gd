extends customWindow

var isMinimize : bool = false

@export_multiline var myPCInfo : String
@export var sysinfoLabel : Label

# Screen Saver tab
@export var screensaverPreview : Container
@export var screensaverSelect : OptionButton
@export var screensaverSettingsButton : BaseButton
@export var screensaverPreviewButton : BaseButton
@export var screensaverWait : SpinBox
var screensaverPreviewInstance : Control

# Screen Saver Settings sub window
@export var settingsWindowNode : customWindow
var settingsWindow : Control
var settingsList : VBoxContainer
var settingsIndex : int = -1
# Settings being edited. Saved on OK, dropped on Cancel or close.
var settingsEdits : Dictionary = {}
const GROUP_BOX_STYLE : StyleBox = preload("res://themes/eXP/styles/groupBox/groupBox.tres")
const SETTINGS_WIDTH : float = 300.0
const GROUPBOX_SCENE : PackedScene = preload("res://scenes/groupBox/groupBox.tscn")

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	super._ready()
	var pN = globalParameters.playerName
	sysinfoLabel.text = myPCInfo.replacen("PLAYERNAME", pN)
	setupSettingsWindow()
	setupScreensaverTab()

func setTaskButton(tB : taskbarButton) -> void:
	myTaskButton = tB
	myTaskButton.pressed.connect(minimizeWindow)

func openWindow() -> void:
	myWindow.visible = true
	_on_window_container_focus_entered()
	updateScreensaverPreview()

func _on_close_button_button_up() -> void:
	super._on_close_button_button_up()
	closeWindow()

func closeWindow() -> void:
	myWindow.visible = false
	closeSettings()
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

func setupScreensaverTab() -> void:
	if not screensaverSelect:
		return
	screensaverSelect.clear()
	for s in globalParameters.SCREENSAVERS.size():
		screensaverSelect.add_item(globalParameters.SCREENSAVERS[s]["name"], s)
	screensaverSelect.select(globalParameters.screensaverIndex)
	screensaverSelect.item_selected.connect(_on_screensaver_selected)
	
	screensaverWait.set_value_no_signal(globalParameters.screensaverWaitMinutes)
	screensaverWait.value_changed.connect(_on_screensaver_wait_changed)
	
	screensaverSettingsButton.pressed.connect(_on_screensaver_settings_pressed)
	screensaverPreviewButton.pressed.connect(_on_screensaver_preview_pressed)
	updateScreensaverButtons()
	updateScreensaverPreview()

func updateScreensaverButtons() -> void:
	var scene : PackedScene = globalParameters.getScreensaverScene()
	screensaverSettingsButton.disabled = (scene == null)
	screensaverPreviewButton.disabled = (scene == null)

func updateScreensaverPreview() -> void:
	if not screensaverPreview:
		return
	if screensaverPreviewInstance:
		screensaverPreviewInstance.queue_free()
		screensaverPreviewInstance = null
	
	var scene : PackedScene = globalParameters.getScreensaverScene()
	if scene:
		screensaverPreviewInstance = scene.instantiate()
		screensaverPreviewInstance.dismiss_on_input = false
		globalParameters.applyScreensaverSettings(screensaverPreviewInstance)
		screensaverPreviewInstance.set("resolution_scale", 1.0)
		screensaverPreviewInstance.set("detail", 0.0)
	else:
		var wallpaper := TextureRect.new()
		wallpaper.texture = _currentWallpaper()
		wallpaper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		wallpaper.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		screensaverPreviewInstance = wallpaper
	screensaverPreviewInstance.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screensaverPreview.add_child(screensaverPreviewInstance)

func _currentWallpaper() -> Texture2D:
	if globalParameters.defaultWallpaper:
		return globalParameters.defaultWallpaper
	if globalParameters.gameNode:
		var desktop : TextureRect = globalParameters.gameNode.Wallpaper
		if desktop:
			return desktop.texture
	return null

func _on_screensaver_selected(index : int) -> void:
	globalParameters.screensaverIndex = index
	closeSettings()
	updateScreensaverButtons()
	updateScreensaverPreview()

func _on_screensaver_wait_changed(value : float) -> void:
	globalParameters.screensaverWaitMinutes = int(value)

func _on_screensaver_settings_pressed() -> void:
	openSettings(globalParameters.screensaverIndex)

func _on_screensaver_preview_pressed() -> void:
	globalParameters.gameNode.screensaverManager.start()

func _on_window_container_focus_entered() -> void:
	super._on_window_container_focus_entered()
	move_child(myWindow, -1)

func updateTheme() -> void:
	super.updateTheme()
	if settingsWindowNode:
		settingsWindowNode.theme = theme

# Screensaver Settings Window
func setupSettingsWindow() -> void:
	if not settingsWindowNode:
		return
	settingsWindow = settingsWindowNode.myWindow
	settingsWindow.custom_minimum_size.y = 0 # height follows the panels
	settingsWindowNode.closeButton.pressed.connect(closeSettings)
	settingsWindowNode.handles.toggleUnresziable()
	settingsWindowNode.imageDisplay.visible = false
	settingsWindowNode.videoPlayer.stop()
	settingsWindowNode.videoPlayer.visible = false
	settingsWindowNode.videoPlayer.stream = null
	settingsWindowNode.visible = false

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 6)
	settingsWindowNode.contentPanel.add_child(margin)

	var layout := VBoxContainer.new()
	margin.add_child(layout)
	settingsList = VBoxContainer.new()
	settingsList.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(settingsList)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	layout.add_child(buttons)
	var reset := Button.new()
	reset.text = "Reset"
	reset.pressed.connect(_on_settings_reset)
	buttons.add_child(reset)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(spacer)
	for pair in [["OK", _on_settings_ok], ["Cancel", closeSettings]]:
		var b := Button.new()
		b.text = pair[0]
		b.custom_minimum_size.x = 64
		b.pressed.connect(pair[1])
		buttons.add_child(b)

func openSettings(index : int) -> void:
	if not settingsWindowNode or globalParameters.getScreensaverScene(index) == null:
		return
	settingsIndex = index
	settingsEdits = globalParameters.getScreensaverSettings(index)
	settingsWindowNode.setTitle(globalParameters.SCREENSAVERS[index]["name"] + " - Settings")
	buildSettingsPanels()
	settingsWindowNode.visible = true
	settingsWindow.visible = true
	settingsWindowNode._on_window_container_focus_entered()
	_fitSettingsWindow.call_deferred(true)

func closeSettings() -> void:
	if not settingsWindowNode:
		return
	settingsWindowNode.visible = false
	settingsIndex = -1

func _on_settings_ok() -> void:
	MusicManager.sfx_player.play_SFX_from_library_poly("click")
	if settingsIndex >= 0:
		globalParameters.setScreensaverSettings(settingsIndex, settingsEdits)
	closeSettings()
	updateScreensaverPreview()

func _on_settings_reset() -> void:
	settingsEdits = globalParameters.getScreensaverDefaults(settingsIndex)
	buildSettingsPanels()

func buildSettingsPanels() -> void:
	for child in settingsList.get_children():
		settingsList.remove_child(child)
		child.queue_free()
	
	for s in globalParameters.getScreensaverSettingsList(settingsIndex):
		if s["type"] == "check":
			var group : Dictionary = {"type": "group", "label": "", "settings":[s]}
			var panel : GroupBox = _makeGroupPanel(group)
			settingsList.add_child(panel)
		elif s["type"] == "slider":
			var panel : GroupBox = _makeSliderPanel(s)
			settingsList.add_child(panel)
		elif s["type"] == "group":
			var panel : GroupBox = _makeGroupPanel(s)
			settingsList.add_child(panel)
		elif s["type"] == "option":
			var panel : GroupBox = _makeOptionPanel(s)
			settingsList.add_child(panel)
		else:
			push_warning("UNKNOWN PANEL TYPE : ", s["type"], " FOR KEY : ", s.get("key", "?"))

	# Resolution and Speed
	var row : HBoxContainer = HBoxContainer.new()
	settingsList.add_child(row)
	var resCount : int = globalParameters.getScreensaverResolutionCount()
	var resolution := _makeSliderPanel({"key": "resolution", "label": "Resolution",
		"min": 0, "max": resCount - 1, "step": 1, "low": "Low", "high": "High"}
		)
	resolution.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(resolution)
	var speed := _makeSliderPanel({"key": "speed", "label": "Speed",
		"min": 0.5, "max": 3.0, "step": 0.5, "low": "Slow", "high": "Fast"}
		)
	speed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(speed)

func _makePanel(titleString : String = "OptionPanel") -> Array:
	var panel : GroupBox = GROUPBOX_SCENE.instantiate()
	panel.title = titleString
	var box : VBoxContainer = panel.get_node("Frame/Content")
	return [panel, box]

func _makeOptionPanel(setting : Dictionary) -> GroupBox:
	var parts := _makePanel(setting["label"])
	var row := _makeOption(setting)
	#var row := HBoxContainer.new()
	parts[1].add_child(row)
	#var label := Label.new()
	#label.text = setting["label"]
	#label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	#row.add_child(label)
	#var option := OptionButton.new()
	#option.custom_minimum_size.x = 120
	#for i in setting["options"].size():
		#option.add_item(setting["options"][i], i)
	#option.select(maxi(setting["values"].find(settingsEdits[setting["key"]]), 0))
	#option.item_selected.connect(func(i : int) -> void:
		#settingsEdits[setting["key"]] = setting["values"][i])
	#row.add_child(option)
	return parts[0]

func _makeOptionRow(setting : Dictionary) -> HBoxContainer:
	var row := HBoxContainer.new()
	var parts := _makePanel(setting["label"])
	var label := Label.new()
	label.text = setting["label"]
	parts[1].add_child(label)
	var option := OptionButton.new()
	for i in setting["options"].size():
		option.add_item(setting["options"][i], i)
	option.select(maxi(setting["values"].find(settingsEdits[setting["key"]]), 0))
	parts[1].add_child(option)
	row.add_child(parts[0])

	var checks : Array[CheckBox] = []
	for extra in setting["extras"]:
		var panel := _makeCheck(extra)
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(panel)
		checks.append(panel)

	var refresh := func() -> void:
		for i in checks.size():
			checks[i].disabled = not setting["extras"][i]["enabled_for"].has(settingsEdits[setting["key"]])
	refresh.call()
	option.item_selected.connect(func(i : int) -> void:
		settingsEdits[setting["key"]] = setting["values"][i]
		refresh.call())
	return row

func _makeOption(setting : Dictionary) -> HBoxContainer:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = setting["label"]
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var option := OptionButton.new()
	option.custom_minimum_size.x = 120
	for i in setting["options"].size():
		option.add_item(setting["options"][i], i)
	option.select(maxi(setting["values"].find(settingsEdits[setting["key"]]), 0))
	option.item_selected.connect(func(i : int) -> void:
		settingsEdits[setting["key"]] = setting["values"][i])
	row.add_child(option)
	return row

func _makeCheck(setting : Dictionary) -> CheckBox:
	var check := CheckBox.new()
	check.text = setting["label"]
	check.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
	check.set_pressed_no_signal(bool(settingsEdits[setting["key"]]))
	check.toggled.connect(func(on : bool) -> void:
		settingsEdits[setting["key"]] = on)
	return check

func _makeGroupPanel(group : Dictionary) -> GroupBox:
	var parts : Array = _makePanel(group["label"])
	var gB : GroupBox = parts[0]
	var content : VBoxContainer = parts[1]
	var row : HBoxContainer = HBoxContainer.new()
	#content.add_child(row)
	for s in group["settings"]:
		if s["type"] == "check":
			var c : CheckBox = _makeCheck(s)
			c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(c)
		elif s["type"] == "option":
			var o : HBoxContainer = _makeOption(s)
			content.add_child(o)
		elif s["type"] == "slider":
			var label : Label = Label.new()
			var r : HBoxContainer = _makeSlider(s,func(text : String) -> void: label.text = text)
			content.add_child(label)
			content.add_child(r)
		else:
			push_warning("SETTING KEY : ",s["key"]," of TYPE : ", s["type"], " found in Group. Skipping!")
	content.add_child(row)
	return gB

func _makeSliderPanel(setting : Dictionary) -> GroupBox:
	var parts : Array = _makePanel(setting["label"])
	var gB : GroupBox = parts[0]
	var content : VBoxContainer = parts[1]
	var row : HBoxContainer = _makeSlider(setting,func(text : String) -> void: gB.title = text)
	#var slider := HSlider.new()
	#slider.theme_type_variation = &"HSliderScale"
	#slider.min_value = setting["min"]
	#slider.max_value = setting["max"]
	#slider.step = setting["step"]
	#slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	#slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	#slider.editable = slider.max_value > slider.min_value
	#slider.set_value_no_signal(settingsEdits[setting["key"]])
	#
	## High/Low
	#var row : HBoxContainer = HBoxContainer.new()
	#if setting.has("low"):
		#var lLabel : Label = Label.new()
		#lLabel.text = setting["low"]
		#row.add_child(lLabel)
	#row.add_child(slider)
	#if setting.has("high"):
		#var hLabel : Label = Label.new()
		#hLabel.text = setting["high"]
		#row.add_child(hLabel)
	content.add_child(row)
	
	#var update := func(value : float) -> void:
		#var shown : String
		#if setting.has("format"):
			#shown = setting["format"].call(value)
		#elif setting.has("low"):
			#shown = ""
		#else:
			#shown = str(int(value))
		#gB.title = setting["label"] + (": " + shown if shown else "")
	#update.call(slider.value)
	#slider.value_changed.connect(func(value : float) -> void:
		#settingsEdits[setting["key"]] = value
		#update.call(value))
	return gB

func _makeSlider(setting : Dictionary, showText : Callable) -> HBoxContainer:
	var slider := HSlider.new()
	slider.theme_type_variation = &"HSliderScale"
	slider.min_value = setting["min"]
	slider.max_value = setting["max"]
	slider.step = setting["step"]
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.editable = slider.max_value > slider.min_value
	slider.set_value_no_signal(settingsEdits[setting["key"]])
	
	# High/Low
	var row : HBoxContainer = HBoxContainer.new()
	if setting.has("low"):
		var lLabel : Label = Label.new()
		lLabel.text = setting["low"]
		row.add_child(lLabel)
	row.add_child(slider)
	if setting.has("high"):
		var hLabel : Label = Label.new()
		hLabel.text = setting["high"]
		row.add_child(hLabel)
	
	var update := func(value : float) -> void:
		var shown : String
		if setting.has("format"):
			shown = setting["format"].call(value)
		elif setting.has("low"):
			shown = ""
		else:
			shown = str(int(value))
		showText.call(setting["label"] + (": " + shown if shown else ""))
	update.call(slider.value)
	slider.value_changed.connect(func(value : float) -> void:
		settingsEdits[setting["key"]] = value
		update.call(value))
	return row

# Auto Adjust and center settings window
func _fitSettingsWindow(center : bool) -> void:
	var content : Vector2 = settingsList.get_parent().get_combined_minimum_size()
	var height := content.y + 12 + 28 + 4 # margins, title bar, bottom border
	settingsWindow.size = Vector2(SETTINGS_WIDTH, height)
	if center:
		settingsWindow.position = myWindow.position + (myWindow.size - settingsWindow.size) * 0.5
