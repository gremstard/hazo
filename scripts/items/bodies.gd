class_name HazoBodies
extends Node3D

const LIFE := 900.0
const EMPTY_LIFE := 60.0
const REACH := 2.8
const SERVER_REACH := 4.5
const MODEL := "res://assets/cnt.glb"
const POSE := &"ual1/Death01"

var bodies := {}
var _next := 1
var _nodes := {}
var target := -1
var _open := {}
var _tick := 0.0
var _model: PackedScene
var _pose_lib: AnimationLibrary

func _ready() -> void:
	Net.register_bodies(self)

func _exit_tree() -> void:
	Net.register_bodies(null)

func server_make(p: HazoPlayer) -> void:
	var slots := []
	for c in [HazoInventory.Place.HOTBAR, HazoInventory.Place.BAG, HazoInventory.Place.GEAR]:
		for i in p.inventory.slots(c).size():
			var s := p.inventory.take(c, i)
			if not s.is_empty():
				slots.append(s)
	p.inventory.fit_to_gear()
	if Net.items != null:
		Net.items._push_inventory(p)
	var b := {"id": _next, "name": Net.display_name(p.owner_peer),
			"pos": _rest_point(p), "yaw": p._yaw, "slots": slots,
			"t": LIFE if not slots.is_empty() else EMPTY_LIFE}
	_next += 1
	bodies[b["id"]] = b
	_show(b, false)
	Net.send_body(wire(b))

func _rest_point(p: HazoPlayer) -> Vector3:
	var at := p.global_position
	if p.is_on_floor():
		return at
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.5, at + Vector3.DOWN * 60.0)
	q.exclude = [p.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit["position"] if not hit.is_empty() else at

func server_open(peer: int, id: int) -> void:
	var p := Session.get_player(peer) as HazoPlayer
	if p == null or p.is_dead() or not bodies.has(id):
		return
	if p.global_position.distance_to(bodies[id]["pos"]) > SERVER_REACH:
		return
	_open[peer] = id
	p.inventory.external = bodies[id]["slots"]

func server_close(peer: int) -> void:
	_open.erase(peer)
	var p := Session.get_player(peer) as HazoPlayer
	if p != null:
		p.inventory.external = []

func server_check(p: HazoPlayer) -> bool:
	var id := int(_open.get(p.owner_peer, -1))
	if id >= 0 and bodies.has(id) and not p.is_dead() \
			and p.global_position.distance_to(bodies[id]["pos"]) <= SERVER_REACH:
		return true
	server_close(p.owner_peer)
	return false

func server_changed(p: HazoPlayer) -> void:
	var id := int(_open.get(p.owner_peer, -1))
	if not bodies.has(id):
		return
	var b: Dictionary = bodies[id]
	if _empty(b["slots"]):
		b["t"] = minf(float(b["t"]), EMPTY_LIFE)
	Net.send_body(wire(b))

func server_take_all(peer: int, c: int) -> void:
	var p := Session.get_player(peer) as HazoPlayer
	if p == null or p.is_dead():
		return
	if c == HazoInventory.EXTERNAL:
		if not server_check(p):
			return
	elif HazoInventory.sack_of(c).is_empty():
		return
	var a := p.inventory.slots(c)
	var got := {}
	for i in a.size():
		var s: Dictionary = a[i]
		if s.is_empty():
			continue
		if s.has("c"):
			if c == HazoInventory.EXTERNAL and p.inventory.put(s):
				a[i] = {}
				got[s["id"]] = int(got.get(s["id"], 0)) + int(s["n"])
			continue
		var left := p.inventory.add(s["id"], int(s["n"]))
		var moved := int(s["n"]) - left
		if moved <= 0:
			continue
		got[s["id"]] = int(got.get(s["id"], 0)) + moved
		if left > 0:
			s["n"] = left
		else:
			a[i] = {}
	if got.is_empty():
		return
	p.inventory.changed.emit()
	if Net.items != null:
		Net.items._push_inventory(p)
	for id in got:
		Net.notify_picked(peer, str(id), int(got[id]))
	if c == HazoInventory.EXTERNAL:
		server_changed(p)

func _process(delta: float) -> void:
	if multiplayer.multiplayer_peer == null or multiplayer.is_server():
		_tick += delta
		if _tick >= 1.0:
			_age(_tick)
			_tick = 0.0
	_aim()

func _age(dt: float) -> void:
	for id in bodies.keys():
		var b: Dictionary = bodies[id]
		b["t"] = float(b["t"]) - dt
		if float(b["t"]) > 0.0:
			continue
		if Net.items != null:
			var k := 0
			for s in b["slots"]:
				if s.is_empty():
					continue
				var a := float(k) * 2.399963
				Net.items.drop_slot(s, (b["pos"] as Vector3)
						+ Vector3(cos(a), 0.0, sin(a)) * (0.4 + 0.25 * sqrt(float(k))))
				k += 1
		for peer in _open.keys():
			if int(_open[peer]) == int(id):
				server_close(int(peer))
		_remove(int(id))
		Net.send_body_gone(int(id))

static func _empty(slots: Array) -> bool:
	for s in slots:
		if not s.is_empty():
			return false
	return true

static func wire(b: Dictionary) -> Dictionary:
	return {"id": int(b["id"]), "name": str(b["name"]), "pos": b["pos"], "yaw": float(b["yaw"]),
			"slots": HazoInventory._pack(b["slots"]), "t": float(b["t"])}

func state() -> Array:
	var out := []
	for b in bodies.values():
		out.append(wire(b))
	return out

func to_save() -> Dictionary:
	return {"bodies": state(), "next": _next}

func from_save(d: Dictionary) -> void:
	for w in d.get("bodies", []):
		on_body(w, true)
	_next = maxi(_next, int(d.get("next", 1)))

func on_body(w: Dictionary, settled: bool = false) -> void:
	var id := int(w["id"])
	var known := bodies.has(id)
	if known and multiplayer.multiplayer_peer != null and multiplayer.is_server():
		return
	var b := {"id": id, "name": str(w["name"]), "pos": w["pos"], "yaw": float(w["yaw"]),
			"slots": HazoInventory._unpack(w["slots"]), "t": float(w["t"])}
	bodies[id] = b
	_next = maxi(_next, id + 1)
	if not known:
		_show(b, settled)
	var hud := HazoInventoryHud.current
	if hud != null and hud.body_id == id:
		hud.body_updated(b["slots"])

func on_state(list: Array) -> void:
	for w in list:
		on_body(w, true)

func on_gone(id: int) -> void:
	_remove(id)

func _remove(id: int) -> void:
	bodies.erase(id)
	if _nodes.has(id):
		(_nodes[id] as Node).queue_free()
		_nodes.erase(id)
	if target == id:
		target = -1
	var hud := HazoInventoryHud.current
	if hud != null and hud.body_id == id:
		hud.close_body()

func _show(b: Dictionary, settled: bool) -> void:
	if Net.dedicated:
		return
	if _model == null:
		_model = load(MODEL) as PackedScene
		_pose_lib = load(HazoPlayer.UAL1) as AnimationLibrary
	if _model == null:
		return
	var root := Node3D.new()
	root.name = "Body%d" % int(b["id"])
	add_child(root)
	root.global_position = b["pos"]
	root.rotation.y = float(b["yaw"])
	var body := _model.instantiate() as Node3D
	body.rotation.y = PI
	root.add_child(body)
	HazoPlayer.toon_model(body)
	var sk := body.find_child("*Skeleton*", true, false) as Skeleton3D
	if sk != null:
		HazoPlayer.fix_motion_scale(sk)
	root.set_meta("skeleton", sk)
	var anim := body.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim != null and _pose_lib != null:
		if not anim.has_animation_library(&"ual1"):
			anim.add_animation_library(&"ual1", _pose_lib)
		if anim.has_animation(POSE):
			var length := anim.get_animation(POSE).length
			anim.play(POSE)
			if settled:
				anim.seek(length - 0.02, true)
				anim.pause()
			else:
				get_tree().create_timer(maxf(0.0, length - 0.03)).timeout.connect(
						func(): if is_instance_valid(anim): anim.pause())
	_nodes[b["id"]] = root

func aim_point(id: int) -> Vector3:
	var root := _nodes.get(id) as Node3D
	if root == null:
		return bodies[id]["pos"] + Vector3.UP * 0.25 if bodies.has(id) else Vector3.ZERO
	var sk := root.get_meta("skeleton") as Skeleton3D
	if sk != null:
		var hips := sk.find_bone(&"Hips")
		if hips >= 0:
			return sk.global_transform * sk.get_bone_global_pose(hips).origin
	return root.global_position + Vector3.UP * 0.25

func _aim() -> void:
	var best := -1
	var local: HazoPlayer = null
	if multiplayer.multiplayer_peer != null:
		local = Session.get_player(multiplayer.get_unique_id()) as HazoPlayer
	var cam := get_viewport().get_camera_3d()
	if local != null and not local.is_dead() and cam != null and not bodies.is_empty():
		var from := cam.global_position
		var fwd := -cam.global_transform.basis.z
		var best_off := INF
		for id in _nodes:
			var to := aim_point(id) - from
			var along := to.dot(fwd)
			if along < 0.2 or along > REACH:
				continue
			var off := (to - fwd * along).length()
			if off < maxf(0.55, along * 0.2) and off < best_off:
				best_off = off
				best = id
	target = best

func target_name() -> String:
	return str(bodies[target]["name"]) if bodies.has(target) else ""

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"interact") or target < 0 or Chat.typing:
		return
	if Net.items != null and not Net.items.target.is_empty():
		return
	var hud := HazoInventoryHud.current
	if hud != null and bodies.has(target):
		hud.open_body(target, bodies[target]["slots"])
		get_viewport().set_input_as_handled()
