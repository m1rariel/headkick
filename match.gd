extends RefCounted

signal sound(hz: float)
const FLOOR_Y = 568
const R = 32
const EFFECTS = ["СКОРОСТЬ", "ПРЫЖОК", "МЕДЛЕННО", "МИНИ"]
class Player:
	var pos: Vector2
	var vel := Vector2.ZERO
	var kick := 0.0
	var effect := -1
	var remaining := 0.0

	func size():
		return 0.66 if effect == 3 else 1.0

	func head():
		return pos - Vector2(0,91*size())

	func move_player(dt, direction, jump, shoot, speed):
		remaining = maxf(0,remaining-dt)
		if remaining == 0:
			effect = -1
		kick = maxf(0,kick-dt)
		if shoot and kick == 0:
			kick = 0.38
		if jump and pos.y >= FLOOR_Y:
			vel.y = -1040 if effect == 1 else -820
		vel.x = direction*speed*(1.55 if effect == 0 else 0.51 if effect == 2 else 1.0)
		vel.y += 2040*dt
		pos += vel*dt
		pos.x = clampf(pos.x,105,1175)
		if pos.y >= FLOOR_Y:
			pos.y = FLOOR_Y
			vel.y = 0

var players = [Player.new(),Player.new()]
var score = [0,0]
var ball: Vector2
var velocity: Vector2
var spin := 0.0
var clock := 60.0
var goal := 0.0
var level: int
var pickup := -1
var spot: Vector2
var cooldown := 3.0
var think := 0.0
var target := 900.0
var last_effect := -1

func _init(difficulty):
	level = difficulty
	reset()

func reset():
	for i in 2:
		players[i].pos = Vector2(313+654*i,FLOOR_Y)
		players[i].vel = Vector2.ZERO
		players[i].kick = 0
	ball = Vector2(640,170)
	velocity = Vector2(165 if randi()%2 else -165,0)
	think = 0

func tick(dt, direction, jump, shoot, guest=null):
	if goal > 0:
		goal = maxf(0,goal-dt)
		if goal == 0:
			reset()
		return
	if clock <= 0:
		return
	clock = maxf(0,clock-dt)
	var me = players[0]
	var bot = players[1]
	me.move_player(dt,direction,jump,shoot,414)
	if guest == null:
		move_bot(dt,bot)
	else:
		bot.move_player(dt,guest.x,guest.y!=0,guest.z!=0,414)
	var gap = 51*(me.size()+bot.size())
	if bot.pos.x-me.pos.x < gap:
		me.pos.x = clampf((me.pos.x+bot.pos.x-gap)*0.5,105,1175-gap)
		bot.pos.x = me.pos.x+gap
	update_pickup(dt)
	velocity.y += 1330*dt
	ball += velocity*dt
	spin += velocity.x*dt/R
	for i in 2:
		var p = players[i]
		var facing = 1-2*i
		var s = p.size()
		if p.kick > 0.22 and ball.distance_to(p.pos+Vector2(64*facing,-46)*s)<R+60*s:
			velocity = Vector2(facing*840,-535+p.vel.y*0.22)
			p.kick = 0.22
			sound.emit(225)
		bounce(p.head(),51*s,p.vel,facing)
		bounce(p.pos-Vector2(0,36*s),36*s,p.vel,facing)
	if ball.x < 114 or ball.x > 1166:
		var bar_x = minf(ball.x,74) if ball.x < 640 else maxf(ball.x,1206)
		bounce(Vector2(bar_x,373),8,Vector2.ZERO,0)
	if ball.y >= FLOOR_Y-R:
		ball.y = FLOOR_Y-R
		velocity.y = -absf(velocity.y)*0.78
		velocity.x *= 0.992
		if velocity.y < -155:
			sound.emit(120)
	if ball.y < R:
		ball.y = R
		velocity.y = absf(velocity.y)*0.85
	if ball.y > 373 and (ball.x < 62 or ball.x > 1218):
		score[1 if ball.x<62 else 0] += 1
		goal = 1.25
		sound.emit(780)
	elif ball.x < R or ball.x > 1280-R:
		ball.x = clampf(ball.x,R,1280-R)
		velocity.x *= -0.88
	velocity = velocity.limit_length(1190)

func bounce(center, radius, speed, facing):
	var offset = ball-center
	if offset.length() >= R+radius:
		return
	var normal = offset.normalized() if offset.length()>0 else Vector2.UP
	ball = center+normal*(R+radius)
	var impact = (velocity-speed*0.56).dot(normal)
	if impact < 0:
		velocity -= normal*impact*1.85
		if facing != 0:
			velocity.x += facing*82
			velocity.y = minf(velocity.y,-310)
		if impact < -100:
			sound.emit(315)

func update_pickup(dt):
	cooldown -= dt
	if cooldown <= 0:
		if pickup == -1:
			last_effect = (last_effect+randi_range(1,3))%4
			pickup = last_effect
			spot = Vector2(randf_range(300,980),337)
			cooldown = 7
		else:
			pickup = -1
			cooldown = 2
	if pickup == -1:
		return
	for i in 2:
		if players[i].head().distance_to(spot) < 85:
			var recipient = players[i if pickup<2 else 1-i]
			recipient.effect = pickup
			recipient.remaining = 6
			pickup = -1
			cooldown = 6
			sound.emit(990)
			break


func move_bot(dt,bot):
	think -= dt
	if think <= 0:
		think = [0.32,0.18,0.09][level]
		target = clampf(ball.x+velocity.x*0.16+64,440,1160)
		if pickup >= 0 and spot.x > 700 and ball.x < 560:
			target = spot.x
	var dx = target-bot.pos.x
	var near = absf(bot.pos.x-ball.x) < 145
	var leap = near and ball.y < 422 and velocity.y > -100
	leap = leap or (pickup >= 0 and absf(bot.pos.x-spot.x)<55)
	bot.move_player(dt,signf(dx) if absf(dx)>10 else 0,leap,near and ball.y>bot.pos.y-124,[245,330,410][level])

# Only the host simulates physics. The guest needs the visible state.
func snapshot():
	var data = PackedFloat32Array([clock,goal,score[0],score[1],ball.x,ball.y,spin,pickup,spot.x,spot.y])
	for p in players:
		data.append_array(PackedFloat32Array([p.pos.x,p.pos.y,p.vel.x,p.vel.y,p.kick,p.effect,p.remaining]))
	return data

func restore(data: PackedFloat32Array):
	if data.size()!=24:
		return
	clock = data[0]
	goal = data[1]
	score = [int(data[2]),int(data[3])]
	ball = Vector2(data[4],data[5])
	spin = data[6]
	pickup = clampi(int(data[7]),-1,3)
	spot = Vector2(data[8],data[9])
	for i in 2:
		var p = players[i]
		var j = 10+i*7
		p.pos = Vector2(data[j],data[j+1])
		p.vel = Vector2(data[j+2],data[j+3])
		p.kick = data[j+4]
		p.effect = clampi(int(data[j+5]),-1,3)
		p.remaining = data[j+6]
