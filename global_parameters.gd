extends Node

enum TaskThemes {Luna, OliveGreen, Embedded, Metallic, Royale, RoyaleDark, Zune}
enum buttonStyle {Classic, Y2K}
enum filesize_unit {
	## Bytes
	Bytes, 
	## KiloBytes
	KB, 
	## MegaBytes
	MB, 
	## GigaBytes
	GB
}

# Window Themes
var LunaTheme : Theme = load("res://themes/eXP/eXP_Luna.tres")
var OliveTheme : Theme = load("res://themes/eXP/eXP_Olive.tres")
var EmbeddedTheme : Theme = load("res://themes/eXP/eXP_Embedded.tres")
var MetallicTheme : Theme = load("res://themes/eXP/eXP_Metallic.tres")
var RoyaleTheme : Theme = load("res://themes/eXP/eXP_Royale.tres")
var RoyaleDarkTheme : Theme = load("res://themes/eXP/eXP_RoyaleDark.tres")
var ZuneTheme : Theme = load("res://themes/eXP/eXP_Zune.tres")

# Task Themes
var LunaTask : Theme = load("res://sprites/UI/XP/taskbar/taskButtons/taskLuna.tres")
var OliveTask : Theme = load("res://sprites/UI/XP/taskbar/taskButtons/taskOlive.tres")
var EmbeddedTask : Theme = load("res://sprites/UI/XP/taskbar/taskButtons/taskEmbedded.tres")
var MetallicTask : Theme = load("res://sprites/UI/XP/taskbar/taskButtons/taskMetallic.tres")
var RoyaleTask : Theme = load("res://sprites/UI/XP/taskbar/taskButtons/taskRoyale.tres")
var RoyaleDarkTask : Theme = load("res://sprites/UI/XP/taskbar/taskButtons/taskRoyaleDark.tres")
var ZuneTask : Theme = load("res://sprites/UI/XP/taskbar/taskButtons/taskZune.tres")

# Icon Store
var icon_dict : Dictionary[String, Texture2D]

@export var firstBoot : bool
@export var skipWelcome : bool
@export var highFidelity : bool
@export var crtFilter : bool
@export var smallIcons : bool
@export var extraPhotosUnlocked : bool
@export var defaultTheme : TaskThemes
@export var defaultWindowTheme : Theme
@export var defaultButtonStyle : buttonStyle
@export var defaultWallpaper : Texture2D
@export var startTheme : MusicTrack
@export var shutdownTheme : MusicTrack

# Error Stats
enum errorType {critical, alert}
var errorCount : int
var trollMode : bool = false

# Player Stats
@export var playerName := "Adam"
@export var playerUser := "AdamZT395"
@export var playerPFP : Texture2D
var pfpIndex = 0

signal GetTrolled
signal CloseAppSignal(taskApp:String)
signal unlockWMP
signal secret4Unlocked
signal secret5Unlocked

@export var secret1 : bool = false
@export var secret2 : bool = false
@export var secret3 : bool = false
var secret3Array : Array[String]
@export var creditsBool : bool = false

@export var secret4 : bool = false
var secret4Array : Array[String]
const SECRET4_PAGES : Array[String] = [
	"JPB - Bliss",
	"JPB - Red Moon Desert",
	"JPB - Follow Me",
	"JPB - Astronaut",
	"JPB - Cook Islands",
]

@export var secret5 : bool = false
var secret5Progress : int = 0
const SECRET5_SEQUENCE : Array = [
	["Red_Moon"],                 # Red
	["Autumn", "Follow_Me"],      # Orange (Either Or)
	["Tulips"],                   # Yellow
	["Bliss"],                    # Green
	["Azul"],                     # Blue
	["Purple_Flower"],            # Purple
]

@export var gameNode : Node2D

# Saved notes and downloads.
var savedNotes : Array[notepadInstance] = []

# Screensaver Properties:
const SCREENSAVERS: Array[Dictionary] = [
	{"name": "(None)", "scene": "", "script": ""},
	{"name": "Starfield", "scene": "res://scenes/screensavers/starfield.tscn", "script": "res://scenes/screensavers/starfield.gd"},
	{"name": "Beziers", "scene": "res://scenes/screensavers/bezier.tscn", "script": "res://scenes/screensavers/bezier.gd"},
	{"name": "3D Pipes", "scene": "res://scenes/screensavers/pipes.tscn", "script": "res://scenes/screensavers/pipes.gd"},
	{"name": "3D FlowerBox", "scene": "res://scenes/screensavers/flowerbox.tscn", "script": "res://scenes/screensavers/flowerbox.gd"}
]
@export var screensaverIndex : int = 0
@export var screensaverWaitMinutes : int = 10 :
	set(value):
		screensaverWaitMinutes = clampi(value,1,99)
var screensaverSettings : Dictionary = {}
const SCREENSAVER_BASE_HEIGHT : int = 360 # Base Resolution is 640*360

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	firstBoot = true
	skipWelcome = false
	highFidelity = false
	crtFilter = false
	defaultTheme = TaskThemes.Luna
	defaultWindowTheme = LunaTheme
	defaultButtonStyle = buttonStyle.Y2K
	startTheme = preload("res://MMSongs/XPStart.tres")
	shutdownTheme = preload("res://MMSongs/XPShutdown.tres")
	errorCount = 0
	
	# Resources
	# ProjectSettings.load_resource_pack("res://graphics.pck")
	# ProjectSettings.load_resource_pack("res://audio.pck")
	# get_tree().change_scene_to_file("res://scenes/main.tscn")
	#screensaverSettings.set(1,{"numStars": 400})
	#print(getScreensaverSettings(1))
	#var instance = getScreensaverScene(1)
	#setScreensaverSettings(1, {"numStars": 400, "streaks": true, "resolution": 5})
	#print(getScreensaverSettings(1))

func activateTroll() -> void:
	GetTrolled.emit()

func activateWMP() -> void:
	unlockWMP.emit()

#func playSFX(sfx : AudioStream) -> void:
	#MusicManager.sfx_player.stream = sfx
	#MusicManager.sfx_player.play()

func closeApp(taskApp : String) -> void:
	CloseAppSignal.emit(taskApp)

# Records a visit to a blog entry, flips secret4 once all photoblogs are seen
func registerBlogVisit(pageName : String) -> void:
	if secret4 or not SECRET4_PAGES.has(pageName) or secret4Array.has(pageName):
		return
	secret4Array.append(pageName)
	print("Secret 4 progress: %d/%d" % [secret4Array.size(), SECRET4_PAGES.size()])
	if secret4Array.size() >= SECRET4_PAGES.size():
		secret4 = true
		print("SECRET 4 UNLOCKED")
		#MusicManager.sfx_player.play_SFX_from_library_poly("notify")
		secret4Unlocked.emit()

# Tracks wallpaper changes, flips secret5 once the rainbow sequence is applied in order
func registerWallpaper(wallpaper : Texture2D) -> void:
	if secret5 or wallpaper == null:
		return
	var wName : String = wallpaper.resource_path.get_file().get_basename()
	if SECRET5_SEQUENCE[secret5Progress].has(wName):
		secret5Progress += 1
	elif secret5Progress > 0 and SECRET5_SEQUENCE[secret5Progress - 1].has(wName):
		return
	elif SECRET5_SEQUENCE[0].has(wName):
		secret5Progress = 1 # Restart Sequence if wrong wallpaper
	else:
		secret5Progress = 0
	print("Secret 5 progress: %d/%d" % [secret5Progress, SECRET5_SEQUENCE.size()])
	if secret5Progress >= SECRET5_SEQUENCE.size():
		secret5 = true
		print("SECRET 5 UNLOCKED")
		secret5Unlocked.emit()

func allSecretsFound() -> bool:
	return secret1 and secret2 and secret3 and secret4 and secret5

# True if the secret flag is set
func isSecretUnlocked(secretName : String) -> bool:
	return bool(get(secretName)) if secretName in self else false

# Get Screensaver by Index
func getScreensaverScene(index : int = screensaverIndex) -> PackedScene:
	if index < 0 or index >= SCREENSAVERS.size():
		return null
	var scenePath : String = SCREENSAVERS[index].get("scene","")
	if scenePath.is_empty():
		return null
	return load(scenePath)

# Get Screensaver Defaults
func getScreensaverDefaults(index : int = screensaverIndex) -> Dictionary:
	var settingsArray : Array[Dictionary] = getScreensaverSettingsList(index)
	var ss_Defaults : Dictionary = {}
	for s in settingsArray:
		if s.get("type") == "group":
			for ss : Dictionary in s.get("settings"):
				var key : String = ss.get("key")
				var value : Variant = ss.get("default")
				ss_Defaults.set(key,value)
		else:
			var key : String = s.get("key")
			var value : Variant = s.get("default")
			ss_Defaults.set(key,value)
	# Speed + Resoulution
	ss_Defaults.set("speed", 1.0)
	ss_Defaults.set("resolution", 0)
	return ss_Defaults

func getScreensaverSettings(index : int = screensaverIndex) -> Dictionary:
	var settings := getScreensaverDefaults(index)
	var current : Dictionary = screensaverSettings.get(index,{})
	settings.merge(current,true)
	return settings

func setScreensaverSettings(index : int, values : Dictionary) -> void:
	var current : Dictionary = screensaverSettings.get(index,{})
	current.merge(values,true)
	screensaverSettings.set(index, current)

func getScreensaverResolutionCount() -> int:
	var native : float = float(get_window().size.y)
	var count : int = int(native/SCREENSAVER_BASE_HEIGHT)
	return maxi(count,1)

func applyScreensaverSettings(instance : Node, index : int = screensaverIndex) -> void:
	var current : Dictionary = getScreensaverSettings(index)
	for k in current:
		if k == "speed" or k == "resolution":
			continue
		instance.set(k, current[k])
	instance.set("speed_scale",current.get("speed"))
	
	var n : int = getScreensaverResolutionCount()
	var level : int = clampi(int(current.get("resolution")),0, n-1)
	instance.set("resolution_scale", level+1)
	if n > 1:
		instance.set("detail",level/float(n-1))
	else:
		instance.set("detail",0.0)

func getScreensaverSettingsList(index : int = screensaverIndex) -> Array[Dictionary]:
	if index < 0 or index >= SCREENSAVERS.size():
		return []
	var scriptPath : String = SCREENSAVERS[index].get("script","")
	if scriptPath.is_empty():
		return []
	var ss_Script : Script = load(scriptPath)
	var settingsArray : Array[Dictionary] = ss_Script.get_script_constant_map().get("SCREENSAVER_SETTINGS",[])
	return settingsArray
