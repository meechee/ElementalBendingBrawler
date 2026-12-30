class_name LocalTransport
extends Transport
## In-memory Transport for tests and same-process play. Endpoints share a
## Hub, which can add delay and drop unreliable packets from a seeded
## generator, so bad-network tests repeat exactly.


class Hub extends RefCounted:
	var delay_ticks: int = 0
	## Chance from 0 to 1 that an INPUT or SNAPSHOT packet is dropped.
	var loss: float = 0.0
	var now: int = 0
	var _rng := RandomNumberGenerator.new()
	var _endpoints: Dictionary[int, LocalTransport] = {}
	var _next_id: int = Transport.HOST_ID + 1
	var _in_flight: Array[Dictionary] = []

	func _init(seed_value: int = 1) -> void:
		_rng.seed = seed_value

	func endpoint() -> LocalTransport:
		var t := LocalTransport.new()
		t._hub = self
		return t

	## Move the hub's clock one tick and deliver what is due.
	func advance() -> void:
		now += 1
		var rest: Array[Dictionary] = []
		for p: Dictionary in _in_flight:
			if int(p["due"]) <= now and _endpoints.has(int(p["to"])):
				_endpoints[int(p["to"])]._inbox.append(
					{"from": p["from"], "channel": p["channel"], "data": p["data"]})
			elif int(p["due"]) > now:
				rest.append(p)
		_in_flight = rest

	func _register(t: LocalTransport, as_host: bool) -> Error:
		if as_host:
			if _endpoints.has(Transport.HOST_ID):
				return ERR_ALREADY_IN_USE
			t._id = Transport.HOST_ID
		else:
			if not _endpoints.has(Transport.HOST_ID):
				return ERR_CANT_CONNECT
			t._id = _next_id
			_next_id += 1
		for other: LocalTransport in _endpoints.values():
			other.peer_joined.emit(t._id)
		for other_id: int in _endpoints:
			t.peer_joined.emit(other_id)
		_endpoints[t._id] = t
		return OK

	func _unregister(t: LocalTransport) -> void:
		if not _endpoints.has(t._id):
			return
		var was_host: bool = t._id == Transport.HOST_ID
		_endpoints.erase(t._id)
		for other: LocalTransport in _endpoints.values():
			other.peer_left.emit(t._id)
		t._id = -1
		if was_host:
			# No host migration in version one: the lobby closes.
			for other: LocalTransport in _endpoints.values().duplicate():
				_unregister(other)

	func _route(from: int, to: int, channel: Transport.Channel, data: PackedByteArray) -> void:
		var targets: Array[int] = []
		if to == Transport.BROADCAST:
			for id: int in _endpoints:
				if id != from:
					targets.append(id)
		else:
			targets.append(to)
		for id: int in targets:
			if channel != Transport.Channel.EVENT and loss > 0.0 and _rng.randf() < loss:
				continue
			_in_flight.append({"from": from, "to": id, "channel": channel,
				"data": data.duplicate(), "due": now + delay_ticks})
		if delay_ticks == 0:
			_deliver_now()

	func _deliver_now() -> void:
		for p: Dictionary in _in_flight:
			if _endpoints.has(int(p["to"])):
				_endpoints[int(p["to"])]._inbox.append(
					{"from": p["from"], "channel": p["channel"], "data": p["data"]})
		_in_flight.clear()


var _hub: Hub
var _id: int = -1
var _inbox: Array[Dictionary] = []


func host() -> Error:
	return _hub._register(self, true)


func join(_address: String) -> Error:
	return _hub._register(self, false)


func leave() -> void:
	_hub._unregister(self)
	_inbox.clear()


func local_id() -> int:
	return _id


func peers() -> PackedInt32Array:
	var out := PackedInt32Array()
	if _id < 0:
		return out
	for id: int in _hub._endpoints:
		if id != _id:
			out.append(id)
	return out


func send(peer_id: int, channel: Transport.Channel, data: PackedByteArray) -> void:
	if _id < 0:
		return
	_hub._route(_id, peer_id, channel, data)


func poll() -> Array[Dictionary]:
	var out: Array[Dictionary] = _inbox
	_inbox = []
	return out
