extends TestCase
## The network layer, as far as the foundation goes: two copies of the
## simulation, each owning one fighter, trading input records over the
## Transport interface. This proves the path netcode will use (input record
## -> bytes -> transport -> RemoteInputSource -> fighter). It is not the
## netcode: there is no prediction, rollback or snapshot correction here.

const PAIR: Array[StringName] = [&"earth", &"fire"]


class Peer extends RefCounted:
	var transport: LocalTransport
	var brawl: BrawlMatch
	var local_slot: int
	var bot: SparringBot
	var sources: Array[RemoteInputSource] = []


func _make_peer(hub: LocalTransport.Hub, as_host: bool, local_slot: int, seed_value: int) -> Peer:
	var p := Peer.new()
	p.transport = hub.endpoint()
	if as_host:
		eq(p.transport.host(), OK, "host")
	else:
		eq(p.transport.join(""), OK, "join")
	p.local_slot = local_slot
	p.bot = SparringBot.new(seed_value)
	var cfg: MatchConfig = MatchConfig.free_for_all(PAIR)
	for i: int in 2:
		var src := RemoteInputSource.new()
		p.sources.append(src)
		cfg.combatants[i].input_source = src
	cfg.warmup_ticks = 30
	p.brawl = make_match(cfg)
	p.brawl.world.record_hashes = true
	return p


## One lockstep turn: read this machine's bot, schedule it `delay` ticks
## ahead locally and send it; take in what has arrived.
func _exchange(p: Peer, delay: int) -> void:
	var w: SimWorld = p.brawl.world
	var f: Fighter = w.fighters[p.local_slot]
	var rec := InputRecord.new()
	if f.control_enabled and not f.is_knocked_out():
		rec = p.bot.sample(f, w)
	var bytes: PackedByteArray = rec.encode()
	var due: int = w.tick + 1 + delay
	p.sources[p.local_slot].push(due, InputRecord.decode(bytes))
	var packet := PackedByteArray()
	packet.resize(4)
	packet.encode_u32(0, due)
	packet.append_array(bytes)
	p.transport.send(Transport.BROADCAST, Transport.Channel.INPUT, packet)


func _receive(p: Peer) -> void:
	for packet: Dictionary in p.transport.poll():
		var data: PackedByteArray = packet["data"]
		p.sources[1 - p.local_slot].push(data.decode_u32(0), InputRecord.decode(data, 4))


func _run(delay: int, loss: float, ticks: int) -> Array[Peer]:
	var hub := LocalTransport.Hub.new(9)
	hub.delay_ticks = delay
	hub.loss = loss
	var host: Peer = _make_peer(hub, true, 0, 101)
	var guest: Peer = _make_peer(hub, false, 1, 202)
	for i: int in ticks:
		_exchange(host, delay)
		_exchange(guest, delay)
		hub.advance()
		_receive(host)
		_receive(guest)
		host.brawl.step()
		guest.brawl.step()
	return [host, guest]


func test_two_machines_stay_in_step() -> void:
	var peers: Array[Peer] = _run(0, 0.0, 1500)
	eq(peers[0].brawl.world.hash_history, peers[1].brawl.world.hash_history, "every tick agrees")
	check(peers[0].brawl.world.events.size() > 5, "and they actually fought")


func test_they_stay_in_step_with_network_delay() -> void:
	var peers: Array[Peer] = _run(4, 0.0, 1500)
	eq(peers[0].brawl.world.hash_history, peers[1].brawl.world.hash_history, "input delay hides 4 ticks of lag")
	eq(peers[0].brawl.round_number, peers[1].brawl.round_number, "same round")


func test_packet_loss_is_survived_but_not_yet_corrected() -> void:
	var peers: Array[Peer] = _run(2, 0.2, 900)
	for p: Peer in peers:
		for f: Fighter in p.brawl.world.fighters:
			check(is_finite(f.pos.x) and is_finite(f.pos.z) and f.pos2().length() <= 18.01, "simulation stays sane")
	# Honest marker: with lost inputs and no correction the two copies drift.
	# When the lobby lane adds snapshots, this becomes an equality check.
	check(peers[0].brawl.world.hash_history != peers[1].brawl.world.hash_history,
		"copies drift under loss until snapshots exist (update this test when they do)")
