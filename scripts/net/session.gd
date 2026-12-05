extends Node

const PLAYER_SCENE := "res://scenes/player/player.tscn"

var players: Node3D
var spawner: MultiplayerSpawner

func _ready() -> void:
	players = Node3D.new()
	players.name = "Players"
	add_child(players)

	spawner = MultiplayerSpawner.new()
	spawner.name = "PlayerSpawner"
	spawner.spawn_path = NodePath("../Players")
	spawner.add_spawnable_scene(PLAYER_SCENE)
	spawner.spawn_function = _make_player
	add_child(spawner)

func _make_player(data) -> Node:
	var peer_id := int(data)
	var p: Node3D = (load(PLAYER_SCENE) as PackedScene).instantiate()
	p.name = str(peer_id)
	return p

func spawn_player(peer_id: int) -> Node3D:
	if not multiplayer.is_server() or spawner == null:
		return null
	if players.has_node(str(peer_id)):
		return get_player(peer_id)
	return spawner.spawn(peer_id) as Node3D

func despawn_player(peer_id: int) -> void:
	var n := players.get_node_or_null(str(peer_id))
	if n != null:
		n.queue_free()

func get_player(peer_id: int) -> Node3D:
	return players.get_node_or_null(str(peer_id)) as Node3D

func clear() -> void:
	if players == null:
		return
	for c in players.get_children():
		players.remove_child(c)
		c.queue_free()
