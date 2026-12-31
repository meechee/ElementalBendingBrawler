class_name Transport
extends RefCounted
## The one doorway for network traffic. Gameplay code talks to this and never
## to WebRTC, ENet or a relay directly, so the lobby lane can swap what sits
## behind it. LocalTransport is the in-memory version used by tests.

enum Channel {
	INPUT,     ## Input records, 60 a second. May be lost or arrive late.
	SNAPSHOT,  ## Fighter states, 30 a second. May be lost.
	EVENT,     ## Hits, cover changes, lobby messages. Always arrives, in order.
}

const BROADCAST: int = 0
const HOST_ID: int = 1

signal peer_joined(peer_id: int)
signal peer_left(peer_id: int)


func host() -> Error:
	return ERR_UNAVAILABLE


## `address` is whatever the implementation needs: a lobby code, an IP, a hub.
func join(_address: String) -> Error:
	return ERR_UNAVAILABLE


func leave() -> void:
	pass


func local_id() -> int:
	return -1


func is_host() -> bool:
	return local_id() == HOST_ID


func peers() -> PackedInt32Array:
	return PackedInt32Array()


func send(_peer_id: int, _channel: Channel, _data: PackedByteArray) -> void:
	pass


## Packets that have arrived since the last poll, oldest first.
## Each is {from: int, channel: Channel, data: PackedByteArray}.
func poll() -> Array[Dictionary]:
	return []
