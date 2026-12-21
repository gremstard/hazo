extends Node

const DEFAULT_PORT := 27015

var game_type: int = HazoGameType.Type.LOCAL
var claim_version := ""
var joined: bool = false

signal status(text: String)
signal session_started
signal session_ended
signal world_config_received

var roster: Dictionary = {}
signal roster_changed
signal chat_line(text: String)
signal area_said(peer: int, text: String)
signal voice_heard(peer: int, data: PackedByteArray)

const NAME_MAX := 16
const RECONNECT_TRIES := 5
const RECONNECT_DELAY := 2.0

var _last_address := ""
var _last_port := 0
var _reconnect_left := 0
var _reconnecting := false

var world_config: Dictionary = {}
var dedicated := false

var _peer: ENetMultiplayerPeer

func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)

func is_online() -> bool:
	return multiplayer.multiplayer_peer != null \
			and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer)

func is_host() -> bool:
	return is_online() and multiplayer.is_server()

func host(port: int = DEFAULT_PORT) -> Error:
	leave()
	game_type = HazoGameType.Type.PUBLIC
	_peer = ENetMultiplayerPeer.new()
	var err := _peer.create_server(port, HazoGameType.max_clients(game_type))
	if err != OK:
		status.emit("Could not host on port %d (error %d)" % [port, err])
		_peer = null
		return err
	_use_auth(_server_auth)
	multiplayer.multiplayer_peer = _peer
	roster = {} if dedicated else {1: GameSettings.player_name.strip_edges().substr(0, NAME_MAX)}
	roster_changed.emit()
	status.emit("Hosting %s on port %d" % [HazoGameType.display_name(game_type), port])
	status.emit("On this network, join %s:%d" % [local_address(), port])
	_open_router(port)
	session_started.emit()
	return OK

func join(address: String, port: int = DEFAULT_PORT) -> Error:
	leave()
	_last_address = address
	_last_port = port
	_reconnect_left = RECONNECT_TRIES
	_peer = ENetMultiplayerPeer.new()
	var err := _peer.create_client(address, port)
	if err != OK:
		status.emit("Could not reach %s:%d (error %d)" % [address, port, err])
		_peer = null
		return err
	_use_auth(_client_auth)
	multiplayer.multiplayer_peer = _peer
	status.emit("Connecting to %s:%d..." % [address, port])
	return OK

func play_offline() -> void:
	leave()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	roster = {1: GameSettings.player_name.strip_edges().substr(0, NAME_MAX)}
	roster_changed.emit()
	session_started.emit()

func leave() -> void:
	world_config.clear()
	joined = false
	roster.clear()
	_reconnecting = false
	_reconnect_left = 0
	roster_changed.emit()
	var session := get_node_or_null(^"/root/Session")
	if session != null:
		session.call("clear")
	if _peer != null:
		_peer.close()
		_peer = null
	multiplayer.multiplayer_peer = null
	_close_router()

const ROUTER_LEASE := 86400
var public_address := ""
var _router: UPNP
var _router_port := 0
var _router_thread: Thread
var _router_gen := 0

func _open_router(port: int) -> void:
	_close_router()
	_router_thread = Thread.new()
	_router_thread.start(_router_work.bind(port, _router_gen))

func _router_work(port: int, gen: int) -> void:
	var upnp := UPNP.new()
	var err := upnp.discover(2000, 2, "InternetGatewayDevice")
	var gw := upnp.get_gateway() if err == UPNP.UPNP_RESULT_SUCCESS else null
	if gw == null or not gw.is_valid_gateway():
		_router_done.call_deferred(null, port, "", "no router answered UPnP (error %d)" % err, gen)
		return
	var r := upnp.add_port_mapping(port, port, "HAZO", "UDP", ROUTER_LEASE)
	if r == UPNP.UPNP_RESULT_ONLY_PERMANENT_LEASE_SUPPORTED:
		r = upnp.add_port_mapping(port, port, "HAZO", "UDP", 0)
	if r != UPNP.UPNP_RESULT_SUCCESS:
		_router_done.call_deferred(null, port, "", "the router refused (UPnP error %d)" % r, gen)
		return
	_router_done.call_deferred(upnp, port, upnp.query_external_address(), "", gen)

func _router_done(upnp: UPNP, port: int, outside: String, why: String, gen: int) -> void:
	if gen != _router_gen:
		if upnp != null:
			upnp.delete_port_mapping(port, "UDP")
		return
	if _router_thread != null:
		_router_thread.wait_to_finish()
		_router_thread = null
	if upnp == null or outside.is_empty():
		public_address = ""
		status.emit("From the internet: not reachable - %s. Forward UDP %d to %s on the router to open it."
				% [why if not why.is_empty() else "the router gave no outside address", port, local_address()])
		return
	_router = upnp
	_router_port = port
	public_address = "%s:%d" % [outside, port]
	status.emit("From the internet, join %s (router port opened by UPnP)" % public_address)

func _close_router() -> void:
	_router_gen += 1
	if _router_thread != null:
		_router_thread.wait_to_finish()
		_router_thread = null
	if _router != null:
		_router.delete_port_mapping(_router_port, "UDP")
		_router = null
	public_address = ""

func _exit_tree() -> void:
	_close_router()

func local_address() -> String:
	for a in IP.get_local_addresses():
		if a.begins_with("127.") or a.contains(":"):
			continue
		if a.begins_with("192.168.") or a.begins_with("10.") or a.begins_with("172."):
			return a
	return "127.0.0.1"

const LINK_TIMEOUT_MS := 60000

func _long_timeout(id: int) -> void:
	if _peer == null:
		return
	var link := _peer.get_peer(id)
	if link != null:
		link.set_timeout(32, LINK_TIMEOUT_MS / 4, LINK_TIMEOUT_MS)

func _on_peer_connected(id: int) -> void:
	_long_timeout(id)
	if multiplayer.is_server():
		if not roster.has(id):
			roster[id] = "Player %d" % id
		_publish_roster()

func _on_peer_disconnected(id: int) -> void:
	if multiplayer.is_server():
		var who: String = display_name(id)
		roster.erase(id)
		_publish_roster()
		broadcast_system("%s left" % who)

func _on_connected() -> void:
	_long_timeout(1)
	joined = true
	status.emit("Connected")
	_reconnect_left = RECONNECT_TRIES
	_reconnecting = false
	announce_name.rpc_id(1, GameSettings.player_name)
	session_started.emit()

func _on_connection_failed() -> void:
	if _try_reconnect():
		return
	status.emit("Connection failed")
	leave()

func _on_server_disconnected() -> void:
	if _try_reconnect():
		return
	status.emit("Host closed the game")
	leave()
	session_ended.emit()

func _try_reconnect() -> bool:
	if _last_address.is_empty() or _reconnect_left <= 0:
		return false
	_reconnect_left -= 1
	_reconnecting = true
	joined = false
	status.emit("Connection lost - retrying (%d left)..." % (_reconnect_left + 1))
	if _peer != null:
		_peer.close()
		_peer = null
	multiplayer.multiplayer_peer = null
	var session := get_node_or_null(^"/root/Session")
	if session != null:
		session.call("clear")
	get_tree().create_timer(RECONNECT_DELAY).timeout.connect(_reconnect_now)
	return true

func _reconnect_now() -> void:
	if not _reconnecting:
		return
	var p := ENetMultiplayerPeer.new()
	if p.create_client(_last_address, _last_port) != OK:
		if not _try_reconnect():
			status.emit("Could not reconnect")
			_reconnecting = false
			session_ended.emit()
		return
	_peer = p
	_use_auth(_client_auth)
	multiplayer.multiplayer_peer = _peer

func is_reconnecting() -> bool:
	return _reconnecting

func display_name(peer_id: int) -> String:
	return roster.get(peer_id, "Player %d" % peer_id)

func _publish_roster() -> void:
	roster_changed.emit()
	receive_roster.rpc(roster)

@rpc("any_peer", "call_remote", "reliable")
func announce_name(wanted: String) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	var clean := wanted.strip_edges().substr(0, NAME_MAX)
	if clean.is_empty():
		clean = "Player %d" % id
	var taken := []
	for k in roster:
		if k != id:
			taken.append(roster[k])
	var candidate := clean
	var n := 2
	while candidate in taken:
		candidate = "%s (%d)" % [clean, n]
		n += 1
	roster[id] = candidate
	_publish_roster()
	broadcast_system("%s joined" % candidate)

@rpc("authority", "call_remote", "reliable")
func receive_roster(r: Dictionary) -> void:
	roster = r
	roster_changed.emit()

@rpc("any_peer", "call_remote", "reliable")
func say(text: String) -> void:
	if not multiplayer.is_server():
		return
	_server_say(multiplayer.get_remote_sender_id(), text)

func send_chat(text: String) -> void:
	var clean := text.strip_edges()
	if clean.is_empty():
		return
	if multiplayer.is_server():
		_server_say(multiplayer.get_unique_id(), clean)
	else:
		say.rpc_id(1, clean)

func _server_say(from: int, text: String) -> void:
	var clean := text.strip_edges().substr(0, 200)
	if clean.is_empty():
		return
	var line := "%s: %s" % [display_name(from), clean]
	receive_chat.rpc(line)
	chat_line.emit(line)

@rpc("authority", "call_remote", "reliable")
func receive_chat(line: String) -> void:
	chat_line.emit(line)

func broadcast_system(text: String) -> void:
	if not multiplayer.is_server():
		return
	var line := "* %s" % text
	receive_chat.rpc(line)
	chat_line.emit(line)

const AREA_HEARD := 150.0

func send_area(text: String) -> void:
	var clean := text.strip_edges()
	if clean.is_empty():
		return
	if multiplayer.is_server():
		_server_area(multiplayer.get_unique_id(), clean)
	else:
		say_area.rpc_id(1, clean)

@rpc("any_peer", "call_remote", "reliable")
func say_area(text: String) -> void:
	if not multiplayer.is_server():
		return
	_server_area(multiplayer.get_remote_sender_id(), text)

func _server_area(from: int, text: String) -> void:
	var clean := text.strip_edges().substr(0, 120)
	var speaker := Session.get_player(from)
	if clean.is_empty() or speaker == null:
		return
	for peer in _peers_near(speaker.global_position, AREA_HEARD, -1):
		if peer == multiplayer.get_unique_id():
			area_said.emit(from, clean)
		else:
			_area_line.rpc_id(peer, from, clean)

@rpc("authority", "call_remote", "reliable")
func _area_line(from: int, text: String) -> void:
	area_said.emit(from, text)

func _peers_near(at: Vector3, dist: float, skip: int) -> Array[int]:
	var out: Array[int] = []
	if Session.players == null:
		return out
	for c in Session.players.get_children():
		var peer := int(String(c.name))
		if peer != skip and peer != 0 and (c as Node3D).global_position.distance_to(at) <= dist:
			out.append(peer)
	return out

const VOICE_HEARD := 45.0
const VOICE_CHANNEL := 3

func send_voice(data: PackedByteArray) -> void:
	if multiplayer.multiplayer_peer == null:
		return
	if multiplayer.is_server():
		_server_voice(multiplayer.get_unique_id(), data)
	else:
		voice_up.rpc_id(1, data)

@rpc("any_peer", "call_remote", "unreliable_ordered", VOICE_CHANNEL)
func voice_up(data: PackedByteArray) -> void:
	if not multiplayer.is_server() or data.size() > 4096:
		return
	_server_voice(multiplayer.get_remote_sender_id(), data)

func _server_voice(from: int, data: PackedByteArray) -> void:
	var speaker := Session.get_player(from)
	if speaker == null or (speaker as HazoPlayer).is_dead():
		return
	for peer in _peers_near(speaker.global_position, VOICE_HEARD, from):
		if peer == multiplayer.get_unique_id():
			voice_heard.emit(from, data)
		else:
			_voice_down.rpc_id(peer, from, data)

@rpc("authority", "call_remote", "unreliable_ordered", VOICE_CHANNEL)
func _voice_down(from: int, data: PackedByteArray) -> void:
	voice_heard.emit(from, data)

func collect_world_config() -> Dictionary:
	var cfg := {}
	var biomes: Resource = load("res://resources/biomes.tres")
	if biomes != null:
		for p in biomes.get_property_list():
			if not (p["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE):
				continue
			var n: String = p["name"]
			if n.begins_with("_") or p["type"] == TYPE_OBJECT:
				continue
			cfg[n] = biomes.get(n)
	var w := HazoWorldFile.active()
	cfg["seed"] = w.numeric()
	cfg["map_type"] = w.resolved_map_type()
	cfg["world_name"] = w.name
	cfg["world_game_type"] = w.game_type
	cfg["day_minutes"] = w.day_minutes
	cfg["map_detail"] = w.map_detail
	cfg["fall_damage"] = w.fall_damage
	cfg["flat"] = w.flat
	cfg["mod_world"] = w.mod_world
	var cycle := get_tree().root.find_child("DayCycle", true, false)
	if cycle != null:
		cfg["phase"] = cycle.get("phase")
	return cfg

@rpc("any_peer", "call_remote", "reliable")
func request_world_config() -> void:
	if not multiplayer.is_server():
		return
	var who := multiplayer.get_remote_sender_id()
	receive_world_config.rpc_id(who, collect_world_config())

@rpc("authority", "call_remote", "reliable")
func receive_world_config(cfg: Dictionary) -> void:
	world_config = cfg
	var w := HazoWorldFile.new()
	w.name = str(cfg.get("world_name", "Server"))
	w.seed_text = str(int(cfg.get("seed", 0)))
	w.map_type = int(cfg.get("map_type", HazoWorldFile.MapType.NATURAL))
	w.game_type = int(cfg.get("world_game_type", game_type))
	w.day_minutes = int(cfg.get("day_minutes", HazoWorldFile.DEFAULT_DAY_LENGTH))
	w.map_detail = int(cfg.get("map_detail", 1))
	w.fall_damage = bool(cfg.get("fall_damage", true))
	w.flat = bool(cfg.get("flat", false))
	w.mod_world = str(cfg.get("mod_world", ""))
	HazoWorldFile.current = w
	status.emit("Received world settings from host")
	world_config_received.emit()

func apply_world_config(biomes: Resource) -> void:
	if world_config.is_empty() or biomes == null:
		return
	for key in world_config:
		if key == "seed" or key == "map_type":
			continue
		if key in biomes:
			biomes.set(key, world_config[key])

signal peer_world_ready(peer_id: int)

@rpc("any_peer", "call_remote", "reliable")
func notify_world_ready() -> void:
	if not multiplayer.is_server():
		return
	peer_world_ready.emit(multiplayer.get_remote_sender_id())

var _terrain_edit: Callable = Callable()
var terrain_edits: Array = []

const EDIT_REACH := 12.0
const EDIT_RADIUS_MAX := 6.0

func register_terrain_editor(cb: Callable) -> void:
	_terrain_edit = cb

func edit_terrain(position: Vector3, radius: float, add: bool) -> void:
	if multiplayer.is_server():
		_server_edit(multiplayer.get_unique_id(), position, radius, add)
	else:
		request_edit.rpc_id(1, position, radius, add)

@rpc("any_peer", "call_remote", "reliable")
func request_edit(position: Vector3, radius: float, add: bool) -> void:
	if not multiplayer.is_server():
		return
	_server_edit(multiplayer.get_remote_sender_id(), position, radius, add)

func _server_edit(from: int, position: Vector3, radius: float, add: bool) -> void:
	var session := get_node_or_null(^"/root/Session")
	if session != null:
		var who: Node3D = session.call("get_player", from)
		if who != null and who.global_position.distance_to(position) > EDIT_REACH:
			return
	if HazoWorld.protected(position):
		return
	apply_edit.rpc(position, clampf(radius, 0.1, EDIT_RADIUS_MAX), add)

@rpc("authority", "call_local", "reliable")
func apply_edit(position: Vector3, radius: float, add: bool) -> void:
	terrain_edits.append([position, radius, add])
	if _terrain_edit.is_valid():
		_terrain_edit.call(position, radius, add)

func server_edit(position: Vector3, radius: float, add: bool) -> void:
	if HazoWorld.protected(position):
		return
	apply_edit.rpc(position, clampf(radius, 0.1, EDIT_RADIUS_MAX), add)

func send_terrain_state(peer: int) -> void:
	_terrain_state.rpc_id(peer, terrain_edits)

@rpc("authority", "call_remote", "reliable")
func _terrain_state(list: Array) -> void:
	terrain_edits = list
	if _terrain_edit.is_valid():
		for e in list:
			_terrain_edit.call(e[0], float(e[1]), bool(e[2]))

func dev_teleport(to: Vector3) -> void:
	if not HazoDev.is_dev():
		return
	if multiplayer.is_server():
		_do_teleport(multiplayer.get_unique_id(), to)
	else:
		request_teleport.rpc_id(1, to)

@rpc("any_peer", "call_remote", "reliable")
func request_teleport(to: Vector3) -> void:
	if not multiplayer.is_server() or not ResourceLoader.exists(HazoDev.SOURCE_MARKER):
		return
	_do_teleport(multiplayer.get_remote_sender_id(), to)

func _do_teleport(peer_id: int, to: Vector3) -> void:
	var session := get_node_or_null(^"/root/Session")
	if session == null:
		return
	var who: Node3D = session.call("get_player", peer_id)
	if who == null:
		return
	who.global_position = to
	if who is CharacterBody3D:
		(who as CharacterBody3D).velocity = Vector3.ZERO
	if who.has_method("teleported"):
		who.call("teleported")

var _respawner: Callable = Callable()

func register_respawner(cb: Callable) -> void:
	_respawner = cb

func respawn(at_bag: bool = false) -> void:
	if multiplayer.is_server():
		if _respawner.is_valid():
			_respawner.call(multiplayer.get_unique_id(), at_bag)
	else:
		request_respawn.rpc_id(1, at_bag)

@rpc("any_peer", "call_remote", "reliable")
func request_respawn(at_bag: bool) -> void:
	if multiplayer.is_server() and _respawner.is_valid():
		_respawner.call(multiplayer.get_remote_sender_id(), at_bag)

var items: HazoGroundItems
signal picked_up(id: StringName, n: int)

func register_items(handler: HazoGroundItems) -> void:
	items = handler

func pickup(key: String) -> void:
	if multiplayer.is_server():
		if items != null:
			items.server_pickup(multiplayer.get_unique_id(), key)
	else:
		request_pickup.rpc_id(1, key)

@rpc("any_peer", "call_remote", "reliable")
func request_pickup(key: String) -> void:
	if multiplayer.is_server() and items != null:
		items.server_pickup(multiplayer.get_remote_sender_id(), key)

func inventory_move(fc: int, fi: int, tc: int, ti: int, count: int) -> void:
	if multiplayer.is_server():
		if items != null:
			items.server_move(multiplayer.get_unique_id(), fc, fi, tc, ti, count)
	else:
		request_inventory_move.rpc_id(1, fc, fi, tc, ti, count)

@rpc("any_peer", "call_remote", "reliable")
func request_inventory_move(fc: int, fi: int, tc: int, ti: int, count: int) -> void:
	if multiplayer.is_server() and items != null:
		items.server_move(multiplayer.get_remote_sender_id(), fc, fi, tc, ti, count)

func inventory_drop(c: int, i: int, count: int) -> void:
	if multiplayer.is_server():
		if items != null:
			items.server_drop(multiplayer.get_unique_id(), c, i, count)
	else:
		request_inventory_drop.rpc_id(1, c, i, count)

@rpc("any_peer", "call_remote", "reliable")
func request_inventory_drop(c: int, i: int, count: int) -> void:
	if multiplayer.is_server() and items != null:
		items.server_drop(multiplayer.get_remote_sender_id(), c, i, count)

func use_slot(c: int, i: int) -> void:
	if multiplayer.is_server():
		if use != null:
			use.server_use_slot(multiplayer.get_unique_id(), c, i)
	else:
		request_use_slot.rpc_id(1, c, i)

@rpc("any_peer", "call_remote", "reliable")
func request_use_slot(c: int, i: int) -> void:
	if multiplayer.is_server() and use != null:
		use.server_use_slot(multiplayer.get_remote_sender_id(), c, i)

func send_inventory(peer: int, wire: Array) -> void:
	receive_inventory.rpc_id(peer, wire)

@rpc("authority", "call_remote", "reliable")
func receive_inventory(wire: Array) -> void:
	var p := Session.get_player(multiplayer.get_unique_id()) as HazoPlayer
	if p != null:
		p.inventory.from_wire(wire)

func notify_picked(peer: int, id: String, n: int) -> void:
	if peer == multiplayer.get_unique_id():
		picked_up.emit(StringName(id), n)
	else:
		_picked.rpc_id(peer, id, n)

@rpc("authority", "call_remote", "reliable")
func _picked(id: String, n: int) -> void:
	picked_up.emit(StringName(id), n)

func broadcast_gone(key: String) -> void:
	_item_gone.rpc(key)

@rpc("authority", "call_remote", "reliable")
func _item_gone(key: String) -> void:
	if items != null:
		items.on_gone(key)

func broadcast_drop(key: String, it: Dictionary) -> void:
	_item_dropped.rpc(it)

@rpc("authority", "call_remote", "reliable")
func _item_dropped(it: Dictionary) -> void:
	if items != null:
		items.on_dropped(it)

func send_ground_state(peer: int) -> void:
	if items != null and peer != multiplayer.get_unique_id():
		_ground_state.rpc_id(peer, items.state())

@rpc("authority", "call_remote", "reliable")
func _ground_state(s: Dictionary) -> void:
	if items != null:
		items.on_state(s)

var bodies: HazoBodies

func register_bodies(handler: HazoBodies) -> void:
	bodies = handler

var loot: HazoLoot

func register_loot(handler: HazoLoot) -> void:
	loot = handler

func send_loot(key: String, wire: Array) -> void:
	if multiplayer.multiplayer_peer != null:
		_loot.rpc(key, wire)

@rpc("authority", "call_remote", "reliable")
func _loot(key: String, wire: Array) -> void:
	if loot != null:
		loot.on_contents(key, wire)

func send_loot_gone(key: String, is_gone: bool) -> void:
	if multiplayer.multiplayer_peer != null:
		_loot_gone.rpc(key, is_gone)

@rpc("authority", "call_remote", "reliable")
func _loot_gone(key: String, is_gone: bool) -> void:
	if loot != null:
		loot.on_gone(key, is_gone)

func send_loot_state(peer: int) -> void:
	if loot != null and peer != multiplayer.get_unique_id():
		_loot_state.rpc_id(peer, loot.state())

@rpc("authority", "call_remote", "reliable")
func _loot_state(list: Array) -> void:
	if loot != null:
		loot.on_state(list)

var _ext := {}

func loot_open(id: Variant, kind := "body") -> void:
	if multiplayer.is_server():
		_server_loot_open(multiplayer.get_unique_id(), kind, id)
	else:
		request_loot_open.rpc_id(1, id, kind)

@rpc("any_peer", "call_remote", "reliable")
func request_loot_open(id: Variant, kind: String) -> void:
	if multiplayer.is_server():
		_server_loot_open(multiplayer.get_remote_sender_id(), kind, id)

func _server_loot_open(peer: int, kind: String, id: Variant) -> void:
	match kind:
		"body":
			if bodies != null:
				bodies.server_open(peer, int(id))
		"fire":
			if building != null:
				building.server_open_fire(peer, int(id))
		"loot":
			if loot != null:
				loot.server_open(peer, str(id))

func loot_close() -> void:
	if multiplayer.multiplayer_peer == null:
		return
	if multiplayer.is_server():
		ext_close(multiplayer.get_unique_id())
	else:
		request_loot_close.rpc_id(1)

@rpc("any_peer", "call_remote", "reliable")
func request_loot_close() -> void:
	if multiplayer.is_server():
		ext_close(multiplayer.get_remote_sender_id())

func ext_open(peer: int, src: Object, key: Variant) -> void:
	var p := Session.get_player(peer) as HazoPlayer
	if p == null:
		return
	_ext[peer] = [src, key]
	p.inventory.external = src.call(&"ext_slots", key)
	p.inventory.external_rule = func(i: int, id: StringName) -> bool:
		return bool(src.call(&"ext_accepts", key, i, id))

func ext_close(peer: int) -> void:
	_ext.erase(peer)
	var p := Session.get_player(peer) as HazoPlayer
	if p != null:
		p.inventory.external = []
		p.inventory.external_rule = Callable()

func ext_check(p: HazoPlayer) -> bool:
	var o: Array = _ext.get(p.owner_peer, [])
	if not o.is_empty() and is_instance_valid(o[0]) and not p.is_dead() \
			and bool(o[0].call(&"ext_reach", o[1], p)):
		return true
	ext_close(p.owner_peer)
	return false

func ext_changed(p: HazoPlayer) -> void:
	var o: Array = _ext.get(p.owner_peer, [])
	if not o.is_empty() and is_instance_valid(o[0]):
		o[0].call(&"ext_changed", o[1])

func ext_took(p: HazoPlayer, i: int, s: Dictionary) -> void:
	var o: Array = _ext.get(p.owner_peer, [])
	if not o.is_empty() and is_instance_valid(o[0]) and o[0].has_method(&"ext_took"):
		o[0].call(&"ext_took", o[1], i, s, p.owner_peer)

func ext_close_all(src: Object, key: Variant) -> void:
	for peer in _ext.keys():
		var o: Array = _ext[peer]
		if o[0] == src and o[1] == key:
			ext_close(int(peer))

func ext_key(peer: int, src: Object) -> Variant:
	var o: Array = _ext.get(peer, [])
	return o[1] if not o.is_empty() and o[0] == src else null

func take_all(c: int) -> void:
	if multiplayer.is_server():
		if bodies != null:
			bodies.server_take_all(multiplayer.get_unique_id(), c)
	else:
		request_take_all.rpc_id(1, c)

@rpc("any_peer", "call_remote", "reliable")
func request_take_all(c: int) -> void:
	if multiplayer.is_server() and bodies != null:
		bodies.server_take_all(multiplayer.get_remote_sender_id(), c)

func send_body(w: Dictionary) -> void:
	if multiplayer.multiplayer_peer != null:
		_body.rpc(w)

@rpc("authority", "call_remote", "reliable")
func _body(w: Dictionary) -> void:
	if bodies != null:
		bodies.on_body(w)

func send_body_gone(id: int) -> void:
	if multiplayer.multiplayer_peer != null:
		_body_gone.rpc(id)

@rpc("authority", "call_remote", "reliable")
func _body_gone(id: int) -> void:
	if bodies != null:
		bodies.on_gone(id)

func send_bodies_state(peer: int) -> void:
	if bodies != null and peer != multiplayer.get_unique_id():
		_bodies_state.rpc_id(peer, bodies.state())

@rpc("authority", "call_remote", "reliable")
func _bodies_state(list: Array) -> void:
	if bodies != null:
		bodies.on_state(list)

var use: HazoUse
var building: HazoBuilding
var worked: HazoWorked

func register_use(handler: HazoUse) -> void:
	use = handler

func register_building(handler: HazoBuilding) -> void:
	building = handler

func register_worked(handler: HazoWorked) -> void:
	worked = handler

func select_slot(i: int) -> void:
	if multiplayer.is_server():
		_server_select(multiplayer.get_unique_id(), i)
	else:
		request_select.rpc_id(1, i)

@rpc("any_peer", "call_remote", "reliable")
func request_select(i: int) -> void:
	if multiplayer.is_server():
		_server_select(multiplayer.get_remote_sender_id(), i)

func _server_select(peer: int, i: int) -> void:
	var p := Session.get_player(peer) as HazoPlayer
	if p != null:
		p.held_slot = clampi(i, 0, 8)

func reverse() -> void:
	if multiplayer.is_server():
		_note_reverse(multiplayer.get_unique_id())
	else:
		request_reverse.rpc_id(1)

@rpc("any_peer", "call_remote", "reliable")
func request_reverse() -> void:
	if multiplayer.is_server():
		_note_reverse(multiplayer.get_remote_sender_id())

func _note_reverse(peer: int) -> void:
	var p := Session.get_player(peer) as HazoPlayer
	if p != null and not p.is_dead() and HazoCombat.block_of(p.held_id()) > 0.0:
		p.reverse_at = HazoCombat.now()

func use_item(primary: bool, origin: Vector3, dir: Vector3, claim: Dictionary,
		extra := {}) -> void:
	if multiplayer.is_server():
		if use != null:
			use.server_use(multiplayer.get_unique_id(), primary, origin, dir, claim, extra)
	else:
		request_use.rpc_id(1, primary, origin, dir, claim, extra)

@rpc("any_peer", "call_remote", "reliable")
func request_use(primary: bool, origin: Vector3, dir: Vector3, claim: Dictionary,
		extra: Dictionary) -> void:
	if multiplayer.is_server() and use != null:
		use.server_use(multiplayer.get_remote_sender_id(), primary, origin, dir, claim, extra)

func pick_bush(claim: Dictionary) -> void:
	if multiplayer.is_server():
		if use != null:
			use.server_pick_bush(multiplayer.get_unique_id(), claim)
	else:
		request_pick_bush.rpc_id(1, claim)

@rpc("any_peer", "call_remote", "reliable")
func request_pick_bush(claim: Dictionary) -> void:
	if multiplayer.is_server() and use != null:
		use.server_pick_bush(multiplayer.get_remote_sender_id(), claim)

func hit_fx(point: Vector3, normal: Vector3, kind: String) -> void:
	_hit_fx.rpc(point, normal, kind)

@rpc("authority", "call_local", "unreliable")
func _hit_fx(point: Vector3, normal: Vector3, kind: String) -> void:
	if use != null and not dedicated:
		use.show_fx(point, normal, kind)
		var snd := HazoSfx.surface(kind)
		if not snd.is_empty():
			HazoSfx.play_at(use, snd, point, -6.0 if kind.ends_with("_dull") else -1.0)

func weapon_broke(peer: int, id: String, point: Vector3) -> void:
	_weapon_broke.rpc(peer, id, point)

@rpc("authority", "call_local", "reliable")
func _weapon_broke(peer: int, _id: String, point: Vector3) -> void:
	if dedicated or use == null:
		return
	HazoSfx.play_at(use, "snap", point)
	use.show_fx(point, Vector3.UP, "steel")
	if peer == multiplayer.get_unique_id():
		var p := Session.get_player(peer) as HazoPlayer
		if p != null:
			p.camera_kick(Vector2(-2.5, randf_range(-2.0, 2.0)))

func hit_confirm(peer: int, weight: float, sound: String, point: Vector3) -> void:
	if peer == multiplayer.get_unique_id() or multiplayer.multiplayer_peer == null:
		_hit_confirm(weight, sound, point)
	elif peer > 0:
		_hit_confirm.rpc_id(peer, weight, sound, point)

@rpc("authority", "call_remote", "unreliable")
func _hit_confirm(weight: float, sound: String, point: Vector3) -> void:
	if dedicated:
		return
	var p := Session.get_player(multiplayer.get_unique_id()) as HazoPlayer
	if p == null:
		return
	if p.held != null and p.held.arm != null:
		p.held.arm.hit_stop(0.03 + 0.07 * weight)
	p.camera_kick(Vector2(0.5 + 1.5 * weight, randf_range(-0.6, 0.6) * weight))
	if not sound.is_empty() and use != null:
		HazoSfx.play_at(use, sound, point, -2.0)

func target_fx(path: NodePath, info: Dictionary) -> void:
	_target_fx.rpc(path, info)

@rpc("authority", "call_local", "unreliable")
func _target_fx(path: NodePath, info: Dictionary) -> void:
	if dedicated:
		return
	var n := get_tree().root.get_node_or_null(path)
	if n != null and n.has_method(&"hazo_hit_fx"):
		n.call(&"hazo_hit_fx", info)
	if use != null:
		var kind := str(n.call(&"hazo_hit_kind")) if n != null and n.has_method(&"hazo_hit_kind") \
				else "wood_dull"
		use.show_fx(info.get("point", Vector3.ZERO), info.get("normal", Vector3.UP), kind)
		if n != null and n.has_method(&"hazo_hit_sound"):
			HazoSfx.play_at(use, str(n.call(&"hazo_hit_sound")), info.get("point", Vector3.ZERO), -2.0)

func hurt_fx(peer: int, drain: bool) -> void:
	if multiplayer.multiplayer_peer == null:
		return
	_hurt_fx.rpc(peer, drain)

@rpc("authority", "call_local", "unreliable")
func _hurt_fx(peer: int, drain: bool) -> void:
	if dedicated:
		return
	var pl := Session.get_player(peer) as HazoPlayer
	if pl == null or pl.hurt == null:
		return
	if drain:
		pl.hurt.drain()
	else:
		pl.hurt.hit()

func combat_fx(victim: int, attacker: int, point: Vector3, normal: Vector3, result: int,
		taken: float, stagger: float, head := false) -> void:
	_combat_fx.rpc(victim, attacker, point, normal, result, taken, stagger, head)

@rpc("authority", "call_local", "reliable")
func _combat_fx(victim: int, attacker: int, point: Vector3, normal: Vector3, result: int,
		taken: float, stagger: float, head: bool) -> void:
	if dedicated:
		return
	if head and taken > 0.0 and use != null:
		HazoSfx.play_at(use, "block", point, -4.0)
	var me := multiplayer.get_unique_id()
	var sound := "flesh"
	match result:
		HazoCombat.Result.REVERSE:
			sound = "clang"
			_play_arm(victim, "parry")
			if use != null:
				use.show_fx(point, normal, "spark")
				use.show_fx(point, normal, "steel")
		HazoCombat.Result.BLOCK:
			sound = "block"
			_play_arm(victim, "blocked")
			if use != null:
				use.show_fx(point, normal, "steel_dull")
		HazoCombat.Result.BREAK:
			sound = "break"
			_play_arm(victim, "recoil")
			if use != null:
				use.show_fx(point, normal, "steel")
	if taken > 0.0 and use != null:
		use.show_fx(point, normal, "flesh")
	if use != null:
		HazoSfx.play_at(use, sound, point)
	var vp := Session.get_player(victim) as HazoPlayer
	if victim == me and vp != null:
		match result:
			HazoCombat.Result.REVERSE: vp.camera_kick(Vector2(-1.2, randf_range(-1.5, 1.5)))
			HazoCombat.Result.BLOCK: vp.camera_kick(Vector2(2.0, 0.0))
			_: vp.camera_kick(Vector2(clampf(taken * (0.25 if head else 0.15), 2.0, 10.0),
					randf_range(-2.0, 2.0) * (2.0 if head else 1.0)))
	if stagger > 0.0 and attacker != 0:
		_play_arm(attacker, "recoil")
		if attacker == me:
			var ap := Session.get_player(attacker) as HazoPlayer
			if ap != null:
				if ap.held != null:
					ap.held.stagger(stagger)
				ap.camera_kick(Vector2(-4.0, randf_range(-3.0, 3.0)))

func knockback(peer: int, impulse: Vector3) -> void:
	var p := Session.get_player(peer) as HazoPlayer
	if p == null:
		return
	p.knockback(impulse)
	if peer != multiplayer.get_unique_id() and multiplayer.multiplayer_peer != null:
		_knockback.rpc_id(peer, impulse)

@rpc("authority", "call_remote", "reliable")
func _knockback(impulse: Vector3) -> void:
	var p := Session.get_player(multiplayer.get_unique_id()) as HazoPlayer
	if p != null:
		p.knockback(impulse)

func stuck(peer: int, seconds: float) -> void:
	var p := Session.get_player(peer) as HazoPlayer
	if p == null:
		return
	p.stuck_for(seconds)
	if use != null:
		use.stagger(peer, seconds)
	_play_arm(peer, "stuck")
	_stuck.rpc(peer, seconds)

@rpc("authority", "call_remote", "reliable")
func _stuck(peer: int, seconds: float) -> void:
	_play_arm(peer, "stuck")
	if peer != multiplayer.get_unique_id():
		return
	var p := Session.get_player(peer) as HazoPlayer
	if p != null:
		p.stuck_for(seconds)
		if p.held != null:
			p.held.stagger(seconds)

func pull_embedded(peer: int) -> void:
	if multiplayer.is_server():
		if use != null:
			use.server_pull(multiplayer.get_unique_id(), peer)
	else:
		request_pull.rpc_id(1, peer)

@rpc("any_peer", "call_remote", "reliable")
func request_pull(peer: int) -> void:
	if multiplayer.is_server() and use != null:
		use.server_pull(multiplayer.get_remote_sender_id(), peer)

func target_event(path: NodePath, info: Dictionary) -> void:
	if multiplayer.multiplayer_peer != null and multiplayer.is_server():
		_target_event.rpc(path, info)

@rpc("authority", "call_local", "reliable")
func _target_event(path: NodePath, info: Dictionary) -> void:
	var n := get_tree().root.get_node_or_null(path)
	if n != null and n.has_method(&"hazo_event"):
		n.call(&"hazo_event", info)

const INTERACT_GROUP := &"hazo_interactable"
const INTERACT_SERVER_REACH := 4.0

func interact(path: NodePath) -> void:
	if multiplayer.is_server():
		_server_interact(multiplayer.get_unique_id(), path)
	else:
		request_interact.rpc_id(1, path)

@rpc("any_peer", "call_remote", "reliable")
func request_interact(path: NodePath) -> void:
	if multiplayer.is_server():
		_server_interact(multiplayer.get_remote_sender_id(), path)

func _server_interact(peer: int, path: NodePath) -> void:
	var p := Session.get_player(peer) as HazoPlayer
	var n := get_tree().root.get_node_or_null(path) as Node3D
	if p == null or p.is_dead() or n == null or not n.is_in_group(INTERACT_GROUP) \
			or not n.has_method(&"hazo_interact"):
		return
	if p.eye_position().distance_to(n.global_position) > INTERACT_SERVER_REACH:
		return
	n.call(&"hazo_interact", peer)

var cracks: HazoCracks

func register_cracks(handler: HazoCracks) -> void:
	cracks = handler

func crack_fx(key: String, point: Vector3, normal: Vector3, damage: float, ground: bool) -> void:
	if multiplayer.multiplayer_peer != null:
		_crack_fx.rpc(key, point, normal, damage, ground)

@rpc("authority", "call_local", "reliable")
func _crack_fx(key: String, point: Vector3, normal: Vector3, damage: float, ground: bool) -> void:
	if cracks != null:
		cracks.show_crack(key, point, normal, damage, ground)

func arm_anim(kind: String) -> void:
	if multiplayer.multiplayer_peer == null:
		return
	if multiplayer.is_server():
		_arm_anim.rpc(multiplayer.get_unique_id(), kind)
	else:
		request_arm_anim.rpc_id(1, kind)

@rpc("any_peer", "call_remote", "unreliable")
func request_arm_anim(kind: String) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if kind.length() > 12:
		return
	_play_arm(peer, kind)
	_arm_anim.rpc(peer, kind)

@rpc("authority", "call_remote", "unreliable")
func _arm_anim(peer: int, kind: String) -> void:
	if peer != multiplayer.get_unique_id():
		_play_arm(peer, kind)

func _play_arm(peer: int, kind: String) -> void:
	var p := Session.get_player(peer) as HazoPlayer
	if p != null and p.held != null and p.held.arm != null:
		p.held.arm.play(kind)

func gun_fx(at: Vector3, dir: Vector3, kind: String, shooter := 0) -> void:
	_gun_fx.rpc(at, dir, kind, shooter)

@rpc("authority", "call_local", "unreliable")
func _gun_fx(at: Vector3, dir: Vector3, kind: String, shooter: int) -> void:
	if use == null or dedicated or (shooter != 0 and shooter == multiplayer.get_unique_id()):
		return
	use.show_gun(at, dir, kind)

func dart_fx(from: Vector3, vel: Vector3, id := "crude_dart") -> void:
	_dart_fx.rpc(from, vel, id)

@rpc("authority", "call_local", "reliable")
func _dart_fx(from: Vector3, vel: Vector3, id: String) -> void:
	if use != null and not dedicated:
		use.show_dart(from, vel, StringName(id))

signal craft_started(id: String, times: int, seconds: float)
signal craft_finished(id: String, made: int)

var _craft_jobs := {}

func craft(id: String, times: int, station: int = -1) -> void:
	if multiplayer.is_server():
		_server_craft(multiplayer.get_unique_id(), id, times, station)
	else:
		request_craft.rpc_id(1, id, times, station)

@rpc("any_peer", "call_remote", "reliable")
func request_craft(id: String, times: int, station: int) -> void:
	if multiplayer.is_server():
		_server_craft(multiplayer.get_remote_sender_id(), id, times, station)

func _server_craft(peer: int, id: String, times: int, station: int) -> void:
	var p := Session.get_player(peer) as HazoPlayer
	var r := HazoCrafting.recipe(id)
	if p == null or p.is_dead() or r.is_empty() or items == null or _craft_jobs.has(peer):
		return
	times = clampi(times, 1, 50)
	var at := _station_tier(station, p)
	var speed := building.station_speed(p.global_position) if at > 0 else 1.0
	if not HazoCrafting.missing(p.inventory, r, at, times, _bench(station, at)).is_empty():
		_tell_craft_finished(peer, id, 0)
		return
	var secs := HazoCrafting.seconds(r, times, speed)
	_craft_jobs[peer] = {"id": id, "times": times, "station": station,
			"ends": Time.get_ticks_msec() / 1000.0 + secs}
	if peer == multiplayer.get_unique_id():
		craft_started.emit(id, times, secs)
	else:
		_craft_started.rpc_id(peer, id, times, secs)

@rpc("authority", "call_remote", "reliable")
func _craft_started(id: String, times: int, secs: float) -> void:
	craft_started.emit(id, times, secs)

func craft_cancel() -> void:
	if multiplayer.is_server():
		_server_craft_cancel(multiplayer.get_unique_id())
	else:
		request_craft_cancel.rpc_id(1)

@rpc("any_peer", "call_remote", "reliable")
func request_craft_cancel() -> void:
	if multiplayer.is_server():
		_server_craft_cancel(multiplayer.get_remote_sender_id())

func _server_craft_cancel(peer: int) -> void:
	if not _craft_jobs.has(peer):
		return
	var job: Dictionary = _craft_jobs[peer]
	_craft_jobs.erase(peer)
	_tell_craft_finished(peer, job["id"], 0)

func _tick_crafts() -> void:
	if _craft_jobs.is_empty():
		return
	var now := Time.get_ticks_msec() / 1000.0
	for peer in _craft_jobs.keys():
		var job: Dictionary = _craft_jobs[peer]
		if now < float(job["ends"]):
			continue
		_craft_jobs.erase(peer)
		var p := Session.get_player(peer) as HazoPlayer
		var r := HazoCrafting.recipe(job["id"])
		if p == null or p.is_dead() or r.is_empty():
			continue
		var at := _station_tier(int(job["station"]), p)
		var spill := []
		var made := HazoCrafting.craft(p.inventory, r, at, int(job["times"]), spill,
				_bench(int(job["station"]), at))
		for d in spill:
			var st := {"m": str(d[2])} if d.size() > 2 and str(d[2]) != "" else {}
			items.drop_at(d[0], int(d[1]), p.global_position + p.global_transform.basis.z * -0.6, [], st)
		if made > 0:
			items._push_inventory(p)
			notify_picked(peer, str(r["out"]), made * int(r["n"]))
		_tell_craft_finished(peer, job["id"], made)

func _bench(station: int, at: int) -> Variant:
	if at <= 0 or building == null:
		return null
	return building.ext_slots(station)

func _station_tier(station: int, p: HazoPlayer) -> int:
	if station < 0 or building == null or not building.station_in_reach(station, p.global_position):
		return 0
	return building.station_tier(station)

func _tell_craft_finished(peer: int, id: String, made: int) -> void:
	if peer == multiplayer.get_unique_id():
		craft_finished.emit(id, made)
	else:
		_craft_finished.rpc_id(peer, id, made)

@rpc("authority", "call_remote", "reliable")
func _craft_finished(id: String, made: int) -> void:
	craft_finished.emit(id, made)

func _process(_delta: float) -> void:
	if multiplayer.multiplayer_peer != null and multiplayer.is_server():
		_tick_crafts()

func place(spec: Dictionary) -> void:
	if multiplayer.is_server():
		if building != null:
			building.server_place(multiplayer.get_unique_id(), spec)
	else:
		request_place.rpc_id(1, spec)

@rpc("any_peer", "call_remote", "reliable")
func request_place(spec: Dictionary) -> void:
	if multiplayer.is_server() and building != null:
		building.server_place(multiplayer.get_remote_sender_id(), spec)

func lay(spec: Dictionary) -> void:
	if multiplayer.is_server():
		if building != null:
			building.server_lay(multiplayer.get_unique_id(), spec)
	else:
		request_lay.rpc_id(1, spec)

@rpc("any_peer", "call_remote", "reliable")
func request_lay(spec: Dictionary) -> void:
	if multiplayer.is_server() and building != null:
		building.server_lay(multiplayer.get_remote_sender_id(), spec)

func unlay(id: int) -> void:
	if multiplayer.is_server():
		if building != null:
			building.server_unlay(multiplayer.get_unique_id(), id)
	else:
		request_unlay.rpc_id(1, id)

@rpc("any_peer", "call_remote", "reliable")
func request_unlay(id: int) -> void:
	if multiplayer.is_server() and building != null:
		building.server_unlay(multiplayer.get_remote_sender_id(), id)

func toggle_door(id: int) -> void:
	if multiplayer.is_server():
		if building != null:
			building.server_toggle_door(multiplayer.get_unique_id(), id)
	else:
		request_door.rpc_id(1, id)

@rpc("any_peer", "call_remote", "reliable")
func request_door(id: int) -> void:
	if multiplayer.is_server() and building != null:
		building.server_toggle_door(multiplayer.get_remote_sender_id(), id)

func lock_container(id: int) -> void:
	if multiplayer.is_server():
		if building != null:
			building.server_lock(multiplayer.get_unique_id(), id)
	else:
		request_lock.rpc_id(1, id)

@rpc("any_peer", "call_remote", "reliable")
func request_lock(id: int) -> void:
	if multiplayer.is_server() and building != null:
		building.server_lock(multiplayer.get_remote_sender_id(), id)

func pull_lever(id: int) -> void:
	if multiplayer.multiplayer_peer == null or multiplayer.is_server():
		if building != null:
			building.server_pull(multiplayer.get_unique_id(), id)
	else:
		request_lever.rpc_id(1, id)

@rpc("any_peer", "call_remote", "reliable")
func request_lever(id: int) -> void:
	if multiplayer.is_server() and building != null:
		building.server_pull(multiplayer.get_remote_sender_id(), id)

func write_note(c: int, i: int, text: String) -> void:
	if multiplayer.multiplayer_peer == null or multiplayer.is_server():
		if items != null:
			items.server_write(multiplayer.get_unique_id(), c, i, text)
	else:
		request_write.rpc_id(1, c, i, text)

@rpc("any_peer", "call_remote", "reliable")
func request_write(c: int, i: int, text: String) -> void:
	if multiplayer.is_server() and items != null:
		items.server_write(multiplayer.get_remote_sender_id(), c, i, text.substr(0, 1000))

var alloys := HazoAlloyBook.new()

func alloys_send(peer: int) -> void:
	var v := alloys.view_of(HazoWorldSave.player_name(peer))
	if peer == multiplayer.get_unique_id():
		alloys.set_mine(v[0], v[1])
	elif multiplayer.multiplayer_peer != null:
		_alloys_view.rpc_id(peer, v[0], v[1])

@rpc("authority", "call_remote", "reliable")
func _alloys_view(view: Dictionary, naming: Array) -> void:
	alloys.set_mine(view, naming)

func alloys_learn(peer: int, key: String) -> void:
	if alloys.learn(HazoWorldSave.player_name(peer), key):
		alloys_send(peer)

func name_alloy(key: String, name: String) -> void:
	if multiplayer.multiplayer_peer == null or multiplayer.is_server():
		_server_name_alloy(multiplayer.get_unique_id(), key, name)
	else:
		request_name_alloy.rpc_id(1, key, name)

@rpc("any_peer", "call_remote", "reliable")
func request_name_alloy(key: String, name: String) -> void:
	if multiplayer.is_server():
		_server_name_alloy(multiplayer.get_remote_sender_id(), key, name)

func _server_name_alloy(peer: int, key: String, name: String) -> void:
	var given := alloys.give_name(HazoWorldSave.player_name(peer), key, name)
	if given.is_empty():
		alloys_send(peer)
		return
	var knowers := alloys.knowers(key)
	for other in roster:
		if knowers.has(str(roster[other])):
			alloys_send(int(other))

func vein_dry(key: String, left: float) -> void:
	if HazoMetalVeins.current != null:
		HazoMetalVeins.current.on_dry(key, left)
	if multiplayer.multiplayer_peer != null and multiplayer.is_server():
		_vein_dry.rpc(key, left)

@rpc("authority", "call_remote", "reliable")
func _vein_dry(key: String, left: float) -> void:
	if HazoMetalVeins.current != null:
		HazoMetalVeins.current.on_dry(key, left)

func send_veins_state(peer: int) -> void:
	if use == null:
		return
	var dry := use.dry_veins()
	for k in dry:
		_vein_dry.rpc_id(peer, str(k), float(dry[k]))

func broadcast_piece(p: Dictionary) -> void:
	_piece.rpc(p)

@rpc("authority", "call_remote", "reliable")
func _piece(p: Dictionary) -> void:
	if building != null:
		building.on_piece(p)

func broadcast_piece_gone(id: int) -> void:
	_piece_gone.rpc(id)

@rpc("authority", "call_remote", "reliable")
func _piece_gone(id: int) -> void:
	if building != null:
		building.on_piece_gone(id)

func send_building_state(peer: int) -> void:
	if building != null and peer != multiplayer.get_unique_id():
		_building_state.rpc_id(peer, building.state())

@rpc("authority", "call_remote", "reliable")
func _building_state(list: Array) -> void:
	if building != null:
		building.on_state(list)

func send_worked(key: String, w: Dictionary) -> void:
	if multiplayer.multiplayer_peer != null:
		_worked.rpc(key, w)

@rpc("authority", "call_remote", "reliable")
func _worked(key: String, w: Dictionary) -> void:
	if worked != null:
		worked.on_entry(key, w)

func send_worked_state(peer: int) -> void:
	if worked != null and peer != multiplayer.get_unique_id():
		_worked_state.rpc_id(peer, worked.state())

@rpc("authority", "call_remote", "reliable")
func _worked_state(all: Dictionary) -> void:
	if worked != null:
		worked.on_state(all)

func _use_auth(callback: Callable) -> void:
	var sm := multiplayer as SceneMultiplayer
	if sm == null:
		return
	sm.auth_callback = callback
	sm.auth_timeout = 8.0
	if not sm.peer_authenticating.is_connected(_on_peer_authenticating):
		sm.peer_authenticating.connect(_on_peer_authenticating)

func _on_peer_authenticating(id: int) -> void:
	if multiplayer.is_server():
		return
	var payload := JSON.stringify({"name": GameSettings.player_name,
			"version": claim_version if not claim_version.is_empty() else HazoVersion.current()})
	var sm := multiplayer as SceneMultiplayer
	sm.send_auth(id, payload.to_utf8_buffer())
	sm.complete_auth(id)

func _client_auth(_id: int, _data: PackedByteArray) -> void:
	pass

func _server_auth(id: int, data: PackedByteArray) -> void:
	var sm := multiplayer as SceneMultiplayer
	var msg = JSON.parse_string(data.get_string_from_utf8())
	var ok := msg is Dictionary
	if ok and str(msg.get("version", "")) != HazoVersion.current():
		status.emit("Refused a player running %s (this game is %s)"
				% [str(msg.get("version", "an old build")), HazoVersion.current()])
		sm.disconnect_peer(id)
		return
	if ok:
		sm.complete_auth(id)
	else:
		status.emit("Refused a player (bad handshake)")
		sm.disconnect_peer(id)
