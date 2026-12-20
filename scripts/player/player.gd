class_name HazoPlayer
extends CharacterBody3D

const UAL1 := "res://assets/UniversalAnimationLibrary/1/UAL1_Standard.glb"
const UAL2 := "res://assets/UniversalAnimationLibrary/2/UAL2_Standard.glb"
const KI := "res://assets/packs/kevin-iglesias/ki_human.res"

enum State { GROUNDED, AIRBORNE, SLIDING, ROLLING, MANTLING, SWIMMING }
enum Gear { CROUCH, WALK, JOG, RUN, SPRINT, CRAWL }

@export var config: MovementConfig

@export_group("Node wiring")
@export var body_collider: CollisionShape3D
@export var animation_tree: AnimationTree
@export var character_root: Node3D
@export var camera: Camera3D
@export var third_person_arm: SpringArm3D
@export var third_person_camera: Camera3D

signal state_changed(from: State, to: State)
signal gear_changed(from: Gear, to: Gear)

@export var net_position: Vector3 = Vector3.ZERO
@export var net_state: int = State.AIRBORNE
@export var net_gear: int = Gear.WALK
@export var net_yaw: float = 0.0
@export var net_pitch: float = 0.0
@export var net_protect_for: float = 0.0
@export var net_speed: float = 0.0
@export var net_crouching: bool = false
@export var net_crawling: bool = false
@export var net_health: float = 100.0
@export var net_food: float = 100.0
@export var net_water: float = 100.0
@export var net_stamina: float = 100.0
@export var net_status: int = 0
@export var net_death_cause: String = ""
@export var net_death_spot: Vector3 = Vector3.ZERO
@export var net_held: String = ""
@export var net_air: float = 100.0
@export var net_guard: bool = false
@export var net_embedded: Array = []

@export var survival: SurvivalConfig
var vitals: HazoVitals
var inventory := HazoInventory.new()
var held_slot := 0
var held: HazoHeld
var guarding := false
var guard_since := 0.0
var reverse_at := -100.0
var _guard_locked_until := 0.0
var _kick := Vector2.ZERO
var _stuck_until := 0.0
var _embedded_node: Node3D
var _embedded_drawn: Array = []

var state: State = State.AIRBORNE
var gear: Gear = Gear.WALK

var owner_peer: int = 1
var _remote_input := {"move": Vector2.ZERO, "buttons": 0, "yaw": 0.0, "pitch": 0.0}
const RECONCILE_SNAP := 2.5
const RECONCILE_RATE := 12.0

var head_camera: HeadCameraModifier
var head_attachment: BoneAttachment3D
var skeleton: Skeleton3D

var _yaw: float = 0.0
var _pitch: float = 0.0
var _nameplate: Label3D
var _third_person: bool = false
var hurt: HazoHurtFlash

func is_third_person() -> bool:
	return _third_person
var dev_fly := false
const FLY_SPEED := 14.0
const FLY_FAST := 3.5

var _move_input: Vector2 = Vector2.ZERO
var _has_move: bool = false
var _jump_held: bool = false
var _jump_pressed: bool = false
var _gear_mod: bool = false
var _crouch_pressed: bool = false
var _crouch_toggled: bool = false
var _roll_pressed: bool = false
var _crouch_was_held: bool = false
var _toggle_was_held: bool = false
var _roll_was_held: bool = false
var _crouch_buffer: float = 0.0
var _roll_buffer: float = 0.0
var _prev_speed: float = 0.0

var _gear_engaged: bool = false
var _gear_arming: bool = false

var _coyote: float = 0.0
var _jump_buffer: float = 0.0
var _slide_time: float = 0.0
var _slide_cooldown: float = 0.0
var _roll_time: float = 0.0
var _roll_cooldown: float = 0.0
var _mantle_cooldown: float = 0.0
var _land_anim: float = 0.0
var _airtime: float = 0.0
var _anim_air: float = 0.0

var _crouching: bool = false
var _current_height: float = 1.8
var _target_height: float = 1.8
var _eye_height: float = 1.62

var _mantle_from: Vector3
var _mantle_to: Vector3
var _mantle_t: float = 0.0
var _mantle_duration: float = 0.55

var _capsule: CapsuleShape3D
var _playback: AnimationNodeStateMachinePlayback
var _anim_state: StringName = &""

func _enter_tree() -> void:
	owner_peer = str(name).to_int()
	set_multiplayer_authority(1)

func is_local() -> bool:
	return owner_peer == multiplayer.get_unique_id()

func is_server() -> bool:
	return multiplayer.is_server()

func _ready() -> void:
	hurt = HazoHurtFlash.new()
	hurt.player = self
	add_child(hurt)
	if config == null:
		config = MovementConfig.new()
	if survival == null:
		survival = SurvivalConfig.new()
	if is_server():
		vitals = HazoVitals.new(self, survival)
		vitals.impact_damage = HazoWorldFile.active().fall_damage
	if body_collider != null and body_collider.shape is CapsuleShape3D:
		body_collider.shape = body_collider.shape.duplicate()
		_capsule = body_collider.shape as CapsuleShape3D
	_current_height = config.stand_height
	_target_height = config.stand_height
	_eye_height = config.eye_height_stand
	_yaw = rotation.y

	if animation_tree != null:
		_ensure_animation_libraries()
		_ensure_swim_state()
		_ensure_directional_move()
		animation_tree.active = true
		_playback = animation_tree.get("parameters/playback")

	_build_head_rig()
	_toon_character()
	held = HazoHeld.new()
	held.name = "Held"
	held.player = self
	add_child(held)
	var steps := HazoFootsteps.new()
	steps.name = "Footsteps"
	add_child(steps)

	set_process_input(is_local())
	set_process_unhandled_input(is_local())
	if is_local():
		_set_view(false)
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		if camera != null:
			camera.current = false
		if third_person_camera != null:
			third_person_camera.current = false
	_build_nameplate()
	Net.area_said.connect(func(peer: int, text: String):
		if peer == owner_peer:
			show_said(text))

func _build_nameplate() -> void:
	if is_local():
		return
	_nameplate = Label3D.new()
	_nameplate.name = "Nameplate"
	_nameplate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_nameplate.fixed_size = true
	_nameplate.pixel_size = 0.0012
	_nameplate.font_size = 64
	_nameplate.outline_size = 18
	_nameplate.modulate = Color(1, 1, 1, 0.95)
	_nameplate.outline_modulate = Color(0, 0, 0, 0.85)
	_nameplate.position = Vector3(0, config.stand_height + 0.35, 0)
	_nameplate.visibility_range_end = NAME_SEEN
	_nameplate.visibility_range_end_margin = 2.0
	_nameplate.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	add_child(_nameplate)
	_refresh_nameplate()
	Net.roster_changed.connect(_refresh_nameplate)

const NAME_SEEN := 14.0
const SAID_PX := 0.0011
const SAID_FONT := 30
const SAID_WIDTH := 520.0
var _said: Sprite3D
var _said_vp: SubViewport
var said_text := ""

func show_said(text: String) -> void:
	said_text = text
	if DisplayServer.get_name() == "headless":
		return
	_clear_said()
	var font := UiKit.font()
	var tsize := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, SAID_WIDTH,
			SAID_FONT, -1, TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND)
	var pad := Vector2(36, 20)
	_said_vp = SubViewport.new()
	_said_vp.transparent_bg = true
	_said_vp.disable_3d = true
	_said_vp.size = Vector2i(ceili(tsize.x + pad.x), ceili(tsize.y + pad.y))
	_said_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel",
			UiKit.box(Color(0.06, 0.06, 0.08, 0.8), Color(1, 1, 1, 0.18), 2, 0, 0))
	panel.size = Vector2(_said_vp.size)
	_said_vp.add_child(panel)
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", SAID_FONT)
	l.add_theme_color_override("font_color", Color(1, 1, 1))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = pad * 0.5
	l.size = Vector2(tsize.x + 1.0, tsize.y)
	_said_vp.add_child(l)
	add_child(_said_vp)
	_said = Sprite3D.new()
	_said.name = "Said"
	_said.texture = _said_vp.get_texture()
	_said.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_said.fixed_size = true
	_said.pixel_size = SAID_PX
	_said.offset = Vector2(0, _said_vp.size.y * 0.5 + (12.0 if is_local() else 78.0))
	_said.position = Vector3(0, config.stand_height + 0.35, 0)
	_said.visibility_range_end = Net.AREA_HEARD
	_said.visible = not is_local() or _third_person
	add_child(_said)
	var t := create_tween()
	t.tween_interval(minf(4.0 + text.length() * 0.07, 14.0))
	t.tween_property(_said, "modulate:a", 0.0, 0.6)
	t.tween_callback(_clear_said)

func _clear_said() -> void:
	if _said != null and is_instance_valid(_said):
		_said.queue_free()
	if _said_vp != null and is_instance_valid(_said_vp):
		_said_vp.queue_free()
	_said = null
	_said_vp = null

func _refresh_nameplate() -> void:
	if _nameplate == null or not is_instance_valid(_nameplate):
		return
	_nameplate.text = Net.display_name(owner_peer)

const _PackImport := preload("res://scripts/world/pack_import.gd")

func _toon_character() -> void:
	if character_root != null:
		toon_model(character_root)

static var _smoothed := {}

static func toon_model(root: Node, across := false) -> void:
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			continue
		var key := mi.mesh.get_instance_id()
		if not _smoothed.has(key):
			_smoothed[key] = _PackImport.smooth_normals(mi.mesh, 180.0, across)
		mi.mesh = _smoothed[key]
		for s in mi.mesh.get_surface_count():
			var src := mi.get_active_material(s)
			if not (src is StandardMaterial3D):
				continue
			var sm := src as StandardMaterial3D
			var toon := _PackImport.toon_material(sm.albedo_color, sm.albedo_texture,
					sm.vertex_color_use_as_albedo,
					sm.cull_mode == BaseMaterial3D.CULL_DISABLED)
			_PackImport.outline(toon, true)
			mi.set_surface_override_material(s, toon)

func _build_head_shadow() -> StringName:
	var head := skeleton.find_bone(&"Head")
	if head < 0:
		return &""
	const NAME := &"HeadShadow"
	var shadow := skeleton.add_bone(NAME)
	skeleton.set_bone_parent(shadow, skeleton.get_bone_parent(head))
	skeleton.set_bone_rest(shadow, skeleton.get_bone_rest(head))
	skeleton.reset_bone_pose(shadow)
	var under_head := {head: true}
	for i in skeleton.get_bone_count():
		var p := skeleton.get_bone_parent(i)
		while p >= 0:
			if p == head:
				under_head[i] = true
				break
			p = skeleton.get_bone_parent(p)
	for mi in skeleton.find_children("*", "MeshInstance3D", false, false):
		var body_mesh := mi as MeshInstance3D
		if body_mesh.skin == null:
			continue
		var skin: Skin = body_mesh.skin.duplicate()
		var head_bind := Transform3D()
		for b in skin.get_bind_count():
			if _bind_bone(skin, b) == head:
				head_bind = skin.get_bind_pose(b)
		for b in skin.get_bind_count():
			if under_head.has(_bind_bone(skin, b)):
				skin.set_bind_bone(b, shadow)
				if skin.get_bind_name(b) != &"":
					skin.set_bind_name(b, NAME)
				skin.set_bind_pose(b, head_bind)
		var twin := MeshInstance3D.new()
		twin.name = body_mesh.name + "Shadow"
		twin.mesh = body_mesh.mesh
		twin.skin = skin
		twin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		twin.transform = body_mesh.transform
		skeleton.add_child(twin)
		twin.skeleton = twin.get_path_to(skeleton)
		body_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return NAME

func _bind_bone(skin: Skin, b: int) -> int:
	var n := skin.get_bind_name(b)
	return skeleton.find_bone(n) if n != &"" else skin.get_bind_bone(b)

func _build_head_rig() -> void:
	if character_root == null:
		return
	var found: Array[Node] = character_root.find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		push_error("HazoPlayer: no Skeleton3D under %s." % character_root.name)
		return
	skeleton = found[0] as Skeleton3D
	fix_motion_scale(skeleton)

	head_attachment = BoneAttachment3D.new()
	head_attachment.name = "HeadAttachment"
	head_attachment.bone_name = "Head"
	skeleton.add_child(head_attachment)

	head_camera = HeadCameraModifier.new()
	head_camera.name = "HeadCameraModifier"
	head_camera.camera = camera if is_local() else null
	head_camera.head_attachment = head_attachment
	head_camera.body = self
	head_camera.movement_tfps = GameSettings.movement_tfps
	head_camera.rotation_tfps = GameSettings.rotation_tfps
	head_camera.eye_offset = config.eye_offset
	head_camera.hide_head = is_local()
	if is_local():
		head_camera.shadow_bone_name = _build_head_shadow()
	skeleton.add_child(head_camera)

	if is_local():
		GameSettings.changed.connect(_on_setting_changed)

func _on_setting_changed(section: StringName, key: StringName, value: Variant) -> void:
	if section != &"controls" or head_camera == null:
		return
	match key:
		&"movement_tfps":
			head_camera.movement_tfps = float(value)
		&"rotation_tfps":
			head_camera.rotation_tfps = float(value)

static func fix_motion_scale(skeleton: Skeleton3D) -> void:
	var hips := skeleton.find_bone(&"Hips")
	if hips < 0:
		return
	var hips_y: float = skeleton.get_bone_global_rest(hips).origin.y
	var lowest := INF
	for i in skeleton.get_bone_count():
		lowest = minf(lowest, skeleton.get_bone_global_rest(i).origin.y)
	if is_inf(lowest):
		return
	var hip_height: float = hips_y - lowest
	if hip_height > 0.01:
		skeleton.motion_scale = hip_height

func _ensure_animation_libraries() -> void:
	var anim := animation_tree.get_node_or_null(animation_tree.anim_player) as AnimationPlayer
	if anim == null:
		push_error("HazoPlayer: AnimationTree.anim_player does not point at an AnimationPlayer.")
		return
	for entry in [["ual1", UAL1], ["ual2", UAL2], ["ki", KI]]:
		var lib_name := StringName(entry[0])
		if anim.has_animation_library(lib_name):
			continue
		var lib: AnimationLibrary = load(entry[1])
		if lib != null:
			anim.add_animation_library(lib_name, lib)

func _ensure_swim_state() -> void:
	var sm := animation_tree.tree_root as AnimationNodeStateMachine
	if sm == null or sm.has_node(&"Swim"):
		return
	var blend := AnimationNodeBlendSpace1D.new()
	blend.min_space = 0.0
	blend.max_space = SWIM_FAST
	for pt in [[&"ual1/Swim_Idle", 0.0], [&"ual1/Swim_Fwd", SWIM_SPEED]]:
		var a := AnimationNodeAnimation.new()
		a.animation = pt[0]
		blend.add_blend_point(a, pt[1], -1, StringName(str(pt[0]).get_file()))
	var others: Array[StringName] = []
	for n in sm.get_node_list():
		if n != &"Start" and n != &"End":
			others.append(n)
	sm.add_node(&"Swim", blend, Vector2(600, 400))
	for n in others:
		for pair in [[n, &"Swim"], [&"Swim", n]]:
			var t := AnimationNodeStateMachineTransition.new()
			t.xfade_time = 0.3
			t.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_ENABLED
			sm.add_transition(pair[0], pair[1], t)

const MOVE_RINGS := [
	[2.25, &"ual1/Walk", &"ki/walk_"],
	[4.0, &"ual1/Jog_Fwd", &"ki/run_"],
	[10.0, &"ual1/Sprint", &"ki/sprint_"],
]

func _ensure_directional_move() -> void:
	var sm := animation_tree.tree_root as AnimationNodeStateMachine
	if sm == null:
		return
	if sm.get_node(&"Move") is AnimationNodeBlendSpace2D:
		_move_2d = true
		return
	var anim := animation_tree.get_node_or_null(animation_tree.anim_player) as AnimationPlayer
	if anim == null or not anim.has_animation_library(&"ki"):
		return
	var blend := AnimationNodeBlendSpace2D.new()
	var reach: float = MOVE_RINGS[-1][0] + 1.0
	blend.min_space = Vector2(-reach, -reach)
	blend.max_space = Vector2(reach, reach)
	blend.sync_mode = AnimationNodeBlendSpace2D.SYNC_MODE_CYCLIC_MUTABLE
	var point := func(clip: StringName, at: Vector2) -> void:
		if not anim.has_animation(clip):
			push_warning("HazoPlayer: no %s for the Move blend." % clip)
			return
		var a := AnimationNodeAnimation.new()
		a.animation = clip
		blend.add_blend_point(a, at, -1, StringName("%s@%d" % [str(clip).get_file(), roundi(at.length())]))
	point.call(&"ual1/Idle", Vector2.ZERO)
	var dirs := {"l": Vector2(-1, 0), "r": Vector2(1, 0), "fl": Vector2(-1, 1),
			"fr": Vector2(1, 1), "b": Vector2(0, -1), "bl": Vector2(-1, -1), "br": Vector2(1, -1)}
	for ring in MOVE_RINGS:
		var r: float = ring[0]
		point.call(ring[1], Vector2(0, r))
		for d in dirs:
			var clip := StringName(str(ring[2]) + d)
			if not anim.has_animation(clip):
				clip = StringName("ki/run_" + d)
			point.call(clip, (dirs[d] as Vector2).normalized() * r)
	sm.replace_node(&"Move", blend)
	_move_2d = true

func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var m := (event as InputEventMouseMotion).screen_relative
		var sens: float = GameSettings.mouse_sensitivity
		_yaw -= deg_to_rad(m.x * sens)
		var dy: float = m.y * sens
		_pitch += dy if GameSettings.invert_y else -dy
		_pitch = clampf(_pitch, -config.pitch_limit_degrees, config.pitch_limit_degrees)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed \
			and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED \
			and (event as InputEventMouseButton).button_index in CAPTURE_BUTTONS:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()

const CAPTURE_BUTTONS := [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]

func _set_view(third: bool) -> void:
	_third_person = third
	if not is_local() or camera == null or third_person_camera == null:
		return
	if third:
		third_person_camera.make_current()
	else:
		camera.make_current()
	if head_camera != null:
		head_camera.hide_head = not third
	if _said != null and is_instance_valid(_said):
		_said.visible = third

const BTN_JUMP := 1
const BTN_GEAR := 2
const BTN_CROUCH := 4
const BTN_TOGGLE := 8
const BTN_ROLL := 16
const BTN_UP := 32
const BTN_DOWN := 64
const BTN_BLOCK := 128
const BTN_CRAWL := 256

func _sample_device_input() -> void:
	var focus := get_viewport().gui_get_focus_owner()
	if Chat.typing or focus is LineEdit or focus is TextEdit or focus is SpinBox:
		_remote_input = {"move": Vector2.ZERO, "buttons": 0,
				"yaw": _yaw, "pitch": _pitch}
		return
	var move := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	if Input.is_action_just_pressed(&"third_person") and HazoDev.is_dev():
		_set_view(not _third_person)
	var buttons := 0
	if Input.is_action_pressed(&"jump"):
		buttons |= BTN_JUMP
	if Input.is_action_pressed(&"gear_up"):
		buttons |= BTN_GEAR
	if Input.is_action_pressed(&"crouch_hold"):
		buttons |= BTN_CROUCH
	if Input.is_action_pressed(&"crouch_toggle"):
		buttons |= BTN_TOGGLE
	if Input.is_action_pressed(&"roll"):
		buttons |= BTN_ROLL
	if Input.is_action_pressed(&"crawl"):
		buttons |= BTN_CRAWL
	var inv := HazoInventoryHud.current
	if Input.is_action_pressed(&"block") and (inv == null or not inv.open):
		buttons |= BTN_BLOCK
	if dev_fly:
		if Input.is_physical_key_pressed(KEY_Q):
			buttons |= BTN_UP
		if Input.is_physical_key_pressed(KEY_E):
			buttons |= BTN_DOWN
	_remote_input = {"move": move, "buttons": buttons,
			"yaw": _yaw, "pitch": _pitch}

@rpc("any_peer", "call_remote", "unreliable_ordered")
func push_input(move: Vector2, buttons: int, yaw: float, pitch: float) -> void:
	if not multiplayer.is_server():
		return
	if multiplayer.get_remote_sender_id() != owner_peer:
		return
	_remote_input = {"move": move, "buttons": buttons, "yaw": yaw, "pitch": pitch}

func _gather_input() -> void:
	_move_input = _remote_input["move"]
	var buttons: int = _remote_input["buttons"]
	_yaw = _remote_input["yaw"]
	_pitch = _remote_input["pitch"]

	_has_move = _move_input.length_squared() > 0.01
	var jump_now: bool = (buttons & BTN_JUMP) != 0
	_jump_pressed = jump_now and not _jump_held
	_jump_held = jump_now
	_gear_mod = (buttons & BTN_GEAR) != 0

	var roll_now: bool = (buttons & BTN_ROLL) != 0
	_roll_pressed = roll_now and not _roll_was_held
	_roll_was_held = roll_now
	if _roll_pressed:
		_roll_buffer = config.jump_buffer

	var toggle_now: bool = (buttons & BTN_TOGGLE) != 0
	if toggle_now and not _toggle_was_held:
		_crouch_toggled = not _crouch_toggled
	_toggle_was_held = toggle_now

	var hold_now: bool = (buttons & BTN_CROUCH) != 0
	var crouch_now: bool = hold_now or toggle_now
	_crouch_pressed = crouch_now and not _crouch_was_held
	_crouch_was_held = crouch_now
	if _crouch_pressed:
		_crouch_buffer = config.jump_buffer

	_crouching = hold_now or _crouch_toggled
	_update_crawl((buttons & BTN_CRAWL) != 0)
	_update_guard((buttons & BTN_BLOCK) != 0)
	if not _crouching and _current_height < config.stand_height - 0.05 \
			and _blocked_above(config.stand_height):
		_crouching = true

var _crawling := false
var _crawl_was_held := false

func _update_crawl(held: bool) -> void:
	var pressed := held and not _crawl_was_held
	_crawl_was_held = held
	if _crawling and (state != State.GROUNDED or is_dead()):
		_crawling = false
	elif pressed and _crawling:
		if not _blocked_above(config.stand_height):
			_crawling = false
		elif not _blocked_above(config.crouch_height):
			_crawling = false
			_crouch_toggled = true
	elif pressed and state == State.GROUNDED and not is_dead():
		_crawling = true
		_crouch_toggled = false
	if _crawling:
		_crouching = false

func is_crawling() -> bool:
	return _crawling

func _stance_height() -> float:
	if _crawling:
		return config.crawl_height
	return config.crouch_height if _crouching else config.stand_height

func _update_guard(want: bool) -> void:
	var now := HazoCombat.now()
	var can := want and not is_dead() and not _crawling and HazoCombat.block_of(held_id()) > 0.0 \
			and state in [State.GROUNDED, State.AIRBORNE] and not is_stuck()
	if can and not guarding and now >= _guard_locked_until:
		guarding = true
		guard_since = now
	elif not can and guarding:
		guarding = false
		_guard_locked_until = now + survival.guard_relock

func break_guard(seconds: float) -> void:
	guarding = false
	_guard_locked_until = HazoCombat.now() + seconds

func knockback(impulse: Vector3) -> void:
	velocity += Vector3(impulse.x, 0.0, impulse.z)
	if impulse.y > 0.0:
		velocity.y = maxf(velocity.y, impulse.y)
		if state == State.GROUNDED:
			_set_state(State.AIRBORNE)

func stuck_for(seconds: float) -> void:
	_stuck_until = maxf(_stuck_until, HazoCombat.now() + seconds)
	if guarding:
		break_guard(seconds)

func is_stuck() -> bool:
	return HazoCombat.now() < _stuck_until

func embed(id: StringName, point: Vector3, dir: Vector3, state := {}) -> void:
	var local := to_local(point)
	local = Vector3(clampf(local.x, -0.22, 0.22), clampf(local.y, 0.3, 1.75),
			clampf(local.z, -0.2, 0.2))
	var e := net_embedded.duplicate()
	e.append([str(id), local, (global_basis.inverse() * dir).normalized(), state])
	net_embedded = e
	if vitals != null:
		vitals.add_status(HazoVitals.Status.EMBEDDED, INF)

func unembed() -> StringName:
	return unembed_slot().get("id", &"")

func unembed_slot() -> Dictionary:
	if net_embedded.is_empty():
		return {}
	var e := net_embedded.duplicate()
	var last: Array = e.pop_back()
	net_embedded = e
	if e.is_empty() and vitals != null:
		vitals.clear_status(HazoVitals.Status.EMBEDDED)
	var slot := {"id": StringName(last[0]), "n": 1}
	if last.size() > 3 and last[3] is Dictionary:
		slot.merge(HazoInventory.state_of(last[3]))
	return slot

func _draw_embedded() -> void:
	if _embedded_drawn == net_embedded:
		return
	_embedded_drawn = net_embedded.duplicate()
	if _embedded_node == null:
		_embedded_node = Node3D.new()
		_embedded_node.name = "Embedded"
		add_child(_embedded_node)
	for c in _embedded_node.get_children():
		c.queue_free()
	for e in net_embedded:
		var look := HazoItems.look(StringName(e[0]))
		if look.is_empty():
			continue
		var m := MeshInstance3D.new()
		m.mesh = look["mesh"]
		var sc := float(look["scale"])
		var ab: AABB = look["aabb"]
		var dir: Vector3 = e[2]
		var b := Basis(Quaternion(Vector3.UP, dir.normalized() if dir.length() > 0.01 else Vector3.FORWARD))
		m.transform = Transform3D(b.scaled(Vector3.ONE * sc),
				(e[1] as Vector3) - b * (Vector3.UP * (ab.end.y - ab.size.y * 0.35) * sc))
		_embedded_node.add_child(m)
	_embedded_node.visible = not (is_local() and not _third_person)

func facing() -> Vector3:
	return _facing()

func camera_kick(deg: Vector2) -> void:
	_kick += deg

func _wish_dir() -> Vector3:
	if not _has_move:
		return Vector3.ZERO
	var local := Vector3(_move_input.x, 0.0, _move_input.y)
	return (Basis(Vector3.UP, _yaw) * local).normalized()

func _facing() -> Vector3:
	return (Basis(Vector3.UP, _yaw) * Vector3.FORWARD).normalized()

func _physics_process(delta: float) -> void:
	var local := is_local()
	var server := is_server()

	if local:
		_sample_device_input()
		if not server:
			push_input.rpc_id(1, _remote_input["move"], _remote_input["buttons"],
					_remote_input["yaw"], _remote_input["pitch"])

	if (server or local) and not is_dead():
		_simulate(delta)
	_show_alive()

	if server:
		if vitals != null:
			vitals.tick(delta)
		_publish()
	elif local:
		_reconcile(delta)
	else:
		_apply_remote(delta)

	_update_animation(delta)
	_push_camera_state()
	_draw_embedded()
	_pose_swim(delta)

const SWIM_HEAD_FROM_EYE := Vector3(0.0, -0.14, 0.06)
const SWIM_TILT := 25.0
const SWIM_EASE := 6.0
var _swim_posed := false
var _swim_at := Vector3.ZERO
var _swim_xf := Transform3D()
var _swim_w := 0.0
var _head_bone := -2

func _pose_swim(delta: float) -> void:
	if character_root == null or skeleton == null or _crawl_posed:
		return
	if not _root_rest_set:
		_root_rest = character_root.transform
		_root_rest_set = true
	var on := state == State.SWIMMING and not is_dead()
	if not on and _swim_w <= 0.0:
		if _swim_posed:
			_swim_posed = false
			character_root.transform = _root_rest
		return
	if _head_bone == -2:
		_head_bone = skeleton.find_bone(&"Head")
	if _head_bone < 0:
		return
	if on:
		var to_root := character_root.global_transform.affine_inverse() * skeleton.global_transform
		var head_in_root: Vector3 = to_root * skeleton.get_bone_global_pose(_head_bone).origin
		var basis := Basis(Vector3.RIGHT, deg_to_rad(SWIM_TILT)) * _root_rest.basis
		var want := Vector3(0.0, _eye_height, 0.0) + SWIM_HEAD_FROM_EYE - basis * head_in_root
		_swim_at = want if _swim_w <= 0.0 else _swim_at.lerp(want, 1.0 - exp(-SWIM_EASE * delta))
		_swim_xf = Transform3D(basis, _swim_at)
	_swim_w = move_toward(_swim_w, 1.0 if on else 0.0, delta * 4.0)
	_swim_posed = true
	character_root.transform = _root_rest.interpolate_with(_swim_xf, smoothstep(0.0, 1.0, _swim_w))

func _simulate(delta: float) -> void:
	_gather_input()
	_tick_timers(delta)
	rotation.y = _yaw

	if dev_fly:
		_process_flying(delta)
		return
	_check_water()
	match state:
		State.GROUNDED: _process_grounded(delta)
		State.AIRBORNE: _process_airborne(delta)
		State.SLIDING: _process_sliding(delta)
		State.ROLLING: _process_rolling(delta)
		State.MANTLING: _process_mantling(delta)
		State.SWIMMING: _process_swimming(delta)

	if state != State.MANTLING:
		var was_floor := is_on_floor()
		var asked := velocity
		move_and_slide()
		if vitals != null:
			vitals.impact(asked, velocity)
		_ground_net(asked)
		_detect_landing(was_floor)

	_apply_height(delta)
	_prev_speed = Vector3(velocity.x, 0.0, velocity.z).length()

func _publish() -> void:
	net_position = global_position
	net_state = state
	net_gear = gear
	net_yaw = _yaw
	net_pitch = _pitch
	if net_protect_for > 0.0:
		net_protect_for = maxf(0.0, net_protect_for - get_physics_process_delta_time())
	net_speed = _prev_speed
	net_crouching = _crouching
	net_crawling = _crawling
	net_guard = guarding
	var h := str(held_id())
	if net_held != h:
		net_held = h

func _reconcile(delta: float) -> void:
	var error: float = global_position.distance_to(net_position)
	if error > RECONCILE_SNAP:
		global_position = net_position
		velocity = Vector3.ZERO
	elif error > 0.02:
		global_position = global_position.lerp(net_position,
				1.0 - exp(-RECONCILE_RATE * delta))
	state = net_state as State
	gear = net_gear as Gear

func _apply_remote(delta: float) -> void:
	global_position = global_position.lerp(net_position,
			1.0 - exp(-RECONCILE_RATE * delta))
	_yaw = net_yaw
	_pitch = net_pitch
	rotation.y = _yaw
	state = net_state as State
	gear = net_gear as Gear
	_crouching = net_crouching
	_crawling = net_crawling
	guarding = net_guard
	_target_height = _stance_height()
	_apply_height(delta)

func _tick_timers(delta: float) -> void:
	_slide_cooldown = maxf(0.0, _slide_cooldown - delta)
	_roll_cooldown = maxf(0.0, _roll_cooldown - delta)
	_mantle_cooldown = maxf(0.0, _mantle_cooldown - delta)
	_land_anim = maxf(0.0, _land_anim - delta)
	_crouch_buffer = maxf(0.0, _crouch_buffer - delta)
	_roll_buffer = maxf(0.0, _roll_buffer - delta)
	if _jump_pressed:
		_jump_buffer = config.jump_buffer
	else:
		_jump_buffer = maxf(0.0, _jump_buffer - delta)
	if is_on_floor():
		_coyote = config.coyote_time
		_airtime = 0.0
	else:
		_coyote = maxf(0.0, _coyote - delta)
		_airtime += delta
	if not _jump_held:
		_gear_engaged = false
		_gear_arming = false

func _set_state(next: State) -> void:
	if next == state:
		return
	var prev := state
	state = next
	state_changed.emit(prev, next)

func _process_grounded(delta: float) -> void:
	if not is_on_floor() and _coyote <= 0.0:
		_set_state(State.AIRBORNE)
		return
	if _crawling:
		_set_gear(Gear.CRAWL)
		_accelerate_ground(_wish_dir(), config.crawl_speed, delta)
		_target_height = _stance_height()
		_jump_buffer = 0.0
		_roll_buffer = 0.0
		velocity.y = minf(velocity.y, 0.0)
		return
	if _try_roll() or _try_slide() or _try_mantle():
		return

	_set_gear(_resolve_gear())
	_accelerate_ground(_wish_dir(), _speed_for_gear(gear), delta)
	_target_height = _stance_height()

	if _consume_jump() or _hop():
		_do_jump()
		return
	velocity.y = minf(velocity.y, 0.0)

func _resolve_gear() -> Gear:
	if _crawling:
		return Gear.CRAWL
	if _crouching:
		return Gear.CROUCH
	if not _has_move:
		return Gear.WALK
	if not HazoVitals.can_exert(self) or net_status & HazoVitals.Status.BROKEN_LEG:
		return Gear.WALK
	if guarding or is_stuck():
		return Gear.WALK
	if _gear_engaged and _jump_held and _gear_mod and net_status & HazoVitals.Status.DEEP_CUT:
		return Gear.RUN
	if _gear_engaged and _jump_held:
		return Gear.SPRINT if _gear_mod else Gear.RUN
	return Gear.JOG if _gear_mod else Gear.WALK

func _speed_for_gear(g: Gear) -> float:
	match g:
		Gear.CROUCH: return config.crouch_speed
		Gear.CRAWL: return config.crawl_speed
		Gear.JOG: return config.jog_speed
		Gear.RUN: return config.run_speed
		Gear.SPRINT: return config.sprint_speed
		_: return config.walk_speed

func _set_gear(next: Gear) -> void:
	if next == gear:
		return
	var prev := gear
	gear = next
	gear_changed.emit(prev, next)

func _accelerate_ground(dir: Vector3, target_speed: float, delta: float) -> void:
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	var goal := dir * target_speed
	var rate := config.ground_accel if dir != Vector3.ZERO else config.ground_decel
	horizontal = horizontal.lerp(goal, 1.0 - exp(-rate * delta))
	velocity.x = horizontal.x
	velocity.z = horizontal.z

func _consume_jump() -> bool:
	if _jump_buffer <= 0.0:
		return false
	if not (is_on_floor() or _coyote > 0.0):
		return false
	if _gear_arming and not _jump_pressed:
		return false
	if not HazoVitals.can_exert(self) or net_status & HazoVitals.Status.BROKEN_LEG:
		return false
	_jump_buffer = 0.0
	return true

const HOP_COST := 0.25

func _hop() -> bool:
	return _gear_engaged and _jump_held and _has_move and is_on_floor() \
			and HazoVitals.can_exert(self) and not (net_status & HazoVitals.Status.BROKEN_LEG)

func _do_jump() -> void:
	var height: float
	if not _has_move:
		height = config.jump_height_standing
		_gear_arming = false
		_gear_engaged = false
	elif _gear_engaged:
		height = config.jump_height_sprint if _gear_mod else config.jump_height_run
		_gear_arming = true
	else:
		height = config.jump_height_jog if _gear_mod else config.jump_height_normal
		_gear_arming = true
	velocity.y = sqrt(2.0 * config.gravity * height)
	_spend(survival.cost_jump * (HOP_COST if _gear_engaged else 1.0))
	_coyote = 0.0
	_set_state(State.AIRBORNE)

func _process_airborne(delta: float) -> void:
	if _try_mantle():
		return
	var g := config.gravity
	if velocity.y < 0.0 or not _jump_held:
		g *= config.fall_gravity_multiplier
	velocity.y = maxf(velocity.y - g * delta, -config.terminal_velocity)

	var dir := _wish_dir()
	var cap := _speed_for_gear(_resolve_gear())
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	if dir != Vector3.ZERO:
		var goal := dir * maxf(cap, horizontal.length())
		horizontal = horizontal.lerp(goal,
				1.0 - exp(-config.ground_accel * config.air_control * delta))
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	_target_height = _stance_height()

func _process_flying(delta: float) -> void:
	var buttons: int = _remote_input["buttons"]
	var up := (1.0 if buttons & BTN_UP else 0.0) - (1.0 if buttons & BTN_DOWN else 0.0)
	var speed := FLY_SPEED * (FLY_FAST if _gear_mod else 1.0)
	var goal := _wish_dir() * speed + Vector3.UP * up * speed
	velocity = velocity.lerp(goal, 1.0 - exp(-10.0 * delta))
	if state != State.AIRBORNE:
		_set_state(State.AIRBORNE)
	move_and_slide()
	_target_height = config.stand_height
	_apply_height(delta)
	_prev_speed = Vector3(velocity.x, 0.0, velocity.z).length()

func _detect_landing(was_on_floor: bool) -> void:
	if state == State.AIRBORNE and is_on_floor():
		_set_state(State.GROUNDED)
		_land_anim = 0.18
		if _jump_held and _has_move and _gear_arming:
			_gear_engaged = true
		if _crouching:
			_crouch_buffer = maxf(_crouch_buffer, config.jump_buffer)
	elif was_on_floor and not is_on_floor() and state == State.GROUNDED and _coyote <= 0.0:
		_set_state(State.AIRBORNE)

const SWIM_ENTER := 1.25
const SWIM_EXIT := 0.95
const SWIM_SPEED := 2.4
const SWIM_FAST := 3.6
const SWIM_VERTICAL := 2.2
const SWIM_RISE := 1.6
const SWIM_DRAG := 3.0
const WATER_LINE := 0.15
const SURFACE_EYE := 0.42

func sea_level() -> float:
	var w := HazoWorld.current
	if w != null and w.biomes != null:
		if not w.biomes.in_sea(global_position):
			return NO_WATER
		return w.biomes.sea_level
	return 0.0
const NO_WATER := -1.0e6

func eyes_under_water() -> bool:
	return eye_position().y < sea_level() + WATER_LINE

func _check_water() -> void:
	if state == State.MANTLING:
		return
	var depth := sea_level() - global_position.y
	if state != State.SWIMMING and depth > SWIM_ENTER:
		_gear_engaged = false
		_gear_arming = false
		_set_state(State.SWIMMING)
	elif state == State.SWIMMING and depth < SWIM_EXIT:
		_set_state(State.GROUNDED if is_on_floor() else State.AIRBORNE)

func _process_swimming(delta: float) -> void:
	_target_height = config.stand_height
	_set_gear(Gear.JOG if _gear_mod and _has_move else Gear.WALK)
	var look := Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, deg_to_rad(_pitch))
	var wish := Vector3.ZERO
	if _has_move:
		wish = (look * Vector3(_move_input.x, 0.0, _move_input.y)).normalized()
	var speed := SWIM_FAST if gear == Gear.JOG else SWIM_SPEED
	var goal := wish * speed
	if _jump_held:
		goal.y += SWIM_VERTICAL
	if _crouch_was_held:
		goal.y -= SWIM_VERTICAL
	var float_feet := sea_level() - (_eye_height - SURFACE_EYE)
	var below := float_feet - global_position.y
	if not _crouch_was_held and goal.y < SWIM_RISE and below > 0.0:
		goal.y = maxf(goal.y, minf(SWIM_RISE, below * 4.0))
	if below <= 0.02 and goal.y > 0.0:
		goal.y = minf(goal.y, below * 6.0)
	velocity = velocity.lerp(goal, 1.0 - exp(-SWIM_DRAG * delta))
	if below < -0.05:
		velocity.y -= config.gravity * delta

func _downhill(along: Vector3) -> float:
	if not is_on_floor() or along.length() < 0.1:
		return 0.0
	var n := get_floor_normal()
	var fall := Vector3(n.x, 0.0, n.z)
	if fall.length() < 0.01:
		return 0.0
	var tilt := acos(clampf(n.y, -1.0, 1.0))
	return tilt * fall.normalized().dot(along.normalized())

func _try_slide() -> bool:
	if _crouch_buffer <= 0.0 or _slide_cooldown > 0.0:
		return false
	var speed := maxf(Vector3(velocity.x, 0.0, velocity.z).length(), _prev_speed)
	var need := config.slide_min_speed
	if _downhill(Vector3(velocity.x, 0.0, velocity.z)) > config.slide_slope_min:
		need = config.slide_min_speed_downhill
	if speed < need or not HazoVitals.can_exert(self):
		return false
	_crouch_buffer = 0.0
	_spend(survival.cost_slide)
	var dir := Vector3(velocity.x, 0.0, velocity.z).normalized()
	velocity.x = dir.x * config.slide_entry_speed
	velocity.z = dir.z * config.slide_entry_speed
	_slide_time = 0.0
	_target_height = config.slide_height
	_set_state(State.SLIDING)
	return true

func _process_sliding(delta: float) -> void:
	_slide_time += delta
	_target_height = config.slide_height
	velocity.y = minf(velocity.y, 0.0) if is_on_floor() else velocity.y - config.gravity * delta

	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	var speed := horizontal.length()
	if _has_move and speed > 0.01:
		var steer := _wish_dir()
		var axis_sign := signf(horizontal.normalized().cross(steer).y)
		horizontal = horizontal.rotated(Vector3.UP, axis_sign * config.slide_steer_rate * delta)
	var slope := _downhill(horizontal) if is_on_floor() else 0.0
	if slope > config.slide_slope_min:
		speed = minf(config.slide_max_speed,
				speed + (config.gravity * sin(slope) * config.slide_slope_pull - config.slide_friction * 0.4) * delta)
		_slide_time = minf(_slide_time, config.slide_max_time * 0.5)
	else:
		speed = maxf(0.0, speed - config.slide_friction * delta)
	horizontal = horizontal.normalized() * speed
	velocity.x = horizontal.x
	velocity.z = horizontal.z

	if _jump_buffer > 0.0 and _jump_pressed:
		_slide_cooldown = config.slide_cooldown
		_jump_buffer = 0.0
		_do_jump()
		return
	if speed < config.slide_exit_speed or _slide_time > config.slide_max_time or not _crouching:
		_slide_cooldown = config.slide_cooldown
		_target_height = _stance_height()
		_set_state(State.GROUNDED if is_on_floor() else State.AIRBORNE)

func _try_roll() -> bool:
	if _roll_buffer <= 0.0 or _roll_cooldown > 0.0 or not is_on_floor():
		return false
	if not HazoVitals.can_exert(self) or net_status & HazoVitals.Status.BROKEN_LEG:
		return false
	_roll_buffer = 0.0
	_spend(survival.cost_roll)
	var dir := _wish_dir()
	if dir == Vector3.ZERO:
		dir = _facing()
	velocity.x = dir.x * config.roll_speed
	velocity.z = dir.z * config.roll_speed
	_roll_time = 0.0
	_target_height = config.roll_height
	_set_state(State.ROLLING)
	return true

func _process_rolling(delta: float) -> void:
	_roll_time += delta
	_target_height = config.roll_height
	velocity.y = minf(velocity.y, 0.0) if is_on_floor() else velocity.y - config.gravity * delta
	if _roll_time >= config.roll_time:
		_roll_cooldown = config.roll_cooldown
		_target_height = _stance_height()
		_set_state(State.GROUNDED if is_on_floor() else State.AIRBORNE)

func _try_mantle() -> bool:
	if _mantle_cooldown > 0.0 or _crouching:
		return false
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	var dir := _wish_dir()
	if dir == Vector3.ZERO:
		dir = horizontal.normalized()
	if dir == Vector3.ZERO or horizontal.length() < config.mantle_min_approach_speed:
		return false

	var ledge := probe_ledge(dir)
	if not ledge.get("found", false):
		return false

	var height: float = ledge["height"]
	if state == State.GROUNDED and height <= config.step_max_height:
		_step_up(ledge, dir)
		return true
	_mantle_from = global_position
	_mantle_to = ledge["top"] + dir * (_radius() + 0.05)
	_mantle_t = 0.0
	_mantle_duration = config.mantle_time * clampf(height / config.mantle_max_height, 0.6, 1.3)
	velocity = Vector3.ZERO
	_target_height = config.stand_height
	_spend(survival.cost_mantle)
	_set_state(State.MANTLING)
	return true

func _step_up(ledge: Dictionary, dir: Vector3) -> void:
	var lift: float = (ledge["top"] as Vector3).y - global_position.y + 0.02
	global_position += Vector3.UP * lift + dir * 0.05
	velocity.y = 0.0
	_eye_height -= lift
	_coyote = config.coyote_time

func probe_ledge(dir: Vector3) -> Dictionary:
	var space := get_world_3d().direct_space_state
	var feet := global_position
	var r := _radius()

	var wall_q := PhysicsRayQueryParameters3D.create(
			feet + Vector3.UP * config.mantle_min_height,
			feet + Vector3.UP * config.mantle_min_height + dir * (r + config.mantle_reach))
	wall_q.exclude = [get_rid()]
	var wall := space.intersect_ray(wall_q)
	if wall.is_empty():
		return {"found": false}
	if absf((wall["normal"] as Vector3).y) > 0.5:
		return {"found": false}

	var probe_xz := feet + dir * (r + config.mantle_reach * 0.6)
	var top_q := PhysicsRayQueryParameters3D.create(
			probe_xz + Vector3.UP * (config.mantle_max_height + 0.35),
			probe_xz + Vector3.UP * (config.mantle_min_height * 0.5))
	top_q.exclude = [get_rid()]
	top_q.hit_from_inside = true
	var top := space.intersect_ray(top_q)
	if top.is_empty() or (top["normal"] as Vector3) == Vector3.ZERO:
		return {"found": false}
	if (top["normal"] as Vector3).angle_to(Vector3.UP) > floor_max_angle:
		return {"found": false}

	var top_pos: Vector3 = top["position"]
	var height: float = top_pos.y - feet.y
	if height < config.mantle_min_height or height > config.mantle_max_height:
		return {"found": false}

	var clear_q := PhysicsRayQueryParameters3D.create(
			top_pos + Vector3.UP * 0.05,
			top_pos + Vector3.UP * (0.05 + config.mantle_clearance))
	clear_q.exclude = [get_rid()]
	clear_q.hit_from_inside = true
	if not space.intersect_ray(clear_q).is_empty():
		return {"found": false}

	var to := top_pos + dir * (r + 0.05)
	if not body_fits(to + Vector3.UP * 0.04):
		return {"found": false}

	return {"found": true, "top": top_pos, "height": height}

func body_fits(feet: Vector3) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = _radius()
	shape.height = maxf(config.stand_height, shape.radius * 2.0 + 0.01)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis(), feet + Vector3.UP * shape.height * 0.5)
	q.exclude = [get_rid()]
	q.collision_mask = collision_mask
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

func _process_mantling(delta: float) -> void:
	_mantle_t += delta / maxf(_mantle_duration, 0.01)
	var t := clampf(_mantle_t, 0.0, 1.0)
	var pos := Vector3(
			lerpf(_mantle_from.x, _mantle_to.x, t * t),
			lerpf(_mantle_from.y, _mantle_to.y, sqrt(t)),
			lerpf(_mantle_from.z, _mantle_to.z, t * t))
	global_position = pos
	velocity = Vector3.ZERO
	if t >= 1.0:
		_mantle_cooldown = config.mantle_cooldown
		_set_state(State.GROUNDED)

func _radius() -> float:
	return _capsule.radius if _capsule != null else 0.35

func _apply_height(delta: float) -> void:
	if _capsule == null:
		return
	if _target_height > _current_height and _blocked_above(_target_height):
		_target_height = _current_height
	_current_height = lerpf(_current_height, _target_height,
			1.0 - exp(-config.crouch_transition_speed * delta))
	_capsule.height = maxf(_current_height, _capsule.radius * 2.0 + 0.01)
	if body_collider != null:
		body_collider.position.y = _capsule.height * 0.5

	var eye_target := config.eye_height_stand
	if state == State.SLIDING or state == State.ROLLING:
		eye_target = config.eye_height_crouch * 0.8
	elif _crawling:
		eye_target = config.eye_height_crawl
	elif _crouching:
		eye_target = config.eye_height_crouch
	_eye_height = lerpf(_eye_height, eye_target,
			1.0 - exp(-config.crouch_transition_speed * delta))

func _blocked_above(height: float) -> bool:
	if height <= _current_height + 0.01:
		return false
	var space := get_world_3d().direct_space_state
	var shape := CylinderShape3D.new()
	shape.radius = _radius() * 0.92
	var from := maxf(_current_height - 0.1, _radius() * 2.0)
	shape.height = maxf(height + 0.05 - from, 0.05)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis(), global_position + Vector3.UP * (from + shape.height * 0.5))
	q.exclude = [get_rid()]
	for r in space.intersect_shape(q, 4):
		var c: Object = r["collider"]
		if c is Area3D:
			continue
		return true
	return false

func _push_camera_state() -> void:
	if third_person_arm != null:
		third_person_arm.rotation.x = deg_to_rad(_pitch)
	if head_camera == null:
		return
	head_camera.stable_eye_height = _eye_height
	var sway := Vector2.ZERO
	if net_status & HazoVitals.Status.SEASICK:
		var t := Time.get_ticks_msec() / 1000.0
		sway = Vector2(sin(t * 1.1) * 2.5, sin(t * 0.7) * 3.0)
	_kick = _kick.lerp(Vector2.ZERO, 1.0 - exp(-14.0 * get_physics_process_delta_time()))
	head_camera.pitch = _pitch + sway.x + _kick.x
	head_camera.yaw = rad_to_deg(_yaw) + sway.y + _kick.y

const CRAWL_HANDS_GAP := 0.15
const CRAWL_HEAD_UP := 70.0
const CRAWL_LIFT := 0.16
var _root_rest := Transform3D.IDENTITY
var _root_rest_set := false
var _crawl_posed := false

func _pose_crawl(on: bool) -> void:
	if character_root == null or skeleton == null:
		return
	if not _root_rest_set:
		_root_rest = character_root.transform
		_root_rest_set = true
	if not on:
		if _crawl_posed:
			_crawl_posed = false
			character_root.transform = _root_rest
			animation_tree.active = true
			_anim_state = &""
		return
	_crawl_posed = true
	animation_tree.active = false
	skeleton.reset_bone_poses()
	var hips := skeleton.find_bone("Hips")
	var hip_h := skeleton.get_bone_global_rest(hips).origin.y if hips >= 0 else 0.95
	var lay := Basis(Vector3.RIGHT, PI * 0.5)
	character_root.transform = Transform3D(_root_rest.basis * lay,
			_root_rest.origin + _root_rest.basis * (lay * Vector3(0, -hip_h, 0) + Vector3(0, CRAWL_LIFT, 0)))
	var holding := held_id() != &""
	for side in ["LeftUpperArm", "RightUpperArm"]:
		var b := skeleton.find_bone(side)
		var hand := skeleton.find_bone(side.replace("UpperArm", "Hand"))
		if b < 0 or hand < 0:
			continue
		var g := skeleton.get_bone_global_rest(b)
		var arm := skeleton.get_bone_global_rest(hand).origin - g.origin
		var reach := arm.length()
		var dx := absf(g.origin.x) * (CRAWL_HANDS_GAP - 1.0) * signf(g.origin.x) if holding else 0.0
		var want := Vector3(dx, sqrt(maxf(reach * reach - dx * dx, 0.0001)), 0.0).normalized()
		var turned := Quaternion(arm.normalized(), want) * g.basis.get_rotation_quaternion()
		var parent := skeleton.get_bone_global_rest(skeleton.get_bone_parent(b)).basis.get_rotation_quaternion()
		skeleton.set_bone_pose_rotation(b, parent.inverse() * turned)
	for n in ["Neck", "Head"]:
		var b := skeleton.find_bone(n)
		if b >= 0:
			skeleton.set_bone_pose_rotation(b, skeleton.get_bone_rest(b).basis.get_rotation_quaternion()
					* Quaternion(Vector3.RIGHT, -deg_to_rad(CRAWL_HEAD_UP) * 0.5))

func _travel(to: StringName) -> void:
	if _playback == null or _anim_state == to:
		return
	_anim_state = to
	_playback.travel(to)

const ANIM_SPEED_RISE := 12.0
const ANIM_SPEED_FALL := 6.0
var _anim_speed := 0.0

const HOP_ANIM_AIR := 0.85

func _update_animation(delta: float) -> void:
	if animation_tree == null or _playback == null:
		return
	_pose_crawl(_crawling)
	if _crawling:
		return
	_anim_air = _anim_air + delta if state == State.AIRBORNE else 0.0
	var raw: float = Vector3(velocity.x, 0.0, velocity.z).length() if is_local() else net_speed
	var k := ANIM_SPEED_RISE if raw > _anim_speed else ANIM_SPEED_FALL
	_anim_speed = lerpf(_anim_speed, raw, 1.0 - exp(-k * delta))
	var speed := _anim_speed
	var move := _move_blend(speed, delta)

	match state:
		State.MANTLING: _travel(&"Mantle")
		State.SWIMMING:
			_travel(&"Swim")
			var through: float = velocity.length() if is_local() else net_speed
			animation_tree.set("parameters/Swim/blend_position", through)
		State.ROLLING: _travel(&"Roll")
		State.SLIDING: _travel(&"SlideStart" if _slide_time < 0.25 else &"Slide")
		State.AIRBORNE:
			if (gear == Gear.RUN or gear == Gear.SPRINT) and _anim_air < HOP_ANIM_AIR:
				_travel(&"Move")
				_set_move_blend(move, speed)
			else:
				_travel(&"JumpStart" if _anim_air < 0.2 and velocity.y > 0.0 else &"Air")
		State.GROUNDED:
			if _land_anim > 0.0 and speed < config.walk_speed:
				_travel(&"Land")
			elif _crouching:
				_travel(&"Crouch")
				animation_tree.set("parameters/Crouch/blend_position", speed)
			else:
				_travel(&"Move")
				_set_move_blend(move, speed)

var _anim_prev_pos := Vector3.ZERO
var _anim_dir := Vector2.ZERO
var _move_2d := false

func _move_blend(speed: float, delta: float) -> Vector2:
	var world := Vector3(velocity.x, 0.0, velocity.z)
	if not is_local() and delta > 0.0:
		world = global_position - _anim_prev_pos
		world.y = 0.0
	_anim_prev_pos = global_position
	var local := Basis(Vector3.UP, _yaw).inverse() * world
	var dir := Vector2(local.x, -local.z)
	if dir.length() > 0.0001:
		_anim_dir = dir.normalized()
	return _anim_dir * speed

func _set_move_blend(move: Vector2, speed: float) -> void:
	if _move_2d:
		animation_tree.set("parameters/Move/blend_position", move)
	else:
		animation_tree.set("parameters/Move/blend_position", speed)

func _spend(amount: float) -> void:
	if vitals != null:
		vitals.spend(amount)

func held_id() -> StringName:
	if not is_server():
		return StringName(net_held)
	var a := inventory.hotbar
	if held_slot < 0 or held_slot >= a.size() or a[held_slot].is_empty():
		return &""
	return a[held_slot]["id"]

func eye_position() -> Vector3:
	return global_position + Vector3.UP * _eye_height

func aim_direction() -> Vector3:
	return (Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, deg_to_rad(_pitch)) \
			* Vector3.FORWARD).normalized()

func is_dead() -> bool:
	return net_health <= 0.0

func die(cause: String) -> void:
	guarding = false
	if not is_server() or is_dead():
		return
	net_death_cause = cause
	net_death_spot = global_position
	net_health = 0.0
	net_status = 0
	velocity = Vector3.ZERO
	for e in net_embedded:
		var slot := {"id": StringName(e[0]), "n": 1}
		if e.size() > 3 and e[3] is Dictionary:
			slot.merge(HazoInventory.state_of(e[3]))
		inventory.put(slot)
	net_embedded = []
	if Net.bodies != null:
		Net.bodies.server_make(self)
	elif Net.items != null:
		Net.items.drop_everything(self)
	Net.broadcast_system("%s died (%s)" % [Net.display_name(owner_peer), cause])

func revive() -> void:
	if vitals != null:
		vitals.reset(true)

func _show_alive() -> void:
	var alive := not is_dead()
	if character_root != null and character_root.visible != alive:
		character_root.visible = alive
		if _nameplate != null:
			_nameplate.visible = alive and not is_local()
	if body_collider != null and body_collider.disabled == alive:
		body_collider.disabled = not alive

func is_protected() -> bool:
	return net_protect_for > 0.0

func protect(seconds: float) -> void:
	if multiplayer.is_server():
		net_protect_for = seconds

var _net_pinned := 0.0
var ground_net_catches := 0

func _ground_net(asked: Vector3) -> void:
	var w := HazoWorld.current
	if w == null:
		return
	var feet := global_position
	if _net_pinned > 0.0:
		_net_pinned -= get_physics_process_delta_time()
		if _has_real_ground():
			_net_pinned = 0.0
		elif velocity.y <= 0.0:
			var top := w.surface_near(feet + Vector3.UP * 0.5)
			if not is_nan(top) and feet.y < top + 0.05:
				global_position.y = top + 0.02
				velocity.y = 0.0
		return
	if w.terrain_sdf(feet + Vector3.UP * 0.4) >= -0.25 or _has_real_ground():
		return
	var surface := w.surface_near(feet + Vector3.UP * 0.4)
	if is_nan(surface) or surface <= feet.y:
		return
	global_position.y = surface + 0.02
	if vitals != null and asked.y < 0.0:
		vitals.impact(Vector3(0.0, asked.y, 0.0), Vector3.ZERO)
	velocity.y = 0.0
	_net_pinned = 10.0
	ground_net_catches += 1

func _has_real_ground() -> bool:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.5,
			global_position + Vector3.DOWN * 0.8)
	q.exclude = [get_rid()]
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func teleported() -> void:
	velocity = Vector3.ZERO
	_crawling = false
	_jump_buffer = 0.0
	_roll_buffer = 0.0
	_crouch_buffer = 0.0
	_mantle_t = 0.0
	_mantle_cooldown = 0.0
	net_position = global_position
