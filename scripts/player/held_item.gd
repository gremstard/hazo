class_name HazoHeld
extends Node3D

const STRIKE_AT := 0.12

var player: HazoPlayer

var _shown := &""
var _hand: BoneAttachment3D
var _hand_mesh: MeshInstance3D
var _view: Node3D
var _view_mesh: MeshInstance3D
var _ready_at := 0.0
var _armed := {true: false, false: false}
var _anim: Tween

func _ready() -> void:
	if player.skeleton != null:
		_hand = BoneAttachment3D.new()
		_hand.name = "RightHandItem"
		_hand.bone_name = "RightHand"
		player.skeleton.add_child(_hand)
		_hand_mesh = MeshInstance3D.new()
		_hand_mesh.rotation_degrees = Vector3(0, 0, -90)
		_hand_mesh.position = Vector3(0.0, 0.08, 0.03)
		_hand.add_child(_hand_mesh)
	if player.is_local() and player.camera != null:
		_view = Node3D.new()
		_view.name = "ViewModel"
		player.camera.add_child(_view)
		_view_mesh = MeshInstance3D.new()
		_view_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_view.add_child(_view_mesh)
		_rest()

func _rest() -> void:
	if _view != null:
		_view.position = Vector3(0.32, -0.24, -0.62)
		_view.rotation_degrees = Vector3(-12, -8, -10)

func _process(delta: float) -> void:
	var id := player.held_id()
	if player.is_dead():
		id = &""
	if id != _shown:
		_show(id)
	var first_person := player.is_local() and not player._third_person
	if _hand_mesh != null:
		_hand_mesh.visible = _shown != &"" and not first_person
	if _view != null:
		_view.visible = _shown != &"" and first_person
	if player.is_local():
		_local(delta)

func _show(id: StringName) -> void:
	_shown = id
	var look := HazoItems.look(id) if id != &"" else {}
	for m in [_hand_mesh, _view_mesh]:
		if m == null:
			continue
		m.mesh = null
		if look.is_empty():
			continue
		m.mesh = look["mesh"]
		var sc := float(look["scale"])
		var ab: AABB = look["aabb"]
		var grip := float(HazoItems.def(id).get("grip", 0.0))
		var centre := ab.get_center()
		var off := -centre * sc + Vector3.UP * grip
		m.scale = Vector3.ONE * sc
		if m == _view_mesh:
			m.position = off
			_view_materials(m)
		else:
			m.position = Vector3(0.0, 0.08, 0.03) + Basis.from_euler(m.rotation) * off
	if HazoBuilding.current != null and HazoItems.kind(id) != HazoItems.Kind.PLACEABLE:
		HazoBuilding.current.show_ghost({})

static var _view_mats := {}
const _VIEW_SHADER := preload("res://shaders/toon_prop_view.gdshader")

func _view_materials(m: MeshInstance3D) -> void:
	for s in m.mesh.get_surface_count():
		var src := m.mesh.surface_get_material(s) as ShaderMaterial
		if src == null:
			m.set_surface_override_material(s, null)
			continue
		if not _view_mats.has(src):
			var v := src.duplicate() as ShaderMaterial
			v.shader = _VIEW_SHADER
			_view_mats[src] = v
		m.set_surface_override_material(s, _view_mats[src])

func _local(_delta: float) -> void:
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	var free := captured and not Chat.typing and not player.is_dead()
	for primary in [true, false]:
		var action := &"use_primary" if primary else &"use_secondary"
		var down := Input.is_action_pressed(action)
		if not captured or not down:
			_armed[primary] = captured and not down
	var building := HazoBuilding.current
	var id := _shown
	var placeable := HazoItems.kind(id) == HazoItems.Kind.PLACEABLE
	if building != null and placeable:
		var cam := get_viewport().get_camera_3d()
		building.show_ghost(building.aim_spec(id, cam, player) if free and cam != null else {})
	if not free:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now < _ready_at:
		return
	for primary in [true, false]:
		var action := &"use_primary" if primary else &"use_secondary"
		if not _armed[primary] or not Input.is_action_pressed(action):
			continue
		var act := HazoItems.action(id, primary)
		if act.is_empty():
			continue
		var kind := str(act["act"])
		if kind in ["place", "rotate"]:
			_armed[primary] = false
		_ready_at = now + float(act.get("cd", 0.5))
		_do(primary, act, kind)
		return

func _do(primary: bool, act: Dictionary, kind: String) -> void:
	match kind:
		"place":
			var b := HazoBuilding.current
			if b != null and not b.ghost_spec.is_empty() and b.ghost_spec.get("ok", false):
				var spec := b.ghost_spec.duplicate()
				spec.erase("ok")
				Net.place(spec)
				_play("place")
			return
		"rotate":
			if HazoBuilding.current != null:
				HazoBuilding.current.rotate_steps += 1
			return
	_play(kind)
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var wait := STRIKE_AT if kind in ["hit", "swing", "jab", "swipe"] else 0.05
	get_tree().create_timer(wait).timeout.connect(func():
		if not is_instance_valid(player) or player.is_dead():
			return
		var c := get_viewport().get_camera_3d()
		if c == null:
			return
		var origin := c.global_position
		var dir := -c.global_transform.basis.z
		var claim := {}
		if Net.use != null and kind in ["hit", "swing", "jab", "swipe"]:
			claim = Net.use.local_claim(origin, dir, float(act.get("reach", 2.3)), [player.get_rid()])
		Net.use_item(primary, origin, dir, claim))

func _play(kind: String) -> void:
	if _view == null:
		return
	if _anim != null and _anim.is_valid():
		_anim.kill()
	_rest()
	var rest_p := _view.position
	var rest_r := _view.rotation_degrees
	_anim = create_tween()
	match kind:
		"hit":
			_anim.tween_property(_view, "rotation_degrees", rest_r + Vector3(28, 0, 0), 0.07)
			_anim.tween_property(_view, "rotation_degrees", rest_r + Vector3(-62, 0, 6), 0.06)
			_anim.parallel().tween_property(_view, "position", rest_p + Vector3(-0.06, -0.05, -0.12), 0.06)
		"swing", "swipe":
			_anim.tween_property(_view, "rotation_degrees", rest_r + Vector3(10, 40, 30), 0.08)
			_anim.tween_property(_view, "rotation_degrees", rest_r + Vector3(-30, -45, -40), 0.08)
			_anim.parallel().tween_property(_view, "position", rest_p + Vector3(-0.3, 0.02, -0.1), 0.08)
		"jab":
			_anim.tween_property(_view, "position", rest_p + Vector3(0, 0.02, 0.08), 0.06)
			_anim.tween_property(_view, "position", rest_p + Vector3(-0.08, 0.05, -0.45), 0.07)
			_anim.parallel().tween_property(_view, "rotation_degrees", rest_r + Vector3(-70, 0, 0), 0.05)
		"eat":
			_anim.tween_property(_view, "position", Vector3(0.05, -0.12, -0.25), 0.15)
			_anim.tween_property(_view, "position", Vector3(0.05, -0.12, -0.25), 0.2)
		"throw":
			_anim.tween_property(_view, "rotation_degrees", rest_r + Vector3(30, 0, 0), 0.08)
			_anim.tween_property(_view, "position", rest_p + Vector3(-0.1, 0.1, -0.6), 0.08)
			_anim.parallel().tween_property(_view, "rotation_degrees", rest_r + Vector3(-80, 0, 0), 0.08)
		"place":
			_anim.tween_property(_view, "position", rest_p + Vector3(0, -0.08, -0.05), 0.07)
	_anim.tween_property(_view, "position", rest_p, 0.22)
	_anim.parallel().tween_property(_view, "rotation_degrees", rest_r, 0.22)
