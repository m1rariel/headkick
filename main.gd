extends Node2D

const MatchGame = preload("res://match.gd")
const FONT = preload("res://RussoOne.ttf")
const BALL = preload("res://ball.svg")
const INK = Color("161635")
const GOLD = Color("ffda36")
const BLUE = Color("177bff")
const RED = Color("f34262")
const COLORS = [Color("16dabb"),Color("3987ff"),Color("b454ff"),Color("ff5164")]
const LEVELS = ["ЛЕГКО","НОРМАЛЬНО","СЛОЖНО"]
const SKINS = [
	["ЛЕО","1673ff","38213c","77404b","ffb275","e37a51"],
	["МАКС","932eff","ff951b","ffde67","ffbf96","f28b60"],
	["РИО","05ad75","201931","503048","ac5a38","703431"],
	["ФРОСТ","00cddb","b1cfef","f9faff","f69468","c4553b"],
	["БЛЕЙЗ","ff304d","251833","583245","d57545","9d4332"]
]
var textures = []
var mode = "menu"
var skin = 0
var level = 1
var muted = false
var game
var age := 0.0
var buttons = {}
var fingers = {}
var speaker = AudioStreamPlayer.new()
var prefs = ConfigFile.new()

var lan = preload("res://lan.gd").new()
var addresses = []
var ip_index = 0

func _ready():
	add_child(preload("res://stadium.gd").new())
	get_child(0).z_index = -1
	add_child(speaker)
	lan.name = "LAN"
	add_child(lan)
	get_viewport().size_changed.connect(center_scene)
	center_scene()
	prefs.load("user://settings.cfg")
	skin = clampi(prefs.get_value("game","skin",0),0,3)
	level = clampi(prefs.get_value("game","level",1),0,2)
	muted = prefs.get_value("game","muted",false)
	var svg = FileAccess.get_file_as_string("res://player.svg.txt")
	for palette in SKINS:
		var data = svg
		for i in range(1,6):
			data = data.replace(SKINS[0][i],palette[i])
		var img = Image.new()
		img.load_svg_from_string(data)
		textures.append(ImageTexture.create_from_image(img))

func center_scene():
	var view = get_viewport_rect().size
	position = view/2-Vector2(640,360)

func beep(hz):
	if muted or not is_inside_tree():
		return
	var wave = AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_8_BITS
	wave.mix_rate = 22050
	var samples = PackedByteArray()
	for i in 2650:
		var t = i/2650.0
		samples.append(int(62*(1-t)*sin(TAU*hz*i/22050.0*(1-0.23*t))) & 255)
	wave.data = samples
	speaker.stream = wave
	speaker.play()

func switch(next):
	mode = next
	fingers.clear()
	buttons.clear()
	queue_redraw()

func new_game():
	game = MatchGame.new(level)
	game.sound.connect(beep)

func act(id):
	if mode=="address" and id.begins_with("num"):
		if lan.address.length()<15:
			lan.address += id.substr(3)
		return
	match id:
		"lan":
			lan.close()
			switch("lan")
		"host":
			addresses = lan.local_ips()
			ip_index = 0
			if addresses.is_empty():
				lan.status = "Нет адреса. Подключитесь к сети Wi-Fi."
			else:
				lan.open(true)
		"next_ip": ip_index = (ip_index+1)%addresses.size()
		"join":
			lan.status = ""
			switch("address")
		"erase": lan.address = lan.address.left(-1)
		"connect":
			if lan.address.is_valid_ip_address() and ":" not in lan.address:
				lan.open(false,lan.address)
			else:
				lan.status = "Введите адрес из четырёх чисел"
		"play":
			if lan.match_active:
				lan.request("again")
			else:
				new_game()
				switch("play")
		"left_skin": skin = (skin+3)%4
		"right_skin": skin = (skin+1)%4
		"less": level = (level+2)%3
		"more": level = (level+1)%3
		"audio": muted = not muted
		"pause","resume":
			if lan.match_active:
				lan.request(id)
			else:
				switch("pause" if id=="pause" else "play")
		"help": switch("help")
		"menu":
			lan.close()
			switch("menu")
		_: return
	beep(510)
	prefs.set_value("game","skin",skin)
	prefs.set_value("game","level",level)
	prefs.set_value("game","muted",muted)
	if id in ["left_skin","right_skin","less","more","audio"]:
		prefs.save("user://settings.cfg")

func _notification(what):
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED] and mode=="play":
		act("pause")

func _input(e):
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode in [KEY_ESCAPE,KEY_P]:
			act("pause" if mode=="play" else "resume" if mode=="pause" else "menu")
		elif e.keycode == KEY_ENTER:
			act("resume" if mode=="pause" else "play" if mode in ["menu","end"] else "menu" if mode=="help" else "")
		elif mode=="menu" and e.keycode in [KEY_LEFT,KEY_RIGHT]:
			act("left_skin" if e.keycode==KEY_LEFT else "right_skin")
	if e is InputEventScreenTouch or e is InputEventMouseButton or e is InputEventScreenDrag:
		if e.device == InputEvent.DEVICE_ID_EMULATION:
			return
		var finger = -1 if e is InputEventMouseButton else e.index
		var drag = e is InputEventScreenDrag
		if drag and not fingers.has(finger):
			return
		if not drag and not e.pressed:
			fingers.erase(finger)
			return
		for id in buttons:
			if buttons[id].has_point(e.position-position):
				if id in ["left","right","jump","kick"]:
					fingers[finger] = id
				elif not drag:
					act(id)
				return
		fingers.erase(finger)

func _physics_process(dt):
	if mode != "play":
		return
	var held = fingers.values()
	var left = Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT) or "left" in held
	var right = Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT) or "right" in held
	var jump = Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP) or "jump" in held
	var kick = Input.is_key_pressed(KEY_SPACE) or "kick" in held
	var direction = int(right)-int(left)
	if lan.match_active:
		if not lan.host:
			lan.send_input(Vector3i(direction,int(jump),int(kick)))
			return
		game.tick(dt,direction,jump,kick,lan.guest_input())
		lan.broadcast()
	else:
		game.tick(dt,direction,jump,kick)
	if game.clock<=0 and game.goal<=0:
		if lan.match_active:
			lan.transition("end")
		else:
			switch("end")

func _process(dt):
	age += dt
	queue_redraw()

func label(txt,x,y,size,col=Color.WHITE,edge=0):
	var point = Vector2(x-FONT.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x/2,y+(FONT.get_ascent(size)-FONT.get_descent(size))/2)
	if edge:
		draw_string_outline(FONT,point,txt,HORIZONTAL_ALIGNMENT_LEFT,-1,size,edge,INK)
	draw_string(FONT,point,txt,HORIZONTAL_ALIGNMENT_LEFT,-1,size,col)

func panel(x,y,w,h,col,r=16,border=4):
	var box = StyleBoxFlat.new()
	box.bg_color = col
	box.set_corner_radius_all(r)
	box.border_color = INK
	box.set_border_width_all(border)
	draw_style_box(box,Rect2(x-w/2,y-h/2,w,h))

func button(id,x,y,w,h,txt,col=INK,size=26):
	buttons[id] = Rect2(x-w/2,y-h/2,w,h)
	var down = id in fingers.values()
	panel(x,y+5,w,h,INK,18)
	panel(x,y+4 if down else y,w,h,col,18)
	if txt:
		label(txt,x,y+2,size,INK if col==GOLD else Color.WHITE)

func arrow(id,x,y,dir):
	button(id,x,y,62,62,"",Color("37396b"))
	draw_polyline([Vector2(x-6*dir,y-12),Vector2(x+6*dir,y),Vector2(x-6*dir,y+12)],Color.WHITE,7,true)

func hero(index,x,y,s,face,angle):
	draw_set_transform(Vector2(x,566),0,Vector2(s,0.17*s))
	draw_circle(Vector2.ZERO,114,Color("06233d61"))
	draw_set_transform(Vector2(x,y),angle,Vector2(s*face,s))
	draw_texture_rect(textures[index],Rect2(-155,-305,300,320),false)
	draw_set_transform(Vector2.ZERO)

func football(p,r,angle):
	draw_set_transform(p,angle)
	draw_texture_rect(BALL,Rect2(-r,-r,2*r,2*r),false)
	draw_set_transform(Vector2.ZERO)

func selector(x,caption,txt,prev,next,col):
	panel(x,613,300,64,INK)
	label(caption,x,601,15,col)
	label(txt,x,625,22)
	arrow(prev,x-121,613,-1)
	arrow(next,x+121,613,1)

func menu():
	button("audio",84,67,72,66,"",Color("383368"))
	draw_colored_polygon([Vector2(62,61),Vector2(72,61),Vector2(84,49),Vector2(84,85),Vector2(72,73),Vector2(62,73)],Color.WHITE)
	if muted:
		for i in [-1,1]:
			draw_line(Vector2(90,67-7*i),Vector2(104,67+7*i),RED,4)
	else:
		for r in [12,21]:
			draw_arc(Vector2(80,67),r,-0.8,0.8,16,Color.WHITE,4,true)
	button("help",1196,67,72,66,"?",Color("383368"),37)
	draw_set_transform(Vector2(640,119),-0.045)
	for side in [-1,1]:
		for j in 3:
			var x = (220-j*8)*side
			var y = -70+j*17
			draw_colored_polygon([Vector2(x,y),Vector2(x+side*(97-20*j),y),Vector2(x,y+12)],GOLD)
	for off in [8,0]:
		label("ФУТБОЛ",0,-44+off,88,INK if off else Color.WHITE,16)
		label("ГОЛОВАМИ",0,43+off,94,INK if off else GOLD,16)
	draw_set_transform(Vector2.ZERO)
	hero(skin,323,563,1.04+sin(age*3)*0.009,1,0.045)
	hero(4,957,563,1.04+cos(age*3)*0.009,-1,-0.045)
	football(Vector2(640,340+sin(age*2.6)*12),68,age*0.38)
	selector(323,"СКИН",SKINS[skin][0],"left_skin","right_skin",Color("69caff"))
	selector(957,"БОТ",LEVELS[level],"less","more",Color("ff8288"))
	panel(640,542,284,80,Color("ed8528"),23)
	button("play",640,532,284,80,"ИГРАТЬ",GOLD,40)
	button("lan",640,632,284,74,"ВДВОЁМ",BLUE,32)

func field():
	for i in 2:
		var face = 1-2*i
		var x = 1280*i
		for j in 5:
			draw_line(Vector2(x+j*face*16,373),Vector2(x+j*face*16,568),Color("ffffff8f"),2)
		for j in 13:
			draw_line(Vector2(x,373+j*16),Vector2(x+74*face,373+j*16),Color("ffffff8f"),2)
		draw_polyline([Vector2(x,373),Vector2(x+74*face,373),Vector2(x+74*face,568)],Color.WHITE,10,true)
		var p = game.players[i]
		var tilt = -face*0.32 if p.kick>0.22 else p.vel.x*0.00015+sin(age*20)*0.04 if p.vel.x else 0.0
		var look = lan.skins[i] if lan.match_active else (skin if i==0 else 4)
		if lan.match_active and (i==0)==lan.host:
			var tip = p.pos-Vector2(0,159*p.size()+(40 if p.effect>=0 else 0))
			draw_colored_polygon([tip,tip+Vector2(-14,-18),tip+Vector2(14,-18)],GOLD)
		hero(look,p.pos.x,p.pos.y,0.5*p.size(),face,tilt)
		if p.kick>0.22:
			draw_arc(p.pos,93*p.size(),-1.1 if i==0 else PI,-0.02 if i==0 else PI+1.1,22,GOLD,8,true)
		if p.effect>=0:
			label(MatchGame.EFFECTS[p.effect]+" "+str(ceili(p.remaining)),p.pos.x,p.pos.y-177*p.size(),22,COLORS[p.effect],7)
	if game.pickup>=0:
		var spot = game.spot
		draw_circle(spot,37,INK)
		draw_circle(spot,32,COLORS[game.pickup])
		label([">>","+","-","S"][game.pickup],spot.x,spot.y,33)
		label(MatchGame.EFFECTS[game.pickup],spot.x,spot.y-54,20,Color.WHITE,6)
	football(game.ball,33,game.spin)
	panel(640,56,366,69,INK)
	panel(513,56,105,63,BLUE)
	panel(767,56,105,63,RED)
	label(str(game.score[0]),513,56,40)
	label(str(game.score[1]),767,56,40)
	var seconds = ceili(game.clock)
	label("%02d:%02d"%[seconds/60,seconds%60],640,56,32,GOLD)
	button("pause",1185,57,76,65,"II",Color("393667"),32)
	var margin = maxf(0,position.x*0.8)
	button("left",115-margin,642,126,104,"",Color("244880"))
	button("right",257-margin,642,126,104,"",Color("244880"))
	for i in [-1,1]:
		var x = 186+71*i-margin
		draw_colored_polygon([Vector2(x+23*i,642),Vector2(x-15*i,619),Vector2(x-15*i,665)],Color.WHITE)
	button("jump",992+margin,642,160,104,"ПРЫЖОК",BLUE,24)
	button("kick",1165+margin,642,154,104,"УДАР",GOLD,30)
	if game.goal>0:
		label("ГОЛ!",640,254,100,GOLD,16)

func _draw():
	buttons.clear()
	if mode=="menu":
		menu()
	elif mode in ["lan","address","connecting","waiting"]:
		network_menu()
	elif mode=="help":
		panel(640,360,870,574,Color("25234d"),32)
		label("КАК ИГРАТЬ",640,145,48,GOLD)
		label("Забей больше голов за 60 секунд. Твои ворота слева.",640,221,25)
		label("A / D — бег      W — прыжок      Пробел — удар",640,273,25)
		label("На телефоне удерживай кнопки под полем.",640,319,24)
		label("Прыгай за бонусами. Эффект длится 6 секунд.",640,396,25,GOLD)
		label("Скорость и прыжок усиливают тебя.",640,447,24)
		label("Замедление и мини уменьшают скорость или рост соперника.",640,492,22)
		button("menu",640,574,260,72,"ПОНЯТНО",GOLD)
	else:
		field()
		if mode!="play":
			buttons.clear()
			draw_rect(Rect2(-500,-400,2280,1520),Color("100d2aaa"))
			panel(640,360,564,455,Color("28244e"),30)
			var a = game.score[0]
			var b = game.score[1]
			var title = "ПОБЕДА!" if a>b else "НИЧЬЯ" if a==b else "ПОРАЖЕНИЕ"
			if lan.match_active and not lan.host:
				title = "ПОБЕДА!" if b>a else "НИЧЬЯ" if a==b else "ПОРАЖЕНИЕ"
			label("ПАУЗА" if mode=="pause" else title,640,223,54,GOLD)
			label("%d  :  %d"%[a,b],640,308,60)
			if mode=="pause":
				button("resume",640,410,330,76,"ПРОДОЛЖИТЬ",GOLD,30)
			elif lan.ready_again:
				label("ЖДЁМ СОПЕРНИКА",640,410,28,GOLD)
			else:
				var again = "ПРИНЯТЬ РЕВАНШ" if lan.other_ready else "РЕВАНШ" if lan.match_active else "ЕЩЁ МАТЧ"
				button("play",640,410,360,76,again,GOLD,28)
			button("menu",640,503,330,65,"В МЕНЮ",Color("44487d"))

func network_menu():
	panel(640,360,828,650,Color("25234d"),32)
	label("ВДВОЁМ  •  WI-FI",640,102,45,GOLD)
	if mode=="lan":
		label("Подключите оба телефона к одной сети Wi-Fi.",640,188,27)
		label("Создатель играет слева, второй игрок — справа.",640,239,24)
		button("host",640,336,460,84,"СОЗДАТЬ МАТЧ",GOLD,32)
		button("join",640,447,460,84,"ПОДКЛЮЧИТЬСЯ",BLUE,32)
		label(lan.status,640,537,22,Color("ffa99a"))
		button("menu",640,608,274,68,"В МЕНЮ",Color("44487d"))
	elif mode=="address":
		label("Введите IP с экрана первого игрока",640,166,24)
		panel(640,230,550,76,INK)
		label(lan.address+"_",640,230,36)
		for i in 12:
			var key = ["1","2","3","4","5","6","7","8","9",".","0","СТЕРЕТЬ"][i]
			button("erase" if i==11 else "num"+key,452+i%3*188,307+int(i/3)*70,174,60,key,Color("44487d"),24)
		label(lan.status,640,563,20,Color("ffa99a"))
		button("lan",475,618,216,66,"НАЗАД",Color("44487d"))
		button("connect",761,618,308,66,"ПОДКЛЮЧИТЬСЯ",GOLD,25)
	else:
		if mode=="waiting":
			label("ВАШ IP-АДРЕС",640,207,26)
			label(addresses[ip_index],640,283,58,GOLD)
			if addresses.size()>1:
				button("next_ip",640,368,320,60,"ДРУГОЙ АДРЕС",BLUE,22)
			label("На втором телефоне выберите «Подключиться»",640,444,25)
			label("и введите этот адрес. Матч начнётся автоматически.",640,487,24)
		else:
			label("ПОДКЛЮЧЕНИЕ…",640,300,39)
			label(lan.address,640,383,38,GOLD)
		button("lan",640,601,280,70,"ОТМЕНА",Color("44487d"))
