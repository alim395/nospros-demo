extends Node

signal albumsReady
signal scanProgress(ratio: float)

var albumPath : String = "res://audio/music/Albums/"
var albumList : Array[MusicPlaylist]
var albumsLoaded : bool = false

# Cache for Album Covers
const COVER_MAX_PX : int = 512
var coverCache : Dictionary = {}

#@export var imageDataString : String
#var file = null

## Called when the node enters the scene tree for the first time.
func _ready() -> void:
	#file = FileAccess.open("res://imageTest.txt", FileAccess.WRITE)
	#if not OS.has_feature("web"):
		#createAlbumList()
	#print(albumList)
	#file.store_string(imageDataString)
	#file.close()
	pass

func countTracks() -> int:
	var n := 0
	for a in ResourceLoader.list_directory(albumPath):
		if not a.contains("/"):
			continue
		for t in ResourceLoader.list_directory(albumPath + a):
			if t.contains(".ogg"):
				n += 1
	return n

# Called from your loading screen
func loadMusicPack(packName: String) -> void:
	# Editor/desktop: the files are already in res://, nothing to download
	if OS.has_feature("web"):
		var ok : bool = await PackLoader.load_pack(packName) # make load_pack return a bool
		if not ok:
			push_error("Music pack failed to load")
			albumsReady.emit()
			return
	await createAlbumList()
	albumsLoaded = true
	albumsReady.emit()

func createAlbumList() -> void:
	var totalTracks := countTracks()
	var doneTracks := 0
	# Check for Albums in Folder
	var aL : Array[MusicPlaylist]
	if ResourceLoader.list_directory(albumPath):
		var aLNames : PackedStringArray = ResourceLoader.list_directory(albumPath)
		for a in aLNames:
			# Check if Directory
			if not a.contains("/"):
				continue
			# Check for Music in Albums
			var album = MusicPlaylist.new()
			#print(a)
			var albumTracks : Array[MusicTrack]
			if ResourceLoader.list_directory(albumPath + a):
				var aTracks = ResourceLoader.list_directory(albumPath + a)
				for t in aTracks:
					# Check if music
					if not t.contains(".ogg"):
						continue
					var mTrack : MusicTrack = MusicTrack.new()
					# Import Metadata
					var stream = ResourceLoader.load(albumPath + a + t) as AudioStreamOggVorbis
					await get_tree().process_frame
					mTrack.track = stream
					var tags = stream.tags
					#for k in tags.keys():
						#print(k)
					#print()
					if tags.has("title"):
						mTrack.name = tags["title"]
					else:
						mTrack.name = t.left(-4)
					if tags.has("artist"):
						mTrack.artist = tags["artist"]
					else:
						mTrack.artist = a.left(-1)
					if tags.has("tracknumber"):
						mTrack.trackNum = tags["tracknumber"]
					if tags.has("metadata_block_picture"):
						var coverKey : String = tags["metadata_block_picture"].md5_text()
						if coverCache.has(coverKey):
							# Same image as an earlier track: reuse its texture
							mTrack.coverArt = coverCache[coverKey]
						else:
							# Remove image/jpeg header
							var imageIndex : int = tags["metadata_block_picture"].find("/9j/")
							#var imageHeader : String = tags["metadata_block_picture"].left(imageIndex)
							var cleanString : String = tags["metadata_block_picture"].right(-imageIndex)
							var imageCover : Image = Image.new()
							var imageRaw : PackedByteArray = Marshalls.base64_to_raw(cleanString)
								#print(imageHeader)
							var error = imageCover.load_jpg_from_buffer(imageRaw)
							if error != OK:
								push_error("FAILED TO LOAD IMAGE FROM BUFFER")
							else:
								# Downscale large covers (a 1200px cover is ~5.8MB uncompressed)
								var longest : int = maxi(imageCover.get_width(), imageCover.get_height())
								if longest > COVER_MAX_PX:
									var factor : float = float(COVER_MAX_PX) / longest
									imageCover.resize(maxi(1, roundi(imageCover.get_width() * factor)), maxi(1, roundi(imageCover.get_height() * factor)), Image.INTERPOLATE_LANCZOS)
								var coverTexture : ImageTexture = ImageTexture.create_from_image(imageCover)
								coverCache[coverKey] = coverTexture
								mTrack.coverArt = coverTexture
								#print(mTrack.name + ": Cover ART FOUND")
					#print(t)
					albumTracks.append(mTrack)
					doneTracks += 1
					scanProgress.emit(float(doneTracks) / max(totalTracks, 1))
			album.name = a.left(-1)
			albumTracks.sort_custom(func(x,y): return x.trackNum < y.trackNum)
			album.tracks = albumTracks
			aL.append(album)
	if aL.size() > 0:
		albumList = aL

func getAlbumList() -> Array[MusicPlaylist]:
	if globalParameters.allSecretsFound():
		addSystemMusic()
	return albumList

# Bonus album with the game's own startup, background and ending music
const SYSTEM_ALBUM : String = "System Music"
const SYSTEM_PATH : String = "res://audio/music/OS/"
func addSystemMusic() -> void:
	for a in albumList:
		if a.name == SYSTEM_ALBUM:
			return
	var album : MusicPlaylist = MusicPlaylist.new()
	album.name = SYSTEM_ALBUM
	for folder in ResourceLoader.list_directory(SYSTEM_PATH):
		if not folder.contains("/"):
			continue
		for t in ResourceLoader.list_directory(SYSTEM_PATH + folder):
			if not t.contains(".ogg"):
				continue
			var mTrack : MusicTrack = MusicTrack.new()
			mTrack.track = ResourceLoader.load(SYSTEM_PATH + folder + t)
			mTrack.name = t.get_basename()
			mTrack.artist = "System"
			album.tracks.append(mTrack)
	albumList.append(album)
