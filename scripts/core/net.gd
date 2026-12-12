extends Node
## Session networking (GDD 11): solo, host or join, up to 6 divers.
## Peer-hosted with ENet over UDP. Steam lobbies/invites can replace the
## transport later without changing gameplay code.

signal players_changed
signal joined              # client: registered with the host
signal join_failed(reason_key: String)
signal session_ended(reason_key: String)
signal player_joined(id: int)  # host only

const PORT := 24680
const MAX_PLAYERS := 6

## id -> {"name": String, "color": int}
var players := {}
var my_name := "Diver"
var _registered := false


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func() -> void: _fail.call_deferred("err_connect"))
	multiplayer.server_disconnected.connect(func() -> void: _on_server_lost.call_deferred())


func _on_server_lost() -> void:
	var was := _registered
	_reset()
	session_ended.emit("err_host_left" if was else "err_connect")


func is_online() -> bool:
	return multiplayer.multiplayer_peer is ENetMultiplayerPeer


func is_host() -> bool:
	return multiplayer.is_server()


func my_id() -> int:
	return multiplayer.get_unique_id()


func start_solo() -> void:
	_reset()
	players = {1: {"name": my_name, "color": 0}}
	players_changed.emit()


func host(port: int = PORT) -> Error:
	_reset()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_PLAYERS - 1)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	players = {1: {"name": my_name, "color": 0}}
	_registered = true
	players_changed.emit()
	return OK


func join(address: String, port: int = PORT) -> Error:
	_reset()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address.strip_edges(), port)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	return OK


func leave() -> void:
	_reset()


func _reset() -> void:
	if multiplayer.multiplayer_peer and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	players = {}
	_registered = false


func _fail(key: String) -> void:
	_reset()
	join_failed.emit(key)


func _on_connected() -> void:
	_register.rpc_id(1, my_name)


func _on_peer_connected(_id: int) -> void:
	pass  # the peer must register before it counts as a player


func _on_peer_disconnected(id: int) -> void:
	if is_host() and players.has(id):
		players.erase(id)
		_sync_players.rpc(players)
		players_changed.emit()


@rpc("any_peer", "reliable")
func _register(player_name: String) -> void:
	if not is_host():
		return
	var id := multiplayer.get_remote_sender_id()
	if players.size() >= MAX_PLAYERS:
		_rejected.rpc_id(id, "err_full")
		return
	var used := []
	for p in players.values():
		used.append(p.color)
	var color := 0
	while color in used:
		color += 1
	var clean := player_name.strip_edges().left(20)
	players[id] = {"name": clean if clean != "" else "Diver", "color": color}
	_sync_players.rpc(players)
	players_changed.emit()
	player_joined.emit(id)


@rpc("authority", "reliable")
func _sync_players(list: Dictionary) -> void:
	players = list
	players_changed.emit()
	if not _registered and players.has(my_id()):
		_registered = true
		joined.emit()


@rpc("authority", "reliable")
func _rejected(key: String) -> void:
	_fail.call_deferred(key)


## Suit colours by player slot.
const COLORS := [Color(0.2, 0.55, 1.0), Color(0.95, 0.3, 0.08), Color(0.3, 0.85, 0.35),
		Color(0.85, 0.3, 0.9), Color(1.0, 0.85, 0.15), Color(0.15, 0.85, 0.85)]


func color_of(id: int) -> Color:
	var c: int = players.get(id, {}).get("color", 0)
	return COLORS[c % COLORS.size()]


func name_of(id: int) -> String:
	return players.get(id, {}).get("name", "?")
