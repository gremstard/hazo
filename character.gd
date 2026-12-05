extends CharacterBody3D
@onready var camFPS = $cnt/Armature/GeneralSkeleton/BoneAttachment3D/Camera3D
@onready var body: CharacterBody3D = self
@onready var camTPS = $cnt/Armature/GeneralSkeleton/BoneAttachment3D/cam2
@onready var anim: AnimationPlayer = $cnt/AnimationPlayer
var speed = 2.25
var jogSpeed = 4
var runSpeed = 7
var sprintSpeed = 10
var walkSpeed = 2.25
var oldSpeed = speed
var speedLvl = "walk"
var jumpHeight = 8
var firstJump = 1
var vel = Vector3(0, 0, 0)
var absMV = Vector3(0, 0, 0)
var gravity = -24
var gravFactor = 1.1
var spaceHold = 0
var pitch = 0
var mouseLocked = true
var mousePos = Vector2(0, 0)
var temp = Vector2(0, 0)
var mouseVelX = 0.0
var mouseVelY = 0.0
var mouseSensitivity = 0.6
var direction = Vector3(0, 0, 0)
var holdTimer = 0

func justPress(intut: String):
	if(Input.is_action_just_pressed(intut)):
		return(true)
	else: return(false)

func booltobit(booly):
	if (booly == true): return 1
	elif (booly == false): return 0
	else: return 0

func looking():
	if(Input.is_action_pressed("keyR")):
		camTPS.make_current()
	else:
		camFPS.make_current()
	mouseVelX = mousePos.x - temp.x
	mouseVelY = mousePos.y - temp.y
	if(Input.is_action_just_pressed("keyEsc")):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		mouseLocked = false
	if(Input.is_action_just_pressed("leftC")):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		mouseLocked = true
	body.rotation_degrees.y -= mouseVelX * mouseSensitivity
	pitch = pitch - mouseVelY * mouseSensitivity
	pitch = clamp(pitch, -89.9, 89.9)

func movement(delta: float) -> void:
	absMV.z = booltobit(Input.is_action_pressed("sKey")) - booltobit(Input.is_action_pressed("wKey"))
	absMV.x = booltobit(Input.is_action_pressed("dKey")) - booltobit(Input.is_action_pressed("aKey"))
	if(Input.is_action_pressed("keyShift")):
		speed = jogSpeed
		speedLvl = "jog"
	else:
		speed = walkSpeed
		speedLvl = "walk"
	if(is_on_floor()):
		vel.y = 0
	if(Input.is_action_pressed("spaceKey")):
		spaceHold += 1
		if(firstJump == 1):
			if(is_on_floor() && !justPress("spaceKey")):
				firstJump = 0
	else:
		firstJump = 1
		spaceHold = 0
	jumpHeight = 10
	if((absMV.z != 0) or (absMV.x != 0)):
		jumpHeight = 8
		if(speedLvl == "jog"):
			jumpHeight = 6
	if(firstJump == 0):
		if(speedLvl == "walk"):
			if(jumpHeight == 10):
				jumpHeight = 8
			if((absMV.z != 0) or (absMV.x != 0)):
				jumpHeight = 5
				speedLvl = "run"
				speed = runSpeed
		if(speedLvl == "jog"):
			speedLvl = "sprint"
			speed = sprintSpeed
			jumpHeight = 3
	if(Input.is_action_pressed("spaceKey")):
		if(body.is_on_floor()): 
			vel.y = jumpHeight
	vel.x = absMV.x * speed
	vel.z = absMV.z * speed
	vel.y += gravity * delta

func animations():
	if(((absMV.z != 0) or (absMV.x != 0))):
		if(speedLvl == "walk"):
			if(anim.current_animation != "UAL1_Standard/Walk"): anim.play("UAL1_Standard/Walk", 0.2)
		if(speedLvl == "jog"):
			if(anim.current_animation != "UAL1_Standard/Jog_Fwd"): anim.play("UAL1_Standard/Jog_Fwd", 0.2)
		elif(speedLvl == "run"):
			if(anim.current_animation != "UAL1_Standard/Jog_Fwd"): anim.play("UAL1_Standard/Jog_Fwd", 0.2)
		elif(speedLvl == "sprint"):
			if(anim.current_animation != "UAL1_Standard/Sprint"): anim.play("UAL1_Standard/Sprint", 0.2)
		if(!is_on_floor()):
			if(speedLvl == "walk"):
				if(anim.current_animation != "UAL1_Standard/Jump"): anim.play("UAL1_Standard/Jump", 0.2)
	else:
		if(!is_on_floor()):
			if(anim.current_animation != "UAL1_Standard/Jump"): anim.play("UAL1_Standard/Jump", 0.2)
		elif(anim.current_animation != "UAL1_Standard/Idle"): anim.play("UAL1_Standard/Idle", 0.2)
func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		mousePos += event.relative

func _ready() -> void:
	mousePos = get_viewport().get_visible_rect().size / 2.0

func _physics_process(delta: float) -> void:
	if(mouseLocked == true): Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	movement(delta)
	direction = (body.transform.basis * Vector3(vel.x, 0, vel.z)).normalized()
	body.velocity.x = speed * direction.x
	body.velocity.z = speed * direction.z
	body.velocity.y = vel.y
	looking()
	animations()
	body.move_and_slide()
	temp = mousePos
	
func _process(_delta: float) -> void:
	pass
