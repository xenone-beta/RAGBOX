extends SceneTree
# Automated regression check. Run in an isolated user data directory.
var app
var passed := true

func _initialize():
	call_deferred("run")

func check(condition,label):
	if not condition:
		push_error("FAILED: "+label)
		passed = false
	else: print("OK  ",label)

func wait_ticks(frames):
	for i in frames: await physics_frame

func click(pos):
	for down in [true,false]:
		var event = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = pos
		event.pressed = down
		root.push_input(event,true)
		await process_frame

func run():
	app = load("res://scenes/Main.tscn").instantiate()
	root.add_child(app)
	app.settings.volume = 0 # Headless runner uses the dummy audio driver.
	await process_frame
	await click(Vector2(358,372))
	check(app.modal=="maps","Play button opens the map menu")
	await click(Vector2(498,378))
	check(app.playing,"Map button starts the level")
	if not app.playing:
		quit(1)
		return
	var world = app.world
	await wait_ticks(250)
	var carrot = world.things[0]
	var origin=carrot.main().position
	var drift=0.0
	for tick in 150:
		await physics_frame
		drift=maxf(drift,origin.distance_to(carrot.main().position))
	print("Standing displacement: ",drift)
	check(drift<5,"Standing drift below 5 px")
	check(carrot.bodies.size()==10 and absf(carrot.main().position.y+99)<8 and carrot.hp>90,"10 bodies, stable upright pose")
	app.dispatch("time")
	await wait_ticks(3)
	var before = world.clock
	await wait_ticks(5)
	check(is_equal_approx(before,world.clock),"Pause")
	app.dispatch("step")
	await wait_ticks(5)
	check(world.clock>before and world.clock-before<0.035,"Single step")
	app.dispatch("item-beet")
	await click(Vector2(440,340))
	check(world.things.size()==7,"Mouse places a beet")
	var beet = world.things.back()
	world.interact(beet,"ice")
	world.down(beet.main().position,true)
	world.drag(Vector2(-330,-360))
	world.up(Vector2(-330,-360))
	check(beet.fixed and beet.main().position.is_equal_approx(Vector2(-330,-360)),"Paused movement")
	app.context(beet,Vector2(490,230))
	app.dispatch("do-copy")
	check(world.things.size()==8,"Context menu copy")
	world.undo()
	check(world.things.size()==7,"Undo")
	for kind in ["rope","spring","weld"]:
		var a = world.things[0].main()
		var b = world.things[1].main()
		world.tie(kind,a,Vector2.ZERO,b,Vector2.ZERO)
	var data = world.snapshot()
	world.clear_scene()
	var testfile = "check_"+str(Time.get_ticks_usec())
	check(app.write_save(testfile,data),"Write binary save")
	world.restore(app.read_save(testfile))
	DirAccess.remove_absolute("user://"+testfile)
	check(world.things.size()==7 and world.ties.size()==3,"Restore bodies and links")
	world.clear_scene()
	app.dispatch("time")
	var man=world.spawn("carrot",Vector2(0,-101))
	var rifle=world.spawn("rifle",Vector2(110,-40))
	world.interact(rifle,"ghost")
	world.interact(rifle,"gravity")
	check(rifle.main().collision_mask==2 and rifle.main().gravity_scale==0,"Per-object settings")
	world.interact(rifle,"ghost")
	world.interact(rifle,"gravity")
	world.interact(rifle,"follow")
	check(world.follow==rifle,"Follow target")
	world.center_camera()
	world.interact(man,"grip")
	await wait_ticks(160)
	print("Hand: ",man.bodies[5].position," / gun: ",rifle.main().position," angle: ",rifle.main().rotation," torso: ",man.main().position)
	check(world.grip_for(man)!=null and rifle.main().position.distance_to(man.bodies[5].position)<90,"Weapon held")
	world.interact(man,"bolt")
	await wait_ticks(2)
	check(not world.traces.is_empty() and man.hp==100,"Character shoots")
	world.select_rect(Vector2(-230,-400),Vector2(250,40))
	world.batch("copy")
	check(world.things.size()==4 and world.ties.size()==2,"Duplicate group with grips")
	world.restore(world.snapshot())
	check(world.grip_for(world.things[0])!=null,"Restored grip")
	world.interact(world.things[0],"grip")
	check(world.ties.size()==1,"Drop weapon")
	world.clear_scene()
	var gun = world.spawn("gun",Vector2(0,-100))
	world.interact(gun,"bolt")
	check(world.things.back().id=="bullet","Cannon")
	world.spawn("tnt",Vector2(-440,-50))
	world.explode(Vector2(-440,-50))
	await wait_ticks(30)
	check(world.things.size()==2,"Explosion chain")
	app.dispatch("pause")
	app.dispatch("settings")
	await process_frame
	check(app.modal=="settings" and app.dialogs.find_children("*","HSlider",true,false).size()==2,"Settings sliders")
	app.dispatch("files")
	await process_frame
	app.dispatch("back")
	app.dispatch("settings")
	app.dispatch("back")
	app.dispatch("help")
	await process_frame
	app.dispatch("back")
	app.dispatch("play")
	app.dispatch("map1")
	app.dispatch("yes")
	world = app.world
	world.clear_scene()
	var a = world.spawn("crate",Vector2(0,-270))
	var b = world.spawn("metal",Vector2(150,-270))
	await wait_ticks(340)
	check(a.main().position.y<100 and b.main().position.y>540,"Wood floats and steel sinks")
	world.clear_scene()
	app.dispatch("cat3")
	var veg=world.spawn("carrot",Vector2(0,320))
	await wait_ticks(1350)
	check(veg.hp<=0 and veg.air<=0,"Drowning")
	world.clear_scene()
	veg=world.spawn("cuke",Vector2(0,-300))
	var knife=world.spawn("blade",Vector2(-85,-254))
	await wait_ticks(1)
	world.fire(knife)
	check(veg.broken.size()>0,"Knife separates limb")
	veg.injury(veg.main(),110,veg.main().position)
	check(veg.organs[2]==0 and veg.hp==0,"Heart injury")
	world.restore(world.snapshot())
	check(world.things[0].broken.size()>0 and world.things[0].organs[2]==0,"Injury save")
	world.clear_scene()
	var j = 0
	for kind in world.C.NAMES:
		var obj = world.spawn(kind,Vector2((j%9-4)*172,-220-floorf(j/9.0)*280))
		if kind in world.C.MACHINES: world.interact(obj,"bolt")
		j+=1
	await wait_ticks(190)
	var valid = true
	for item in world.things:
		for part in item.bodies:
			if not part.position.is_finite(): valid = false
	check(valid and j==29,"Full catalog stress test")
	app.dispatch("menu")
	await process_frame
	check(not app.playing and app.get_node("Title").visible,"Return to menu")
	quit(0 if passed else 1)
