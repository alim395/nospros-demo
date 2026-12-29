extends Control

@export var NEXT_SCENE_PATH: String = "res://scenes/game.tscn"

var progress := []
var downloadRatio := 0.0
var scanRatio := 0.0
var phase := "download"
var sceneRequested := false
var finished := false

@export var web_packs: Array[String] = ["music.pck", "video.pck"]
const FRIENDLY_NAMES := {"music.pck": "music", "video.pck": "videos"}

var currentPack := ""
var packIndex := 0
var packCount := 0

func _friendly(pack_name: String) -> String:
	return FRIENDLY_NAMES.get(pack_name, pack_name.get_basename())

func _ready() -> void:
	$StatusLabel.text = "Checking game data…"
	PackLoader.progress_changed.connect(_on_download_progress)
	PackLoader.pack_started.connect(_on_pack_started)
	PackLoader.pack_saving.connect(func(n: String):
		$StatusLabel.text = "Saving %s…" % _friendly(n))
	PackLoader.pack_failed.connect(func(n: String):
		$StatusLabel.text = "Couldn't download %s. Please reload to try again." % _friendly(n))
	MusicFiles.scanProgress.connect(func(r: float):
		phase = "scan"
		scanRatio = r)

	if OS.has_feature("web"):
		var ok : bool = await PackLoader.load_packs(web_packs)
		if not ok:
			return  # pack_failed already set the label
	await MusicFiles.loadMusicPack("music.pck")
	phase = "scene"
	ResourceLoader.load_threaded_request(NEXT_SCENE_PATH)
	sceneRequested = true

func _on_pack_started(pack_name: String, index: int, count: int) -> void:
	currentPack = _friendly(pack_name)
	packIndex = index
	packCount = count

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
			$StatusLabel.text = "Starting…"
			var status = ResourceLoader.load_threaded_get_status(NEXT_SCENE_PATH, progress)
			target = 80.0 + progress[0] * 20.0
			if status == ResourceLoader.THREAD_LOAD_LOADED:
				_finish()
			elif status == ResourceLoader.THREAD_LOAD_FAILED:
				finished = true
				push_error("Failed to load " + NEXT_SCENE_PATH)
			# DEBUG: In case of rare freezing
			if Engine.get_process_frames() % 60 == 0:
				print("status=%d progress=%.3f" % [status, progress[0]])

	# Smooth the bar so it lerps instead of jumping
	$ProgressBar.value = lerpf($ProgressBar.value, target, 0.15)

func _finish() -> void:
	finished = true
	$ProgressBar.value = 100
	await get_tree().create_timer(0.5).timeout
	MusicManager.is_looping_song = false
	MusicManager.stop_music.emit()
	var scene = ResourceLoader.load_threaded_get(NEXT_SCENE_PATH)
	get_tree().change_scene_to_packed(scene)
