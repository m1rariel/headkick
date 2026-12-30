extends Node

const PORT = 37421
const IDLE = Vector3i.ZERO
var peer: ENetMultiplayerPeer
var host := false
var other := 0
var skins := [0,0]
var controls := IDLE
var last_input := 0
var last_send := 0
var last_controls := IDLE
var deadline := 0
var revision := 0
var ready_again := false
var other_ready := false
var status := ""
var address := ""
var match_active := false
@onready var ui = get_parent()

func _ready():
	multiplayer.connected_to_server.connect(_connected)
	multiplayer.connection_failed.connect(fail)
	multiplayer.server_disconnected.connect(fail)
	multiplayer.peer_disconnected.connect(_disconnected)
	multiplayer.peer_connected.connect(_peer_entered)

func local_ips():
	var result = []
	for ip in IP.get_local_addresses():
		if ":" in ip or ip.begins_with("127.") or ip.begins_with("169.254."):
			continue
		if ip.begins_with("192.168."):
			result.push_front(ip)
		else:
			result.append(ip)
	return result

func open(server, ip=""):
	close()
	host = server
	peer = ENetMultiplayerPeer.new()
	var err = peer.create_server(PORT,1) if server else peer.create_client(ip,PORT)
	if err != OK:
		fail("Не удалось открыть соединение")
		return
	multiplayer.multiplayer_peer = peer
	if server:
		ui.switch("waiting")
	else:
		deadline = Time.get_ticks_msec()+8000
		ui.switch("connecting")

func close():
	if peer:
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
		peer.close()
		peer = null
	host = false
	other = 0
	match_active = false
	revision = 0
	deadline = 0
	controls = IDLE
	last_controls = IDLE
	ready_again = false
	other_ready = false
	status = ""

func fail(reason="Связь потеряна. Проверьте Wi-Fi и повторите попытку."):
	if peer:
		close()
		status = reason
		ui.switch("lan")

func _process(_dt):
	if deadline and Time.get_ticks_msec() > deadline:
		fail("Нет ответа. Проверьте адрес и сеть Wi-Fi.")

func _disconnected(id):
	if host and id == other:
		fail("Второй игрок вышел из матча")

func _peer_entered(id):
	if host:
		other = id
		deadline = Time.get_ticks_msec()+8000

func _connected():
	other = 1
	join_game.rpc_id(1,ui.skin)

@rpc("any_peer","call_remote","reliable")
func join_game(skin: int):
	if not host or multiplayer.get_remote_sender_id()!=other or match_active:
		return
	deadline = 0
	skins = [ui.skin,clampi(skin,0,3)]
	start_round()

func start_round():
	ui.new_game()
	ui.game.sound.connect(send_sound)
	match_active = true
	ready_again = false
	other_ready = false
	transition("play")

func send_sound(hz):
	if match_active and host:
		play_sound.rpc_id(other,hz)

@rpc("authority","call_remote","unreliable")
func play_sound(hz: float):
	ui.beep(hz)

func request(action):
	if not match_active:
		return
	if host:
		handle(action,false)
	else:
		if action=="again":
			ready_again = true
		command.rpc_id(1,action,revision)

@rpc("any_peer","call_remote","reliable")
func command(action: String, version: int):
	if host and match_active and multiplayer.get_remote_sender_id()==other and version==revision:
		handle(action,true)

func handle(action,remote):
	if action=="pause" and ui.mode=="play":
		transition("pause")
	elif action=="resume" and ui.mode=="pause":
		transition("play")
	elif action=="again" and ui.mode=="end":
		if remote:
			other_ready = true
		else:
			ready_again = true
			invited.rpc_id(other)
		if ready_again and other_ready:
			start_round()

@rpc("authority","call_remote","reliable")
func invited():
	other_ready = true

func transition(mode):
	revision += 1
	controls = IDLE
	ui.switch(mode)
	change_mode.rpc_id(other,mode,revision,skins,ui.game.snapshot())

@rpc("authority","call_remote","reliable")
func change_mode(mode: String, version: int, choices: Array, state: PackedFloat32Array):
	if host or mode not in ["play","pause","end"] or choices.size()!=2:
		return
	if not match_active or ui.mode=="end":
		ui.new_game()
		ready_again = false
		other_ready = false
	match_active = true
	deadline = 0
	revision = version
	skins = [clampi(choices[0],0,3),clampi(choices[1],0,3)]
	ui.game.restore(state)
	ui.switch(mode)

func send_input(value):
	var now = Time.get_ticks_msec()
	if value != last_controls or now-last_send >= 32:
		input_frame.rpc_id(1,revision,value)
		last_controls = value
		last_send = now

@rpc("any_peer","call_remote","unreliable_ordered",1)
func input_frame(version: int, value: Vector3i):
	if host and match_active and multiplayer.get_remote_sender_id()==other and version==revision:
		controls = value.clamp(Vector3i(-1,0,0),Vector3i.ONE)
		last_input = Time.get_ticks_msec()

func guest_input():
	return controls if Time.get_ticks_msec()-last_input < 250 else IDLE

func broadcast():
	if Engine.get_physics_frames()%2==0:
		frame.rpc_id(other,revision,ui.game.snapshot())

@rpc("authority","call_remote","unreliable_ordered",2)
func frame(version: int, state: PackedFloat32Array):
	if match_active and version==revision and ui.mode=="play":
		ui.game.restore(state)
