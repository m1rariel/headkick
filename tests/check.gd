extends SceneTree

const Game = preload("res://match.gd")
const STEP = 1.0/120
var scene

func _initialize():
	run.call_deferred()

func touch(index, id, pressed):
	var e = InputEventScreenTouch.new()
	e.index = index
	e.position = scene.buttons[id].get_center()+scene.position
	e.pressed = pressed
	scene._input(e)

func run():
	seed(12)
	for level in 3:
		var g = Game.new(level)
		for i in 10000:
			g.tick(STEP,signf(g.ball.x-g.players[0].pos.x-50),i%110==0,true)
			assert(g.players[0].pos.x < g.players[1].pos.x)
			assert(g.ball.is_finite())
		assert(g.clock==0)
		print("Level ",level," score ",g.score)
	for effect in 4:
		var g = Game.new(1)
		g.pickup = effect
		g.spot = g.players[0].head()
		g.tick(STEP,0,false,false)
		var recipient = g.players[0 if effect<2 else 1]
		assert(recipient.effect==effect and g.pickup==-1)
		recipient.move_player(6.1,0,false,false,0)
		assert(recipient.effect==-1)
	var last = Game.new(0)
	last.clock = STEP
	last.ball = Vector2(1220,460)
	last.tick(STEP,0,false,false)
	assert(last.score==[1,0] and last.goal>0)
	for i in 200:
		last.tick(STEP,0,false,false)
	assert(last.score==[1,0] and last.clock==0 and last.goal==0)
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	var previous = scene.skin
	touch(0,"right_skin",true)
	assert(scene.skin==(previous+1)%4)
	touch(0,"left_skin",true)
	assert(scene.skin==previous)
	touch(0,"help",true)
	await process_frame
	await process_frame
	assert(scene.mode=="help")
	touch(0,"menu",true)
	await process_frame
	await process_frame
	touch(0,"play",true)
	await process_frame
	await process_frame
	assert(scene.mode=="play")
	touch(1,"right",true)
	touch(2,"jump",true)
	touch(3,"kick",true)
	scene._physics_process(STEP)
	var p = scene.game.players[0]
	assert(p.vel.x>0 and p.vel.y<0 and p.kick>0)
	touch(1,"right",false)
	assert(scene.fingers.size()==2)
	touch(4,"pause",true)
	var time = scene.game.clock
	scene._physics_process(STEP)
	assert(scene.mode=="pause" and scene.fingers.is_empty() and scene.game.clock==time)
	scene.act("resume")
	scene.game.clock = STEP
	scene._physics_process(STEP)
	assert(scene.mode=="end")
	scene.act("play")
	assert(scene.game.clock==60 and scene.game.score==[0,0])
	await create_timer(0.3).timeout
	print("PASS")
	quit()
