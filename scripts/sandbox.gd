extends "res://scripts/scenery.gd"
const C = preload("res://scripts/catalog.gd")
const Entity = preload("res://scripts/entity.gd")
const MAX_BODIES = 440
signal sound(key:String)
signal notify(text:String)
var things:Array = []
var traces := []
var cases := []
var drops := []
var pools := []
var flashes := []
var ties:Array = []
var fx:Array = []
var history:Array = []
var follow = null
var selected = []
var marquee = null
var grab = null
var hold := Vector2.ZERO
var wire = null
var pan := false
var tool := "hand"
var item := "carrot"
var shake := 0.0
var cursor := Vector2.ZERO
var over := false
var cache := {}
var drag_static := false
var count := 0
var last_thud := 0.0
var level := 0

func _ready():
	init_art()
	$Front.draw.connect(draw_front)
	for key in C.NAMES:
		var path = "actors/" if key in C.VEG else "items/"
		cache[key] = load("res://art/"+path+key+".png")

func setup(index:int,options:Dictionary,examples:=true):
	settings = options
	level = index
	lake = index==1
	center_camera()
	var floor_mat = PhysicsMaterial.new()
	floor_mat.friction = 0.92
	$Ground.physics_material_override = floor_mat
	if lake:
		for side in [-1,1]:
			bank(Vector2(side*50690,700),Vector2(100000,1400))
		bank(Vector2(0,1012),Vector2(1380,800))
	else:
		var floor_shape = CollisionShape2D.new()
		floor_shape.shape = WorldBoundaryShape2D.new()
		$Ground.add_child(floor_shape)
	if examples:
		if lake:
			spawn("cuke",Vector2(-801,-102))
			spawn("crate",Vector2(-492,54))
			spawn("ball",Vector2(-210,48))
			spawn("board",Vector2(42,65))
		else:
			spawn("carrot",Vector2(-138,-102))
			spawn("crate",Vector2(132,-48))
			spawn("crate",Vector2(225,-48))
			spawn("crate",Vector2(180,-141))
			spawn("barrel",Vector2(327,-54))
			spawn("ball",Vector2(6,-33))
	refresh()

func bank(p,sz):
	var shape = CollisionShape2D.new()
	shape.position = p
	shape.shape = RectangleShape2D.new()
	shape.shape.size = sz
	$Ground.add_child(shape)

func center_camera():
	follow=null
	$Camera.position = Vector2(-267,-36) if lake else Vector2(-40,-194)
	$Camera.zoom = Vector2.ONE*(0.67 if lake else 1.08)
	$Camera.force_update_scroll()
	refresh()

func adjust_zoom(factor:float,screen:Vector2):
	var cam = $Camera
	var old = cam.zoom.x
	cam.zoom = Vector2.ONE*clampf(old*factor,0.27,2.7)
	cam.position += (screen-Vector2(720,405))*(1.0/old-1.0/cam.zoom.x)
	shift(Vector2.ZERO)

func shift(offset):
	var cam = $Camera
	cam.position += offset
	if lake: cam.position.x = clampf(cam.position.x,-97000,97000)
	cam.position.y = clampf(cam.position.y,-4300,480 if lake else 40)
	cam.force_update_scroll()
	refresh()

func spawn(kind,where):
	if count+(10 if kind in C.VEG else 1)>MAX_BODIES:
		notify.emit("Достигнут лимит физических тел")
		return null
	var e = Entity.new()
	$Props.add_child(e)
	e.build(kind,where)
	things.append(e)
	count += e.bodies.size()
	return e

func remove_entity(e):
	if not things.has(e): return
	if (grab!=null and grab.get_parent()==e) or (wire!=null and wire[0].get_parent()==e):
		cancel()
	untie(e)
	count -= e.bodies.size()
	if follow==e: follow=null
	selected.erase(e)
	things.erase(e)
	$Props.remove_child(e)
	e.queue_free()

func clear_scene():
	selected.clear()
	cancel()
	for e in things.duplicate(): remove_entity(e)
	traces.clear()
	cases.clear()
	drops.clear()
	pools.clear()
	flashes.clear()
	fx.clear()
	shake = 0
	refresh()

func hit(point):
	for i in range(things.size()-1,-1,-1):
		var e = things[i]
		for k in range(e.bodies.size()-1,-1,-1):
			var b = e.bodies[C.ORDER[k] if e.live else 0]
			var d = b.to_local(point).abs()
			if e.id in C.ROUND:
				if d.length()<=b.size_px.x/2: return b
			elif d.x<=b.size_px.x/2 and d.y<=b.size_px.y/2:
				return b
	return null

func place(p):
	if settings.snap: p = p.snapped(Vector2(48,48))
	var half = Vector2(34,99) if item in C.VEG else cache[item].get_size()*1.5
	var basin = lake and absf(p.x)<690
	if basin: p.x = clampf(p.x,-690+half.x,690-half.x)
	p.y = minf(p.y,(612 if basin else 0)-half.y-2)
	return p

func cancel():
	marquee = null
	grab = null
	wire = null
	pan = false

func down(p,paused):
	selected.clear()
	var b = hit(p)
	if tool=="burst":
		checkpoint()
		explode(p)
	elif tool=="spawn" and b==null:
		checkpoint()
		spawn(item,place(p))
		sound.emit("tap")
	elif b==null:
		pan = tool=="hand"
	elif tool in ["hand","spawn"]:
		checkpoint()
		grab = b
		hold = b.to_local(p)
		drag_static = paused or b.freeze
		b.sleeping = false
	elif tool in ["rope","spring","weld"]:
		wire = [b,b.to_local(p)]
	else:
		interact(b.get_parent(),tool)
	refresh()

func drag(p):
	if grab!=null and drag_static:
		var diff = p-grab.to_global(hold)
		var entity = grab.get_parent()
		entity.move(diff)
		var link = grip_for(entity)
		if link:
			var other = link[3].get_parent() if entity.live else link[1].get_parent()
			other.move(diff)

func up(p):
	if marquee!=null:
		select_rect(marquee,p)
		return
	if wire!=null:
		var b = hit(p)
		if b!=wire[0]:
			checkpoint()
			tie(tool,wire[0],wire[1],b,b.to_local(p) if b else p)
	cancel()
	refresh()

func interact(e,what):
	if not things.has(e): return
	if what=="follow":
		follow=null if follow==e else e
		return
	checkpoint()
	var b = e.main()
	match what:
		"grip": equip(e)
		"gravity":
			e.weightless=not e.weightless
			for part in e.bodies:
				part.sleeping=false
				part.gravity_scale=0.0 if e.weightless else settings.gravity/16.0
		"ghost": e.set_ghost(not e.ghosted)
		"delete": remove_entity(e)
		"ice": e.lock(not e.fixed)
		"heal":
			var old = b.position
			var kind = e.id
			remove_entity(e)
			spawn(kind,old)
		"copy":
			var dupe = spawn(e.id,b.position+Vector2(b.size_px.x+45,0))
			if dupe:
				dupe.restore(e.serialize())
				dupe.move(Vector2(b.size_px.x+45,0))
		"unlink": untie(e)
		"rotate": e.move(Vector2.ZERO,PI/4)
		"bolt":
			if e.live and grip_for(e):
				var gun = grip_for(e)[3].get_parent()
				gun.burst = 3 if gun.id=="rifle" else 1
				gun.cooldown = maxf(0,gun.cooldown)
			elif e.live: e.relaxed = not e.relaxed
			elif e.id in C.WEAPONS:
				e.burst = 3 if e.id=="rifle" else 1
				e.cooldown = maxf(0,e.cooldown)
			elif e.id in ["tnt","mine"]: e.fuse = 0
			elif e.id=="gun":
				var start = b.to_global(Vector2(86,-9))
				var ball = spawn("bullet",start)
				if ball:
					var v = Vector2.RIGHT.rotated(b.rotation)*2950
					ball.main().linear_velocity = v
					b.apply_central_impulse(-v*ball.main().mass)
					spray(start,Color("ffc54a"),18,260)
					sound.emit("boom")
			elif e.id in C.MACHINES:
				e.active = not e.active
				if e.id=="rocket": e.fuse = 3.0 if e.active else -1.0
			else: b.apply_central_impulse(Vector2.UP*b.mass*630)
	refresh()

func tie(kind,a,pa,b,pb,rest=-1.0):
	var start = a.to_global(pa)
	var finish = b.to_global(pb) if b else pb
	var length = maxf(4,start.distance_to(finish)) if rest<0 else rest
	var joint = null
	if kind=="grip":
		for limb in a.get_parent().bodies:
			limb.add_collision_exception_with(b)
			b.add_collision_exception_with(limb)
		a.get_parent().held_rid=b.get_rid()
		b.set_meta("full_mass",b.mass)
		b.mass=0.12
		b.z_index=12
	if kind in ["weld","grip"]:
		joint = PinJoint2D.new()
		joint.position = start if b else finish
		joint.angular_limit_enabled = kind=="weld"
		joint.angular_limit_lower = -0.001
		joint.angular_limit_upper = 0.001
		add_child(joint)
		joint.node_a = joint.get_path_to(a)
		joint.node_b = joint.get_path_to(b if b else $Ground)
	ties.append([kind,a,pa,b,pb,length,joint])

func untie(entity):
	for link in ties.duplicate():
		if link[1].get_parent()==entity or (link[3] and link[3].get_parent()==entity):
			release_link(link)

func tension(dt):
	for l in ties.duplicate():
		if l[0]=="grip":
			var actor=l[1].get_parent()
			if actor.hp<=0 or actor.detached(l[1].index):
				release_link(l)
			elif not actor.relaxed and actor.stun<=0 and not actor.fixed and (not grab or grab.get_parent()!=actor and grab!=l[3]):
				var gun=l[3]
				var weapon=gun.get_parent()
				var long_arm=weapon.id in ["rifle","shotgun"]
				var goals=[0.19,-0.05,-1.15,-1.75]
				if long_arm and l[1].index==3:
					goals=[-0.98,-2.10,-0.15,-1.2]
					# Two-segment inverse kinematics. Avoid an overconstrained pin loop.
					var shoulder=actor.main().to_global(Vector2(18,-21))
					var delta=gun.to_global(l[4]+Vector2(51,-5))-shoulder
					var reach=clampf(delta.length(),5,65.9)
					var theta=delta.angle()-PI/2
					goals[2]=theta-0.22+acos(clampf((reach*reach+198)/(69*reach),-1,1))
					goals[3]=theta-0.09-acos(clampf((reach*reach-198)/(63*reach),-1,1))
				for idx in [2,3,4,5]:
					if actor.detached(idx) or idx in actor.fractures: continue
					var arm=actor.bodies[idx]
					var target=clampf(angle_difference(arm.rotation,goals[idx-2])*36,-10,10)
					arm.angular_velocity=lerpf(arm.angular_velocity,target,0.65)
				var aim=clampf(angle_difference(gun.rotation,-weapon.recoil*0.044)*36,-10,10)
				gun.angular_velocity=lerpf(gun.angular_velocity,aim,0.65)
			continue
		if l[0]=="weld": continue
		var a = l[1]
		var b = l[3]
		var p = a.to_global(l[2])
		var q = b.to_global(l[4]) if b else l[4]
		var axis = p.direction_to(q)
		var stretch = p.distance_to(q)-l[5]
		var rope = l[0]=="rope"
		if rope and stretch<=0: continue
		var va = a.linear_velocity+(p-a.position).rotated(PI/2)*a.angular_velocity
		var vb = b.linear_velocity+(q-b.position).rotated(PI/2)*b.angular_velocity if b else Vector2.ZERO
		var damp = (vb-va).dot(axis)
		var m = (0.0 if a.freeze else 1.0/a.mass)+(0.0 if not b or b.freeze else 1.0/b.mass)
		if m==0: continue
		var magnitude = (stretch*3100+damp*62 if rope else stretch*340+damp*10)
		var imp = axis*clampf(magnitude,0 if rope else -12000,24000)*dt/m
		if not a.freeze: a.apply_impulse(imp,p-a.position)
		if b and not b.freeze: b.apply_impulse(-imp,q-b.position)

func checkpoint():
	history.append(snapshot())
	if history.size()>24: history.pop_front()

func undo():
	if not history.is_empty():
		restore(history.pop_back())
		notify.emit("Действие отменено")
	else: notify.emit("Нет действий для отмены")

func ref_body(b):
	return [things.find(b.get_parent()),b.index] if b else [-1,0]

func snapshot():
	var objects = []
	var links = []
	for e in things: objects.append(e.serialize())
	for l in ties: links.append([l[0],ref_body(l[1]),l[2],ref_body(l[3]),l[4],l[5]])
	return {"format":1,"level":level,"pos":$Camera.position,"zoom":$Camera.zoom,"objects":objects,"links":links,"clock":clock,"pools":pools.duplicate(true)}

func restore(data):
	clear_scene()
	$Camera.position = data.pos
	$Camera.zoom = data.zoom
	clock = data.clock
	pools=data.get("pools",[]).duplicate(true)
	for state in data.objects:
		var e = spawn(state[0],state[8][1 if state[0] in C.VEG else 0][0].origin)
		e.restore(state)
	for l in data.links:
		var a = things[l[1][0]].bodies[l[1][1]]
		var b = things[l[3][0]].bodies[l[3][1]] if l[3][0]>=0 else null
		tie(l[0],a,l[2],b,l[4],l[5])
	refresh()

func spray(p,col,n,speed):
	if not settings.fx: return
	for i in n:
		if fx.size()>=650: break
		var v = Vector2.from_angle(randf()*TAU)*randf()*speed+Vector2.UP*speed*0.36
		fx.append([p,v,col,randf_range(0.18,0.76),randf_range(3,10)])

func explode(p):
	sound.emit("boom")
	if settings.shake: shake = 16
	if settings.fx: fx.append([p,Vector2.ZERO,Color.WHITE,0.38,0])
	spray(p,Color("ffb735"),52,680)
	spray(p,Color("ff5522"),40,530)
	for e in things:
		var near = INF
		for b in e.bodies:
			var d = b.position.distance_to(p)
			near = minf(near,d)
			if e.fixed or d>440: continue
			b.apply_central_impulse((b.position-p+Vector2.UP*19).normalized()*b.mass*2360*pow(1-d/440,2))
			b.angular_velocity = randf_range(-10,10)
		if e.id in ["tnt","rocket","mine"] and near<181 and e.fuse<0: e.fuse = 0.12
		if near<220 and e.id in ["crate","glass"]: e.fuse = 0
		if e.live and near<405:
			for limb in e.bodies:
				var damage = 160.0-limb.position.distance_to(p)*0.6
				if damage>0:
					e.injury(limb,damage,p)
					blood(limb.position,p.direction_to(limb.position),4,340)
			e.stun = 3
			spray(e.main().position,Color("f59540"),16,345)

func machinery(e):
	var b = e.main()
	if e.id in ["engine","rocket"]:
		var push = 3800 if e.id=="rocket" else 2300
		b.apply_central_force(Vector2.RIGHT.rotated(b.rotation)*b.mass*push)
		if randf()<0.45: spray(b.to_global(Vector2(-b.size_px.x*0.55,0)),Color.ORANGE,2,160)
	elif e.id in ["fan","magnet"]:
		for obj in things:
			if obj==e or obj.fixed: continue
			for body in obj.bodies:
				var p = b.to_local(body.position)
				if e.id=="fan" and absf(p.x)<70 and p.y<0 and p.y>-480:
					body.apply_central_force(Vector2.UP.rotated(b.rotation)*body.mass*(3450+p.y*5))
				if e.id=="magnet" and obj.id in ["metal","gun","bullet","barrel","rocket","engine","magnet"] and p.length()<570:
					body.apply_central_force(body.position.direction_to(b.position)*body.mass*242000/maxf(p.length(),45))

func simulate(e,dt):
	e.age += dt
	e.recoil=move_toward(e.recoil,0,dt*13)
	if e.bleeding>0:
		e.bleeding=maxf(0,e.bleeding-dt)
		if settings.fx and not e.marks.is_empty() and randf()<dt*6:
			var idx=e.marks.keys().pick_random()
			blood(e.bodies[idx].to_global(e.marks[idx].back()[0]),Vector2.DOWN,1,65)
	e.cooldown -= dt
	if e.burst>0 and e.cooldown<=0:
		fire(e)
		e.burst-=1
		e.cooldown=C.ARMS[e.id].delay
	if e.live:
		var head = e.bodies[0].position
		e.breathe(dt,lake and absf(head.x)<690 and head.y>73)
		if e.air<8 and randf()<0.04: spray(head,Color("98e7ff"),2,55)
	e.stun -= dt
	e.hurt_delay -= dt
	if e.fuse>=0:
		e.fuse -= dt
		if e.fuse<=0:
			var p = e.main().position
			remove_entity(e)
			if e.id in ["glass","crate"]:
				spray(p,Color("c5fcff") if e.id=="glass" else Color("c48850"),27,315)
			else: explode(p)
			return
	var main = e.main()
	if (e.id=="bullet" and e.age>7) or main.position.y>1800 or not main.position.is_finite():
		remove_entity(e)
		return
	if e.active: machinery(e)
	if e.fixed: return
	var g = 0.0 if e.weightless else settings.gravity*96.0
	if e.live: e.flex(dt)
	var submerged = lake and absf(main.position.x)<690 and main.position.y>36
	if e.live and e.hp>0 and not e.relaxed and e.stun<=0 and not submerged and g>0 and not e.detached(7) and not e.detached(9) and (not grab or grab.get_parent()!=e):
		e.balance(g)
	for b in e.bodies:
		b.gravity_scale = g/1536.0
		var hit_speed = b.touch_speed
		if b.touched_spring and b.linear_velocity.y>-1050:
			b.linear_velocity.y = -1080
		elif e.id=="mine" and e.age>0.35 and b.touched_item: e.fuse = 0
		elif e.id=="rocket" and e.active and hit_speed>210: e.fuse = 0
		elif e.id=="tnt" and hit_speed>1250: e.fuse = 0
		elif (e.id=="glass" and hit_speed>620) or (e.id=="crate" and hit_speed>1370): e.fuse = 0
		elif e.live and hit_speed>830 and e.hurt_delay<=0:
			e.hurt_delay = 0.55
			e.stun = 1.5
			e.injury(b,minf(120,(hit_speed-700)*0.055),b.impact_point)
			blood(b.impact_point,Vector2.UP,5,157)
		if hit_speed>350 and clock-last_thud>0.11:
			last_thud = clock
			sound.emit("hit")
		b.touch_speed = 0.0
		b.touched_spring = false
		b.touched_item = false
		var depth = clampf((b.position.y-66)/b.size_px.y+0.5,0,1) if lake and absf(b.position.x)<690 else 0.0
		if depth>0:
			var lift = (0.82 if e.hp<=0 else (0.97 if b.index==0 else 0.99)) if e.live else 1.0/C.PROPS[e.id][3]
			if not b.wet and b.linear_velocity.y>125: spray(Vector2(b.position.x,66),Color("b8faff"),7,208)
			b.apply_central_force((Vector2.UP*lift*g-b.linear_velocity*Vector2(2.15,2.7))*b.mass*depth)
			b.angular_velocity *= maxf(0,1.0-dt*depth*4)
		b.wet = depth>0

func _physics_process(dt):
	clock += dt
	advance_debris(dt)
	for t in traces.duplicate():
		t[2]-=dt
		if t[2]<=0: traces.erase(t)
	if grab and not drag_static:
		var off = hold.rotated(grab.rotation)
		# A damped centre drive keeps corner grabs from feeding angular velocity
		# back into the next force step. Gravity compensation includes attached limbs.
		var e=grab.get_parent()
		var ratio=0.0 if grab.wet else 1.0
		if e.live and not e.detached(grab.index) and not grab.wet:
			ratio=clampf(e.total_mass/grab.mass,1,16)
		var err=cursor-grab.position-off
		var goal=(err*22.0).limit_length(1580)
		var acc=(goal-grab.linear_velocity)*62.0
		var pull=acc.limit_length(46000)+Vector2.UP*96*settings.gravity*ratio*(0 if e.weightless else 1)
		grab.apply_central_force(pull*grab.mass)
		grab.angular_velocity*=0.68
		if e.live:
			for part in e.bodies:
				part.angular_velocity*=0.88
				part.linear_velocity*=0.957

	tension(dt)
	for e in things.duplicate():
		simulate(e,dt)
	for i in range(fx.size()-1,-1,-1):
		var f = fx[i]
		f[3] -= dt
		if f[3]<=0:
			fx.remove_at(i)
		elif f[4]>0:
			f[0] += f[1]*dt
			f[1].y += dt*755
	shake = move_toward(shake,0,dt*59)
	$Camera.offset = Vector2(randf()-0.5,randf()-0.5)*shake
	refresh()

func refresh():
	queue_redraw()
	$Front.queue_redraw()

func draw_front():
	var n = $Front
	var hover = hit(cursor) if over else null
	for e in things:
		var b = e.main()
		for stain in e.stains:
			var pt=e.bodies[stain[0]].to_global(stain[1])
			n.draw_rect(Rect2(pt-Vector2.ONE*2,Vector2.ONE*stain[2]),Color("861e2a"))
		if e.fixed:
			n.draw_rect(Rect2(b.position-Vector2(6,6),Vector2(12,12)),Color("123745"))
			n.draw_rect(Rect2(b.position-Vector2(3,3),Vector2(6,6)),Color("75faff"))
		if follow==e:
			var top=b.position-Vector2(0,151 if e.live else b.size_px.y/2+22)
			n.draw_colored_polygon(PackedVector2Array([top+Vector2(-9,-7),top+Vector2(9,-7),top+Vector2(0,3)]),Color("bafa58"))
		if e.active:
			n.draw_texture(images.glow,b.position-Vector2(64,64),Color("adff4566"))
			n.draw_circle(b.position,5,Color.GREEN_YELLOW)
		if e.live:
			for leg in [7,9]:
				var foot=e.bodies[leg]
				n.draw_set_transform(foot.position,foot.rotation)
				n.draw_rect(Rect2(-8,10,24,10),Color("21252a"))
				n.draw_rect(Rect2(-6,11,20,4),Color("485359"))
				n.draw_rect(Rect2(10,12,4,3),Color("c4d5cb"))
			n.draw_set_transform(Vector2.ZERO)
			for joint in C.JOINTS:
				if joint[1] not in e.broken: continue
				for side in [0,1]:
					var idx=joint[side]
					var limb=e.bodies[idx]
					var anchor=(Vector2(joint[2],joint[3])-Vector2(C.PARTS[idx][0],C.PARTS[idx][1]))*3
					n.draw_set_transform(limb.to_global(anchor),limb.rotation)
					n.draw_rect(Rect2(-7,-4,14,9),Color("621829"))
					n.draw_rect(Rect2(-5,-3,10,5),Color("c63834"))
					n.draw_rect(Rect2(-2,-3,4,7),Color("f9dcb6"))
				n.draw_set_transform(Vector2.ZERO)
			if settings.anatomy:
				for idx in range(1,10):
					var limb=e.bodies[idx]
					n.draw_set_transform(limb.position,limb.rotation)
					var size=limb.size_px.y*0.4
					var split=idx in e.fractures
					for side in [-1,1]:
						n.draw_line(Vector2(0,size*side),Vector2(4*side if split else 0,0),Color("eddcc0"),4)
						n.draw_circle(Vector2(0,size*side),3.7,Color("fff1ce"))
					if split: n.draw_rect(Rect2(-4,-2,8,4),Color("a41733"))
				n.draw_set_transform(Vector2.ZERO)
			if settings.anatomy or not e.wounds.is_empty():
				for i in 4:
					if not settings.anatomy and e.organs[i]>30: continue
					var part=e.bodies[0 if i==0 else 1]
					var center=part.to_global(Vector2(0,[0,-17,0,18][i]))
					var col=Color(["e4a8c9","ec8d92","e12d42","a66046"][i]) if e.organs[i]>0 else Color("42333a")
					var masks=[["0110110","1111111","1101011","1111111","0111110"],["0101010","1101011","1110111","1110111","1100011"],["0110110","1111111","0111110","0011100","0001000"],["0111110","1111111","1111100","1110000","0100000"]]
					n.draw_set_transform(center,part.rotation)
					for row in 5:
						for col_idx in 7:
							if masks[i][row][col_idx]=="1":
								var pixel=Vector2((col_idx-3)*3,row*3-6)
								n.draw_rect(Rect2(pixel,Vector2(3,3)),col.lightened(0.22) if row<2 else col.darkened(row*0.08))
					n.draw_set_transform(Vector2.ZERO)
					if settings.anatomy and hover and hover.get_parent()==e:
						var title=["Мозг","Лёгкие","Сердце","Печень"][i]
						n.draw_string(ThemeDB.fallback_font,center+Vector2(44,5),title+(" ×" if e.organs[i]<=0 else ""),HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color.WHITE)
			if e.hp<=0:
				var head=e.bodies[0]
				n.draw_set_transform(head.position,head.rotation)
				n.draw_line(Vector2(9,-9),Vector2(23,6),Color.BLACK,4)
				n.draw_line(Vector2(9,6),Vector2(23,-9),Color.BLACK,4)
				n.draw_set_transform(Vector2.ZERO)
	for t in traces:
		var tip=t[0].lerp(t[1],clampf(1.0-t[2]/0.065,0,1))
		n.draw_line(tip.move_toward(t[0],74),tip,Color("fff1ba"),1.6)
	render_debris(n)

	if hover and not grab:
		n.draw_set_transform(hover.position,hover.rotation)
		n.draw_rect(Rect2(-hover.size_px/2,hover.size_px),Color("ff6953") if tool=="delete" else Color("daff92bb"),false,2)
		n.draw_set_transform(Vector2.ZERO)
	for l in ties:
		if l[0]=="grip":
			var actor=l[1].get_parent()
			for idx in [3,5]:
				if idx!=l[1].index and (l[1].index!=3 or actor.detached(idx)): continue
				var arm=actor.bodies[idx]
				n.draw_set_transform(arm.to_global(Vector2(0,14)),arm.rotation)
				n.draw_rect(Rect2(-7,-5,14,11),Color("25222a"))
				n.draw_rect(Rect2(-5,-5,10,9),Color({"carrot":"ed8830","cuke":"76bb46","corn":"ffcb52","radish":"ea4740","beet":"d94e76","eggplant":"945caf"}[actor.id]))
			n.draw_set_transform(Vector2.ZERO)
			continue
		var a = l[1].to_global(l[2])
		var b = l[3].to_global(l[4]) if l[3] else l[4]
		n.draw_line(a,b,Color("142235"),7)
		n.draw_line(a,b,Color("f7b65f") if l[0]=="rope" else Color("b9e8ff"),4)
		if l[0]=="spring":
			for i in range(1,mini(350,int(a.distance_to(b)/10))):
				n.draw_circle(a.move_toward(b,i*10.0),5,Color("c9dbe5"))
		for p in [a,b]:
			n.draw_circle(p,6,Color("213548"))
			n.draw_circle(p,3,Color("ffcd49"))
	if lake: water(n)
	for f in fx:
		if f[4]==0:
			var s = Vector2.ONE*(670-1120*f[3])
			n.draw_texture_rect(images.flash,Rect2(f[0]-s/2,s),false,Color(1,1,1,minf(1,6*f[3])))
		else:
			n.draw_rect(Rect2(f[0],Vector2.ONE*f[4]),Color(f[2],minf(1,4*f[3])))
	if marquee!=null:
		var region=Rect2(marquee,cursor-marquee).abs()
		n.draw_rect(region,Color("acf44a24"))
		n.draw_rect(region,Color("b1ef67"),false,2)
	for e in selected:
		var region=Rect2(e.main().position,Vector2.ZERO)
		for body in e.bodies:
			region=region.merge(Rect2(body.position-body.size_px/2,body.size_px))
		n.draw_rect(region.grow(6),Color("b1ef67"),false,2)
	if wire: n.draw_line(wire[0].to_global(wire[1]),cursor,Color("b0f344"),2.5)
	if grab: n.draw_line(grab.to_global(hold),cursor,Color.WHITE,1.5)
	if over and tool=="spawn" and not grab and not hover:
		var tex = cache[item]
		var sz = tex.get_size()*3.0
		var delta = Vector2(0,-15) if item in C.VEG else Vector2.ZERO
		n.draw_texture_rect(tex,Rect2(place(cursor)-sz/2+delta,sz),false,Color(1,1,1,0.6))

func fire(e):
	var b=e.main()
	var spec=C.ARMS[e.id]
	var stab=e.id=="blade"
	var pellets=7 if e.id=="shotgun" else 1
	var muzzle=b.to_global(Vector2(b.size_px.x/2,spec.bore))
	var grip=grip_for(e)
	var ignored=e.own.duplicate()
	if grip: ignored.append_array(grip[1].get_parent().own)
	for j in pellets:
		var spread=(j-3)*0.041+randf_range(-0.013,0.013) if pellets>1 else 0.0
		var axis=Vector2.RIGHT.rotated(b.rotation+spread)
		var origin=b.to_global(Vector2(0,spec.bore))
		var end=origin+axis*(103 if stab else 3500)
		var excluded=ignored.duplicate()
		var power=float(spec.power)
		for step in 2:
			var ray=PhysicsRayQueryParameters2D.create(origin,end,3,excluded)
			var contact=get_world_2d().direct_space_state.intersect_ray(ray)
			if not contact: break
			var target=contact.collider
			var point=contact.position
			if not target is RigidBody2D:
				end=point
				break
			var victim=target.get_parent()
			if not target.freeze: target.apply_impulse(axis*spec.push*power/spec.power,point-target.position)
			if victim.live:
				victim.injury(target,power,point)
				blood(point,-axis,4,125)
				if spec.through>0 and step==0:
					# Reverse ray against just this oriented box to locate the exit.
					var p=target.to_local(point)
					var v=axis.rotated(-target.rotation)
					var extent=target.size_px*0.5
					var dist=INF
					for i in 2:
						if absf(v[i])>0.0001:
							dist=minf(dist,(signf(v[i])*extent[i]-p[i])/v[i])
					if dist>0 and dist<100:
						var exit_point=point+axis*dist
						victim.scar(target,exit_point,power*1.14)
						blood(exit_point,axis,9,355)
						excluded.append(target.get_rid())
						origin=exit_point+axis*0.01
						power*=spec.through
						continue
			elif victim.id in ["glass","mine","tnt","crate","rocket"]: victim.fuse=0
			else: spray(point,Color("ffc781"),4,122)
			end=point
			break
		if not stab: traces.append([muzzle,end,0.065])
	if not stab and settings.fx:
		flashes.append([muzzle,b.rotation,0.06,1.55 if pellets>1 else 1.0])
		if cases.size()>=48: cases.pop_front()
		cases.append([b.to_global(Vector2(-6,spec.bore)),Vector2(-115,-215).rotated(b.rotation+randf_range(-0.2,0.2)),1.6,0.0,pellets>1])
	if not b.freeze:
		b.apply_central_impulse(Vector2.LEFT.rotated(b.rotation)*spec.kick*(0.5 if grip else 1.0))
		b.angular_velocity-=spec.rise
	e.recoil=spec.rise
	sound.emit("hit" if stab else "boom")

func blood(point,axis,amount,speed):
	if not settings.fx: return
	for j in amount:
		if drops.size()>=160: break
		var velocity=axis.rotated(randf_range(-0.65,0.65))*speed*randf_range(0.35,1.2)
		drops.append([point,velocity,1.35,randf_range(1.7,4.0)])

func advance_debris(dt):
	for f in flashes.duplicate():
		f[2]-=dt
		if f[2]<=0: flashes.erase(f)
	for group in [cases,drops]:
		for i in range(group.size()-1,-1,-1):
			var d=group[i]
			d[2]-=dt
			if d[2]<=0 or (lake and absf(d[0].x)<690 and d[0].y>66):
				group.remove_at(i)
				continue
			d[1].y+=dt*settings.gravity*72
			var next=d[0]+d[1]*dt
			var shell=d.size()==5
			if shell: d[3]+=dt*15
			var ray=PhysicsRayQueryParameters2D.create(d[0],next,2 if shell else 3)
			var contact=get_world_2d().direct_space_state.intersect_ray(ray)
			if not contact:
				d[0]=next
				continue
			if shell:
				d[0]=contact.position+contact.normal*2
				d[1]=d[1].bounce(contact.normal)*0.39
				if d[1].length()<32: group.remove_at(i)
				continue
			var body=contact.collider
			if body is RigidBody2D:
				var spots=body.get_parent().stains
				if spots.size()>=24: spots.pop_front()
				spots.append([body.index,body.to_local(contact.position),d[3]])
			else:
				var merged=false
				for pool in pools:
					if pool[0].distance_to(contact.position)<13:
						pool[1]=minf(43,pool[1]+d[3])
						merged=true
						break
				if not merged:
					if pools.size()>=180: pools.pop_front()
					pools.append([contact.position,d[3]*1.6])
			group.remove_at(i)

func render_debris(n):
	for p in pools:
		n.draw_rect(Rect2(p[0]-Vector2(p[1],2),Vector2(p[1]*2,4)),Color("671527"))
		n.draw_rect(Rect2(p[0]-Vector2(p[1]*0.55,3),Vector2(p[1],2)),Color("c83636"))
	for d in drops:
		n.draw_line(d[0],d[0]-(d[1]*0.024).limit_length(11),Color("ad2430"),d[3])
	for c in cases:
		n.draw_set_transform(c[0],c[3])
		n.draw_rect(Rect2(-4,-2,8,4),Color("c94728") if c[4] else Color("daa449"))
		n.draw_rect(Rect2(-4,-2,2,4),Color("fff0a1"))
	for f in flashes:
		n.draw_set_transform(f[0],f[1],Vector2.ONE*f[3])
		n.draw_texture_rect(images.glow,Rect2(-48,-64,128,128),false,Color("ffab40ac"))
		n.draw_colored_polygon(PackedVector2Array([Vector2.ZERO,Vector2(22,-12),Vector2(16,-4),Vector2(40,0),Vector2(16,4),Vector2(22,12)]),Color("ffb73b"))
		n.draw_rect(Rect2(0,-3,21,6),Color("fffade"))
	n.draw_set_transform(Vector2.ZERO)

# A grip is a saved link between a forearm and the handle of a weapon.
func grip_for(e):
	for link in ties:
		if link[0]=="grip" and (link[1].get_parent()==e or link[3].get_parent()==e):
			return link
	return null

func equip(e):
	var current = grip_for(e)
	if current:
		release_link(current)
		return
	var actor = e if e.live else null
	var weapon = e if e.id in C.WEAPONS else null
	if not actor and not weapon: return
	var best = 290.0
	for candidate in things:
		if candidate==e or grip_for(candidate): continue
		var person = e if e.live else candidate
		var gun = candidate if e.live else e
		if not person.live or person.hp<=0 or person.detached(5) or gun.id not in C.WEAPONS: continue
		var distance = person.bodies[5].position.distance_to(gun.main().position)
		if distance<best:
			best = distance
			actor = person
			weapon = gun
	if not weapon or not actor:
		notify.emit("Поднеси оружие ближе к руке")
		return
	var arm = actor.bodies[3 if weapon.id in ["rifle","shotgun"] and not actor.detached(3) else 5]
	var gun_body = weapon.main()
	weapon.lock(false)
	var handle = C.ARMS[weapon.id].handle
	gun_body.rotation = actor.main().rotation
	gun_body.position = arm.to_global(Vector2(0,14))-handle.rotated(gun_body.rotation)
	tie("grip",arm,Vector2(0,14),gun_body,handle)
	notify.emit("F — применить оружие   ·   G — бросить")

func release_link(link):
	if link[0]=="grip":
		link[1].get_parent().held_rid=RID()
		for limb in link[1].get_parent().bodies:
			limb.remove_collision_exception_with(link[3])
			link[3].remove_collision_exception_with(limb)
		link[3].mass = link[3].get_meta("full_mass",link[3].mass)
		link[3].z_index = 0
	if link[6]: link[6].free()
	ties.erase(link)

func select_rect(a,b):
	selected.clear()
	var area = Rect2(a,b-a).abs()
	for e in things:
		for body in e.bodies:
			if area.has_point(body.position):
				selected.append(e)
				break
	marquee = null
	refresh()

func batch(action):
	if selected.is_empty(): return
	checkpoint()
	var group = selected.duplicate()
	match action:
		"ice":
			var freeze = not group.all(func(e): return e.fixed)
			for e in group: e.lock(freeze)
		"delete":
			for e in group: remove_entity(e)
		"copy":
			var needed = 0
			var left = INF
			var right = -INF
			for e in group:
				needed += e.bodies.size()
				for b in e.bodies:
					left = minf(left,b.position.x-b.size_px.x/2)
					right = maxf(right,b.position.x+b.size_px.x/2)
			if count+needed>MAX_BODIES:
				notify.emit("Слишком много объектов")
				return
			var delta = Vector2(right-left+32,0)
			var clones = {}
			for e in group:
				var dupe = spawn(e.id,e.main().position+delta)
				dupe.restore(e.serialize())
				dupe.move(delta)
				clones[e]=dupe
			for link in ties.duplicate():
				var a = link[1]
				var b = link[3]
				if not clones.has(a.get_parent()) or (b and not clones.has(b.get_parent())): continue
				var nb = clones[b.get_parent()].bodies[b.index] if b else null
				tie(link[0],clones[a.get_parent()].bodies[a.index],link[2],nb,link[4] if b else link[4]+delta,link[5])
			selected=clones.values()
	refresh()
