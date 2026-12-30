extends Node2D

func strip(y, height, color):
	draw_rect(Rect2(-500,y,2280,height),color)

func _draw():
	var rng = RandomNumberGenerator.new()
	rng.seed = 44
	var sky = Gradient.new()
	sky.colors = PackedColorArray([Color("342381"),Color("9953cd"),Color("ff8477"),Color("ffdc83")])
	sky.offsets = PackedFloat32Array([0.0,0.42,0.74,1.0])
	for y in range(-300,501,3):
		strip(y,3,sky.sample(maxf(y+90,0)/510.0))
	for i in range(22):
		var x = rng.randf_range(-400,1660)
		var y = rng.randf_range(90,350)
		draw_colored_polygon([Vector2(x,y),Vector2(x+95,y-7),Vector2(x+140,y-23),Vector2(x+191,y-20),Vector2(x+203,y-10),Vector2(x+330,y)], Color("ffceb831"))
	for r in range(240,90,-10):
		draw_circle(Vector2(640,365),r,Color("ffdd760c"))
	draw_circle(Vector2(640,365),89,Color("fff4ae"))
	for i in range(-20,95):
		var h = rng.randi_range(18,85)
		draw_rect(Rect2(i*20,393-h,19,h),Color("ad52867f"))
	for side in [-1,1]:
		draw_set_transform(Vector2(640,0),0,Vector2(side,1))
		for p in [Vector2(490,172),Vector2(298,282)]:
			draw_line(p,p+Vector2(35,218),Color("442655"),13)
			draw_set_transform(Vector2(640+side*p.x,p.y),side*0.24,Vector2(side,1))
			draw_rect(Rect2(-67,-31,134,62),Color("38255b"))
			for a in range(-3,4):
				for b in range(-1,2):
					var point = Vector2(a*18,b*18)
					draw_circle(point,14,Color("ffed9988"))
					draw_circle(point,7,Color("fffde6"))
			draw_colored_polygon([Vector2(-64,19),Vector2(60,19),Vector2(96,330),Vector2(-220,330)],Color("fff1a321"))
			draw_set_transform(Vector2(640,0),0,Vector2(side,1))
	draw_set_transform(Vector2.ZERO)
	for x in range(-500,1780,10):
		var top = 391 - int(0.00032*(x-640)*(x-640))
		draw_rect(Rect2(x,top,11,520-top),Color("302252"))
		draw_rect(Rect2(x,top,11,7),Color("ffbe96"))
		if x%100==0:
			draw_line(Vector2(x,top),Vector2(x,top-43),Color("34204a"),3)
			draw_colored_polygon([Vector2(x,top-43),Vector2(x+33,top-35),Vector2(x,top-26)],Color("ff3861") if x>640 else Color("399aff"))
		for y in range(top+16,490,9):
			var c = ["704080","b85986","ffd18f","593171","523274","362659","45326b"][rng.randi()%7]
			draw_circle(Vector2(x+rng.randf_range(0,8),y),rng.randf_range(2,5),Color(c))
	strip(476,28,Color("161b45"))
	for x in range(-500,1780,72):
		draw_line(Vector2(x,489),Vector2(x+64,489),Color("617bde"),5)
	strip(504,550,Color("129362"))
	for i in range(-16,16):
		draw_colored_polygon([Vector2(640+i*88,504),Vector2(640+i*88+88,504),Vector2(640+(i+1)*210,940),Vector2(640+i*210,940)],Color("14ac65") if i%2 else Color("22bb6b"))
	for y in range(504,940,3):
		strip(y,3,Color(0.03,0.1,0.27,clampf((y-555)/390.0,0,0.84)))
	strip(504,6,Color("b1ff85"))
	strip(565,4,Color("ccffc98a"))
	draw_line(Vector2(640,507),Vector2(640,950),Color("ccffc98a"),5)
	draw_set_transform(Vector2(640,600),0,Vector2(1,0.35))
	draw_arc(Vector2.ZERO,192,0,TAU,96,Color("ccffc98a"),6,true)
	draw_set_transform(Vector2.ZERO)
	for i in range(650):
		var p = Vector2(rng.randf_range(-400,1700),rng.randf_range(510,880))
		draw_line(p,p+Vector2(6,-2),Color("dafa8238"),2)
