extends Node2D
const WORLD = "res://art/world/"
var images = {}
var lake := false
var settings:Dictionary
var clock := 0.0

func init_art():
	for k in ["labTile","floorTile","cloudTile","turf","near","mid","far","flash","glow"]:
		images[k] = load(WORLD+k+".png")

func strip(key,x1,x2,y,shift=0.0,tint=Color.WHITE):
	var im = images[key]
	var w = im.get_width()
	var x = floor((x1-shift)/w)*w+shift
	while x<x2:
		draw_texture(im,Vector2(roundf(x),roundf(y)),tint)
		x += w

func _draw():
	if images.is_empty(): return
	var camera = $Camera
	var zoom = camera.zoom.x
	var half = Vector2(740,425)/zoom/3.0
	var center = camera.position/3.0
	var a = (center-half).floor()
	var b = (center+half).ceil()
	var night = settings.night
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*3)
	var area = Rect2(a,b-a)
	draw_rect(area,Color("111a27"))
	if not lake and settings.get("studio",true):
		var mid = Color("41464a") if night else Color("a7b3b0")
		var seam = Color("363b3e") if night else Color("939f9e")
		draw_rect(area,mid)
		for i in range(floori(a.x/48),ceili(b.x/48)):
			var x=i*48
			draw_line(Vector2(x,a.y),Vector2(x,b.y),seam,0.8)
			for j in range(floori(a.y/48),ceili(b.y/48)):
				draw_rect(Rect2(x-1,j*48-1,2,2),seam.darkened(0.13))
		for j in range(floori(a.y/48),ceili(b.y/48)):
			draw_line(Vector2(a.x,j*48),Vector2(b.x,j*48),seam,0.8)
		# High windows cast angled light across the concrete panels.
		for section in range(floori(a.x/480)-1,ceili(b.x/480)+1):
			var x=section*480
			for i in 3:
				var p=Vector2(x-160+i*42,-280)
				var tint=Color("adceff0b") if night else Color("ffffdf22")
				draw_colored_polygon(PackedVector2Array([p,p+Vector2(35,0),p+Vector2(171,280),p+Vector2(136,280)]),tint)
			var mark=Vector2(x+144,-168)
			draw_string(preload("res://art/ui/RussoOne.ttf"),mark,"R / "+str(posmod(section,99)+1).pad_zeros(2),HORIZONTAL_ALIGNMENT_LEFT,-1,20,Color("19262a26"))
			for i in 4:
				draw_rect(Rect2(x+144+i*6,-162,4,2),Color("19262a30"))
		for j in range(12):
			draw_rect(Rect2(a.x,-36+j*3,area.size.x,3),Color(0.04,0.06,0.09,j*0.015))
		if b.y>0:
			draw_rect(Rect2(a.x,0,area.size.x,b.y),Color("393e42") if not night else Color("202327"))
			draw_rect(Rect2(a.x,0,area.size.x,2),Color("202528"))
			draw_rect(Rect2(a.x,2,area.size.x,2),Color("545a60"))
			for col in range(floori(a.x/96),ceili(b.x/96)):
				var x=col*96
				draw_rect(Rect2(x+4,7,88,2),Color("10171977"))
				draw_rect(Rect2(x+5,10,86,1),Color("72807d55"))
				for k in [6,87]:
					draw_rect(Rect2(x+k,15,3,3),Color("20272a"))
				if posmod(col,4)==1:
					for k in 6:
						for j in 5: draw_rect(Rect2(x+23+k*8-j,14+j,4,1),Color("d6ad53"))
				draw_rect(Rect2(col*96,2,1,b.y),Color("16192068"))
	elif not lake:
		var y = floorf(a.y/320.0)*320
		while y<0 and y<b.y:
			strip("labTile",a.x,b.x,y)
			y+=320
		if night:
			draw_rect(area,Color("070f29a4"))
			for col in range(floori(a.x/256)-1,ceili(b.x/256)+1):
				for row in range(floori(a.y/320)-1,1):
					var p = Vector2(col*256+150,row*320+75)
					draw_texture_rect(images.glow,Rect2(p-Vector2(109,86),Vector2(218,218)),false,Color("73ccff70"))
					draw_rect(Rect2(p-Vector2(34,0),Vector2(68,4)),Color("afffff"))
		strip("floorTile",a.x,b.x,0)
	else:
		var sky = Color("101837") if night else Color("519ecf")
		var horizon = Color("7473a4") if night else Color("fff7cf")
		for i in 80:
			draw_rect(Rect2(a.x,a.y+i*area.size.y/80,area.size.x,area.size.y/80+1),sky.lerp(horizon,i/62.0))
		if night:
			for i in 92:
				draw_rect(Rect2(a+area.size*Vector2(fposmod(i*2.2487,1),fposmod(i*4.0217,0.5)),Vector2.ONE),Color("f3fbff"))
		var sun = (a+area.size*Vector2(0.70,0.21)).round()
		draw_texture(images.glow,sun-Vector2(64,64),Color("fff9ad72"))
		for j in range(-16,17):
			var w = roundi(sqrt(256-j*j))
			draw_rect(Rect2(sun.x-w,sun.y+j,w*2,1),Color("fff8cc"))
		var base = maxf(22,a.y+area.size.y*0.67)
		strip("cloudTile",a.x,b.x,base-244,center.x*0.93+clock*2,Color(1,1,1,0.18 if night else 0.96))
		for i in 3:
			var key = ["far","mid","near"][i]
			strip(key,a.x,b.x,base-228,center.x*(0.89-i*0.16),Color("525a8e") if night else Color.WHITE)
		draw_rect(Rect2(a.x,0,area.size.x,maxf(0,b.y+1)),Color("1b2431"))
		for side in [-1,1]:
			draw_set_transform(Vector2.ZERO,0,Vector2(3*side,3))
			var x = 230+maxf(0,floorf((center.x*side-half.x-230)/128)*128)
			while x < center.x*side+half.x:
				draw_texture(images.turf,Vector2(x,0),Color("676996") if night else Color.WHITE)
				for k in 6:
					var v = Vector2(x+8+k*19,0)
					draw_line(v,v-Vector2(3,5+sin(k)*2),Color("709840"),1.5)
					draw_line(v,v-Vector2(-2,4),Color("8fb14c"),1.5)
				x+=128
			if night:
				for lamp in [251,400]:
					draw_rect(Rect2(lamp,-42,2,42),Color("292434"))
					draw_rect(Rect2(lamp-6,-43,9,2),Color("232738"))
					draw_rect(Rect2(lamp-7,-41,6,8),Color("ffd982"))
					draw_texture(images.glow,Vector2(lamp-68,-101),Color("ffcd6570"))
		draw_set_transform(Vector2.ZERO,0,Vector2.ONE*3)
		draw_rect(Rect2(-230,0,460,23),Color("182a47") if night else Color("336576"))
		for i in 61:
			draw_rect(Rect2(-230,22+i*3,460,3),Color("48859b").lerp(Color("162d43"),i/60.0))
		draw_rect(Rect2(-230,204,460,6),Color("897050"))
		for i in 120:
			var x = -228+fposmod(i*39.12,445)
			draw_rect(Rect2(x,199+sin(i)*3,8+i%6,8),Color("515b56") if i%2 else Color("6b6962"))
			if i%6==0:
				draw_line(Vector2(x,199),Vector2(x+sin(i+clock)*3,185),Color("28705d"),2)
	if settings.grid:
		for i in range(floori(a.x/16),ceili(b.x/16)):
			draw_line(Vector2(i*16,a.y),Vector2(i*16,b.y),Color("deffff38"),0.5)
		for i in range(floori(a.y/16),ceili(b.y/16)):
			draw_line(Vector2(a.x,i*16),Vector2(b.x,i*16),Color("deffff38"),0.5)

	# Footprint shadows stay on the receiving plane as the camera moves.
	for e in $Props.get_children():
		var body=e.main()
		var p=body.position/3.0
		var ground=204 if lake and absf(p.x)<230 else 0
		var height=ground-p.y-(33 if e.live else body.size_px.y/6)
		if height>100 or p.x<a.x-60 or p.x>b.x+60: continue
		var radius=clampf(body.size_px.x/5+7,12,54)
		var opacity=clampf(0.65-height*0.006,0.05,0.65)
		draw_texture_rect(images.glow,Rect2(p.x-radius,ground-3,radius*2,8),false,Color(0.01,0.025,0.04,opacity))

func water(n):
	n.draw_set_transform(Vector2.ZERO,0,Vector2.ONE*3)
	n.draw_rect(Rect2(-230,22,460,182),Color("0c3f748d") if settings.night else Color("27bbdf64"))
	for i in range(-230,230,2):
		var y = roundf(22+sin(i*0.08+clock*2)*0.8+cos(i*0.22+clock)*0.6)
		n.draw_rect(Rect2(i,y,2,2),Color("9ceefa"))
	for i in 94:
		var x = roundf(-221+fposmod(i*81.3,435)+sin(clock+i)*3)
		n.draw_rect(Rect2(x,25+pow(fposmod(i*2.708,1),3)*150,3+i%11,1),Color("b1faff66"))
	n.draw_set_transform(Vector2.ZERO)

