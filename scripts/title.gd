extends Node2D

var t := 0.0
var sprites := {}

func _ready():
	for id in ["world/chamber","world/flash","items/crate","items/barrel","items/tnt","items/board","items/brick","items/tyre","ui/carrot","ui/cuke","ui/fade","ui/logo"]:
		sprites[id] = load("res://art/" + id + ".png")
	scale = Vector2(3,3)

func _process(delta):
	if visible:
		t += delta
		queue_redraw()

func paint(id, x, y, angle, factor):
	var im = sprites[id]
	draw_set_transform(Vector2(x,y),angle,Vector2.ONE*factor)
	draw_texture(im,-im.get_size()*0.5)
	draw_set_transform(Vector2.ZERO)

func _draw():
	draw_texture(sprites["world/chamber"],Vector2.ZERO)
	paint("items/crate",455,209,0,1.5)
	paint("items/crate",458,166,0.08,1.45)
	paint("items/barrel",239,210,0,1.3)
	paint("world/flash",370,196,0.03*sin(t),0.94+0.03*sin(t*3))
	for i in 125:
		var r = 51+fmod(i*34.7+t*11,101)
		var p = Vector2(370,196)+Vector2.from_angle(i*4.87)*r
		draw_rect(Rect2(p.round(),Vector2(1+i%3,1+i%2)),Color("ff942c") if i%3 else Color("ffec8c"))
	paint("items/crate",396+sin(t)*2,71+sin(t*0.8)*4,0.45+t*0.058,1.26)
	paint("items/tnt",251,126+cos(t*0.74)*6,-0.47+sin(t*0.85)*0.12,1.28)
	paint("items/board",420,130+sin(t)*3,-0.74-t*0.025,0.81)
	paint("items/brick",270,185+cos(t)*4,0.82+t*0.14,1.04)
	paint("ui/carrot",320+sin(t*0.8)*3,114+cos(t*0.91)*4,-0.33+sin(t*0.7)*0.04,1.93)
	paint("items/crate",269,210,-0.32,1.22)
	paint("items/crate",292,218,0,0.94)
	paint("ui/cuke",432,180+sin(t)*3,0.54,1.23)
	paint("items/tyre",392,218,0,1)
	paint("items/crate",462,209,0,1.5)
	draw_texture(sprites["ui/fade"],Vector2.ZERO)
	draw_texture(sprites["ui/logo"],Vector2(25,49))
