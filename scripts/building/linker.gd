class_name HazoLinker
extends Node3D

const REACH := 5.0
const C_OK := Color(0.45, 1.0, 0.5)
const C_BAD := Color(1.0, 0.35, 0.3)
const C_RUN := Color(0.92, 0.92, 0.88)

var building: HazoBuilding
var kind: StringName = &""
var start := {}
var bends: Array = []
var aim := {}
var _run: MeshInstance3D
var _last: MeshInstance3D
var _mark: MeshInstance3D

func _ready() -> void:
	_run = MeshInstance3D.new()
	_last = MeshInstance3D.new()
	_mark = MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.035
	s.height = 0.07
	_mark.mesh = s
	for m in [_run, _last, _mark]:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visible = false
		add_child(m)

func clear() -> void:
	start = {}
	bends = []
	aim = {}
	for m in [_run, _last, _mark]:
		if m != null:
			m.visible = false

func update(item: StringName, cam: Camera3D, me: HazoPlayer, free: bool) -> void:
	if not HazoPower.is_link(item):
		if kind != &"" or not start.is_empty():
			kind = &""
			clear()
		return
	if item != kind:
		clear()
		kind = item
	aim = _aim_at(cam, me) if free and cam != null else {}
	_draw(me)

func _aim_at(cam: Camera3D, me: HazoPlayer) -> Dictionary:
	var from := cam.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from - cam.global_transform.basis.z * REACH)
	q.exclude = [me.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return {}
	var at: Vector3 = hit["position"]
	var n: Vector3 = hit["normal"]
	var wire := kind == HazoPower.WIRE
	var out := {"id": -1, "port": "", "at": at + n * (HazoPower.WIRE_R if wire else HazoPower.PIPE_R)}
	var c: Object = hit["collider"]
	if not (c is Node and (c as Node).has_meta(&"structure")):
		return out
	var id := int((c as Node).get_meta(&"structure"))
	if not building.pieces.has(id):
		return out
	var p: Dictionary = building.pieces[id]
	if wire and not HazoElectrics.ports(p["type"]).is_empty():
		var best := ""
		var best_d := INF
		for port in HazoElectrics.ports(p["type"]):
			var d := HazoPower.port_pos(p, port).distance_to(at)
			if d < best_d:
				best_d = d
				best = port
		return {"id": id, "port": best, "at": HazoPower.port_pos(p, best)}
	if not wire and HazoPower.pipeable(p["type"]):
		return {"id": id, "port": "", "at": at + n * HazoPower.PIPE_R}
	return out

func _who() -> String:
	return HazoWorldSave.player_name(multiplayer.get_unique_id())

func _can_start(a: Dictionary) -> bool:
	if int(a.get("id", -1)) < 0:
		return false
	if kind == HazoPower.WIRE:
		return HazoPower.wire_at(building, int(a["id"]), str(a["port"])) < 0 \
				and not HazoPower.foreign(building, a["at"], _who())
	return not HazoPower.foreign(building, a["at"], _who())

func _points(a: Dictionary) -> Array:
	var pts := [start["at"]]
	pts.append_array(bends)
	if not a.is_empty():
		pts.append(a["at"])
	return pts

func _fits(pts: Array, me: HazoPlayer) -> bool:
	if HazoPower.run_length(pts) > HazoPower.MAX_RUN or HazoPower.cost(pts) > me.inventory.count_of(kind):
		return false
	for v in pts:
		if HazoPower.foreign(building, v, _who()):
			return false
	return true

func _can_end(a: Dictionary, me: HazoPlayer) -> bool:
	var id := int(a.get("id", -1))
	if id < 0 or id == int(start["id"]):
		return false
	if kind == HazoPower.WIRE:
		if HazoPower.wire_at(building, id, str(a["port"])) >= 0:
			return false
		if HazoElectrics.is_input(str(a["port"])) == HazoElectrics.is_input(str(start["port"])):
			return false
	elif HazoPower.piped(building, id, int(start["id"])):
		return false
	return _fits(_points(a), me)

func click(me: HazoPlayer) -> void:
	if aim.is_empty():
		return
	if start.is_empty():
		if _can_start(aim):
			start = aim.duplicate()
			bends = []
		return
	if _can_end(aim, me):
		Net.lay({"type": kind, "a": int(start["id"]), "ap": str(start["port"]),
				"b": int(aim["id"]), "bp": str(aim["port"]), "bends": bends.duplicate(),
				"ea": start["at"], "eb": aim["at"]})
		clear()
		return
	if int(aim["id"]) < 0 and bends.size() < HazoPower.MAX_BENDS and _fits(_points(aim), me):
		bends.append(aim["at"])

func back(me: HazoPlayer) -> void:
	if not bends.is_empty():
		bends.pop_back()
		return
	if not start.is_empty():
		clear()
		return
	if aim.is_empty() or int(aim["id"]) < 0:
		return
	var id := int(aim["id"])
	if kind == HazoPower.WIRE:
		var w := HazoPower.wire_at(building, id, str(aim["port"]))
		if w >= 0:
			Net.unlay(w)
		return
	var best := -1
	var best_d := INF
	for lid in HazoPower.links_on(building, id):
		var p: Dictionary = building.pieces[lid]
		if p["type"] != HazoPower.PIPE:
			continue
		var pts: Array = p["pts"]
		var end: Vector3 = pts[0] if int(p["a"]) == id else pts[pts.size() - 1]
		var d := end.distance_to(aim["at"])
		if d < best_d:
			best_d = d
			best = lid
	if best >= 0:
		Net.unlay(best)

func _draw(me: HazoPlayer) -> void:
	var wire := kind == HazoPower.WIRE
	var r := HazoPower.WIRE_R if wire else HazoPower.PIPE_R
	_mark.visible = not aim.is_empty()
	if not aim.is_empty():
		var good := _can_start(aim) if start.is_empty() else (_can_end(aim, me) \
				or (int(aim["id"]) < 0 and _fits(_points(aim), me)))
		_mark.global_position = aim["at"]
		_mark.material_override = _mat(C_OK if good else C_BAD)
		_mark.scale = Vector3.ONE * (1.0 if wire else 1.6)
	if start.is_empty():
		_run.visible = false
		_last.visible = false
		return
	var pts := _points({})
	_run.visible = pts.size() > 1
	if _run.visible:
		_run.mesh = HazoPower.tube(pts, r, C_RUN)
	_last.visible = not aim.is_empty()
	if _last.visible:
		var ends := _can_end(aim, me)
		var ok := ends or (int(aim["id"]) < 0 and _fits(_points(aim), me))
		_last.mesh = HazoPower.tube([pts[pts.size() - 1], aim["at"]], r,
				C_OK if ends else (C_RUN if ok else C_BAD))

static var _mats := {}

static func _mat(c: Color) -> StandardMaterial3D:
	if _mats.has(c):
		return _mats[c]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c, 0.8)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mats[c] = m
	return m
