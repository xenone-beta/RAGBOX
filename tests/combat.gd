extends SceneTree
var ok=true
func _initialize():
	call_deferred("run")
func check(test,label):
	if not test:
		ok=false
		push_error(label)
	else: print("OK  ",label)
func run():
	var w=load("res://scenes/Sandbox.tscn").instantiate()
	root.add_child(w)
	w.setup(0,{"gravity":16,"night":false,"fx":true,"shake":false,"grid":false,"anatomy":true,"snap":false},false)
	for key in ["rifle","shotgun","pistol"]:
		var actor=w.spawn("cuke",Vector2(0,-100))
		var e=w.spawn(key,Vector2(100,-55))
		w.equip(actor)
		for tick in 230: await physics_frame
		var b=e.main()
		var support=b.to_global(w.C.ARMS[key].handle+Vector2(51,-5))
		var palm=actor.bodies[5].to_global(Vector2(0,14))
		print(key," torso ",actor.main().position," main angles ",actor.bodies[2].rotation," ",actor.bodies[3].rotation," palm ",palm," target ",support," err ",palm.distance_to(support)," bore ",b.to_global(Vector2(0,w.C.ARMS[key].bore))," rot ",b.rotation," grip gap ",w.grip_for(actor)[1].to_global(Vector2(0,14)).distance_to(b.to_global(w.C.ARMS[key].handle))," arms ",actor.bodies[4].rotation," ",actor.bodies[5].rotation)
		if key!="pistol": check(palm.distance_to(support)<5,"Supporting hand "+key)
		check(absf(b.rotation)<0.06,"Barrel level "+key)
		w.fire(e)
		check(w.cases.size()==1 and w.flashes.size()==1 and actor.hp==100,"Case, flash, shooter "+key)
		for tick in 55: await physics_frame
		check(absf(b.rotation)<0.08 and b.linear_velocity.length()<42,"Recoil settles "+key)
		w.clear_scene()
	var pistol=w.spawn("pistol",Vector2(-180,-146.5))
	pistol.lock(true)
	var a=w.spawn("carrot",Vector2(0,-100))
	var b=w.spawn("beet",Vector2(187,-100))
	a.lock(true)
	b.lock(true)
	for tick in 3: await physics_frame
	w.fire(pistol)
	check(a.marks.get(0,[]).size()==2 and b.marks.has(0),"Through shot")
	if a.marks.has(0):
		check(a.marks[0][0][0].x<0 and a.marks[0][1][0].x>0,"Entry and exit")
	a.injury(a.bodies[7],55,a.bodies[7].position)
	check(7 in a.fractures and not a.detached(7),"Fracture before separation")
	for tick in 145: await physics_frame
	check(w.pools.size()>0,"Blood reaches ground")
	var state=w.snapshot()
	w.restore(state)
	check(w.things[1].marks==a.marks and w.pools==state.pools and 7 in w.things[1].fractures,"Save wound geometry")
	for obj in state.objects: obj.resize(15)
	w.restore(state)
	check(w.things[1].wounds.has(7),"Legacy damage")
	quit(0 if ok else 1)
