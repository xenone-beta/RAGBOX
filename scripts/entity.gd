extends Node2D
const C = preload("res://scripts/catalog.gd")
const Part = preload("res://scripts/part.gd")
const REST = [0.0,0.0,0.19,-0.05,-0.19,-0.32,0,0,0,0]

var id:String
var live:bool
var bodies:Array = []
var fixed := false
var relaxed := false
var weightless := false
var ghosted := false
var hp := 100.0
var active := false
var age := 0.0
var stun := 0.0
var fuse := -1.0
var hurt_delay := 0.0
var total_mass := 0.0
var joints := {}
var organs := [100.0,100.0,100.0,100.0]
var air := 8.0
var broken := []
var wounds := {}
var marks := {}
var fractures := []
var bleeding := 0.0
var held_rid := RID()
var recoil := 0.0
var stains := []
var burst := 0
var cooldown := 0.0
var own:Array[RID] = []

func build(kind:String, at:Vector2):
	id = kind
	live = kind in C.VEG
	var shapes = C.PARTS if live else [[0,0,C.PROPS[id][1],C.PROPS[id][2]]]
	for i in shapes.size():
		var d = shapes[i]
		var b = Part.new()
		b.name = "Body%d" % i
		b.index = i
		b.size_px = Vector2(d[2],d[3])*3.0
		b.position = at+Vector2(d[0],d[1])*3.0
		b.mass = maxf(0.24,d[2]*d[3]/130.0*((0.73 if i==0 else 1.0) if live else C.PROPS[id][3]))
		total_mass += b.mass
		b.collision_mask = 3
		b.contact_monitor = true
		b.max_contacts_reported = 5
		b.angular_damp = 0.45
		b.linear_damp = 0.035
		b.can_sleep = not live
		b.continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE if id in ["bullet","rocket","ball"] else RigidBody2D.CCD_MODE_CAST_RAY
		var mat = PhysicsMaterial.new()
		mat.friction = 0.68
		mat.bounce = 0.82 if id=="ball" else (0.25 if id=="tyre" else 0.025)
		b.physics_material_override = mat
		var shape = CollisionShape2D.new()
		if id in C.ROUND:
			shape.shape = CircleShape2D.new()
			shape.shape.radius = b.size_px.x*0.5
		else:
			shape.shape = RectangleShape2D.new()
			shape.shape.size = b.size_px
			if id in ["shotgun","rifle"]:
				shape.shape.size.y=24
				shape.position.y=-6
		b.add_child(shape)
		var image = Sprite2D.new()
		image.texture = load("res://art/actors/%s_%d.png" % [kind,i] if live else "res://art/items/%s.png"%kind)
		image.scale = Vector2.ONE*3
		if live:
			image.z_index = C.ORDER.find(i)
			if i>=2: image.scale.x = b.size_px.x/image.texture.get_width()
			if i>=6: image.scale.x *= 0.87
		b.add_child(image)
		add_child(b)
		for other in bodies:
			b.add_collision_exception_with(other)
			other.add_collision_exception_with(b)
		bodies.append(b)
		own.append(b.get_rid())
	if live:
		for d in C.JOINTS:
			var joint = PinJoint2D.new()
			joints[d[1]] = joint
			joint.position = at+Vector2(d[2],d[3])*3.0
			joint.angular_limit_enabled = false
			joint.angular_limit_lower = d[4]
			joint.angular_limit_upper = d[5]
			joint.bias = 0.45
			add_child(joint)
			joint.node_a = joint.get_path_to(bodies[d[0]])
			joint.node_b = joint.get_path_to(bodies[d[1]])
	if id in ["platform","spring"]:
		lock(true)

func main():
	return bodies[1 if live else 0]

func lock(value:bool):
	fixed = value
	for b in bodies:
		b.freeze = value
		b.linear_velocity = Vector2.ZERO
		b.angular_velocity = 0.0
		b.sleeping = false

func move(offset:Vector2,angle:=0.0):
	var p = main().position
	for b in bodies:
		b.position = p+offset+(b.position-p).rotated(angle)
		b.rotation += angle
		b.sleeping = false

func balance(gravity:float):
	var body = main()
	var p = body.position
	var ignored=own.duplicate()
	if held_rid.is_valid(): ignored.append(held_rid)
	var ray = PhysicsRayQueryParameters2D.create(p,p+Vector2(0,116),3,ignored)
	var hit = get_world_2d().direct_space_state.intersect_ray(ray)
	if not hit or body.linear_velocity.y>760: return
	if hit and hit.normal.y < -0.55 and hit.position.y>p.y+10:
		var v = body.linear_velocity
		if hit.collider is RigidBody2D:
			v -= hit.collider.linear_velocity
		var lift = clampf((hit.position.y-p.y-100)*24.0-v.y*22.0-gravity*0.81,-5900,0)
		var force = Vector2(clampf(-v.x*6,-2500,2500),lift)*total_mass
		body.apply_central_force(force)
		if hit.collider is RigidBody2D:
			hit.collider.apply_central_force(-force)
	for b in bodies:
		if detached(b.index) or b.index in fractures or (held_rid.is_valid() and b.index in [2,3,4,5]): continue
		var goal = REST[b.index] if b.index in [2,3,4,5] else 0.0
		var speed = 9 if b.index in [2,3,4,5] else 20
		b.angular_velocity = lerpf(b.angular_velocity,clampf(angle_difference(b.rotation,goal)*speed,-7,7),0.17)

func serialize():
	var states = []
	for b in bodies:
		states.append([b.transform,b.linear_velocity,b.angular_velocity])
	return [id,fixed,relaxed,hp,active,age,stun,fuse,states,organs.duplicate(),air,broken.duplicate(),wounds.duplicate(),weightless,ghosted,marks.duplicate(true),fractures.duplicate(),bleeding,stains.duplicate(true)]

func restore(data):
	lock(data[1])
	relaxed = data[2]
	hp = data[3]
	active = data[4]
	age = data[5]
	stun = data[6]
	fuse = data[7]
	for i in bodies.size():
		var b = bodies[i]
		var state = data[8][i]
		b.transform = state[0]
		b.linear_velocity = state[1]
		b.angular_velocity = state[2]

	if data.size()>=15:
		weightless=data[13]
		set_ghost(data[14])
	if data.size()>9:
		organs = data[9].duplicate()
		air = data[10]
		wounds = data[12].duplicate()
		for idx in data[11]: sever(idx)

	if data.size()>=19:
		marks=data[15].duplicate(true)
		fractures=data[16].duplicate()
		bleeding=data[17]
		stains=data[18].duplicate(true)
		for idx in marks: repaint(idx)
	elif live:
		for idx in wounds: scar(bodies[idx],bodies[idx].position,wounds[idx])

func detached(idx):
	return idx in broken or (idx in [3,5,7,9] and idx-1 in broken)

func sever(idx):
	if not joints.has(idx): return
	joints[idx].free()
	joints.erase(idx)
	broken.append(idx)
	if idx==0: hp=0
	if idx>=6: relaxed=true

# Only the damaged part gets a private texture. Rebuild on injury or restore.
func scar(b,point,amount):
	var idx=b.index
	if not marks.has(idx): marks[idx]=[]
	var local=b.to_local(point).clamp(-b.size_px*0.46,b.size_px*0.46)
	var spots=marks[idx]
	if spots.size()>=16: spots.pop_front()
	spots.append([local,amount])
	repaint(idx)

func repaint(idx):
	var b=bodies[idx]
	var sprite=b.get_child(1)
	var tex=load("res://art/actors/%s_%d.png"%[id,idx])
	var im=tex.get_image()
	im.convert(Image.FORMAT_RGBA8)
	var sz=im.get_size()
	for spot in marks[idx]:
		var origin=Vector2(sz)*0.5+spot[0]/sprite.scale
		var radius=clampf(spot[1]/25.0+0.9,1.3,5.0)
		for x in sz.x:
			for y in sz.y:
				if im.get_pixel(x,y).a<0.5: continue
				var d=Vector2(x+0.5,y+0.5).distance_to(origin)+((x*13+y*7)%5)*0.15
				if d>radius: continue
				var color=Color("631c2c") if d>radius*0.71 else Color("ad2632")
				if d<radius*0.48:
					color=Color("390f22")
					if spot[1]>=45 and absf(x+0.5-sz.x*0.5)<1.1: color=Color("ecd6aa")
					elif spot[1]>=60: color=Color.TRANSPARENT
				elif (x+y)%3==0: color=Color("e05642")
				im.set_pixel(x,y,color)
	sprite.texture=ImageTexture.create_from_image(im)

func injury(b,amount,point):
	if not live or detached(b.index): return
	var idx = b.index
	wounds[idx] = wounds.get(idx,0.0)+amount
	scar(b,point,amount)
	bleeding=minf(5,bleeding+amount*0.025)
	if idx>=2 and wounds[idx]>=52 and idx not in fractures:
		fractures.append(idx)
		if idx>=6: relaxed=true
	hp = maxf(0,hp-amount*(0.62 if idx<2 else 0.17))
	stun = 1.4
	if idx<2:
		var y = b.to_local(point).y
		var organ = 0 if idx==0 else (1 if y < -9 else (2 if y<10 else 3))
		organs[organ] = maxf(0,organs[organ]-amount)
		if organs[0]<=0 or organs[2]<=0: hp=0
	if idx!=1 and wounds[idx]>=90: sever(idx)

func status():
	if hp<=0: return "Погиб"
	if air<3: return "Задыхается"
	if fractures.size()>0: return "Перелом"
	if wounds.size()>0: return "Ранен"
	return "Жив"

func breathe(dt,under):
	if hp<=0: return
	if under or organs[1]<=0:
		air = maxf(0,air-dt)
		if air<=0: hp=maxf(0,hp-24*dt)
	else: air=minf(8,air+dt*3)
	if organs[3]<=0: hp=maxf(0,hp-4*dt)

# Wrap relative angles through ±PI and ease into the stop instead of
# imposing an instantaneous angular correction in the pin solver.
func flex(dt):
	for d in C.JOINTS:
		if not joints.has(d[1]): continue
		var a=bodies[d[0]]
		var b=bodies[d[1]]
		var angle=angle_difference(a.rotation,b.rotation)
		var slack=0.72 if d[1] in fractures else 0.0
		var diff=clampf(angle,d[4]-slack,d[5]+slack)-angle
		var rel=b.angular_velocity-a.angular_velocity
		var correction=clampf((diff*190.0-rel*(18.0 if absf(diff)>0.015 else 3.2))*dt,-3.5,3.5)
		b.angular_velocity+=correction*0.8
		a.angular_velocity-=correction*0.2

func set_ghost(value):
	ghosted=value
	for b in bodies:
		b.collision_layer = 4 if ghosted else 1
		b.collision_mask = 2 if ghosted else 3
		b.modulate.a = 0.62 if ghosted else 1.0
		b.sleeping=false
