extends Control

@export_file("*.tscn") var nextScenePath : String = "res://scenes/main.tscn"
@export var logoTime : float = 0.5
@export var minLoadTime : float = 5.5
@export var blackTime : float = 2.0

@onready var bar : Control = $Screen/Bar
@export var bootSound : AudioStreamOggVorbis

func _ready() -> void:
	if bootSound:
		$AudioStreamPlayer.stream = bootSound
		$AudioStreamPlayer.play()
	$Screen.hide()
	await get_tree().create_timer(blackTime).timeout
	$Screen.show()
	bar.hide()
	await get_tree().create_timer(logoTime).timeout

	# Load in the background.
	var error := ResourceLoader.load_threaded_request(nextScenePath)
	if error != OK:
		push_error("Splash could not request %s: %s" % [nextScenePath, error_string(error)])
		return
	bar.start()
	await get_tree().create_timer(minLoadTime).timeout

	# Enfornce Minimum Load Time
	while ResourceLoader.load_threaded_get_status(nextScenePath) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame

	if ResourceLoader.load_threaded_get_status(nextScenePath) != ResourceLoader.THREAD_LOAD_LOADED:
		bar.stop()
		push_error("Splash failed to load " + nextScenePath)
		return
	
	# Black Screen then Transition
	$Screen.hide()
	await get_tree().create_timer(blackTime).timeout
	get_tree().change_scene_to_packed(ResourceLoader.load_threaded_get(nextScenePath))
