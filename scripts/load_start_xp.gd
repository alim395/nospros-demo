extends Control

enum Step {COLLECT, UPDATE, PREPARE, INSTALL, FINALIZE}
enum State {PENDING, ACTIVE, DONE}

const BULLETS : Array[Texture2D] = [
	preload("res://sprites/setup/step_pending.png"),
	preload("res://sprites/setup/step_active.png"),
	preload("res://sprites/setup/step_done.png"),
]
const STYLES : Array[LabelSettings] = [
	preload("res://themes/setup/stepPending.tres"),
	preload("res://themes/setup/stepActive.tres"),
	preload("res://themes/setup/stepDone.tres"),
]

@export var NEXT_SCENE_PATH: String = "res://scenes/game.tscn"

var progress := []
var downloadRatio := 0.0
var scanRatio := 0.0
var sceneRatio := 0.0
var phase := "download"
var sceneRequested := false
var finished := false

@export var web_packs: Array[String] = ["music.pck", "video.pck"]
const FRIENDLY_NAMES := {"music.pck": "music", "video.pck": "videos"}

@export var minReadTime := 5.0
var startTime := 0
var skip := false # Added Skip

var currentPack := ""
var packIndex := 0
var packCount := 0
var failedPack := ""

# Bug Fix for Deadlock
const WARM_SCENES: Array[String] = [
	"res://scenes/dialogs/errorWindow.tscn",
	"res://scenes/dialogs/customYN.tscn",
	"res://scenes/customApps/customMusicPlayer.tscn",
	"res://scenes/customApps/customBrowser.tscn",
	"res://scenes/customApps/customNotepad.tscn",
	"res://scenes/customApps/customMediaPlayer.tscn",
	"res://scenes/customApps/customPCApp.tscn",
	"res://scenes/customApps/customTrollApp.tscn",
	"res://scenes/customApps/customMemeFolder.tscn",
	"res://scenes/volume.tscn",
]

## DEBUG
#@export var debugDelay := 30

func _friendly(pack_name: String) -> String:
	return FRIENDLY_NAMES.get(pack_name, pack_name.get_basename())

func _set_step(current : Step) -> void:
	for i in $Steps.get_child_count():
		var state := State.PENDING
		if i < current:
			state = State.DONE
		elif i == current:
			state = State.ACTIVE
		var row := $Steps.get_child(i)
		row.get_node("Bullet").texture = BULLETS[state]
		row.get_node("Label").label_settings = STYLES[state]

func _hold() -> void:
	phase = "hold"
	_set_step(Step.FINALIZE)
	$Pages.stop()
	while not skip and Time.get_ticks_msec() - startTime < minReadTime * 1000.0:
		$StatusLabel.text = "Ready. Click to continue."
		await get_tree().process_frame

func _input(event : InputEvent) -> void:
	if phase == "hold" and event is InputEventMouseButton and event.pressed:
		skip = true

func _ready() -> void:
	startTime = Time.get_ticks_msec() # DEBUG
	_set_step(Step.COLLECT)
	$StatusLabel.text = "Checking game data…"
	PackLoader.progress_changed.connect(_on_download_progress)
	PackLoader.pack_started.connect(_on_pack_started)
	PackLoader.pack_saving.connect(func(n: String):
		$StatusLabel.text = "Saving %s…" % _friendly(n))
	PackLoader.pack_failed.connect(func(n: String):
		failedPack = _friendly(n))
	MusicFiles.scanProgress.connect(func(r: float):
		phase = "scan"
		scanRatio = r)

	if OS.has_feature("web"):
		var ok : bool = await PackLoader.load_packs(web_packs)
		if not ok:
			$StatusLabel.text = "Couldn't download %s. Please reload to try again." % failedPack
			$Pages.stop()
			$Squares.stop()
			return
	_set_step(Step.PREPARE)
	await MusicFiles.loadMusicPack("music.pck")
	await _load_game_scene()

func _load_game_scene() -> void:
	phase = "scene"
	_set_step(Step.INSTALL)
	$StatusLabel.text = "Starting…"
	await get_tree().process_frame  # let the label show before the first load

	var warm: Array[Resource] = []  # keeps the scenes cached until game.tscn is loaded
	for i in WARM_SCENES.size():
		var res := load(WARM_SCENES[i])
		if res == null:
			push_error("Failed to load " + WARM_SCENES[i])
		warm.append(res)
		sceneRatio = float(i + 1) / WARM_SCENES.size()
		await get_tree().process_frame

	var scene := load(NEXT_SCENE_PATH) as PackedScene
	if scene == null:
		finished = true
		$StatusLabel.text = "Couldn't start the game. Please restart and try again."
		push_error("Failed to load " + NEXT_SCENE_PATH)
		$Pages.stop()
		$Squares.stop()
		return
	#if OS.is_debug_build() and debugDelay > 0.0:
		#await get_tree().create_timer(debugDelay).timeout
	await _hold()
	await _finish(scene)

func _on_pack_started(pack_name: String, index: int, count: int) -> void:
	currentPack = _friendly(pack_name)
	packIndex = index
	packCount = count
	_set_step(Step.UPDATE)

func _on_download_progress(ratio: float, downloaded: int, total: int) -> void:
	downloadRatio = ratio
	if total <= 0:
		return
	var title := "Downloading %s" % currentPack
	if packCount > 1:
		title += " (%d of %d)" % [packIndex, packCount]
	$StatusLabel.text = "%s\n%.0f / %.0f MB" % [title, downloaded / 1048576.0, total / 1048576.0]

func _process(_delta: float) -> void:
	if finished:
		return

	var target := 0.0
	match phase:
		"download":
			target = downloadRatio * 60.0
		"scan":
			$StatusLabel.text = "Reading music library… %d%%" % int(scanRatio * 100.0)
			target = 60.0 + scanRatio * 20.0
		"scene":
			target = 80.0 + sceneRatio * 20.0
		"hold":
			target = 100.0

	# Smooth the bar so it lerps instead of jumping
	$ProgressBar.value = lerpf($ProgressBar.value, target, 0.15)

func _finish(scene: PackedScene) -> void:
	finished = true
	$ProgressBar.value = 100
	await get_tree().create_timer(0.5).timeout
	MusicManager.is_looping_song = false
	MusicManager.stop_music.emit()
	get_tree().change_scene_to_packed(scene)
