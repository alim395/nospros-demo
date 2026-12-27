extends Control

# SETTINGS
const SHAPE_SETTINGS : Dictionary = {"type": "option", "key": "currentShape",
	"label": "Shape", "default": SHAPE_TYPE.CUBE,
	"options": ["Cube", "Tetrahedron", "Pyramids"],
	"values": [SHAPE_TYPE.CUBE, SHAPE_TYPE.TETRAHEDRON, SHAPE_TYPE.PYRAMIDS]}

const COLORING_SETTINGS : Dictionary = {"type": "option", "key": "currentMode",
	"label": "Coloring", "default": COLOR_MODE.PER_SIDE,
	"options": ["Per Side", "Checkerboard", "One Color"],
	"values": [COLOR_MODE.PER_SIDE, COLOR_MODE.CHECKERBOARD, COLOR_MODE.ONE_COLOR]}

const LOOK_GROUP : Dictionary = {"type": "group", "label": "Visual", "settings": [
		SHAPE_SETTINGS,
		COLORING_SETTINGS,
		SLANT_SETTINGS,
		SMOOTH_SETTINGS
		]}

const COMPLEXITY_SETTINGS : Dictionary = {"type" : "slider", "key" : "complexity", 
	"label" : "Complexity", "default" : 12, 
	"min" : 8, "max" : 16, "step" : 1}

#const COMPLEXITY_GROUP : Dictionary = {"type": "group", "label": "Complexity", "settings": [
		#COMPLEXITY_SETTINGS,
		#COMPLEXITY_SETTINGS
	#]}

const CYCLE_SETTINGS : Dictionary = {"type" : "check", "key" : "isCycle", 
	"label" : "Color Cycle", "default" : false}

const SLANT_SETTINGS : Dictionary = {"type" : "check", "key" : "isSlanted", 
	"label" : "Slanted", "default" : false}

#const VFX_GROUP : Dictionary = {"type": "group", "label": "Temporal", "settings": [
		#CYCLE_SETTINGS,
		#SLANT_SETTINGS,
		#]}

const SPIN_SETTINGS : Dictionary = {"type" : "check", "key" : "isSpin", 
	"label" : "Spin", "default" : true}

const BLOOM_SETTINGS : Dictionary = {"type" : "check", "key" : "isBloom", 
	"label" : "Bloom", "default" : true}

const MOTION_GROUP : Dictionary = {"type": "group", "label": "Motion FX", "settings": [
		SPIN_SETTINGS,
		BLOOM_SETTINGS,
		CYCLE_SETTINGS
		]}

const SMOOTH_SETTINGS : Dictionary = {"type" : "check", "key" : "isSmooth", 
	"label" : "Smooth", "default" : true}

const SCREENSAVER_SETTINGS : Array[Dictionary] = [
	LOOK_GROUP,
	COMPLEXITY_SETTINGS,
	MOTION_GROUP
]

# CONSTANTS
const FACES  : Dictionary[String,Array] = {
	"RIGHT"  : [Vector3.RIGHT, Vector3.UP, Vector3.BACK],
	"LEFT"   : [Vector3.LEFT, Vector3.BACK, Vector3.UP],
	"TOP"    : [Vector3.UP, Vector3.RIGHT, Vector3.FORWARD],
	"BOTTOM" : [Vector3.DOWN, Vector3.FORWARD, Vector3.RIGHT],
	"TOWARD" : [Vector3.MODEL_FRONT,Vector3.RIGHT, Vector3.UP],
	"AWAY"   : [Vector3.MODEL_REAR, Vector3.UP, Vector3.RIGHT]
}

const PYRAMID_FACES : Dictionary[String, Array] = {
	"TRF" : [Vector3.RIGHT, Vector3.UP, Vector3.MODEL_FRONT],
	"TLF" : [Vector3.MODEL_FRONT, Vector3.UP, Vector3.LEFT],
	"BRF" : [Vector3.MODEL_FRONT, Vector3.DOWN, Vector3.RIGHT],
	"BLF" : [Vector3.LEFT, Vector3.DOWN, Vector3.MODEL_FRONT],
	"TRB" : [Vector3.RIGHT, Vector3.MODEL_REAR, Vector3.UP],
	"TLB" : [Vector3.MODEL_REAR, Vector3.LEFT, Vector3.UP],
	"BRB" : [Vector3.MODEL_REAR, Vector3.RIGHT, Vector3.DOWN],
	"BLB" : [Vector3.LEFT, Vector3.MODEL_REAR, Vector3.DOWN],
}

const TETRA_CORNERS : Dictionary[String, Vector3] = {
	"A" : Vector3(1,1,1),
	"B" : Vector3(1,-1,-1),
	"C" : Vector3(-1,1,-1),
	"D" : Vector3(-1,-1,1)
}
const TETRA_FACES : Dictionary[String, Array] = {
	"one" : [TETRA_CORNERS["A"],TETRA_CORNERS["B"],TETRA_CORNERS["C"]],
	"two" : [TETRA_CORNERS["D"],TETRA_CORNERS["B"],TETRA_CORNERS["A"]],
	"thr" : [TETRA_CORNERS["A"],TETRA_CORNERS["C"],TETRA_CORNERS["D"]],
	"fou" : [TETRA_CORNERS["D"],TETRA_CORNERS["C"],TETRA_CORNERS["B"]]
}

const COLOR_PALETTE   = [Color.BLUE, Color.MAGENTA, Color.RED, Color.GREEN, Color.CYAN, Color.YELLOW, Color.ORANGE_RED, Color.PURPLE]
const CHECKER_PALETTE = [Color.GREEN, Color.CYAN, Color.YELLOW, Color.BLUE, Color.MAGENTA, Color.RED, Color.PURPLE, Color.ORANGE_RED]

const MORPH_MIN = -1.0
const MORPH_MAX = 5.0
const MORPH_PERIOD = 12.5

var cornerDistance : float
var faceDistance : float
var morphScale : float
var displayScale : float

var clock = 0.0

const SPIN_SPEED = 0.8
var axis : Vector3
const DRIFT_SPEED = 0.6
var velocity : Vector3

enum SHAPE_TYPE {CUBE, PYRAMIDS, TETRAHEDRON}
var currentShape : int = SHAPE_SETTINGS["default"]

enum COLOR_MODE {PER_SIDE, ONE_COLOR, CHECKERBOARD}
var currentMode : int = COLORING_SETTINGS["default"]
var isSlanted : bool = SLANT_SETTINGS["default"]
var isCycle : bool = CYCLE_SETTINGS["default"]
const CYCLE_SPEED = 0.04

var complexity : int = COMPLEXITY_SETTINGS["default"]
var smoothness : int = 1

var isSpin : bool = SPIN_SETTINGS["default"]
var isBloom : bool = BLOOM_SETTINGS["default"]
var isSmooth : bool = SMOOTH_SETTINGS["default"]

# External Parameters
@export var speed_scale : float = 1 :
	set(value):
		speed_scale = clampf(value, 0.5, 3)
@export var resolution_scale : float = 1 :
	set(value):
		resolution_scale = clampf(value,1, 6)
@export var detail : float = 0.0

# Members
@onready var camera : Camera3D = $SubViewportContainer/SubViewport/Camera3D
@onready var subviewportcontainer : SubViewportContainer = $SubViewportContainer
@onready var subviewport : SubViewport = $SubViewportContainer/SubViewport
@onready var meshInstance : MeshInstance3D = $SubViewportContainer/SubViewport/MeshInstance3D

# Dismiss Input
@export var dismiss_on_input : bool = false
signal dismissed
var is_dismissed : bool = false

# DEBUG
var hq_mode : bool = false
#var maxTook : int

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	set_process(is_visible_in_tree())
	applyResolution()
	restart()
	#currentShape = SHAPE_TYPE.CUBE
	#currentMode = COLOR_MODE.CHECKERBOARD
	#complexity = 16
	#isSmooth = true

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	clock += delta * speed_scale
	var m : float = getMorph()
	#var start : int = Time.get_ticks_usec()
	buildMesh(complexity * smoothness,m)
	#var took : int = Time.get_ticks_usec() - start
	#if took > maxTook:
		#maxTook = maxi(maxTook,took)
		#print(maxTook)
	if isSpin:
		meshInstance.rotate(axis,SPIN_SPEED * delta * speed_scale)
	meshInstance.position += velocity * DRIFT_SPEED * delta * speed_scale
	var R : float = getReach(m)
	var limits : Vector2 = getLimits(R)
	if absf(meshInstance.position.x) > limits.x:
		meshInstance.position.x = clampf(meshInstance.position.x, -limits.x, limits.x)
		if signf(velocity.x) == signf(meshInstance.position.x):
			velocity.x *= -1
	if absf(meshInstance.position.y) > limits.y:
		meshInstance.position.y = clampf(meshInstance.position.y, -limits.y, limits.y)
		if signf(velocity.y) == signf(meshInstance.position.y):
			velocity.y *= -1
	meshInstance.orthonormalize()
	#print(corner)
	#print(getMorph())
	

func _input(event: InputEvent) -> void:
	if OS.is_debug_build():
		if event.is_action_pressed("DEBUG_HQ"):
			hq_mode = not hq_mode
			applyHQ()
			#print("HQ is ", hq_mode)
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
	is_dismissed = false
	clock = (0 - MORPH_MIN) * MORPH_PERIOD/((MORPH_MAX - MORPH_MIN) * 2)
	axis = Vector3(randf_range(-1,1),randf_range(-1,1),randf_range(-1,1)).normalized()
	if axis.is_equal_approx(Vector3.ZERO):
		axis = Vector3.UP
	var theta = randf_range(0, TAU)
	velocity = Vector3(cos(theta), sin(theta), 0)
	meshInstance.position = Vector3.ZERO
	meshInstance.rotation = Vector3.ZERO

func _on_visibility_changed() -> void:
	set_process(is_visible_in_tree())
	if is_visible_in_tree() and is_node_ready():
		restart()

func getGridPoints(s : int, n : Vector3, u : Vector3, v : Vector3) -> PackedVector3Array:
	var gridPoints : PackedVector3Array
	for j in range(s + 1):
		var b : float = j*(2.0/s) - 1
		for i in range(s + 1):
			var a : float = i*(2.0/s) - 1
			gridPoints.append(n + a * u + b * v)
	return gridPoints

func getTriGridPoints(s : int, V0 : Vector3, V1 : Vector3, V2 : Vector3) -> PackedVector3Array:
	var gridPoints : PackedVector3Array
	for b in range(s+1):
		for a in range(s + 1 - b):
			gridPoints.append(V0 + (V1 - V0) / s * a + (V2 - V0) / s * b)
	return gridPoints

func getIndex(i : int, j: int, s : int) -> int:
	return j * (s + 1) + i 

func getTriIndices(s : int) -> PackedInt32Array:
	var triIndicies : PackedInt32Array
	for j in range(s):
		for i in range(s):
			var bottomLeft : int= getIndex(i,j,s)
			var bottomRight : int = getIndex(i+1,j,s)
			var topLeft : int = getIndex(i,j+1,s)
			var topRight : int = getIndex(i+1,j+1,s)
			triIndicies.append(bottomLeft)
			triIndicies.append(topLeft)
			triIndicies.append(topRight)
			triIndicies.append(bottomLeft)
			triIndicies.append(topRight)
			triIndicies.append(bottomRight)
	return triIndicies

func getTriFaceIndices(s : int) -> PackedInt32Array:
	var triFaceIndicies : PackedInt32Array
	var thisStart : int = 0
	for b in range(s):
		var nextStart : int = thisStart + s + 1 - b
		for a in range(s - b):
			var here : int = thisStart + a
			var right : int = thisStart + a + 1
			var above : int = nextStart + a
			var aboveRight : int = nextStart + a + 1
			triFaceIndicies.append(here)
			triFaceIndicies.append(above)
			triFaceIndicies.append(right)
			if a < (s - b - 1):
				triFaceIndicies.append(right)
				triFaceIndicies.append(above)
				triFaceIndicies.append(aboveRight)
		thisStart = nextStart
	return triFaceIndicies

func buildMesh(s : int, m : float) -> void:
	var triIndicies : PackedInt32Array
	var faces : Dictionary[String,Array]
	var checks : PackedInt32Array
	if currentShape == SHAPE_TYPE.CUBE:
		triIndicies = getTriIndices(s)
		faces = FACES
		checks = getSquareChecks(s)
		morphScale = 1
		displayScale = 1
		cornerDistance = sqrt(3)
		faceDistance = 1
	elif currentShape == SHAPE_TYPE.PYRAMIDS:
		triIndicies = getTriFaceIndices(s)
		faces = PYRAMID_FACES
		checks = getTriFaceChecks(s)
		morphScale = 1
		displayScale = 1
		cornerDistance = sqrt(3)
		faceDistance = 1
	elif currentShape == SHAPE_TYPE.TETRAHEDRON:
		triIndicies = getTriFaceIndices(s)
		faces = TETRA_FACES
		checks = getTriFaceChecks(s)
		morphScale = 0.85
		displayScale = sqrt(3.0) / 2.4
		cornerDistance = 2.4
		faceDistance = 0.8
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if not isSmooth:
		st.set_smooth_group(-1)
	var fCount : int = 0
	#for f in FACES:
		#var nuv : Array = FACES[f]
		#var gridPoints : PackedVector3Array = getGridPoints(s,nuv[0], nuv[1], nuv[2])
		#st.set_color(COLOR_PALETTE[fCount])
		#for t in triIndicies:
			#st.add_vertex(gridPoints[t].lerp(gridPoints[t].normalized(), m))
		#fCount+=1
	for f in faces:
		var corners : Array = faces[f]
		var gridPoints : PackedVector3Array
		if currentShape == SHAPE_TYPE.CUBE:
			gridPoints = getGridPoints(s,corners[0], corners[1], corners[2])
		elif currentShape == SHAPE_TYPE.PYRAMIDS:
			gridPoints = getTriGridPoints(s,corners[0] * sqrt(3), corners[1] * sqrt(3), corners[2] * sqrt(3))
		elif currentShape == SHAPE_TYPE.TETRAHEDRON:
			gridPoints = getTriGridPoints(s,corners[0] * sqrt(3) * 0.8, corners[1] * sqrt(3) * 0.8, corners[2] * sqrt(3) * 0.8)
		
		var faceColor : Color = cycleColor(COLOR_PALETTE[fCount])
		var checkColor : Color = cycleColor(CHECKER_PALETTE[fCount])
		if currentMode == COLOR_MODE.PER_SIDE or currentMode == COLOR_MODE.CHECKERBOARD:
			st.set_color(faceColor)
		elif currentMode == COLOR_MODE.ONE_COLOR:
			st.set_color(Color.WHITE)
		for p in range(triIndicies.size()):
			var t : int = triIndicies[p]
			if currentMode == COLOR_MODE.CHECKERBOARD:
				var tNumber : int = p / 3
				var cNumber : int = checks[tNumber]
				if cNumber == 0:
					st.set_color(faceColor)
				else:
					st.set_color(checkColor)
			st.add_vertex(gridPoints[t].lerp(gridPoints[t].normalized(), m * morphScale)*displayScale)
		fCount+=1
	st.generate_normals()
	meshInstance.mesh = st.commit()

func getSquareChecks(s : int) -> PackedInt32Array:
	var squareChecks : PackedInt32Array
	for j in range(s):
		for i in range(s):
			if isSlanted:
				squareChecks.append(posmod(floori(float(j - i) / smoothness), 2))
				squareChecks.append(posmod(floori(float(j - i - 1) / smoothness), 2))
			else:
				squareChecks.append((i / smoothness + j / smoothness) % 2)
				squareChecks.append((i / smoothness + j / smoothness) % 2)
	return squareChecks

func getTriFaceChecks(s : int) -> PackedInt32Array:
	var triFaceChecks : PackedInt32Array
	#var thisStart : int = 0
	for b in range(s):
		for a in range(s - b):
			var sum : int = a % smoothness + b % smoothness
			if isSlanted:
				triFaceChecks.append((b/smoothness) % 2)
			else:
				if sum < smoothness:
					triFaceChecks.append(0)
				else:
					triFaceChecks.append(1)
			if a < (s - b - 1):
				if isSlanted:
					triFaceChecks.append((b/smoothness) % 2)
				else:
					if sum < (smoothness - 1):
						triFaceChecks.append(0)
					else:
						triFaceChecks.append(1)
	return triFaceChecks

func getMorph() -> float:
	if not isBloom:
		return 0
	var phase : float = wrapf(clock/MORPH_PERIOD,0.0,1.0)
	var swing : float = 0.0
	if phase < 0.5:
		swing = phase * 2
	else:
		swing = 2 * (1 - phase)
	return lerpf(MORPH_MIN,MORPH_MAX,swing)

func getLimits(R : float) -> Vector2:
	var limits : Vector2
	var cameraZ : float = camera.position.z
	#var R : float = 2.46 # For Cube
	var camDistance : float = cameraZ - R
	var tan_v : float = tan(deg_to_rad(camera.fov / 2)) * camDistance
	var tan_h : float = tan_v * size.x/size.y
	limits = Vector2(maxf(tan_h-R,0), maxf(tan_v-R,0))
	return limits

func getReach(m : float) -> float:
	var corner : float = absf(lerpf(cornerDistance, 1.0, m * morphScale) * displayScale)
	var face : float = absf(lerpf(faceDistance, 1.0, m * morphScale) * displayScale)
	return maxf(corner, face) * 1.05 # Margin of Error

func cycleColor(paint : Color) -> Color:
	if isCycle:
		paint.h = wrapf(paint.h + clock * CYCLE_SPEED,0,1)
	return paint

func applyResolution() -> void:
	subviewportcontainer.size = size * resolution_scale
	subviewportcontainer.scale = Vector2.ONE * (1.0 / resolution_scale)

func _on_resized() -> void:
	if is_visible_in_tree() and is_node_ready():
		applyResolution()

func applyHQ() -> void:
	if hq_mode:
		subviewport.msaa_3d = Viewport.MSAA_4X
		smoothness = 2
	else:
		subviewport.msaa_3d = Viewport.MSAA_DISABLED
		smoothness = 1
