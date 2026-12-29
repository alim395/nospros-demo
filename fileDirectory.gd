class_name FileDirectory

enum Kind { FOLDER, PICTURE, SONG, VIDEO, NOTE }

const ROOT : String = "C"
const DOCUMENTS : String = "C/My Documents"
const PICTURES : String = "C/My Pictures"
const MUSIC : String = "C/My Music"
const VIDEOS : String = "C/My Videos"
const MEMES : String = "C/My Pictures/Memes"
const WALLPAPERS : String = "C/My Pictures/Wallpapers"
const EXTRAS : String = "C/My Pictures/Extras"
const EXTRAS_SOURCE : String = "res://sprites/backgrounds/extras/"

const ICONS_PATH : String = "res://sprites/icons/"

# Other Folders in the address bar
const ADDRESS_LIST : Array[String] = [ROOT, DOCUMENTS, PICTURES, MUSIC, VIDEOS]

const FOLDERS : Dictionary[String, Dictionary] = {
	ROOT: {},
	DOCUMENTS: {},
	PICTURES: {},
	MUSIC: {},
	VIDEOS: {"files": ["res://video/wmv/planet.ogv"]},
	EXTRAS: {"sources": [EXTRAS_SOURCE]},
	PICTURES + "/Icons": {},
	MEMES: {"sources": ["res://sprites/memes/", "res://video/memes/"]},
	PICTURES + "/User Pictures": {"sources": ["res://sprites/userIcons/"]},
	WALLPAPERS: {"sources": ["res://sprites/backgrounds/wallpapers/"]},
	PICTURES + "/Icons/Classic": {"files": [
		ICONS_PATH + "BrowserClassic.png", ICONS_PATH + "BrowserClassic2.png", ICONS_PATH + "CD_Icon.png",
		ICONS_PATH + "Folder_Icon.png", ICONS_PATH + "PC_Icon.png", ICONS_PATH + "Photo_Icon.png",
		ICONS_PATH + "Settings.png", ICONS_PATH + "Smile.png", ICONS_PATH + "Text_Icon.png",
		ICONS_PATH + "Video_Icon.png", ICONS_PATH + "errorProgram.png", ICONS_PATH + "wmp1.png"]},
	PICTURES + "/Icons/Y2K": {"files": [
		ICONS_PATH + "Browser_Icon.png", ICONS_PATH + "CD_Icon3.png", ICONS_PATH + "Folder_Icon3.png",
		ICONS_PATH + "GT_6.png", ICONS_PATH + "PC_Icon3.png", ICONS_PATH + "Photo_Icon3.png",
		ICONS_PATH + "Settings_2.png", ICONS_PATH + "Text_Icon3.png", ICONS_PATH + "Video_Icon3.png",
		ICONS_PATH + "wmp3.png"]},
	PICTURES + "/Icons/Extra": {"files": [
		ICONS_PATH + "CD_Icon2.png", ICONS_PATH + "Folder_Icon2.png", ICONS_PATH + "PC_Icon2.png",
		ICONS_PATH + "Photo_Icon2.png", ICONS_PATH + "Text_Icon2.png", ICONS_PATH + "Video_Icon2.png",
		ICONS_PATH + "wmp2.png"]},
}

const FOLDER_ICONS : Dictionary[String, Texture2D] = {
	ROOT: preload("res://sprites/explorer/drive.png"),
	DOCUMENTS: preload("res://sprites/explorer/my_documents.png"),
	PICTURES: preload("res://sprites/explorer/my_pictures.png"),
	MUSIC: preload("res://sprites/explorer/my_music.png"),
	VIDEOS: preload("res://sprites/explorer/my_videos.png"),
}
const DEFAULT_FOLDER_ICON : Texture2D = preload("res://sprites/explorer/folders.png")
const SHORTCUT_ICON : Texture2D = preload("res://sprites/explorer/folder_shortcut.png")
const PICTURE_ICON : Texture2D = preload("res://sprites/explorer/file_jpg.png")
const GIF_ICON : Texture2D = preload("res://sprites/explorer/file_gif.png")
const SONG_ICON : Texture2D = preload("res://sprites/explorer/file_song.png")
const VIDEO_ICON : Texture2D = preload("res://sprites/explorer/file_video.png")
const NOTE_ICON : Texture2D = preload("res://sprites/explorer/file_note.png")

# Everything inside a folder: (subfolders first, then files)
static func getContents(path : String) -> Array[Dictionary]:
	var contents : Array[Dictionary] = []
	for folder in FOLDERS:
		if folder.get_base_dir() == path:
			contents.append(_folderEntry(folder))
	
	# Secret 5: a shortcut to Extras, for while the other folders are still locked
	if path == WALLPAPERS and globalParameters.secret5:
		var shortcut : Dictionary = _folderEntry(EXTRAS)
		shortcut.icon = SHORTCUT_ICON
		shortcut.detail = "Shortcut"
		contents.append(shortcut)
	
	# Music comes from the Music Player's albums
	if path == MUSIC:
		for album in MusicFiles.getAlbumList():
			contents.append(_folderEntry(MUSIC + "/" + album.name))
	elif path.get_base_dir() == MUSIC:
		contents.append_array(_getSongs(path.get_file()))
	
	var folderInfo : Dictionary = FOLDERS.get(path, {})
	var sources : Array = folderInfo.get("sources", []).duplicate()
	# RETIRED: NOT TO BE USED DUMMY
	#if path == WALLPAPERS and globalParameters.extraPhotosUnlocked:
		#sources.append(EXTRAS_SOURCE)
	for source : String in sources:
		for fileName in ResourceLoader.list_directory(source):
			# Ignore Directories
			if not fileName.contains("/"):
				contents.append(_mediaEntry(source + fileName))
	for file : String in folderInfo.get("files", []):
		contents.append(_mediaEntry(file))
	
	if path == DOCUMENTS:
		contents.append_array(_getNotes())
	return contents

static func getAddress(path : String) -> String:
	return "C:\\" + path.trim_prefix(ROOT).trim_prefix("/").replace("/", "\\")

static func getTitle(path : String) -> String:
	return "C:" if path == ROOT else path.get_file()

# Still Image
static func getStillImage(source : String) -> String:
	if source.get_extension() == "ogv":
		return source.get_base_dir() + "/thumb/" + source.get_file().get_basename() + ".jpg"
	return source

static func getFolderIcon(path : String) -> Texture2D:
	return FOLDER_ICONS.get(path, DEFAULT_FOLDER_ICON)

static func _folderEntry(path : String) -> Dictionary:
	return {"kind": Kind.FOLDER, "name": path.get_file(), "path": path,
		"icon": getFolderIcon(path), "detail": "File Folder", "type": ""}

# Pictures and videos (NOT MEMES)
static func _mediaEntry(file : String) -> Dictionary:
	var baseName : String = file.get_file().get_basename()
	if file.get_extension() == "ogv":
		if file.contains("/memes/"):
			return {"kind": Kind.PICTURE, "name": baseName + ".gif", "source": file,
				"icon": GIF_ICON, "detail": "", "type": "GIF Image"}
		return {"kind": Kind.VIDEO, "name": baseName + ".wmv", "source": file,
			"icon": VIDEO_ICON, "detail": "", "type": "Video File"}
	return {"kind": Kind.PICTURE, "name": file.get_file(), "source": file,
		"icon": PICTURE_ICON, "detail": "", "type": "JPEG Image" if file.get_extension() == "jpg" else "PNG Image"}

static func _getSongs(albumName : String) -> Array[Dictionary]:
	var songs : Array[Dictionary] = []
	for album in MusicFiles.getAlbumList():
		if album.name != albumName:
			continue
		for i in album.tracks.size():
			var song : MusicTrack = album.tracks[i]
			var seconds : int = int(song.track.get_length())
			songs.append({"kind": Kind.SONG, "name": song.name, "album": albumName, "track": i,
				"icon": SONG_ICON, "detail": song.artist, "type": "%d:%02d" % [seconds / 60, seconds % 60]})
	return songs

# README, Notes and Other Downloads.
static func _getNotes() -> Array[Dictionary]:
	var notes : Array[Dictionary] = []
	if not is_instance_valid(WebDirectory.AppManager):
		return notes
	for note : notepadInstance in WebDirectory.AppManager.NotepadWins.savedNotepadInstances:
		var fileName : String = note.getName()
		notes.append({"kind": Kind.NOTE, "name": fileName if fileName.ends_with(".txt") else fileName + ".txt",
			"note": fileName, "icon": NOTE_ICON, "detail": "Text Document", "type": "%d characters" % note.getText().length()})
	return notes
