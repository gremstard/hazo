extends Node

const SOUNDS := {
	"click": "res://assets/sfx/ui/click.ogg",
	"open": "res://assets/sfx/ui/open.ogg",
	"close": "res://assets/sfx/ui/close.ogg",
	"crafted": "res://assets/sfx/ui/crafted.ogg",
	"pickup": "res://assets/sfx/world/pickup.ogg",
}
const VOLUME := {"click": -10.0, "open": -8.0, "close": -10.0, "crafted": -6.0, "pickup": -14.0}
const PICKUP_GAP := 0.15

var _players: Array[AudioStreamPlayer] = []
var _last_pickup := -10.0

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 4:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	get_tree().node_added.connect(_on_node_added)

func _on_node_added(n: Node) -> void:
	if n is BaseButton:
		(n as BaseButton).pressed.connect(play.bind("click"))
	elif n is TabBar:
		(n as TabBar).tab_clicked.connect(func(_i): play("click"))

func play(kind: String) -> void:
	if _players.is_empty() or not SOUNDS.has(kind):
		return
	if kind == "pickup":
		var now := Time.get_ticks_msec() / 1000.0
		if now - _last_pickup < PICKUP_GAP:
			return
		_last_pickup = now
	var p: AudioStreamPlayer = _players.pop_front()
	_players.append(p)
	p.stream = load(SOUNDS[kind])
	p.volume_db = VOLUME.get(kind, -8.0)
	p.pitch_scale = randf_range(0.96, 1.04)
	p.play()
