extends Control

const DENSITY_SETTINGS : Dictionary = {"type" : "slider", "key" : "numStars", "label" : "Density", "default" : 200, 
	"min" : 50, "max" : 1000, "step" : 50,"low": "Sparse", "high": "Dense"}
const STREAK_SETTINGS : Dictionary = {"type" : "check", "key" : "streaks", "label" : "Trails", "default" : false}
const TINT_SETTINGS : Dictionary = {"type" : "check", "key" : "tint", "label" : "Tinted", "default" : false}
const STYLE_GROUP : Dictionary = {"type": "group", "label": "Style", "settings": [
		STREAK_SETTINGS,
		TINT_SETTINGS,
		]}

const SCREENSAVER_SETTINGS : Array[Dictionary] = [
	DENSITY_SETTINGS,
	STYLE_GROUP,
]

var center : Vector2
#var star_pos : Vector3
var star_poss: Array[Vector3]
#var screen_pos : Vector2
var screen_poss : Array[Vector2]
#var s : float = 2.0
var maxS : float = 3.0
var minDepth : float = 0.05
var maxDepth : float = 4
#var square : Vector2 = Vector2(s,s)
var speed : float = 2
@export var numStars : int = DENSITY_SETTINGS.get("default") :
	set(value):
		var oldValue : int = numStars
		numStars = clampi(value, DENSITY_SETTINGS.get("min"), DENSITY_SETTINGS.get("max"))
		if is_node_ready():
			star_poss.resize(numStars)
			screen_poss.resize(numStars)
			tintColors.resize(numStars)
			for i in range(oldValue, numStars):
				setupStar(i,maxDepth)
		#print(value, " ", type_string(typeof(value)))

# External Parameters
@export var speed_scale : float = 1 :
	set(value):
		speed_scale = clampf(value, 0.5, 3)
@export var resolution_scale : float = 1 :
	set(value):
		resolution_scale = clampf(value,1, 6)
@export var detail : float = 0.0 # IGNORED, kept to avoid breaking other screensavers

# Optional Options
@export var streaks : bool = STREAK_SETTINGS.get("default")
var streakTime : float = 0.08
@export var tint : bool = TINT_SETTINGS.get("default")
var tintSaturation : float = 0.25
var tintColors : Array[Color]

# Dismiss Input
@export var dismiss_on_input : bool = false
signal dismissed
var is_dismissed : bool = false

# DEBUG
var hq_mode : bool = false

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	#star_pos = Vector3(0.3,0.2, 4)
	#star_poss.resize(numStars)
	#screen_poss.resize(numStars)
	#tintColors.resize(numStars)
	#for i in range(numStars):
		#star_poss[i] = randomStarPos(randf_range(minDepth,maxDepth))
		#tintColors[i] = Color.from_hsv(randf(), tintSaturation, 1)
	#is_dismissed = false
	set_process(is_visible_in_tree())
	restart()
	#set("numStars", 300.7)

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	center = size/2
	var index : int = 0
	#if star_pos.z <= 0.05:
		#star_pos.z = 4
	#else:
		#screen_pos = center - (square/2) + Vector2(star_pos.x,star_pos.y)/star_pos.z * size.y/2
		#star_pos.z -= speed * delta
	while index < numStars:
		star_poss[index].z -= speed * speed_scale * delta
		if star_poss[index].z <= minDepth:
			setupStar(index,maxDepth)
		var offset : Vector2 = calcProjectOffset(star_poss[index])
		if absf(offset.x) > (size.x/2 + maxS) or absf(offset.y) > (size.y/2 + maxS):
			setupStar(index,maxDepth)
			offset = calcProjectOffset(star_poss[index])
		screen_poss[index] = center + offset
		index+=1
	queue_redraw()

# Draw the Background and Stars
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)
	#draw_rect(Rect2(screen_pos,square), Color.GREEN)
	var index : int = 0
	for sp in screen_poss:
		var nearness : float = clampf((maxDepth - star_poss[index].z)/(maxDepth-minDepth), 0, 1)
		var rawS : float = 1 + (maxS-1) * pow(nearness,3)
		var s : float = maxf(roundf(rawS * resolution_scale) / resolution_scale,1)
		var opacity : float = clampf((1.5*nearness),0.15,1)
		var square : Vector2 = Vector2(s,s)
		var starColor : Color = Color(Color.WHITE,opacity)
		if tint:
			starColor = Color(tintColors[index],opacity)
		if streaks:
			var tailZ : float = minf(star_poss[index].z + speed * speed_scale * streakTime,maxDepth)
			var tailPos : Vector2 = calcProjectOffset(Vector3(star_poss[index].x, star_poss[index].y, tailZ)) + center
			var width : float = maxf(0.6 * s, 1)
			if not hq_mode:
				draw_line(tailPos, sp, starColor, width)
			else:
				draw_line(tailPos, sp, starColor, maxf(0.6 * rawS, 1),true)
		else:
			#draw_rect(Rect2((sp - (square/2)).round(),square), starColor)
			if not hq_mode:
				draw_rect(Rect2(round((sp - (square/2)) * resolution_scale) / resolution_scale,square), starColor)
			else:
				draw_circle(sp, rawS/2, starColor, true, -1.0, true)
		index+=1

func randomStarPos(z : float) -> Vector3:
	var aspectRatio : float = size.x / size.y
	var R : float = sqrt((aspectRatio * aspectRatio) + 1)
	var theta : float = randf_range(0,TAU)
	var r : float = R * sqrt(randf())
	var x : float = r * cos(theta)
	var y : float = r * sin(theta)
	return Vector3(x,y,z)

func calcProjectOffset(sp : Vector3) -> Vector2:
	var project : Vector2 = Vector2(sp.x,sp.y)/maxf(sp.z, minDepth) * size.y/2
	return project

func setupStar(i : int, z : float) -> void:
	star_poss[i] = randomStarPos(z)
	tintColors[i] = Color.from_hsv(randf(), tintSaturation, 1)

func _input(event: InputEvent) -> void:
	if OS.is_debug_build():
		if event.is_action_pressed("DEBUG_HQ"):
			hq_mode = not hq_mode
			#print("HQ MODE IS ", hq_mode)
	if dismiss_on_input and not is_dismissed:
		if event is InputEventMouseMotion:
			var motion : InputEventMouseMotion = event
			if motion.relative.is_zero_approx():
				return
		elif event.is_action("DEBUG_HQ"):
			return
		elif not event.is_pressed():
			return
		is_dismissed = true
		dismissed.emit()
		#print("DISMISSED")

func restart() -> void:
	star_poss.resize(numStars)
	screen_poss.resize(numStars)
	tintColors.resize(numStars)
	for i in range(numStars):
		setupStar(i,randf_range(minDepth,maxDepth))
	is_dismissed = false

func _on_visibility_changed() -> void:
	set_process(is_visible_in_tree())
	if is_visible_in_tree() and is_node_ready():
		restart()
