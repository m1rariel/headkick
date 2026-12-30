extends SceneTree

var scene
var server = "--host" in OS.get_cmdline_user_args()

func _initialize():
	run.call_deferred()

func run():
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	scene.prefs = ConfigFile.new()
	scene.muted = true
	scene.skin = 2 if server else 3
	var net = scene.lan
	scene.addresses = ["127.0.0.1"]
	if server:
		net.open(true)
	else:
		scene.act("join")
		for digit in "127.0.0.1":
			scene.act("num"+digit)
		assert(net.address=="127.0.0.1")
		scene.act("connect")
	while not net.match_active:
		await process_frame
	assert(net.skins==[2,3])
	if server:
		scene.game.players[0].effect = 1
		scene.game.players[0].remaining = 6
		scene.fingers[0]="right"
		while scene.game.players[1].pos.x>900:
			await process_frame
		assert(scene.game.players[1].pos.y<565)
		scene.game.ball = Vector2(1225,460)
	else:
		scene.fingers[0]="left"
		scene.fingers[1]="jump"
		while scene.game.score[0]==0:
			await process_frame
		assert(scene.game.players[0].pos.x>330)
		assert(scene.game.players[0].effect==1)
		net.request("pause")
	while scene.mode!="pause":
		await process_frame
	var frozen = scene.game.clock
	await create_timer(0.15).timeout
	assert(scene.game.clock==frozen and scene.game.score==[1,0])
	if server:
		net.request("resume")
		scene.game.clock=0.2
	while scene.mode!="end":
		await process_frame
	net.request("again")
	while scene.mode!="play":
		await process_frame
	assert(scene.game.score==[0,0] and scene.game.clock>59)
	if server:
		while scene.mode!="lan":
			await process_frame
		assert(not net.peer)
	else:
		await create_timer(0.15).timeout
		net.close()
	print("LAN PASS ",server)
	quit()
