extends customWindow

#@export var myTaskButton : taskbarButton
var isMinimize : bool = false

@export var isShuffle := false
@export var isLoop := false
@export var isPaused := false
var isPlaying := false
var isInitial := true
var isSeeking := false
@export var albumList : Array[MusicPlaylist]
var defaultAlbum : MusicPlaylist

var currentAlbum : MusicPlaylist
var currentAlbumNum := 0
var currentTrack : MusicTrack
var currentTrackArtist : String
var currentTrackNum := 0

@export var trackNumLabel : Label
@export var playtimeLabel : Label
@export var albumOption : OptionButton
@export var trackOption : OptionButton
@export var albumArt : TextureRect
@export var coverArt : Texture2D
@export var defaultAlbumArt : Texture2D
@export var artistLabel : Label
@export var seekSlider : HSlider

@export var loopButton : Button
@export var shuffleButton : Button

var randomArray : Array[int]
var randomIndex : int

@export var playSound : AudioStream
@export var pauseSound : AudioStream
@export var stopSound : AudioStream
@export var changeSound : AudioStream

# For Secret 3
@export var secret3Active : bool = false
@export var radialVisualizer : Control
@export var displayButton : BaseButton
@export var secretSongs : Dictionary[int,String]
@export_multiline var secretMessages : Array[String]
var secretFlags : Array[bool]
@export var secret3button : BaseButton

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	super._ready()
	# Signals
	if !MusicManager.is_connected("all_music_finished", _on_all_music_finished):
		MusicManager.all_music_finished.connect(_on_all_music_finished)
	# ONLY FOR DEBUG, Load Music During testing
	if MusicFiles.getAlbumList().is_empty():
		await MusicFiles.createAlbumList()
	updateAlbumList(MusicFiles.getAlbumList())
	defaultAlbum = albumList[0]
	currentTrackNum = 0
	currentAlbumNum = 0
	currentAlbum = defaultAlbum
	currentTrack = currentAlbum.tracks[0]
	if currentAlbum.art != null:
		albumArt.texture = currentAlbum.art
	if currentTrack.coverArt != null:
		albumArt.texture = currentTrack.coverArt
	setTrackLabel()
	
	for a in albumList:
		albumOption.add_item(a.name)
	albumOption.select(0)
	
	for t in currentAlbum.tracks:
		trackOption.add_item(t.name)
	trackOption.select(0)
	
	# Set Title:
	updateTitle()
	updateProgramIcon()
	
	currentTrackArtist = currentTrack.artist
	artistLabel.text = currentTrackArtist
	artistLabel.tooltip_text = currentTrackArtist
	
	seekSlider.editable = false
	seekSlider.set_default_cursor_shape(CursorShape.CURSOR_FORBIDDEN)
	seekSlider.max_value = currentTrack.track.get_length()
	
	MusicManager.stop_music.emit()
	
	# Secret 3
	radialVisualizer.clearSecret()
	secret3button.disabled = true
	secret3button.visible = false
	if secretSongs:
		secretFlags.resize(secretSongs.size())
		for s in secretSongs:
			secretFlags.set(s,false)
			if secretSongs.get(s) in globalParameters.secret3Array:
				secretFlags.set(s,true)
	else:
		print("No secrets to be found here.")


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(_delta: float) -> void:
	if(isPlaying):
		updateSeekSlider(seekSlider.value)

func setTrackLabel() -> void:
	var trackNumText = "[%02d]" % (currentTrackNum + 1)
	trackNumLabel.text = trackNumText
	pass

func _on_play_button_pressed() -> void:
	if seekSlider.value != 0:
		isInitial = false
	seekSlider.editable = true
	seekSlider.set_default_cursor_shape(CursorShape.CURSOR_POINTING_HAND)
	if not isPlaying:
		isPlaying = true
		if not isPaused:
			MusicManager.play_song.emit(currentTrack, false, false, 0)
		else:
			MusicManager.resume_music.emit()
			if(isSeeking):
				MusicManager.current_player.play(seekSlider.value)
				isSeeking = false
			else:
				MusicManager.sfx_player.play_SFX_from_library("mp_Play")
			isPaused = false

func _on_pause_button_pressed() -> void:
	if isPlaying:
		isPlaying = false
		isPaused = true
		MusicManager.pause_music.emit()
		if not isSeeking:
			MusicManager.sfx_player.play_SFX_from_library("mp_Pause")

func _on_stop_button_pressed() -> void:
	isInitial = true
	seekSlider.editable = false
	seekSlider.set_default_cursor_shape(CursorShape.CURSOR_FORBIDDEN)
	if isPaused:
		MusicManager.resume_music.emit()
	isPlaying = false
	isPaused = false
	seekSlider.value = 0
	updateTrackTime(0)
	MusicManager.stop_music.emit()
	MusicManager.sfx_player.play_SFX_from_library("mp_Stop")

func _on_track_option_button_item_selected(index: int) -> void:
	seekSlider.editable = true
	seekSlider.set_default_cursor_shape(CursorShape.CURSOR_POINTING_HAND)
	currentTrackNum = index
	updateSong()
	MusicManager.sfx_player.play_SFX_from_library("mp_Change")

func _on_album_option_button_item_selected(index: int) -> void:
	currentAlbumNum = index
	updateAlbum()
	currentTrackNum = 0
	updateSong()

func updateAlbum() -> void:
	if(currentAlbumNum < 0):
		currentAlbumNum = 0
	elif (currentAlbumNum >= (albumList.size() - 1)):
		currentAlbumNum = albumList.size() - 1
	
	isPaused = false
	isPlaying = false
	MusicManager.stop_music.emit()
	
	currentAlbum = albumList[currentAlbumNum]
	
	if currentAlbum.art != null:
		albumArt.texture = currentAlbum.art
	else:
		albumArt.texture = defaultAlbumArt
	
	trackOption.clear()
	for t in currentAlbum.tracks:
		trackOption.add_item(t.name)
	trackOption.select(0)

# Play a song picked in My Music
func playFile(albumName : String, trackNum : int) -> void:
	# The System Music album may have been added while the player was open
	updateAlbumList(MusicFiles.getAlbumList())
	for i in range(albumOption.item_count, albumList.size()):
		albumOption.add_item(albumList[i].name)
	for i in albumList.size():
		if albumList[i].name == albumName:
			currentAlbumNum = i
	if isPaused:
		MusicManager.resume_music.emit()
	albumOption.select(currentAlbumNum)
	updateAlbum()
	currentTrackNum = trackNum
	trackOption.select(trackNum)
	updateSong()

func updateSong() -> void:
	if isPaused:
		MusicManager.resume_music.emit()
	if(currentTrackNum < 0):
		currentTrackNum = 0
	elif (currentTrackNum >= (currentAlbum.tracks.size() - 1)):
		currentTrackNum = currentAlbum.tracks.size() - 1
	isPlaying = false
	MusicManager.stop_music.emit()
	
	currentTrack = currentAlbum.tracks[currentTrackNum]
	seekSlider.max_value = currentTrack.track.get_length()
	setTrackLabel()
	currentTrackArtist = currentTrack.artist
	artistLabel.text = currentTrackArtist
	artistLabel.tooltip_text = currentTrackArtist
	isPlaying = true
	MusicManager.play_song.emit(currentTrack, false, false, 0)
	seekSlider.editable = true
	seekSlider.set_default_cursor_shape(CursorShape.CURSOR_POINTING_HAND)
	
	if currentTrack.coverArt != null:
		albumArt.texture = currentTrack.coverArt
	
	updateTitle()
	
	# Secret 3 
	if secret3Active:
		checkS3Songs(currentTrack.name)
		checkS3Flags(currentTrack.name)
	
func _on_prev_track_pressed() -> void:
	currentTrackNum -= 1
	updateSong()
	trackOption.select(currentTrackNum)
	MusicManager.sfx_player.play_SFX_from_library("mp_Change")

func _on_next_track_pressed() -> void:
	currentTrackNum += 1
	updateSong()
	trackOption.select(currentTrackNum)
	MusicManager.sfx_player.play_SFX_from_library("mp_Change")

func updateSeekSlider(songSeconds := 0.0) -> void:
	if isSeeking:
		seekSlider.set_value_no_signal(songSeconds)
	else:
		songSeconds = MusicManager.current_player.get_playback_position()
		seekSlider.set_value_no_signal(songSeconds)
	updateTrackTime(songSeconds)
	if(seekSlider.value == seekSlider.max_value or (songSeconds == 0 && !isInitial)):
		print("current song is done")
		isPlaying = false
		MusicManager.all_music_finished.emit()
	if songSeconds > 0:
		isInitial = false

func updateTrackTime(s : int) -> void:
	var seconds = s % 60
	var minutes = int(s/60)
	
	var playTimetext = "%02d:%02d" % [minutes, seconds]
	playtimeLabel.text = playTimetext

#func _on_window_close_requested() -> void:
	##MusicManager.stop_music.emit()
	#globalParameters.closeApp("Music")
	#queue_free()

#func _on_tree_exiting() -> void:
	#MusicManager.stop_music.emit()

func _on_all_music_finished() -> void:
	_on_stop_button_pressed()
	# Delay needed to fix bug with seeking
	await get_tree().create_timer(1.0).timeout
	if isLoop:
		print("Looping!")
		updateSong()
		trackOption.select(currentTrackNum)
		_on_play_button_pressed()
	elif isShuffle:
		print("Shuffling!")
		if randomArray.is_empty() || randomIndex == randomArray.size():
			randomIndex = 0
			randomArray.assign(range(currentAlbum.tracks.size()))
			randomArray.shuffle()
		currentTrackNum = randomArray[randomIndex]
		randomIndex += 1
		updateSong()
		trackOption.select(currentTrackNum)
		_on_play_button_pressed()
	else:
		print("All music is done!")


func _on_loop_button_toggled(toggled_on: bool) -> void:
	isLoop = toggled_on
	if(isLoop):
		print("LOOPING ON")
		MusicManager.sfx_player.play_SFX_from_library("mp_Stop")
	if isLoop && isShuffle:
		shuffleButton.button_pressed = false

func _on_shuffle_toggled(toggled_on: bool) -> void:
	isShuffle = toggled_on
	if(isShuffle):
		print("SHUFFLE ON")
		MusicManager.sfx_player.play_SFX_from_library("mp_Stop")
	if isLoop && isShuffle:
		loopButton.button_pressed = false

func _on_seek_slider_drag_started() -> void:
	isSeeking = true
	_on_pause_button_pressed()

func _on_seek_slider_drag_ended(value_changed: bool) -> void:
	if value_changed:
		MusicManager.current_player.seek(seekSlider.value)
	_on_play_button_pressed()

func _on_seek_forward_button_down() -> void:
	MusicManager.current_player.pitch_scale = 2.0

func _on_seek_forward_button_up() -> void:
	MusicManager.current_player.pitch_scale = 1.0

func _on_seek_back_pressed() -> void:
	isSeeking = true
	_on_pause_button_pressed()
	seekSlider.value -= 10
	MusicManager.current_player.seek(seekSlider.value)
	_on_play_button_pressed()

#func _on_seek_back_button_down() -> void:
	#isSeeking = true
	#_on_pause_button_pressed()
	#seekSlider.value -= 10
#
#func _on_seek_back_button_up() -> void:
	#MusicManager.current_player.seek(seekSlider.value)
	#_on_play_button_pressed()

func setTaskButton(tB : taskbarButton) -> void:
	myTaskButton = tB
	myTaskButton.pressed.connect(minimizeWindow)

func _on_close_button_button_up() -> void:
	super._on_close_button_button_up()
	closeWindow()

func openWindow() -> void:
	myWindow.visible = true
	_on_window_container_focus_entered()

func closeWindow() -> void:
	_on_stop_button_pressed()
	myWindow.visible = false
	if get_parent():
		get_parent().get_node("%Taskbar").closeTask("Music")
	queue_free()

func minimizeWindow() -> void:
	isMinimize = true
	myWindow.visible = not isMinimize
	if myTaskButton.button_pressed:
		isMinimize = false
		myWindow.visible = not isMinimize
		myWindow.grab_focus()

func updateAlbumList(aL : Array[MusicPlaylist]) -> void:
	for a in aL:
		print(a.name)
	albumList = aL

func activateS3() -> void:
	# Runs on every click of the Music icon, but should only change the display once
	if secret3Active:
		return
	secret3Active = true
	displayButton.showVisual(radialVisualizer)
	# A secret song might already be playing
	if isPlaying:
		checkS3Songs(currentTrack.name)
		checkS3Flags(currentTrack.name)

func checkS3Songs(songName : String) -> void:
	for s in secretSongs:
		if secretSongs.get(s) == songName:
			secretFlags[s] = true
			print("Key #" + str(s) + " Found!")
			radialVisualizer.setSecret(secretMessages[s], true)
			if not(songName in globalParameters.secret3Array):
				print("Secret not found yet")
				globalParameters.secret3Array.append(songName)
				print(globalParameters.secret3Array)
			return
	radialVisualizer.clearSecret()

func checkS3Flags(songName : String) -> void:
	for s in secretSongs:
		if not secretFlags[s]:
			return
	print("All Flags TRUE!")
	if songName == "Butterflies":
		secret3button.disabled = false
		secret3button.visible = true

func _on_secret_3_button_pressed() -> void:
	print("SECRET 3 UNLOCKED")
	secret3button.disabled = true
	secret3button.visible = false
	secret3Active = false
	radialVisualizer.clearSecret()
	# Unlock WMP
	globalParameters.activateWMP()

func updateTitle() -> void:
	if currentTrack:
		setTitle(currentTrack.name + " - Music Player")
	else:
		setTitle("Unknown - Music Player")

func updateProgramIcon() -> void:
	setProgamIcon(globalParameters.icon_dict.get("Music"))
