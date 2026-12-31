extends TestCase


func _pair(hub: LocalTransport.Hub) -> Array[LocalTransport]:
	var host: LocalTransport = hub.endpoint()
	var guest: LocalTransport = hub.endpoint()
	eq(host.host(), OK, "host")
	eq(guest.join(""), OK, "join")
	return [host, guest]


func test_host_and_join_get_ids() -> void:
	var hub := LocalTransport.Hub.new()
	var p: Array[LocalTransport] = _pair(hub)
	eq(p[0].local_id(), Transport.HOST_ID, "host id")
	check(p[0].is_host(), "host is host")
	check(p[1].local_id() > Transport.HOST_ID and not p[1].is_host(), "guest id")
	eq(Array(p[0].peers()), [p[1].local_id()], "host sees guest")
	eq(Array(p[1].peers()), [Transport.HOST_ID], "guest sees host")


func test_join_without_host_fails() -> void:
	var hub := LocalTransport.Hub.new()
	eq(hub.endpoint().join(""), ERR_CANT_CONNECT, "no host")
	var a: LocalTransport = hub.endpoint()
	a.host()
	eq(hub.endpoint().host(), ERR_ALREADY_IN_USE, "second host")


func test_peer_joined_signals() -> void:
	var hub := LocalTransport.Hub.new()
	var host: LocalTransport = hub.endpoint()
	var seen: Array[int] = []
	host.peer_joined.connect(func(id: int) -> void: seen.append(id))
	host.host()
	var guest: LocalTransport = hub.endpoint()
	var guest_seen: Array[int] = []
	guest.peer_joined.connect(func(id: int) -> void: guest_seen.append(id))
	guest.join("")
	eq(seen, [guest.local_id()], "host told of guest")
	eq(guest_seen, [Transport.HOST_ID], "guest told of host")


func test_direct_send_arrives_once() -> void:
	var hub := LocalTransport.Hub.new()
	var p: Array[LocalTransport] = _pair(hub)
	p[1].send(Transport.HOST_ID, Transport.Channel.INPUT, PackedByteArray([1, 2, 3]))
	var got: Array[Dictionary] = p[0].poll()
	eq(got.size(), 1, "one packet")
	eq(got[0]["from"], p[1].local_id(), "from")
	eq(got[0]["channel"], Transport.Channel.INPUT, "channel")
	eq(got[0]["data"], PackedByteArray([1, 2, 3]), "data")
	eq(p[0].poll().size(), 0, "poll drains")
	eq(p[1].poll().size(), 0, "sender gets nothing")


func test_broadcast_reaches_everyone_else() -> void:
	var hub := LocalTransport.Hub.new()
	var p: Array[LocalTransport] = _pair(hub)
	var third: LocalTransport = hub.endpoint()
	third.join("")
	p[0].send(Transport.BROADCAST, Transport.Channel.EVENT, PackedByteArray([9]))
	eq(p[1].poll().size(), 1, "guest")
	eq(third.poll().size(), 1, "third")
	eq(p[0].poll().size(), 0, "not the sender")


func test_delay_holds_packets() -> void:
	var hub := LocalTransport.Hub.new()
	hub.delay_ticks = 3
	var p: Array[LocalTransport] = _pair(hub)
	p[0].send(p[1].local_id(), Transport.Channel.INPUT, PackedByteArray([7]))
	hub.advance()
	hub.advance()
	eq(p[1].poll().size(), 0, "not yet")
	hub.advance()
	eq(p[1].poll().size(), 1, "after three ticks")


func test_loss_drops_only_unreliable_and_repeats_exactly() -> void:
	var counts: Array[int] = []
	for run: int in 2:
		var hub := LocalTransport.Hub.new(42)
		hub.loss = 0.5
		var p: Array[LocalTransport] = _pair(hub)
		for i: int in 200:
			p[0].send(p[1].local_id(), Transport.Channel.INPUT, PackedByteArray([i]))
			p[0].send(p[1].local_id(), Transport.Channel.EVENT, PackedByteArray([i]))
		var inputs: int = 0
		var events: int = 0
		for packet: Dictionary in p[1].poll():
			if packet["channel"] == Transport.Channel.EVENT:
				events += 1
			else:
				inputs += 1
		eq(events, 200, "every guaranteed packet arrives")
		check(inputs > 60 and inputs < 140, "about half the inputs arrive, got %d" % inputs)
		counts.append(inputs)
	eq(counts[0], counts[1], "same seed, same losses")


func test_host_leaving_closes_the_lobby() -> void:
	var hub := LocalTransport.Hub.new()
	var p: Array[LocalTransport] = _pair(hub)
	var left: Array[int] = []
	p[1].peer_left.connect(func(id: int) -> void: left.append(id))
	p[0].leave()
	check(left.has(Transport.HOST_ID), "guest told host left")
	eq(p[1].local_id(), -1, "guest is disconnected: no host migration")
	p[1].send(Transport.HOST_ID, Transport.Channel.EVENT, PackedByteArray([1]))
	eq(p[0].poll().size(), 0, "nothing is delivered after leaving")
