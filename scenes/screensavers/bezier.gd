extends Control

# SETTINGS
const LOOP_SETTINGS : Dictionary = {"type" : "slider", "key" : "curves_per_loop",
	"label" : "Curves per Loop", "default" : 4, 
	"min" : 1, "max" : 10, "step" : 1}
const TRAIL_SETTINGS : Dictionary = {"type" : "slider", "key" : "trail_length", 
	"label" : "Trail Length", "default" : 40, 
	"min" : 10, "max" : 150, "step" : 10}
const FADE_SETTINGS : Dictionary = {"type" : "check", "key" : "fade_trail", 
	"label" : "Fade Trail", "default" : false}
const SHIFT_SETTINGS : Dictionary = {"type" : "check", "key" : "hue_shift", 
	"label" : "Hue Shift", "default" : false}
const VFX_GROUP : Dictionary = {"type": "group", "label": "VFX", "settings": [
		FADE_SETTINGS,
		SHIFT_SETTINGS,
		]}

const SCREENSAVER_SETTINGS : Array[Dictionary] = [
	LOOP_SETTINGS,
	TRAIL_SETTINGS,
	VFX_GROUP,
]

# CONSTANTS
const MIN_SPEED = 0.08
const MAX_SPEED = 0.25
const STEPS_PER_SECOND = 30
const STEP_TIME = 1.0/STEPS_PER_SECOND
const MAX_STEPS_PER_FRAME = 4
const SAMPLES = 16
const HUE_SPEED = 0.03

var control_pts : Array[Vector2]
var trails : Array[PackedVector2Array]
var pts_v : Array[Vector2]
var accum_t : float

# Cache
var cache : Array[PackedVector2Array]
var cache_size : Vector2
var cache_samples : int

# Colors
var current_hue : float
var color_array : Array[Color]

# External Parameters
@export var speed_scale : float = 1 :
	set(value):
		speed_scale = clampf(value, 0.5, 3)
@export var resolution_scale : float = 1 :
	set(value):
		resolution_scale = clampf(value,1, 6)
@export var detail : float = 0.0 # IGNORED, kept to avoid breaking other screensavers

# Options
@export var curves_per_loop : int = LOOP_SETTINGS.get("default") :
	set(value):
		curves_per_loop = clampi(value,LOOP_SETTINGS.get("min"),LOOP_SETTINGS.get("max"))
		if is_node_ready():
			restart()
@export var trail_length : int = TRAIL_SETTINGS.get("default") :
	set(value):
		trail_length = clampi(value, TRAIL_SETTINGS.get("min"), TRAIL_SETTINGS.get("max"))
@export var fade_trail : bool = FADE_SETTINGS.get("default")
@export var hue_shift : bool = SHIFT_SETTINGS.get("default")

# Dismiss Input
@export var dismiss_on_input : bool = false
signal dismissed
var is_dismissed : bool = false

# DEBUG
var hq_mode : bool = false

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	set_process(is_visible_in_tree())
	restart()

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	accum_t += delta * speed_scale
	var step_count : int = 0
	while accum_t >= STEP_TIME and step_count < MAX_STEPS_PER_FRAME:
		accum_t -= STEP_TIME
		_step()
		step_count+=1
		if step_count == MAX_STEPS_PER_FRAME:
			accum_t = 0
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)
	#draw_curve(control_pts)
	# Draw Curve + Echoes
	#for echo in trails:
		#draw_curve(echo)
	var samples : int = mini(int(SAMPLES * resolution_scale), 32)
	var width : float = -1.0
	if hq_mode:
		samples *= 2
		width = 2.0 / resolution_scale
	
	# CACHE INVALIDATION
	if cache_size != size or cache_samples != samples:
		cache.fill(PackedVector2Array())
		cache_size = size
		cache_samples = samples
	
	#var before := Time.get_ticks_usec()
	for i in trails.size():
		if cache[i].is_empty():
			cache[i] = build_curve(trails[i],samples)
		if fade_trail:
			var age : float = float((trails.size() - 1 - i)) / (trail_length - 1)
			draw_polyline(cache[i],color_array[i].darkened(age),width,hq_mode)
		else:
			draw_polyline(cache[i],color_array[i],width,hq_mode)
	#var after := Time.get_ticks_usec()
	#print(after-before)
	
func _step() -> void:
	for i in control_pts.size():
		var pos : Vector2 = control_pts[i]
		var vel : Vector2 = pts_v[i]
		pos += vel * STEP_TIME
		# BOUNCE
		if pos.x < 0:
			pos.x = 0
			vel.x *= -1
		elif pos.x > 1:
			pos.x = 1
			vel.x *= -1
		if pos.y < 0:
			pos.y = 0
			vel.y *= -1
		elif pos.y > 1:
			pos.y = 1
			vel.y *= -1
		control_pts[i] = pos
		pts_v[i] = vel

	# UPDATE HUE + ECHO ECHO
	if hue_shift:
		current_hue = wrapf(current_hue + HUE_SPEED * STEP_TIME, 0.0, 1.0)
	color_array.append(Color.from_hsv(current_hue,1,1))
	trails.append(PackedVector2Array(control_pts))
	cache.append(PackedVector2Array())
	while trails.size() > trail_length:
		color_array.pop_front()
		trails.pop_front()
		cache.pop_front()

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

# B(t) = u³·S + 3u²t·H1 + 3ut²·H2 + t³·E
func bezier_formula(t: float, s : Vector2, h1 : Vector2, h2 : Vector2, e : Vector2) -> Vector2:
	var u : float = (1 - t)
	var B : Vector2 = u*u*u*s + 3*u*u*t*h1 + 3*u*t*t*h2 + t*t*t*e
	return B

func rand_velocity() -> Vector2:
	var theta : float = randf_range(0, TAU)
	var direction : Vector2 = Vector2.from_angle(theta)
	var speed : float = randf_range(MIN_SPEED,MAX_SPEED)
	var velocity : Vector2 = direction * speed
	return velocity

func build_curve(echo : PackedVector2Array, samples : int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var cp_size : int = echo.size()
	for c in cp_size/2:
		var s : Vector2 = (echo[posmod(2 * c - 1, cp_size)] + echo[posmod(2 * c, cp_size)]) / 2 * size
		var h1 : Vector2 = echo[posmod(2 * c, cp_size)] * size
		var h2 : Vector2 = echo[posmod(2 * c + 1, cp_size)] * size
		var e : Vector2 = (echo[posmod(2 * c + 1, cp_size)] + echo[posmod(2 * c + 2, cp_size)]) / 2 * size
		for i in range(samples):
			var t: float = float(i) / samples
			var p: Vector2 = bezier_formula(t,s,h1,h2,e)
			pts.append(p)
	pts.append(pts[0])
	return pts

func restart() -> void:
	control_pts.clear()
	trails.clear()
	pts_v.clear()
	cache.clear()
	color_array.clear()
	accum_t = 0
	
	current_hue = randf()
	for c in 2 * curves_per_loop:
		control_pts.append(Vector2(randf_range(0,1),randf_range(0,1)))
		pts_v.append(rand_velocity())

	is_dismissed = false

func _on_visibility_changed() -> void:
	set_process(is_visible_in_tree())
	if is_visible_in_tree() and is_node_ready():
		restart()
