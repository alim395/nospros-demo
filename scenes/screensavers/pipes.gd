extends Control

# SETTINGS
const PIPE_LIMIT_SETTINGS : Dictionary = {"type" : "slider", "key" : "pipes_at_once", 
	"label" : "Pipes at Once", "default" : 1, 
	"min" : 1, "max" : 4, "step" : 1}
const FILL_LIMIT_SETTINGS : Dictionary = {"type" : "slider", "key" : "fill_limit", 
	"label" : "Fill Limit", "default" : 0.25, 
	"min" : 0.15, "max" : 0.40, "step" : 0.05,
	"low" : "Strict", "high" : "Generous"}

enum JOINT_TYPE { ELBOW, BALL, MIXED, CYCLE }
const JOINT_SETTINGS : Dictionary = {"type": "option", "key": "jointType",
	"label": "Joint Type", "default": JOINT_TYPE.ELBOW,
	"options": ["Elbow", "Ball", "Mixed", "Cycle"],
	"values": [JOINT_TYPE.ELBOW, JOINT_TYPE.BALL, JOINT_TYPE.MIXED, JOINT_TYPE.CYCLE]}

const JOINT_GROUP : Dictionary = {"type": "group", "label": "Joints", "settings": [
		JOINT_SETTINGS,
		]}

#const LIMIT_GROUP : Dictionary = {"type": "group", "label": "Pipe Limits", "settings": [
		#PIPE_LIMIT_SETTINGS,
		#FILL_LIMIT_SETTINGS,
		#]}
	
const SCREENSAVER_SETTINGS : Array[Dictionary] = [
	JOINT_GROUP,
	PIPE_LIMIT_SETTINGS,
	FILL_LIMIT_SETTINGS,
]

# CONSTANTS
const CELL_GRID = Vector3i(20,12,12)
#const CELL_GRID = Vector3i(6,6,6)
const NUM_CELLS = CELL_GRID.x * CELL_GRID.y * CELL_GRID.z
const MIN_RUN = 3
const STRAIGHT_CHANCE = 0.7
const DIRECTIONS = [Vector3i.UP, Vector3i.DOWN, Vector3i.LEFT, Vector3i.RIGHT, Vector3i.BACK, Vector3i.FORWARD]
#const PIPES_AT_ONCE = 1
var pipes_at_once = PIPE_LIMIT_SETTINGS.default
#const FILL_LIMIT = 0.25
var fill_limit = FILL_LIMIT_SETTINGS.default
const LENGTH_LIMIT = 150
const SMOOTH_FACTOR = 4

const COLOR_PALETTE = [Color.RED, Color.GREEN, Color.BLUE, Color.CYAN, Color.YELLOW, Color.MAGENTA, Color.ORANGE_RED, Color.WHITE]
var usedColors : Array[Color]

var jointType := JOINT_SETTINGS.default
var currentJoint : int
var jointCount : int = 0
#const CAMERA_DISTANCE = 30

#const MIN_SPEED = 0.04
#const MAX_SPEED = 0.25
const STEPS_PER_SECOND = 25
const STEP_TIME = 1.0/STEPS_PER_SECOND
const MAX_STEPS_PER_FRAME = 4

var accum_t : float

# OBJECTS
class Pipe:
	var pipeID : int
	var pipeList : Array[Vector3i]
	var heading : Vector3i
	var straightCount : int = 0
	var stopped : bool = false
	var color : Color

var pipes : Array[Pipe]

# External Parameters
@export var speed_scale : float = 1 :
	set(value):
		speed_scale = clampf(value, 0.5, 3)
@export var resolution_scale : float = 1 :
	set(value):
		resolution_scale = clampf(value,1, 6)
@export var detail : float = 0.0 # IGNORED, kept to avoid breaking other screensavers

# Members
#@onready var pipe : MeshInstance3D = $SubViewportContainer/SubViewport/MeshInstance3D
@onready var pipeMultiMesh : MultiMeshInstance3D = $SubViewportContainer/SubViewport/Pipes
@onready var ballMultiMesh : MultiMeshInstance3D = $SubViewportContainer/SubViewport/Balls
@onready var pipeRadius : float = pipeMultiMesh.multimesh.mesh.top_radius
@onready var ballRadius : float = ballMultiMesh.multimesh.mesh.radius
var visiblePipes : int = 0
var visibleBalls : int = 0
var taken : Dictionary[Vector3i, int]
var cornerIsBall : Dictionary[Vector3i, bool]
#var pipeList : Array[Vector3i]
#var heading : Vector3i
#var straightCount : int = 0

@onready var camera : Camera3D = $SubViewportContainer/SubViewport/Camera3D
@onready var subviewportcontainer : SubViewportContainer = $SubViewportContainer
@onready var subviewport : SubViewport = $SubViewportContainer/SubViewport

# Options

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
	pipeMultiMesh.multimesh.instance_count = NUM_CELLS
	ballMultiMesh.multimesh.instance_count = NUM_CELLS
	#print(getCorners())
	#for i in range(30):
		#grow()
	##print(pipeList)
	#draw_pipe()
	#print("PIPES : ",pipeMultiMesh.multimesh.visible_instance_count)
	#print("BALLS : ",ballMultiMesh.multimesh.visible_instance_count)
	#print("FIT DISTANCE : ",getFitDistance())

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	accum_t += delta * speed_scale
	var step_count : int = 0
	while accum_t >= STEP_TIME and step_count < MAX_STEPS_PER_FRAME:
		if float(taken.size()) / NUM_CELLS >= fill_limit:
			restart()
			return
		#var anyGrew : bool = false
		accum_t -= STEP_TIME 
		while count_active() < pipes_at_once:
			var sp : bool = start_pipe()
			if not sp:
				restart()
				return
		for p in pipes:
			if p.stopped:
				continue
			if not grow(p):
				#print("DONE")
				p.stopped = true
		step_count+=1
		if step_count == MAX_STEPS_PER_FRAME:
			accum_t = 0
	if step_count > 0:
		#var start : int = Time.get_ticks_usec()
		draw_all()
		#var took : int = Time.get_ticks_usec() - start
		#maxTook = maxi(maxTook,took)
		#print(maxTook)

func cell_to_world(cell_coord : Vector3i) -> Vector3:
	var middle : Vector3 = (Vector3(CELL_GRID) - Vector3.ONE) / 2.0
	var worldPos : Vector3 = Vector3(cell_coord) - middle
	return worldPos

func place_pipe(start_cell : Vector3i, d : Vector3, L : float, i : int, c : Color) -> void:
	var centre : Vector3 = cell_to_world(start_cell) + d * L / 2.0
	#pipe.position = centre
	#pipe.scale.y = L
	#print(centre)
	var helper : Vector3 = Vector3.UP
	if not is_zero_approx(d.y):
		helper = Vector3.RIGHT
	var xArrow : Vector3 = helper.cross(d).normalized()
	var yArrow : Vector3 = d * L
	var zArrow : Vector3 = xArrow.cross(d)
	var basis : Basis = Basis(xArrow,yArrow,zArrow)
	var t : Transform3D = Transform3D(basis,centre)
	pipeMultiMesh.multimesh.set_instance_transform(i,t)
	pipeMultiMesh.multimesh.set_instance_color(i,c)
	#pipeMultiMesh.multimesh.visible_instance_count +=1
	#print(pipe.basis.determinant())

func place_ball(start_cell : Vector3i, i : int, c : Color, s : float) -> void:
	var centre : Vector3 = cell_to_world(start_cell)
	var t : Transform3D = Transform3D(Basis.IDENTITY * s,centre)
	ballMultiMesh.multimesh.set_instance_transform(i,t)
	ballMultiMesh.multimesh.set_instance_color(i,c)
	#ballMultiMesh.multimesh.visible_instance_count +=1

func is_free(cell : Vector3i) -> bool:
	var x : int = cell.x
	var y : int = cell.y
	var z : int = cell.z
	# Check grid boundraries
	if x < 0 or x >= CELL_GRID.x or y < 0 or y >= CELL_GRID.y or z < 0 or z >= CELL_GRID.z:
		return false
	# Check if cell is empty
	if taken.has(cell):
		return false
	return true

func add_cell(cell : Vector3i, pipe : Pipe) -> void:
	pipe.pipeList.append(cell)
	taken[cell] = pipe.pipeID

func grow(pipe : Pipe) -> bool:
	if pipe.pipeList.size() == LENGTH_LIMIT + 1:
		return false
	var tip : Vector3i = pipe.pipeList[-1]
	var freeArray : Array[Vector3i]
	for d in DIRECTIONS:
		var result : Vector3i = tip + d
		if is_free(result):
			freeArray.append(result)
	if freeArray.is_empty():
		return false
	else:
		var straight : Vector3i = tip + pipe.heading
		if is_free(straight) and (pipe.straightCount < MIN_RUN or randf() < STRAIGHT_CHANCE):
			pipe.straightCount+=1
			add_cell(straight,pipe)
			return true
		else:
			var i : int = randi() % freeArray.size()
			var temp_heading : Vector3i = freeArray[i] - tip
			if temp_heading != pipe.heading:
				cornerIsBall[tip] = randf() < 0.5
				pipe.straightCount = 1
				pipe.heading = temp_heading
			else:
				pipe.straightCount+=1
			add_cell(freeArray[i],pipe)
			return true

func draw_all() -> void:
	visiblePipes = 0
	visibleBalls = 0
	for p in pipes:
		draw_pipe(p)
	pipeMultiMesh.multimesh.visible_instance_count = visiblePipes
	ballMultiMesh.multimesh.visible_instance_count = visibleBalls

func draw_pipe(pipe : Pipe) -> void:
	var startCell : Vector3i = pipe.pipeList[0]
	var past_d : Vector3i = Vector3i.ZERO
	var current_d : Vector3i = Vector3i.ZERO
	var lengthPipe : int = 0
	#place_ball(startCell,visibleBalls)
	#visibleBalls+=1
	for i in range(1,pipe.pipeList.size()):
		current_d = pipe.pipeList[i] - pipe.pipeList [i-1]
		if past_d == Vector3i.ZERO:
			past_d = current_d
		if past_d == current_d:
			lengthPipe+=1
		else:
			place_pipe(startCell,past_d, lengthPipe, visiblePipes, pipe.color)
			visiblePipes+=1
			place_ball(startCell,visibleBalls, pipe.color,getBallScale(pipe,startCell))
			visibleBalls+=1
			past_d = current_d
			startCell = pipe.pipeList[i-1]
			lengthPipe = 1
	#print(startCell, " ", past_d * lengthPipe)
	place_pipe(startCell,past_d, lengthPipe, visiblePipes, pipe.color)
	visiblePipes+=1
	place_ball(startCell,visibleBalls,pipe.color,getBallScale(pipe,startCell))
	visibleBalls+=1
	if pipe.stopped:
		place_ball(pipe.pipeList[-1],visibleBalls,pipe.color,1)
		visibleBalls+=1

func start_pipe() -> bool:
	var tries : int = 0
	while tries < 100:
		var start : Vector3i = Vector3i(randi() % CELL_GRID.x, randi() % CELL_GRID.y, randi() % CELL_GRID.z)
		if is_free(start):
			var newPipe : Pipe = Pipe.new()
			newPipe.pipeID = pipes.size()
			newPipe.color = randomColor()
			pipes.append(newPipe)
			add_cell(start,newPipe)
			return true
		tries += 1
	return false

func count_active() -> int:
	var count : int = 0
	for p in pipes:
		if not p.stopped:
			count+=1
	return count

func randomColor() -> Color:
	var c : Color = COLOR_PALETTE.pick_random()
	var last_c : Color
	while usedColors.has(c):
		if usedColors.size() == COLOR_PALETTE.size():
			last_c = usedColors[-1]
			usedColors.clear()
		c = COLOR_PALETTE.pick_random()
		while c == last_c:
			c = COLOR_PALETTE.pick_random()
	usedColors.append(c)
	return c 

func setCameraRandom() -> void:
	# Rotation
	var pitch : float = randf_range(15,25)
	if randf() < 0.5:
		pitch *= -1
	var yaw : float = randf_range(28,40)
	if randf() < 0.5:
		yaw *= -1
	camera.rotation_degrees.x = pitch
	camera.rotation_degrees.y = yaw
	setCameraPosition()

func setCameraPosition() -> void:
	# Position
	var camera_backward : Vector3 = camera.basis.z.normalized()
	camera.position = camera_backward * getFitDistance() * 1.04 # 4% Margin of Error

func getCorners() -> Array[Vector3]:
	var v : Vector3 = cell_to_world(CELL_GRID - Vector3i.ONE)
	var corners : Array[Vector3]
	for sx in [-1, 1]:
		for sy in [-1, 1]:
			for sz in [-1, 1]:
				var offset : Vector3 = Vector3(ballRadius, ballRadius, ballRadius)
				corners.append(Vector3((v.x + offset.x)* sx, (v.y + offset.y)* sy, (v.z + offset.z)* sz))
	return corners

func getFitDistance() -> float:
	var maxDistance : float = 0.0
	var tan_v : float = tan(deg_to_rad(camera.fov / 2))
	var tan_h : float = tan_v * (float(subviewport.size.x)/subviewport.size.y)
	for c in getCorners():
		var side : float = camera.basis.x.dot(c)
		var up : float = camera.basis.y.dot(c)
		var towards : float = camera.basis.z.dot(c)
		var w : float = towards + absf(side) / tan_h
		var h : float = towards + absf(up) / tan_v
		maxDistance = maxf(maxDistance,w)
		maxDistance = maxf(maxDistance,h)
	return maxDistance

func getBallScale(pipe : Pipe, cell : Vector3i) -> float:
	if cell == pipe.pipeList[0]:
		return 1.0
	if currentJoint == JOINT_TYPE.ELBOW:
		return pipeRadius/ballRadius
	if currentJoint == JOINT_TYPE.MIXED:
		if not cornerIsBall[cell]:
			return pipeRadius/ballRadius
	return 1.0

func _input(event: InputEvent) -> void:
	if OS.is_debug_build():
		if event.is_action_pressed("DEBUG_HQ"):
			hq_mode = not hq_mode
			applyHQ()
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
	taken.clear()
	cornerIsBall.clear()
	is_dismissed = false
	if not pipes.is_empty():
		pipes.clear()
	usedColors.clear()
	#pipeList.clear()
	#heading = DIRECTIONS[randi() % DIRECTIONS.size()]
	#straightCount = 0
	accum_t = 0
	pipeMultiMesh.multimesh.visible_instance_count = 0
	ballMultiMesh.multimesh.visible_instance_count = 0
	if jointType == JOINT_TYPE.CYCLE:
		currentJoint = jointCount
		jointCount = (jointCount + 1) % (JOINT_TYPE.size() - 1)
	else:
		currentJoint = jointType
	#for i in range(2):
		#start_pipe()
	setCameraRandom()
	start_pipe()

func _on_visibility_changed() -> void:
	set_process(is_visible_in_tree())
	if is_visible_in_tree() and is_node_ready():
		restart()

func _on_sub_viewport_size_changed() -> void:
	if is_visible_in_tree() and is_node_ready():
		setCameraPosition()

func applyResolution() -> void:
	subviewportcontainer.size = size * resolution_scale
	subviewportcontainer.scale = Vector2.ONE * (1.0 / resolution_scale)

func applyHQ() -> void:
	if hq_mode:
		subviewport.msaa_3d = Viewport.MSAA_4X
		pipeMultiMesh.multimesh.mesh.radial_segments = 48
		ballMultiMesh.multimesh.mesh.radial_segments = 48
		ballMultiMesh.multimesh.mesh.rings = 24
	else:
		subviewport.msaa_3d = Viewport.MSAA_DISABLED
		pipeMultiMesh.multimesh.mesh.radial_segments = 12
		ballMultiMesh.multimesh.mesh.radial_segments = 12
		ballMultiMesh.multimesh.mesh.rings = 6

func _on_resized() -> void:
	if is_visible_in_tree() and is_node_ready():
		applyResolution()
